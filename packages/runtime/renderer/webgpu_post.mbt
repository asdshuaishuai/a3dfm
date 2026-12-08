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
  #|@group(1) @binding(8) var lensBlur: texture_2d<f32>;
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
  #|// the blur disc of a point at view depth z, in pixels of the full frame
  #|fn lensCircle(z: f32) -> f32 {
  #|  return post.value5.x * post.value6.x * (post.value0.y * 0.5) / post.value5.y * abs(1.0 - post.value5.y / z);
  #|}
  #|
  #|// interleaved gradient noise turns every pixel's tap spiral
  #|fn lensTurn(p: vec2f) -> f32 {
  #|  return fract(52.9829189 * fract(dot(p, vec2f(0.06711056, 0.00583715))));
  #|}
  #|
  #|@fragment
  #|fn dofMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let full = post.value0.xy;
  #|  let half = post.value0.zw;
  #|  // the pixel's centre in rows counted from the bottom, as the scene's uv is
  #|  let point = vec2f(floor(position.x) + 0.5, half.y - 0.5 - floor(position.y));
  #|  let centre = point * 2.0;
  #|  let uv = point / half;
  #|  // the disc is gathered at half resolution, one lens sample per tap. The texel's colour
  #|  // is the average of the four full-resolution texels under it, so its depth is the
  #|  // nearest the lens reads among them: a texel holding part of a nearer surface is
  #|  // blurred by that surface's disc, whichever of its rows the surface covers
  #|  let corner = vec2i(centre);
  #|  let depth = min(
  #|    min(fetchLensDepth(corner), fetchLensDepth(corner + vec2i(-1, 0))),
  #|    min(fetchLensDepth(corner + vec2i(0, -1)), fetchLensDepth(corner + vec2i(-1, -1)))
  #|  );
  #|  // no wider than the tap budget covers: beyond it the disc would be a scatter of points
  #|  let radius = min(lensCircle(depth) * 0.5, 7.0);
  #|  var sum = fetchColor(source, uv);
  #|  if (radius > 0.75) {
  #|    let taps = i32(clamp(ceil(radius * radius * 1.5), 6.0, 64.0));
  #|    // a golden-angle spiral turned per pixel; each tap is the last one turned by the
  #|    // golden angle again, so the loop carries no trigonometry
  #|    let turn = 6.2831853 * lensTurn(point);
  #|    var direction = vec2f(cos(turn), sin(turn));
  #|    let spread = radius * 2.0 / sqrt(f32(taps));
  #|    var total = sum;
  #|    for (var index = 0; index < 64; index = index + 1) {
  #|      if (index >= taps) {
  #|        break;
  #|      }
  #|      let offset = direction * (spread * sqrt(f32(index) + 0.5));
  #|      // the tap is one texel, colour and depth alike: a filtered colour would carry the
  #|      // far side of a silhouette into a tap whose depth is on the near side
  #|      let tapTexel = clamp(vec2i(floor(centre + offset)), vec2i(0), vec2i(full) - vec2i(1));
  #|      let tapDepth = fetchLensDepth(tapTexel);
  #|      // a lens sample's ray is read where it meets the depth it finds: a sharper layer's
  #|      // footprint around this pixel is the smaller, so the sample is drawn in by the
  #|      // ratio of the two discs; a blurrier one is read where it lies. A surface in focus
  #|      // therefore neither bleeds nor takes colour, whatever side of a silhouette its
  #|      // pixel centre falls
  #|      let scale = min(1.0, min(lensCircle(tapDepth) * 0.5, 7.0) / radius);
  #|      let sampleTexel = clamp(vec2i(floor(centre + offset * scale)), vec2i(0), vec2i(full) - vec2i(1));
  #|      total = total + textureLoad(source, vec2i(sampleTexel.x, i32(full.y) - 1 - sampleTexel.y), 0).rgb;
  #|      direction = vec2f(
  #|        direction.x * -0.73736888 - direction.y * 0.67549029,
  #|        direction.x * 0.67549029 + direction.y * -0.73736888,
  #|      );
  #|    }
  #|    sum = total / (1.0 + f32(taps));
  #|  }
  #|  // premultiplied by its share of the blur: a texel in focus adds nothing to a blurred neighbour
  #|  let blend = clamp(radius * 2.0 - 1.0, 0.0, 1.0);
  #|  return vec4f(sum * blend, blend);
  #|}
  #|
  #|@fragment
  #|fn presentLensMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let uv = clamp(input.uv, vec2f(0.001), vec2f(0.999));
  #|  // in focus is a disc under a pixel wide; the blur takes over from there
  #|  let disc = lensCircle(linearDepth(fetchDepth(vec2i(floor(uv * post.value0.xy)))));
  #|  let clamped = clamp(uv, vec2f(0.001), vec2f(0.999));
  #|  let gathered = textureSampleLevel(lensBlur, postSampler, textureUv(clamped), 0.0);
  #|  let blurred = select(fetchColor(source, uv), gathered.rgb / max(gathered.a, 0.0001), gathered.a > 0.0001);
  #|  let color = mix(fetchColor(source, uv), blurred, clamp(disc - 1.0, 0.0, 1.0));
  #|  let ao = fetchScalar(auxA, uv);
  #|  let bloom = fetchColor(auxB, uv) * 0.5 + fetchColor(auxC, uv) * 0.3 + fetchColor(auxD, uv) * 0.2;
  #|  var graded = color * mix(1.0, ao, post.value2.z) + bloom * post.value2.w;
  #|  if (post.value0.z > 0.5) {
  #|    graded = graded * fetchScalar(auxA, vec2f(0.5));
  #|  }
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
  #|// the depth the lens reads, in view units: of one texel and the four it touches
  #|fn lensDepthAt(p: vec2i) -> f32 {
  #|  let around = min(
  #|    min(linearDepth(fetchDepth(p + vec2i(1, 0))), linearDepth(fetchDepth(p - vec2i(1, 0)))),
  #|    min(linearDepth(fetchDepth(p + vec2i(0, 1))), linearDepth(fetchDepth(p - vec2i(0, 1))))
  #|  );
  #|  return min(linearDepth(fetchDepth(p)), around);
  #|}
  #|
  #|// a texel that straddles a silhouette is resolved at its pixel centre alone, while its
  #|// colour averages every sample: read as that centre it belongs to the far side, and its
  #|// near half travels into the far blur. The lens therefore reads each texel as near as the
  #|// nearest surface it touches
  #|@fragment
  #|fn lensDepthMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let p = vec2i(i32(floor(position.x)), i32(post.value0.y) - 1 - i32(floor(position.y)));
  #|  return vec4f(lensDepthAt(p), 0.0, 0.0, 1.0);
  #|}
  #|
  #|fn fetchLensDepth(p: vec2i) -> f32 {
  #|  let clamped = clampPixel(p);
  #|  let row = i32(post.value0.y) - 1 - clamped.y;
  #|  return textureLoad(auxA, vec2i(clamped.x, row), 0).r;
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
  #|  if (post.value0.z > 0.5) {
  #|    graded = graded * fetchScalar(auxA, vec2f(0.5));
  #|  }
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
  #|@fragment
  #|fn lumaDownMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let cell = floor(input.uv * 16.0);
  #|  var sum = 0.0;
  #|  for (var oy = 0; oy < 4; oy++) {
  #|    for (var ox = 0; ox < 4; ox++) {
  #|      let sampleUv = (cell * 4.0 + vec2f(f32(ox), f32(oy)) + vec2f(0.5)) / 64.0;
  #|      let rgb = max(fetchColor(source, sampleUv), vec3f(0.0));
  #|      let luma = dot(rgb, vec3f(0.2126, 0.7152, 0.0722));
  #|      sum = sum + log(max(luma, 1e-4));
  #|    }
  #|  }
  #|  return vec4f(sum / 16.0, 0.0, 0.0, 1.0);
  #|}
  #|
  #|@fragment
  #|fn lumaAvgMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  var sum = 0.0;
  #|  for (var y = 0; y < 16; y++) {
  #|    for (var x = 0; x < 16; x++) {
  #|      sum = sum + textureLoad(source, vec2i(x, y), 0).r;
  #|    }
  #|  }
  #|  let avgLuma = exp(sum / 256.0);
  #|  let keyValue = 0.18 * post.value0.x;
  #|  let autoGain = clamp(keyValue / max(avgLuma, 1e-4), 0.125, 8.0);
  #|  let gain = mix(1.0, autoGain, post.value0.y);
  #|  return vec4f(gain, avgLuma, 0.0, 1.0);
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
  #|  normals: vec4f,
  #|  lightVP: mat4x4f,
  #|  shadowing: vec4f,
  #|  inverseLightVP: mat4x4f,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> volume: VolumeUniforms;
  #|@group(1) @binding(1) var volumeDensity: texture_3d<f32>;
  #|@group(1) @binding(2) var volumeColour: texture_3d<f32>;
  #|@group(1) @binding(3) var volumeDepth: texture_depth_2d;
  #|@group(1) @binding(4) var volumeSampler: sampler;
  #|@group(1) @binding(5) var volumeNoise: texture_3d<f32>;
  #|@group(1) @binding(6) var noiseSampler: sampler;
  #|@group(1) @binding(7) var volumeShadow: texture_depth_2d;
  #|@group(1) @binding(8) var volumeShadowSampler: sampler_comparison;
  #|@group(2) @binding(0) var probeTexture: texture_2d<f32>;
  #|@group(2) @binding(1) var probeSampler: sampler;
  #|
  #|// the normal shading is a pipeline constant: a pipeline that does not ask
  #|// for it is compiled without that code. It has to be a constant and not a
  #|// uniform, because a software rasteriser's just-in-time compiler runs the
  #|// march several times slower with that code merely inside the loop, taken
  #|// or not
  #|override volume_normals : bool = false;
  #|
  #|// the second switch, for a field that receives the key light's shadow: its
  #|// samples read the light's depth map, which the group carries for every field
  #|override volume_geometry_shadow : bool = false;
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
  #|// the shadow box's own measures, as the main shader reads them off the
  #|// light's matrix: one lateral texel in world units, and the depth range
  #|fn volumeShadowMeasures() -> vec2f {
  #|  return vec2f(
  #|    2.0 / (length(vec3f(volume.lightVP[0].x, volume.lightVP[1].x, volume.lightVP[2].x)) * 1024.0),
  #|    2.0 / length(vec3f(volume.lightVP[0].z, volume.lightVP[1].z, volume.lightVP[2].z)),
  #|  );
  #|}
  #|
  #|// the key light's shadow at a sample: the lookup a surface would get at the
  #|// same point. The map holds the first caster along the light's axis, so one
  #|// lookup says whether geometry stands between the sample and the light. A
  #|// sample has no surface: the frontal face's bias, no slope, the plain
  #|// 3x3 filter
  #|fn volumeShadowAt(location: vec3f) -> f32 {
  #|  let clip = volume.lightVP * vec4f(location, 1.0);
  #|  let projected = clip.xyz / clip.w * 0.5 + vec3f(0.5);
  #|  if (projected.z > 1.0 || projected.x < 0.0 || projected.x > 1.0 || projected.y < 0.0 || projected.y > 1.0) {
  #|    return 1.0;
  #|  }
  #|  let shadowUv = vec2f(projected.x, 1.0 - projected.y);
  #|  let box = volumeShadowMeasures();
  #|  let bias = box.x * 1.7013 / box.y;
  #|  var visibility = 0.0;
  #|  for (var x: i32 = -1; x <= 1; x = x + 1) {
  #|    for (var y: i32 = -1; y <= 1; y = y + 1) {
  #|      let offset = vec2f(f32(x), f32(y)) / 1024.0;
  #|      visibility += textureSampleCompareLevel(volumeShadow, volumeShadowSampler, shadowUv + offset, projected.z - bias);
  #|    }
  #|  }
  #|  return visibility / 9.0;
  #|}
  #|
  #|// the normal of a sample: against the density's gradient, so it points out
  #|// of a dense part; and how much the sample is like a surface, by the share
  #|// of its density the gradient takes across one cell (a quarter and it is one)
  #|fn volumeNormalAt(location: vec3f, uvw: vec3f, density: f32, size: vec3f) -> vec4f {
  #|  let step = 1.0 / volume.normals.z;
  #|  let cell = size * step;
  #|  var gradient = vec3f(0.0);
  #|  if (volume.noiseB.w > 0.5) {
  #|    // the density of a noise field is a function of several texture reads:
  #|    // three more of them, forward from the sample, not six
  #|    gradient = vec3f(
  #|      (volumeDensityAt(location + vec3f(cell.x, 0.0, 0.0), uvw + vec3f(step, 0.0, 0.0), false) - density) / cell.x,
  #|      (volumeDensityAt(location + vec3f(0.0, cell.y, 0.0), uvw + vec3f(0.0, step, 0.0), false) - density) / cell.y,
  #|      (volumeDensityAt(location + vec3f(0.0, 0.0, cell.z), uvw + vec3f(0.0, 0.0, step), false) - density) / cell.z,
  #|    );
  #|  } else {
  #|    gradient = vec3f(
  #|      (volumeDensityAt(location + vec3f(cell.x, 0.0, 0.0), uvw + vec3f(step, 0.0, 0.0), false) - volumeDensityAt(location - vec3f(cell.x, 0.0, 0.0), uvw - vec3f(step, 0.0, 0.0), false)) * 0.5 / cell.x,
  #|      (volumeDensityAt(location + vec3f(0.0, cell.y, 0.0), uvw + vec3f(0.0, step, 0.0), false) - volumeDensityAt(location - vec3f(0.0, cell.y, 0.0), uvw - vec3f(0.0, step, 0.0), false)) * 0.5 / cell.y,
  #|      (volumeDensityAt(location + vec3f(0.0, 0.0, cell.z), uvw + vec3f(0.0, 0.0, step), false) - volumeDensityAt(location - vec3f(0.0, 0.0, cell.z), uvw - vec3f(0.0, 0.0, step), false)) * 0.5 / cell.z,
  #|    );
  #|  }
  #|  let length = length(gradient);
  #|  let surface = clamp(length * min(min(cell.x, cell.y), cell.z) * 4.0 / max(density, 1e-5), 0.0, 1.0);
  #|  return vec4f(select(vec3f(0.0), -gradient / length, length > 1e-6), surface);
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
  #|  var lightShadow = 1.0;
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
  #|    if (volume_normals) {
  #|      lightShadow = exp(-opticalDepth * volume.density.y);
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
  #|  // the normal shading came later and stands in its own branch: with both
  #|  // knobs at nothing the sample is lit exactly as it was. The key light's
  #|  // share of the sample is wrapped by where the normal faces, and the rim
  #|  // adds to it where the view grazes the surface of a volume lit from behind,
  #|  // and what the field puts between that surface and the light dims the rim
  #|  if (volume_normals && (volume.normals.x > 0.0001 || volume.normals.y > 0.0001)) {
  #|    let shapedNormal = volumeNormalAt(location, uvw, density, size);
  #|    let normal = shapedNormal.xyz;
  #|    let surface = shapedNormal.w;
  #|    let toLight = volume.lightPosition.xyz - location;
  #|    let lightDirection = toLight / max(length(toLight), 1e-4);
  #|    let baseAmbient = select(ambientLight, localAmbient, ambientGrad > 0.0001);
  #|    var key = sampleLight - baseAmbient;
  #|    let wrap = clamp((dot(normal, lightDirection) + 0.5) / 1.5, 0.0, 1.0);
  #|    // a normal says a sample faces away from the light; that only keeps the
  #|    // light off it where the field between them is opaque, which the march
  #|    // through the field knows and, without it, a surface-like sample is taken to be
  #|    let gate = volume.normals.x * surface * select(1.0, clamp(1.0 - lightShadow, 0.0, 1.0), volume.shading.y > 0.5);
  #|    key = key * mix(1.0, wrap, gate);
  #|    let grazing = 1.0 - abs(dot(normal, direction));
  #|    let facing = max(dot(direction, lightDirection), 0.0);
  #|    key = key + volume.light.rgb * (0.5 * volume.normals.y * surface * grazing * grazing * facing * lightShadow);
  #|    sampleLight = baseAmbient + key;
  #|  }
  #|  // the key light's shadow map says whether geometry stands between this
  #|  // sample and the light; the rim is the key light's too, so it is dimmed with it
  #|  if (volume_geometry_shadow && volume.shadowing.x > 0.0001) {
  #|    let baseAmbient = select(ambientLight, localAmbient, ambientGrad > 0.0001);
  #|    sampleLight = baseAmbient + (sampleLight - baseAmbient) * mix(1.0, volumeShadowAt(location), volume.shadowing.x);
  #|  }
  #|  return sampleLight;
  #|}
  #|
  #|// the key light's transmittance through this field, seen from the light: a
  #|// texel is a line along the light's axis through the frame that holds the
  #|// casting fields, from its near face to its far one, and what the field
  #|// takes out along it is integrated in a fixed number of steps. The knob is
  #|// mixed in here; fields
  #|// that cast multiply into one map through the blend. The rows run
  #|// top-down here and the light's matrix was written for the other way
  #|@fragment
  #|fn fieldShadowMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let uv = (vec2f(position.x, position.y) + 0.5) / volume.viewport.xy;
  #|  let ndc = vec2f(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
  #|  let nearPoint = volume.inverseLightVP * vec4f(ndc, -1.0, 1.0);
  #|  let farPoint = volume.inverseLightVP * vec4f(ndc, 1.0, 1.0);
  #|  let start = nearPoint.xyz / nearPoint.w;
  #|  let end = farPoint.xyz / farPoint.w;
  #|  let march = distance(end, start);
  #|  let direction = (end - start) / max(march, 1e-5);
  #|  let stepLength = march / 32.0;
  #|  var opticalDepth = 0.0;
  #|  for (var i = 0; i < 32; i = i + 1) {
  #|    let point = start + direction * ((f32(i) + 0.5) * stepLength);
  #|    let uvw = (point - (volume.centre.xyz - volume.halfExtent.xyz)) / (2.0 * volume.halfExtent.xyz);
  #|    if (all(uvw >= vec3f(0.0)) && all(uvw <= vec3f(1.0))) {
  #|      opticalDepth += volumeDensityAt(point, uvw, true) * stepLength;
  #|    }
  #|  }
  #|  return vec4f(mix(1.0, exp(-opticalDepth * volume.density.y), volume.shadowing.y), 0.0, 0.0, 1.0);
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
  #|struct GeodesicRay {
  #|  p: vec3f,
  #|  v: vec3f,
  #|};
  #|
  #|struct GeodesicTrace {
  #|  outDir: vec3f,
  #|  bend: f32,
  #|  hitPos: vec3f,
  #|  state: i32,
  #|};
  #|
  #|fn hash31(p: vec3f) -> f32 {
  #|  var q = fract(p * vec3f(0.1031, 0.1030, 0.0973));
  #|  q = q + dot(q, q.yzx + vec3f(33.33));
  #|  return fract((q.x + q.y) * q.z);
  #|}
  #|
  #|fn geodesicAccelerate(x: vec3f, h2: f32) -> vec3f {
  #|  let r2 = dot(x, x);
  #|  return x * (-1.5 * h2 / (r2 * r2 * sqrt(r2)));
  #|}
  #|
  #|fn geodesicAdvance(ray: GeodesicRay, h2: f32, stride: f32) -> GeodesicRay {
  #|  let halfStride = 0.5 * stride;
  #|  let a1 = geodesicAccelerate(ray.p, h2);
  #|  let v2 = ray.v + a1 * halfStride;
  #|  let a2 = geodesicAccelerate(ray.p + ray.v * halfStride, h2);
  #|  let v3 = ray.v + a2 * halfStride;
  #|  let a3 = geodesicAccelerate(ray.p + v2 * halfStride, h2);
  #|  let v4 = ray.v + a3 * stride;
  #|  let a4 = geodesicAccelerate(ray.p + v3 * stride, h2);
  #|  let sixth = stride / 6.0;
  #|  return GeodesicRay(
  #|    ray.p + sixth * (ray.v + 2.0 * v2 + 2.0 * v3 + v4),
  #|    ray.v + sixth * (a1 + 2.0 * a2 + 2.0 * a3 + a4),
  #|  );
  #|}
  #|
  #|fn frameToShapeDir(o: vec3f, dir: vec3f) -> vec3f {
  #|  let dist = length(o);
  #|  let radial = o / dist;
  #|  let along = dot(dir, radial);
  #|  let tangent = dir - radial * along;
  #|  let sinA = length(tangent);
  #|  if (sinA < 1e-6) {
  #|    return dir;
  #|  }
  #|  let sinP = sinA * sqrt(dist / (dist - 1.0 + sinA * sinA));
  #|  let cosP = sign(along) * sqrt(max(1.0 - sinP * sinP, 0.0));
  #|  return normalize(tangent * (sinP / sinA) + radial * cosP);
  #|}
  #|
  #|
  #|fn geodesicTrace(o: vec3f, dir: vec3f, n: vec3f, rIn: f32, rOut: f32) -> GeodesicTrace {
  #|  let start = frameToShapeDir(o, dir);
  #|  let cross0 = cross(o, start);
  #|  let h2 = dot(cross0, cross0);
  #|  let farOut = max(6.0 * sqrt(h2), 8.0);
  #|  var ray = GeodesicRay(o, start);
  #|  var result = GeodesicTrace(dir, 0.0, vec3f(0.0), 0);
  #|  for (var i = 0; i < 448; i++) {
  #|    let r2 = dot(ray.p, ray.p);
  #|    if (r2 < 1.0) {
  #|      result.state = 1;
  #|      return result;
  #|    }
  #|    if (r2 > farOut * farOut && dot(ray.p, ray.v) > 0.0) {
  #|      break;
  #|    }
  #|    let r = sqrt(r2);
  #|    let kappa = 1.5 * h2 / (r2 * r2);
  #|    let stride = min(0.2 * r, max(0.012, 0.05 / kappa));
  #|    let next = geodesicAdvance(ray, h2, stride);
  #|    let s0 = dot(ray.p, n);
  #|    let s1 = dot(next.p, n);
  #|    if (s0 * s1 < 0.0) {
  #|      let crossing = ray.p + (next.p - ray.p) * (s0 / (s0 - s1));
  #|      let rc = length(crossing);
  #|      if (rc >= rIn && rc <= rOut) {
  #|        result.state = 2;
  #|        result.hitPos = crossing;
  #|        return result;
  #|      }
  #|    }
  #|    ray = next;
  #|  }
  #|  let r2 = dot(ray.p, ray.p);
  #|  let residual = 1.5 * h2 / (r2 * sqrt(r2));
  #|  let outward = ray.p - ray.v * dot(ray.p, ray.v);
  #|  let shapeDir = normalize(ray.v - outward * (residual / max(length(outward), 1e-6)));
  #|  // the sky and the scene are looked up by coordinate direction, as the ray leaves for them: in the frame of the place it stopped they would depend on where that is
  #|  result.outDir = shapeDir;
  #|  result.bend = acos(clamp(dot(dir, result.outDir), -1.0, 1.0));
  #|  return result;
  #|}
  #|
  #|fn blackbody(t: f32) -> vec3f {
  #|  let tt = t * t;
  #|  let u = (0.860117757 + 1.54118254e-4 * t + 1.28641212e-7 * tt) /
  #|    (1.0 + 8.42420235e-4 * t + 7.08145163e-7 * tt);
  #|  let v = (0.317398726 + 4.22806245e-5 * t + 4.20481691e-8 * tt) /
  #|    (1.0 - 2.89741816e-5 * t + 1.61456053e-7 * tt);
  #|  let d = 2.0 * u - 8.0 * v + 4.0;
  #|  let x = 3.0 * u / d;
  #|  let y = 2.0 * v / d;
  #|  let bigX = x / y;
  #|  let bigZ = (1.0 - x - y) / y;
  #|  var colour = vec3f(
  #|    3.2406 * bigX - 1.5372 - 0.4986 * bigZ,
  #|    -0.9689 * bigX + 1.8758 + 0.0415 * bigZ,
  #|    0.0557 * bigX - 0.2040 + 1.0570 * bigZ,
  #|  );
  #|  colour = max(colour, vec3f(0.0));
  #|  return colour / max(max(colour.r, colour.g), max(colour.b, 1e-4));
  #|}
  #|
  #|fn noise2(x: f32, y: f32, period: f32, seed: f32) -> f32 {
  #|  let ix = floor(x);
  #|  let iy = floor(y);
  #|  let fx = x - ix;
  #|  let fy = y - iy;
  #|  let x0 = ix - floor(ix / period) * period;
  #|  let x1 = x0 + select(1.0, 1.0 - period, x0 + 1.0 >= period);
  #|  let sx = fx * fx * (3.0 - 2.0 * fx);
  #|  let sy = fy * fy * (3.0 - 2.0 * fy);
  #|  let a = hash31(vec3f(x0, iy, seed));
  #|  let b = hash31(vec3f(x1, iy, seed));
  #|  let c = hash31(vec3f(x0, iy + 1.0, seed));
  #|  let d = hash31(vec3f(x1, iy + 1.0, seed));
  #|  return mix(mix(a, b, sx), mix(c, d, sx), sy);
  #|}
  #|
  #|fn noise3(p: vec3f, seed: f32) -> f32 {
  #|  let i = floor(p);
  #|  let f = p - i;
  #|  let u = f * f * (3.0 - 2.0 * f);
  #|  let base = i + vec3f(0.0, 0.0, seed);
  #|  let c000 = hash31(base);
  #|  let c100 = hash31(base + vec3f(1.0, 0.0, 0.0));
  #|  let c010 = hash31(base + vec3f(0.0, 1.0, 0.0));
  #|  let c110 = hash31(base + vec3f(1.0, 1.0, 0.0));
  #|  let c001 = hash31(base + vec3f(0.0, 0.0, 1.0));
  #|  let c101 = hash31(base + vec3f(1.0, 0.0, 1.0));
  #|  let c011 = hash31(base + vec3f(0.0, 1.0, 1.0));
  #|  let c111 = hash31(base + vec3f(1.0, 1.0, 1.0));
  #|  return mix(
  #|    mix(mix(c000, c100, u.x), mix(c010, c110, u.x), u.y),
  #|    mix(mix(c001, c101, u.x), mix(c011, c111, u.x), u.y),
  #|    u.z,
  #|  );
  #|}
  #|
  #|fn diskBandNoise(band: f32, w: f32, phi: f32, span: f32, time: f32, loopSeconds: f32, radius: f32) -> f32 {
  #|  let uBand = exp((band + 0.5) / 12.0 * span);
  #|  var speed = 4.0 / (radius * sqrt(2.0 * uBand * uBand * uBand));
  #|  if (loopSeconds > 0.0) {
  #|    speed = 6.2831853 * max(1.0, round(speed * loopSeconds / 6.2831853)) / loopSeconds;
  #|  }
  #|  let turn = fract((phi - speed * time) / 6.2831853);
  #|  let y = w * 2.0 + band * 3.7;
  #|  let seed = 1.0 + band * 0.173;
  #|  let coarse = noise2(turn * 6.0, y, 6.0, seed);
  #|  let fine = noise2(turn * 12.0 + 0.37, y * 2.0 + 1.3, 12.0, seed + 0.5);
  #|  return 0.62 * coarse + 0.38 * fine;
  #|}
  #|
  #|fn accretionDisk(pos: vec3f, n: vec3f, axisA: vec3f, axisB: vec3f, lm: f32, camDist: f32, rIn: f32, rOut: f32, time: f32, loopSeconds: f32, radius: f32, temperature: f32) -> vec4f {
  #|  let r = length(pos);
  #|  let omega = 1.0 / sqrt(2.0 * r * r * r);
  #|  let ut = 1.0 / sqrt(max(1.0 - 1.5 / r, 0.05));
  #|  let observer = sqrt(max(1.0 - 1.0 / max(camDist, 1.02), 0.01));
  #|  let shift = min(1.0 / (ut * observer * max(1.0 - omega * lm, 0.05)), 8.0);
  #|  let u = r / rIn;
  #|  let tau = pow(u, -0.75) * pow(max(1.0 - 1.0 / sqrt(u), 0.0), 0.25) / 0.488;
  #|  let flat = pos - n * dot(pos, n);
  #|  let phi = atan2(dot(flat, axisB), dot(flat, axisA));
  #|  let span = log(rOut / rIn);
  #|  let w = log(u) / span * 12.0;
  #|  let band = floor(w);
  #|  let blend = smoothstep(0.0, 1.0, w - band);
  #|  let pattern = mix(
  #|    diskBandNoise(band, w, phi, span, time, loopSeconds, radius),
  #|    diskBandNoise(band + 1.0, w, phi, span, time, loopSeconds, radius),
  #|    blend,
  #|  );
  #|  let fade = 1.0 - smoothstep(0.9 * rOut, rOut, r);
  #|  let energy = min(pow(tau * shift, 4.0) * mix(1.1, 0.55 + pattern, volume.shading.z) * fade, 4096.0);
  #|  return vec4f(blackbody(temperature * tau * shift), energy);
  #|}
  #|
  #|fn cubeFaceDir(face: i32, uv: vec2f) -> vec3f {
  #|  if (face == 0) {
  #|    return vec3f(1.0, uv.y, uv.x);
  #|  }
  #|  if (face == 1) {
  #|    return vec3f(-1.0, uv.y, uv.x);
  #|  }
  #|  if (face == 2) {
  #|    return vec3f(uv.x, 1.0, uv.y);
  #|  }
  #|  if (face == 3) {
  #|    return vec3f(uv.x, -1.0, uv.y);
  #|  }
  #|  if (face == 4) {
  #|    return vec3f(uv.x, uv.y, 1.0);
  #|  }
  #|  return vec3f(uv.x, uv.y, -1.0);
  #|}
  #|
  #|fn starLayer(dir: vec3f, cells: f32, seed: f32, sigma: f32, radialDir: vec3f, compression: f32) -> vec3f {
  #|  let a = abs(dir);
  #|  var face = 0;
  #|  var uv = vec2f(0.0);
  #|  if (a.x >= a.y && a.x >= a.z) {
  #|    face = select(0, 1, dir.x < 0.0);
  #|    uv = vec2f(dir.z, dir.y) / a.x;
  #|  } else if (a.y >= a.z) {
  #|    face = select(2, 3, dir.y < 0.0);
  #|    uv = vec2f(dir.x, dir.z) / a.y;
  #|  } else {
  #|    face = select(4, 5, dir.z < 0.0);
  #|    uv = vec2f(dir.x, dir.y) / a.z;
  #|  }
  #|  let cell = floor(uv * cells);
  #|  let key = vec3f(cell, f32(face) * 13.0 + seed);
  #|  let r1 = hash31(key);
  #|  let r2 = hash31(key + vec3f(0.37, 0.11, 0.53));
  #|  let r3 = hash31(key + vec3f(0.71, 0.93, 0.29));
  #|  let starUv = (cell + 0.5 + (vec2f(r1, r2) - 0.5) * 0.5) / cells;
  #|  let starDir = normalize(cubeFaceDir(face, starUv));
  #|  let cosg = clamp(dot(dir, starDir), -1.0, 1.0);
  #|  let offset = starDir - dir * cosg;
  #|  let dr = dot(offset, radialDir);
  #|  let dt = sqrt(max(dot(offset, offset) - dr * dr, 0.0));
  #|  let sigmaR = max(sigma * compression, sigma * 0.5);
  #|  let flux = pow(r3, 24.0) * 14.0 + pow(r3, 5.0) * 0.1;
  #|  let shape = exp(-0.5 * (dr * dr / (sigmaR * sigmaR) + dt * dt / (sigma * sigma)));
  #|  return blackbody(mix(3000.0, 12000.0, r1 * r1)) * (flux * (sigma / sigmaR) * shape);
  #|}
  #|
  #|fn galaxyBand(dir: vec3f, compression: f32) -> vec3f {
  #|  let pole = normalize(vec3f(0.8, 0.6, 0.0));
  #|  let lat = dot(dir, pole);
  #|  let band = exp(-lat * lat * 39.0);
  #|  var cloud = noise3(dir * 3.1, 1.0);
  #|  var dust = noise3(dir * 5.3 + vec3f(2.7, 1.3, 0.9), 2.0);
  #|  if (compression > 0.3) {
  #|    cloud = mix(cloud, noise3(dir * 9.7 + vec3f(0.4, 3.1, 1.7), 3.0), 0.35);
  #|    dust = mix(dust, noise3(dir * 14.0 + vec3f(3.3, 0.2, 2.8), 4.0), 0.35);
  #|  }
  #|  let lanes = smoothstep(0.3, 0.62, dust);
  #|  let glow = band * (0.1 + 0.9 * cloud) * (0.35 + 0.65 * lanes);
  #|  return mix(vec3f(0.45, 0.52, 0.82), vec3f(0.95, 0.82, 0.66), band) * (glow * 0.5 + 0.012);
  #|}
  #|
  #|// the scene's own background along a direction: the analytic sky, and the
  #|// stars and the galaxy band when the environment has a star field
  #|fn skyTone(dir: vec3f) -> vec3f {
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
  #|  return select(below + mie * exp(-max(-dir.y, 0.0) * 18.0), sky + mie, dir.y >= 0.0);
  #|}
  #|
  #|// the sky as it reaches the frame: the background strength picks between the
  #|// clear colour and the lit sky
  #|fn skyLit(dir: vec3f) -> vec3f {
  #|  let baseClear = vec3f(0.0020, 0.0031, 0.0060);
  #|  return mix(baseClear, skyTone(dir) * volume.viewport.w, volume.light.w);
  #|}
  #|
  #|// two layers of stars and the galaxy, each star a Gaussian of `sigma` that a
  #|// lens squashes along `radialDir` by `compression`
  #|fn starLight(dir: vec3f, compression: f32, radialDir: vec3f) -> vec3f {
  #|  let focalPx = volume.viewport.z * volume.viewport.y * 0.5;
  #|  let sigma = 0.6 / focalPx;
  #|  let stars = starLayer(dir, 26.0, 1.0, sigma, radialDir, compression) +
  #|    starLayer(dir, 44.0, 5.0, sigma, radialDir, compression) +
  #|    galaxyBand(dir, compression);
  #|  return stars * volume.density.w;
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
  #|  var lit = skyLit(dir);
  #|  if (volume.density.w > 0.0) {
  #|    lit = lit + starLight(dir, 1.0, right);
  #|  }
  #|  return vec4f(lit, 1.0);
  #|}
  #|
  #|// the scene probe by direction: six square faces in one atlas, three columns
  #|// and two rows, each drawn from the structure's centre along an axis of an
  #|// orthonormal basis with a focal length of one, so the six tile the sphere. A face's own
  #|// right and up are found by the rule the vertex shader that drew it uses: a
  #|// cross by the upright axis, so the basis has no axis upright. The atlas
  #|// rows run top-down, as the viewport's do, so a face's up is the top of its tile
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
  #|  let texel = volume.cameraTarget.w;
  #|  let uv = clamp(vec2f(0.5) + 0.5 * slope, vec2f(texel), vec2f(1.0 - texel));
  #|  let atlas = vec2f((face % 3.0 + uv.x) / 3.0, (floor(face / 3.0) + 1.0 - uv.y) / 2.0);
  #|  return textureSampleLevel(probeTexture, probeSampler, atlas, 0.0);
  #|}
  #|
  #|// light through a space-time structure: each pixel's ray is integrated along a
  #|// null geodesic, meets whatever matter lies in the structure on the way, and
  #|// ends on the scene's own background along the direction it leaves by. A ray
  #|// that never leaves brings nothing back, and that is the black hole. The
  #|// scene's own geometry is drawn first and has left its depth: the structure
  #|// reports where it stands along the ray and stays behind what stands nearer
  #|struct SpaceTimeOutput {
  #|  @location(0) color: vec4f,
  #|  @builtin(frag_depth) depth: f32,
  #|}
  #|
  #|@fragment
  #|fn spaceTimeMain(@builtin(position) position: vec4f) -> SpaceTimeOutput {
  #|  let viewport = volume.viewport.xy;
  #|  let ndc = vec2f(position.x / viewport.x * 2.0 - 1.0, 1.0 - position.y / viewport.y * 2.0);
  #|  let origin = volume.cameraPosition.xyz;
  #|  let forward = normalize(volume.cameraTarget.xyz - origin);
  #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
  #|  let up = cross(right, forward);
  #|  let dir = normalize(forward + right * (ndc.x * viewport.x / viewport.y / volume.viewport.z) + up * (ndc.y / volume.viewport.z));
  #|  let centre = volume.centre.xyz;
  #|  let radius = volume.centre.w;
  #|  let reach = volume.shading.w / radius;
  #|  let n = normalize(volume.halfExtent.xyz);
  #|  let rIn = volume.halfExtent.w;
  #|  let rOut = volume.density.x;
  #|  let raw = (origin - centre) / radius;
  #|  let camDist = max(length(raw), 1.02);
  #|  let o = raw * (camDist / max(length(raw), 1e-6));
  #|  let axisA = normalize(cross(n, select(vec3f(0.0, 0.0, 1.0), vec3f(1.0, 0.0, 0.0), abs(n.z) > 0.9)));
  #|  let axisB = cross(n, axisA);
  #|  let start = frameToShapeDir(o, dir);
  #|  let cross0 = cross(o, start);
  #|  let h2 = dot(cross0, cross0);
  #|  let lm = -dot(cross0, n) / sqrt(max(1.0 - h2 / (camDist * camDist * camDist), 0.01));
  #|  let b = sqrt(h2);
  #|  var outDir = dir;
  #|  var bend = 0.0;
  #|  var disk = vec4f(0.0);
  #|  var captured = false;
  #|  var hit = false;
  #|  var hitPos = vec3f(0.0);
  #|  var scene = vec4f(0.0);
  #|  if (b > reach) {
  #|    // far from the structure the field is weak: the deflection of a straight ray is closed form
  #|    let outward = o - start * dot(o, start);
  #|    let deflection = 2.0 / b + 2.9452431 / (b * b);
  #|    outDir = normalize(start - outward * (deflection / max(length(outward), 1e-6)));
  #|    bend = deflection;
  #|  } else {
  #|    let trace = geodesicTrace(o, dir, n, rIn, rOut);
  #|    captured = trace.state == 1;
  #|    hit = trace.state == 2;
  #|    if (trace.state == 2) {
  #|      hitPos = trace.hitPos;
  #|      disk = accretionDisk(trace.hitPos, n, axisA, axisB, lm, camDist, rIn, rOut, volume.shading.x, volume.shading.y, radius, volume.density.y);
  #|    }
  #|    outDir = trace.outDir;
  #|    bend = trace.bend;
  #|  }
  #|  var lit = vec3f(0.0);
  #|  if (!captured && volume.cameraPosition.w > 0.5) {
  #|    // what the scene itself shows along the way out, where the probe holds it; the sky behind it elsewhere
  #|    scene = probeSample(outDir);
  #|  }
  #|  if (!captured) {
  #|    let compression = clamp(1.0 / (1.0 + 1.5 * bend / max(b, 0.5)), 0.15, 1.0);
  #|    let toCentre = -o / length(o);
  #|    let radialRaw = toCentre - outDir * dot(toCentre, outDir);
  #|    let radialDir = select(radialRaw / length(radialRaw), right, length(radialRaw) < 1e-5);
  #|    let open = select(1.0, 0.0, hit);
  #|    let seen = select(0.0, 1.0, scene.a > 1e-4);
  #|    let sceneLit = scene.rgb / max(scene.a, 1e-4);
  #|    lit = (skyLit(outDir) * (1.0 - seen) + sceneLit * seen) * open + (starLight(outDir, compression, radialDir) * (1.0 - seen) * open + disk.rgb * disk.a * volume.density.z) * volume.viewport.w;
  #|  }
  #|  // where the structure stands along this ray: the matter that was hit, else the plane through the centre, in the depth the scene's own vertices are given (the clip depth of this API is already 0 to 1)
  #|  let standZ = dot(centre + hitPos * radius - origin, forward);
  #|  let standDepth = 1.0002500625 - 0.0500125031 / standZ;
  #|  var output: SpaceTimeOutput;
  #|  output.color = vec4f(lit, 1.0);
  #|  output.depth = select(1.0, clamp(standDepth, 0.0, 1.0), standZ > 1e-6);
  #|  return output;
  #|}
  #|

///|
// The reflection of a glossy opaque surface, in two passes over the parameters the
// scene wrote for it. The trace runs at half resolution: for one of the four texels
// it covers it sends the same cone the main shader sends, up to eight rays on a
// disc of the reflection's own width, and returns the hits' mean colour with their
// share. The replacement runs at full resolution, weighs the four texels around a
// pixel by their bilinear place, their distance and their normal, and adds the
// difference between what was hit and the analytic sky, times the specular share
const SSR_SHADER : String =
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
  #|// value0 the camera's position, value1 its target, value2 the frame's width, height
  #|// and focal with the reflection strength, value3 the ambient colour and intensity,
  #|// value4 the light colour and the sky strength, value5 the haze and its distance,
  #|// value6 the light position, value7 the trace's width and height; the ambient and
  #|// the light colour carry the exposure, as the scene they are compared with does
  #|@group(0) @binding(0) var<uniform> post: PostUniforms;
  #|// the trace reads the reflection source, the material and the frame; the
  #|// replacement reads the trace, the depth and normal it traced, the material, the
  #|// frame and the shaded reflection
  #|@group(1) @binding(1) var source: texture_2d<f32>;
  #|@group(1) @binding(2) var auxA: texture_2d<f32>;
  #|@group(1) @binding(3) var auxB: texture_2d<f32>;
  #|@group(1) @binding(4) var auxC: texture_2d<f32>;
  #|@group(1) @binding(5) var auxD: texture_2d<f32>;
  #|@group(1) @binding(6) var sceneDepth: texture_depth_2d;
  #|@group(1) @binding(7) var postSampler: sampler;
  #|
  #|struct SsrVertexOutput {
  #|  @builtin(position) position: vec4f,
  #|};
  #|
  #|@vertex
  #|fn postVertex(@builtin(vertex_index) index: u32) -> SsrVertexOutput {
  #|  let p = vec2f(f32((index << 1) & 2), f32(index & 2));
  #|  var output: SsrVertexOutput;
  #|  output.position = vec4f(p * 2.0 - 1.0, 0.0, 1.0);
  #|  return output;
  #|}
  #|
  #|fn transmissionDepth(d: f32) -> f32 {
  #|  let near = 0.05;
  #|  let far = 200.0;
  #|  let z = d * 2.0 - 1.0;
  #|  return (2.0 * near * far) / ((far + near) - z * (far - near));
  #|}
  #|
  #|fn ssrDepth(world: vec3f) -> f32 {
  #|  let forward = normalize(post.value1.xyz - post.value0.xyz);
  #|  return dot(world - post.value0.xyz, forward);
  #|}
  #|
  #|fn ssrProject(world: vec3f) -> vec3f {
  #|  let forward = normalize(post.value1.xyz - post.value0.xyz);
  #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
  #|  let up = cross(right, forward);
  #|  let relative = world - post.value0.xyz;
  #|  let cameraZ = max(dot(relative, forward), 0.0001);
  #|  return vec3f(dot(relative, right) * post.value2.z * post.value2.y / post.value2.x, dot(relative, up) * post.value2.z, cameraZ) / cameraZ;
  #|}
  #|
  #|fn ssrUv(world: vec3f) -> vec2f {
  #|  let ndc = ssrProject(world).xy;
  #|  return vec2f(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
  #|}
  #|
  #|fn ssrSceneDepth(uv: vec2f) -> f32 {
  #|  let texel = vec2i(clamp(uv, vec2f(0.0), vec2f(0.999)) * post.value2.xy);
  #|  return transmissionDepth(textureLoad(sceneDepth, texel, 0));
  #|}
  #|
  #|fn ssrGap(world: vec3f) -> f32 {
  #|  return ssrDepth(world) - ssrSceneDepth(ssrUv(world));
  #|}
  #|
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
  #|// the world position a parameter pass wrote for a full resolution texel: the
  #|// texel's centre gives the direction, the surface's distance the length
  #|fn ssrWorld(texel: vec2i, distance: f32) -> vec3f {
  #|  let forward = normalize(post.value1.xyz - post.value0.xyz);
  #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
  #|  let up = cross(right, forward);
  #|  // the uv of ssrUv, which runs down from the top of the frame like a texel
  #|  let uv = vec2f((f32(texel.x) + 0.5) / post.value2.x, (f32(texel.y) + 0.5) / post.value2.y);
  #|  let ndc = vec2f(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
  #|  let aspect = post.value2.x / post.value2.y;
  #|  return post.value0.xyz + normalize(forward + right * (ndc.x * aspect / post.value2.z) + up * (ndc.y / post.value2.z)) * distance;
  #|}
  #|
  #|fn shadowRotation(p: vec2f) -> f32 {
  #|  return fract(sin(dot(p, vec2f(12.9898, 78.233))) * 43758.5453);
  #|}
  #|
  #|fn ssrEdge(uv: vec2f) -> f32 {
  #|  return smoothstep(0.0, 0.15, uv.x) * smoothstep(0.0, 0.15, 1.0 - uv.x) * smoothstep(0.0, 0.15, uv.y) * smoothstep(0.0, 0.15, 1.0 - uv.y);
  #|}
  #|
  #|fn ssrSample(hit: vec4f) -> vec4f {
  #|  let uv = ssrUv(hit.xyz);
  #|  let weight = ssrEdge(uv);
  #|  return vec4f(textureSampleLevel(source, postSampler, uv, 0.0).rgb * weight, weight);
  #|}
  #|
  #|fn ssrCone(world: vec3f, n: vec3f, v: vec3f, roughness: f32, pixel: vec2f) -> vec4f {
  #|  let r = reflect(-v, n);
  #|  let centre = ssrTrace(world, n, r, 56, 0.08, 5);
  #|  var sum = vec4f(0.0);
  #|  var reach = 1.0;
  #|  if (centre.w > 0.5) {
  #|    sum = ssrSample(centre);
  #|    reach = length(centre.xyz - world) / max(length(centre.xyz - post.value0.xyz), 0.0001);
  #|  }
  #|  let spread = roughness * roughness;
  #|  let taps = 1.0 + floor(clamp(spread * post.value2.z * post.value2.y * 0.5 * reach / 16.0, 0.0, 7.0));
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
  #|fn envBRDFApprox(roughness: f32, nDotV: f32) -> vec2f {
  #|  let r = roughness * vec4f(-1.0, -0.0275, -0.572, 0.022) + vec4f(1.0, 0.0425, 1.04, -0.04);
  #|  let a004 = min(r.x * r.x, exp2(-9.28 * nDotV)) * r.x + r.y;
  #|  return vec2f(-1.04, 1.04) * a004 + r.zw;
  #|}
  #|
  #|// the main shader's specular environment, the term the reflection replaces
  #|fn analyticEnvironment(r: vec3f, world: vec3f) -> vec3f {
  #|  let ambient = post.value3;
  #|  let sky = mix(ambient.xyz * 0.6, ambient.xyz * 1.4, smoothstep(-0.15, 0.65, r.y));
  #|  let ground = ambient.xyz * 0.32;
  #|  var environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * ambient.w;
  #|  if (post.value4.w > 0.0001) {
  #|    let zenith = ambient.xyz * vec3f(0.55, 0.72, 1.0);
  #|    let horizon = ambient.xyz * 1.25;
  #|    let bounce = ambient.xyz * vec3f(0.5, 0.4, 0.32);
  #|    let dome = mix(horizon, zenith, pow(smoothstep(0.0, 1.0, r.y), 0.55));
  #|    let physical = mix(bounce, dome, smoothstep(-0.06, 0.05, r.y));
  #|    let l = normalize(post.value6.xyz - world);
  #|    let sunglow = pow(max(dot(r, l), 0.0), 160.0);
  #|    environment = mix(environment, (physical + post.value4.xyz * sunglow * 2.5) * ambient.w, post.value4.w);
  #|  }
  #|  return environment;
  #|}
  #|
  #|struct TraceOutput {
  #|  @location(0) radiance: vec4f,
  #|  @location(1) depthNormal: vec4f,
  #|};
  #|
  #|@fragment
  #|fn ssrTraceMain(@builtin(position) position: vec4f) -> TraceOutput {
  #|  var output: TraceOutput;
  #|  output.radiance = vec4f(0.0);
  #|  output.depthNormal = vec4f(-1.0, 0.0, 0.0, 0.0);
  #|  // the nearest of the four full resolution texels this one covers: the pixels of a
  #|  // surface behind it weigh the tap low in the pass that follows, and keep the sky
  #|  let corner = vec2i(position.xy) * 2;
  #|  var found = false;
  #|  var chosen = vec4f(0.0);
  #|  var texel = corner;
  #|  for (var j: i32 = 0; j < 2; j = j + 1) {
  #|    for (var i: i32 = 0; i < 2; i = i + 1) {
  #|      let at = corner + vec2i(i, j);
  #|      let candidate = textureLoad(auxB, at, 0);
  #|      if (dot(candidate.xyz, candidate.xyz) > 0.5 && (!found || candidate.w < chosen.w)) {
  #|        found = true;
  #|        chosen = candidate;
  #|        texel = at;
  #|      }
  #|    }
  #|  }
  #|  if (!found) {
  #|    return output;
  #|  }
  #|  // the sky is rough: such a pixel keeps the analytic term
  #|  let roughness = textureLoad(auxA, texel, 0).w;
  #|  if (roughness >= 0.7) {
  #|    return output;
  #|  }
  #|  let world = ssrWorld(texel, chosen.w);
  #|  let v = normalize(post.value0.xyz - world);
  #|  let cone = ssrCone(world, normalize(chosen.xyz), v, roughness, vec2f(f32(texel.x), post.value2.y - f32(texel.y)));
  #|  // the share of its shading the traced surface keeps goes into the coverage: a
  #|  // transmissive surface replaces the sky in that proportion, an opaque one in all
  #|  let kept = textureLoad(auxC, texel, 0).r;
  #|  output.radiance = vec4f(cone.rgb, cone.a * select(1.0, kept, kept > 0.0));
  #|  output.depthNormal = vec4f(chosen.w, chosen.xyz);
  #|  return output;
  #|}
  #|
  #|fn ssrTapWeight(offset: vec2i, fraction: vec2f, distance: f32, normal: vec3f, traced: vec4f) -> f32 {
  #|  let across = select(1.0 - fraction.x, fraction.x, offset.x == 0);
  #|  let down = select(1.0 - fraction.y, fraction.y, offset.y == 0);
  #|  let near = exp(-abs(distance - traced.x) / max(0.08 * distance, 0.25));
  #|  let facing = pow(max(dot(normal, traced.yzw), 0.0), 32.0);
  #|  return across * down * near * facing;
  #|}
  #|
  #|// the reflection's radiance takes the analytic sky's place where something was
  #|// hit. An opaque surface is replaced before the transparent groups are drawn over
  #|// it, a transmissive one after the composite pass has drawn it: each pass keeps to
  #|// the surfaces of its own
  #|fn ssrReplace(position: vec4f, transmissive: bool) -> vec4f {
  #|  let pixel = vec2i(position.xy);
  #|  let frame = textureLoad(auxC, pixel, 0);
  #|  // nothing glossy was drawn at this texel
  #|  if (dot(frame.xyz, frame.xyz) < 0.5) {
  #|    return vec4f(0.0);
  #|  }
  #|  let material = textureLoad(auxB, pixel, 0);
  #|  // the sky is rough: such a pixel keeps the analytic term
  #|  if (material.w >= 0.7) {
  #|    return vec4f(0.0);
  #|  }
  #|  // the parameter pass moves the dot with the view up by two on a transmissive
  #|  // surface, which is how the two replacements tell the surfaces apart
  #|  let shaded = textureLoad(auxD, pixel, 0);
  #|  if ((shaded.w > 1.5) != transmissive) {
  #|    return vec4f(0.0);
  #|  }
  #|  // this pixel's centre against the centres of the trace's texels, which sit half
  #|  // way between the four texels each of them covers
  #|  let centre = (position.xy - 1.0) * 0.5;
  #|  let base = vec2i(floor(centre));
  #|  let fraction = fract(centre);
  #|  let limit = vec2i(textureDimensions(source)) - vec2i(1);
  #|  // the hits' colour goes in weighted by its coverage and comes out divided by
  #|  // that same weight: what replaces the sky is the colour, times the coverage once
  #|  var radiance = vec3f(0.0);
  #|  var covered = 0.0;
  #|  var weights = 0.0;
  #|  for (var j: i32 = 0; j < 2; j = j + 1) {
  #|    for (var i: i32 = 0; i < 2; i = i + 1) {
  #|      let at = clamp(base + vec2i(i, j), vec2i(0), limit);
  #|      let tap = textureLoad(source, at, 0);
  #|      let traced = textureLoad(auxA, at, 0);
  #|      let weight = ssrTapWeight(vec2i(i, j), fraction, frame.w, normalize(frame.xyz), traced);
  #|      radiance = radiance + tap.rgb * tap.a * weight;
  #|      covered = covered + tap.a * weight;
  #|      weights = weights + weight;
  #|    }
  #|  }
  #|  // no tap of this pixel's own surface hit anything: the analytic sky stays
  #|  if (covered < 0.0001) {
  #|    return vec4f(0.0);
  #|  }
  #|  radiance = radiance / covered;
  #|  let coverage = covered / weights;
  #|  let world = ssrWorld(pixel, frame.w);
  #|  let ab = envBRDFApprox(material.w, shaded.w - select(0.0, 2.0, transmissive));
  #|  let fenv = clamp(material.xyz * ab.x + vec3f(ab.y), vec3f(0.0), vec3f(1.0));
  #|  var difference = (radiance - analyticEnvironment(normalize(shaded.xyz), world)) * fenv * clamp(post.value2.w * coverage, 0.0, 1.0);
  #|  // aerial perspective follows the main shader: it applies to the whole colour
  #|  if (post.value5.x > 0.0001) {
  #|    difference = difference * (1.0 - post.value5.x * (1.0 - exp(-frame.w / max(post.value5.y, 0.001))));
  #|  } else {
  #|    difference = difference * (1.0 - smoothstep(24.0, 90.0, frame.w));
  #|  }
  #|  return vec4f(difference, 0.0);
  #|}
  #|
  #|@fragment
  #|fn ssrReplaceMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  return ssrReplace(position, false);
  #|}
  #|
  #|@fragment
  #|fn ssrReplaceTransmissiveMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  return ssrReplace(position, true);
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
const POST_PASS_SSR_TRACE : Int32 = 16

///|
const POST_PASS_SSR_REPLACE : Int32 = 17

///|
const POST_PASS_DOF : Int32 = 18

///|
const POST_PASS_LENS_DEPTH : Int32 = 19

///|
const POST_PASS_FIELD_SHADOW : Int32 = 20

///|
// the second field of a pass: a write reaches the buffer before the whole
// encoder runs, so two fields drawn from one encoder cannot share a slot
const POST_PASS_VOLUME_SECOND : Int32 = 21

///|
const POST_PASS_FIELD_SHADOW_SECOND : Int32 = 22

///|
const POST_PASS_LUMA_DOWN : Int32 = 23

///|
const POST_PASS_LUMA_AVG : Int32 = 24

///|
const POST_PASS_COUNT : Int32 = 25

///|
const POST_UNIFORM_FLOATS : Int32 = 96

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
  present_lens_pipeline : GpuRenderPipeline
  dof_pipeline : GpuRenderPipeline
  lens_depth_pipeline : GpuRenderPipeline
  accumulate_pipeline : GpuRenderPipeline
  depth_pipeline : GpuRenderPipeline
  far_depth_pipeline : GpuRenderPipeline
  depth_data : JsFloat32Array
  volume_texture_layout : GpuBindGroupLayout
  volume_shader : GpuShaderModule
  post_shader : GpuShaderModule
  volume_pipeline_layout : JsValue
  volume_pipeline : GpuRenderPipeline
  volume_half_pipeline : GpuRenderPipeline
  volume_variant_pipelines : Array[GpuRenderPipeline?]
  volume_variant_half_pipelines : Array[GpuRenderPipeline?]
  volume_upsample_pipeline : GpuRenderPipeline
  sky_bg_pipeline : GpuRenderPipeline
  space_time_pipeline : GpuRenderPipeline
  ssr_trace_pipeline : GpuRenderPipeline
  ssr_replace_pipeline : GpuRenderPipeline
  ssr_replace_single_pipeline : GpuRenderPipeline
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
  field_shadow : GpuTarget
  mut field_shadow_pipeline : GpuRenderPipeline?
  mut ssr_material : GpuTarget
  mut ssr_frame : GpuTarget
  mut ssr_shading : GpuTarget
  mut ssr_extra : GpuTarget
  mut ssr_trace : GpuTarget
  mut ssr_trace_meta : GpuTarget
  mut lens : GpuTarget
  mut lens_depth : GpuTarget
  // the scene probe the structure pass reads: its atlas and depth, their
  // layout and the group that binds them
  probe_layout : GpuBindGroupLayout
  mut probe_group : GpuBindGroup
  mut probe : GpuTarget
  mut probe_depth : GpuTarget
  // the scene's indirect light as a table: its target, the program that fills it from the
  // probe, the layout and group of the four floats that program reads, and their data
  scene_table : GpuTarget
  scene_table_pipeline : GpuRenderPipeline
  scene_table_layout : GpuBindGroupLayout
  scene_table_group : GpuBindGroup
  scene_table_buffer : GpuBuffer
  scene_table_data : JsFloat32Array
  luma_down_pipeline : GpuRenderPipeline
  luma_avg_pipeline : GpuRenderPipeline
  luma_down : GpuTarget
  luma_avg : GpuTarget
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
  for binding in [1, 2, 3, 4, 5, 8] {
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
        layout_entry(7, "texture", sampler_type("depth")),
        layout_entry(8, "sampler", sampler_type("comparison")),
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
  flags : Int32,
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
  if flags != 0 {
    let constants = js_object_new()
    js_set(constants, "volume_normals", to_js((flags & 1) != 0))
    js_set(constants, "volume_geometry_shadow", to_js((flags & 2) != 0))
    js_set(fragment, "constants", to_js(constants))
  }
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
  flags : Int32,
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
  if flags != 0 {
    let constants = js_object_new()
    js_set(constants, "volume_normals", to_js((flags & 1) != 0))
    js_set(constants, "volume_geometry_shadow", to_js((flags & 2) != 0))
    js_set(fragment, "constants", to_js(constants))
  }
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
// two colour targets: the reflection, radiance and coverage, and the depth and
// normal of the surface that traced it, which the pass after it weighs its taps by
fn create_ssr_trace_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let radiance = js_object_new()
  js_set(radiance, "format", to_js("rgba16float"))
  let meta = js_object_new()
  js_set(meta, "format", to_js("rgba16float"))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js("ssrTraceMain"))
  js_set(fragment, "targets", to_js(js_array_from([radiance, meta])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// the difference from the analytic sky is added to the scene's linear colour, on
// every sample of the multisampled target
fn create_ssr_replace_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  pipeline_layout : JsValue,
  entry : String,
  samples : Int32,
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
  js_set(target, "format", to_js("rgba16float"))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(samples))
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
  entry : String,
  depth_compare~ : String = "always",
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
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth24plus"))
  js_set(depth, "depthWriteEnabled", to_js(false))
  js_set(depth, "depthCompare", to_js(depth_compare))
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
// the scene probe as the structure pass reads it: its atlas and a sampler
fn probe_layout_descriptor() -> JsObject {
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        layout_entry(0, "texture", sampler_type("float")),
        layout_entry(1, "sampler", sampler_type("filtering")),
      ]),
    ),
  )
  descriptor
}

///|
// the probe's atlas, three faces by two of `face` to a side in a float colour
// texture, a depth of the atlas's own size (a pass's attachments share one
// size; every face's pass clears it), and the group the structure pass reads
// them through. Made again when the face's size changes
fn ensure_probe(renderer : GpuRenderer, face : Int32) -> Unit {
  if renderer.post.probe.width == face * 3 {
    return
  }
  destroy_target(renderer.post.probe)
  destroy_target(renderer.post.probe_depth)
  let device = renderer.device
  renderer.post.probe = create_target(device, face * 3, face * 2, "rgba16float")
  renderer.post.probe_depth = create_target(
    device,
    face * 3,
    face * 2,
    "depth32float",
  )
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(renderer.post.probe_layout))
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, renderer.post.probe.view),
        bind_group_entry(1, to_js(renderer.post.sampler)),
      ]),
    ),
  )
  renderer.post.probe_group = gpu_create_bind_group(device, descriptor)
}

///|
// the depth pre-pass skins like the shadow pass: it shares the shadow layout
// and binds each draw's own shadow bind group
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
// the far-surface pass keeps the farthest face: the same draw as the pre-pass with the
// compare the other way round
fn create_far_depth_pipeline(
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
  js_set(depth, "depthCompare", to_js("greater"))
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
fn create_gpu_post(
  device : GpuDevice,
  format : String,
  shadow_pipeline_layout : JsValue,
) -> GpuPost {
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
  // the structure pass reads the probe on a group of its own, past the volume's
  let probe_layout = gpu_create_bind_group_layout(
    device,
    probe_layout_descriptor(),
  )
  let none : Array[JsObject] = []
  let empty_descriptor = js_object_new()
  js_set(empty_descriptor, "entries", to_js(js_array_from(none)))
  let empty_layout = gpu_create_bind_group_layout(device, empty_descriptor)
  let structure_layouts = js_object_new()
  js_set(
    structure_layouts,
    "bindGroupLayouts",
    to_js(
      js_array_from([
        to_js(uniform_layout),
        to_js(empty_layout),
        to_js(probe_layout),
      ]),
    ),
  )
  let structure_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, structure_layouts),
  )
  let sampler = gpu_create_sampler_filtered(device, 1, 1)
  // the group the structure pass reads before any probe exists: a flat float
  // texture, so the draw is valid while the probe is off
  let probe_dummy = create_target(device, 1, 1, "rgba16float")
  let probe_descriptor = js_object_new()
  js_set(probe_descriptor, "layout", to_js(probe_layout))
  js_set(
    probe_descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, probe_dummy.view),
        bind_group_entry(1, to_js(sampler)),
      ]),
    ),
  )
  let probe_group = gpu_create_bind_group(device, probe_descriptor)
  // the scene's indirect light as a table: seventeen by thirty-two cells, filled from the
  // probe (the probe's own group, on the volume module's terms) by a program that reads
  // four floats of its own: the light's direction from the camera, the probe's texel and
  // the exposure
  let scene_table_layout = gpu_create_bind_group_layout(
    device,
    uniform_layout_descriptor(),
  )
  let table_layouts = js_object_new()
  js_set(
    table_layouts,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(probe_layout), to_js(scene_table_layout)])),
  )
  let scene_table_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, table_layouts),
  )
  let scene_table_pipeline = create_post_pipeline(
    device,
    gpu_create_shader_module(device, SCENE_TABLE_SHADER),
    "sceneTableMain",
    "rgba16float",
    scene_table_pipeline_layout,
  )
  let scene_table_buffer = gpu_create_buffer(device, 16, 0x40 | 0x8)
  let scene_table_descriptor = js_object_new()
  js_set(scene_table_descriptor, "layout", to_js(scene_table_layout))
  js_set(
    scene_table_descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, to_js(buffer_resource(scene_table_buffer))),
      ]),
    ),
  )
  let scene_table_group = gpu_create_bind_group(device, scene_table_descriptor)
  let post_shader = gpu_create_shader_module(device, POST_SHADER)
  let volume_shader = gpu_create_shader_module(device, VOLUME_SHADER)
  let ssr_shader = gpu_create_shader_module(device, SSR_SHADER)
  let passes : Array[GpuPostPass] = []
  for _ in 0..<POST_PASS_COUNT {
    passes.push(create_post_pass(device, uniform_layout))
  }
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
    sampler,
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
    present_lens_pipeline: create_post_pipeline(
      device, post_shader, "presentLensMain", format, post_pipeline_layout,
    ),
    dof_pipeline: create_post_pipeline(
      device, post_shader, "dofMain", "rgba16float", post_pipeline_layout,
    ),
    lens_depth_pipeline: create_post_pipeline(
      device, post_shader, "lensDepthMain", "rgba16float", post_pipeline_layout,
    ),
    accumulate_pipeline: create_blended_post_pipeline(
      device, post_shader, "accumulateMain", "rgba16float", post_pipeline_layout,
    ),
    depth_pipeline: create_depth_pipeline(
      device,
      gpu_create_shader_module(device, SHADOW_SHADER),
      shadow_pipeline_layout,
    ),
    far_depth_pipeline: create_far_depth_pipeline(
      device,
      gpu_create_shader_module(device, SHADOW_SHADER),
      shadow_pipeline_layout,
    ),
    depth_data: js_f32_array_new(16),
    volume_texture_layout,
    volume_pipeline: create_volume_pipeline(
      device, post_shader, volume_shader, "rgba16float", volume_pipeline_layout,
      0,
    ),
    volume_half_pipeline: create_volume_half_pipeline(
      device, post_shader, volume_shader, "rgba16float", volume_pipeline_layout,
      0,
    ),
    volume_shader,
    post_shader,
    volume_pipeline_layout,
    volume_variant_pipelines: [None, None, None],
    volume_variant_half_pipelines: [None, None, None],
    volume_upsample_pipeline: create_volume_upsample_pipeline(
      device, post_shader, "rgba16float", post_pipeline_layout,
    ),
    sky_bg_pipeline: create_sky_bg_pipeline(
      device, post_shader, volume_shader, "rgba16float", depth_pipeline_layout, "skyBgMain",
    ),
    // the scene's opaque geometry is already there: the structure stays behind what stands nearer than it does
    space_time_pipeline: create_sky_bg_pipeline(
      device,
      post_shader,
      volume_shader,
      "rgba16float",
      structure_pipeline_layout,
      "spaceTimeMain",
      depth_compare="less-equal",
    ),
    ssr_trace_pipeline: create_ssr_trace_pipeline(
      device, ssr_shader, post_pipeline_layout,
    ),
    ssr_replace_pipeline: create_ssr_replace_pipeline(
      device, ssr_shader, post_pipeline_layout, "ssrReplaceMain", 4,
    ),
    ssr_replace_single_pipeline: create_ssr_replace_pipeline(
      device, ssr_shader, post_pipeline_layout, "ssrReplaceTransmissiveMain", 1,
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
    field_shadow: create_target(
      device,
      FIELD_SHADOW_SIZE,
      FIELD_SHADOW_SIZE,
      "rgba16float",
    ),
    field_shadow_pipeline: None,
    ssr_material: empty_target(),
    ssr_frame: empty_target(),
    ssr_shading: empty_target(),
    ssr_extra: empty_target(),
    ssr_trace: empty_target(),
    ssr_trace_meta: empty_target(),
    lens: empty_target(),
    lens_depth: empty_target(),
    probe_layout,
    probe_group,
    probe: empty_target(),
    probe_depth: empty_target(),
    scene_table: create_target(device, 17, 32, "rgba16float"),
    scene_table_pipeline,
    scene_table_layout,
    scene_table_group,
    scene_table_buffer,
    scene_table_data: js_f32_array_new(4),
    luma_down_pipeline: create_post_pipeline(
      device, post_shader, "lumaDownMain", "rgba16float", post_pipeline_layout,
    ),
    luma_avg_pipeline: create_post_pipeline(
      device, post_shader, "lumaAvgMain", "rgba16float", post_pipeline_layout,
    ),
    luma_down: create_target(device, 16, 16, "rgba16float"),
    luma_avg: create_target(device, 1, 1, "rgba16float"),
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
  light_vp : JsFloat32Array,
  light_inverse : Array[Float],
) -> Array[Float] {
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let centre = js_vec3(js_get(field, "centre"))
  let extent = js_vec3(js_get(field, "halfExtent"))
  let ambient = linear_color(js_string(environment, "ambientColor"))
  let light_color = linear_color(js_string(light, "color"))
  let light_position = js_vec3(js_get(light, "position"))
  let noise_values = volume_noise_values(field)
  let lightVP = Array::make(16, 0.0F)
  for index in 0..<16 {
    lightVP[index] = float_get(light_vp, index)
  }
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
    js_float(field, "normalShading"),
    js_float(field, "rim"),
    Float::from_int(js_int(field, "resolution")),
    0.0F,
  ]
  // then the light's matrix and the switches' second vec4
  for index in 0..<16 {
    values.push(lightVP[index])
  }
  values.push(js_float(field, "receiveShadow"))
  values.push(js_float(field, "castShadow"))
  values.push(0.0F)
  values.push(0.0F)
  for word in light_inverse {
    values.push(word)
  }
  values
}

///|
fn render_webgpu_sky_bg(
  renderer : GpuRenderer,
  pass : GpuRenderPassEncoder,
  plan : JsValue,
  sky_bg : Float,
  star_field : Float,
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
    star_field,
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
// the structure fills the volume's `centre` (its centre and radius) and the
// far word of `shading` (its extent); the matter fills `halfExtent` (its axis
// and inner edge) and the first three words of `density` and of `shading`. The
// far word of `cameraPosition` says whether the scene probe is read and the
// far word of `cameraTarget` is half a texel of it
fn render_webgpu_space_time(
  renderer : GpuRenderer,
  pass : GpuRenderPassEncoder,
  plan : JsValue,
  sky_bg : Float,
  star_field : Float,
  probe : Bool,
) -> Unit {
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let structure = js_get(plan, "spaceTime")
  let matter = js_get(plan, "celestial")
  let has_matter = !js_is_null(matter) && !js_is_undefined(matter)
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let centre = js_vec3(js_get(structure, "position"))
  let axis = if has_matter {
    js_vec3(js_get(matter, "axis"))
  } else {
    Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, }
  }
  let ambient = linear_color(js_string(environment, "ambientColor"))
  let light_color = linear_color(js_string(light, "color"))
  let light_position = js_vec3(js_get(light, "position"))
  let values = [
    eye.x,
    eye.y,
    eye.z,
    if probe {
      1.0F
    } else {
      0.0F
    },
    target.x,
    target.y,
    target.z,
    if probe {
      0.5F / Float::from_int(renderer.probe_face)
    } else {
      0.0F
    },
    Float::from_int(from_js(js_get(plan, "width"))),
    Float::from_int(from_js(js_get(plan, "height"))),
    js_float(camera, "focal"),
    js_float(environment, "exposure"),
    centre.x,
    centre.y,
    centre.z,
    js_float(structure, "radius"),
    axis.x,
    axis.y,
    axis.z,
    if has_matter {
      js_float(matter, "inner")
    } else {
      1.0F
    },
    if has_matter {
      js_float(matter, "outer")
    } else {
      0.0F
    },
    if has_matter {
      Float::from_int(js_int(matter, "temperature"))
    } else {
      0.0F
    },
    if has_matter {
      js_float(matter, "brightness")
    } else {
      0.0F
    },
    star_field,
    from_js(js_array_get(to_js(ambient), 0)),
    from_js(js_array_get(to_js(ambient), 1)),
    from_js(js_array_get(to_js(ambient), 2)),
    js_float(environment, "ambientIntensity"),
    from_js(js_array_get(to_js(light_color), 0)),
    from_js(js_array_get(to_js(light_color), 1)),
    from_js(js_array_get(to_js(light_color), 2)),
    sky_bg,
    if has_matter {
      js_float(matter, "time")
    } else {
      0.0F
    },
    if has_matter {
      js_float(matter, "loop")
    } else {
      0.0F
    },
    if has_matter {
      js_float(matter, "turbulence")
    } else {
      0.0F
    },
    js_float(structure, "extent"),
    light_position.x,
    light_position.y,
    light_position.z,
    0.0F,
  ]
  post_write(renderer, POST_PASS_SKY_BG, values)
  gpu_pass_set_pipeline(pass, renderer.post.space_time_pipeline)
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SKY_BG].bind_group,
  )
  gpu_pass_set_bind_group(pass, 2, renderer.post.probe_group)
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
// a specialised volume pipeline (1 the normal shading, 2 the geometry shadow
// a field receives), built the first time a field with those switches is drawn
fn ensure_volume_variant_pipeline(
  renderer : GpuRenderer,
  half : Bool,
  flags : Int32,
) -> GpuRenderPipeline {
  let post = renderer.post
  let built = if half {
    post.volume_variant_half_pipelines[flags - 1]
  } else {
    post.volume_variant_pipelines[flags - 1]
  }
  if built is Some(pipeline) {
    return pipeline
  }
  let pipeline = if half {
    create_volume_half_pipeline(
      renderer.device,
      post.post_shader,
      post.volume_shader,
      "rgba16float",
      post.volume_pipeline_layout,
      flags,
    )
  } else {
    create_volume_pipeline(
      renderer.device,
      post.post_shader,
      post.volume_shader,
      "rgba16float",
      post.volume_pipeline_layout,
      flags,
    )
  }
  if half {
    post.volume_variant_half_pipelines[flags - 1] = Some(pipeline)
  } else {
    post.volume_variant_pipelines[flags - 1] = Some(pipeline)
  }
  pipeline
}

///|
// a field's volume bind group: its textures, the scene depth and the key
// light's shadow map, cached by field and post version
fn volume_field_group(renderer : GpuRenderer, field : JsValue) -> GpuBindGroup {
  let noise = js_string(field, "source") == "noise"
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
          bind_group_entry(7, to_js(renderer.shadow_view)),
          bind_group_entry(8, to_js(renderer.shadow_sampler)),
        ]),
      ),
    )
    let created = gpu_create_bind_group(renderer.device, descriptor)
    js_set(renderer.post.volume_groups, cache_key, to_js(created))
    created
  } else {
    from_js(cached)
  }
  group
}

///|
// the fields' transmittance for the key light, one map that they multiply into
fn create_field_shadow_pipeline(
  device : GpuDevice,
  vertex_shader : GpuShaderModule,
  fragment_shader : GpuShaderModule,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(vertex_shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js("rgba16float"))
  let product = js_object_new()
  js_set(product, "srcFactor", to_js("dst"))
  js_set(product, "dstFactor", to_js("zero"))
  js_set(product, "operation", to_js("add"))
  let kept = js_object_new()
  js_set(kept, "srcFactor", to_js("zero"))
  js_set(kept, "dstFactor", to_js("zero"))
  js_set(kept, "operation", to_js("add"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(product))
  js_set(blend, "alpha", to_js(kept))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js("fieldShadowMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn ensure_field_shadow_pipeline(renderer : GpuRenderer) -> GpuRenderPipeline {
  if renderer.post.field_shadow_pipeline is Some(pipeline) {
    return pipeline
  }
  let pipeline = create_field_shadow_pipeline(
    renderer.device,
    renderer.post.post_shader,
    renderer.post.volume_shader,
    renderer.post.volume_pipeline_layout,
  )
  renderer.post.field_shadow_pipeline = Some(pipeline)
  pipeline
}

///|
// what the fields that cast keep of the key light on its way to the scene: for
// each of them a texel is a line along the light's axis through a frame with
// the shadow map's sides and the casting fields' own depth, and what the field
// takes out along it is integrated; the fields multiply
// into one map, cleared to one. Its uniforms have a slot of their own, because
// a write reaches the buffer before the whole encoder runs, not before its pass
fn render_webgpu_field_shadow(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
) -> Unit {
  let pipeline = ensure_field_shadow_pipeline(renderer)
  let scatters = js_get(plan, "scatters")
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let light_words = field_shadow_view_projection_words(plan)
  let light_inverse = invert4(light_words)
  let mut first = true
  let mut ordinal = 0
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    if js_float(field, "castShadow") <= 0.0001F {
      continue
    }
    let slot = if ordinal == 0 {
      POST_PASS_FIELD_SHADOW
    } else {
      POST_PASS_FIELD_SHADOW_SECOND
    }
    ordinal += 1
    post_write(
      renderer,
      slot,
      volume_uniforms(
        FIELD_SHADOW_SIZE,
        FIELD_SHADOW_SIZE,
        environment,
        camera,
        light,
        field,
        32,
        0.0F,
        js_f32_array(light_words),
        light_inverse,
      ),
    )
    let group = volume_field_group(renderer, field)
    let clear = js_object_new()
    js_set(clear, "r", to_js(1.0F))
    js_set(clear, "g", to_js(1.0F))
    js_set(clear, "b", to_js(1.0F))
    js_set(clear, "a", to_js(1.0F))
    let descriptor = js_object_new()
    js_set(
      descriptor,
      "colorAttachments",
      to_js(
        js_array_from([
          color_attachment(
            renderer.post.field_shadow.view,
            js_null(),
            clear,
            if first {
              "clear"
            } else {
              "load"
            },
            "store",
          ),
        ]),
      ),
    )
    first = false
    let pass = gpu_begin_render_pass(encoder, descriptor)
    gpu_pass_set_pipeline(pass, pipeline)
    gpu_pass_set_bind_group(pass, 0, renderer.post.passes[slot].bind_group)
    gpu_pass_set_bind_group(pass, 1, group)
    gpu_pass_draw(pass, 3)
    gpu_pass_end(pass)
  }
}

///|
fn render_webgpu_volumes(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light_inverse : Array[Float],
) -> Unit {
  let scatters = js_get(plan, "scatters")
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let light_vp = light_view_projection(plan)
  let full_width : Int32 = from_js(js_get(plan, "width"))
  let full_height : Int32 = from_js(js_get(plan, "height"))
  let mut ordinal = 0
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    let noise = js_string(field, "source") == "noise"
    let slot = if ordinal == 0 {
      POST_PASS_VOLUME
    } else {
      POST_PASS_VOLUME_SECOND
    }
    ordinal += 1
    // 1 the normal shading, 2 the geometry shadow a field receives
    let flags = (if js_float(field, "normalShading") > 0.0F ||
        js_float(field, "rim") > 0.0F {
        1
      } else {
        0
      }) |
      (if js_float(field, "receiveShadow") > 0.0F { 2 } else { 0 })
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
    post_write(
      renderer,
      slot,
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
        light_vp,
        light_inverse,
      ),
    )
    let group = volume_field_group(renderer, field)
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
      gpu_pass_set_pipeline(
        half_pass,
        if flags != 0 {
          ensure_volume_variant_pipeline(renderer, true, flags)
        } else {
          renderer.post.volume_half_pipeline
        },
      )
      gpu_pass_set_bind_group(
        half_pass,
        0,
        renderer.post.passes[slot].bind_group,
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
        white_view(renderer),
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
      gpu_pass_set_pipeline(
        pass,
        if flags != 0 {
          ensure_volume_variant_pipeline(renderer, false, flags)
        } else {
          renderer.post.volume_pipeline
        },
      )
      gpu_pass_set_bind_group(pass, 0, renderer.post.passes[slot].bind_group)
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
  destroy_target(renderer.post.ssr_material)
  destroy_target(renderer.post.ssr_frame)
  destroy_target(renderer.post.ssr_shading)
  destroy_target(renderer.post.ssr_extra)
  destroy_target(renderer.post.ssr_trace)
  destroy_target(renderer.post.ssr_trace_meta)
  destroy_target(renderer.post.lens)
  destroy_target(renderer.post.lens_depth)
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
  // the reflection's parameters at full resolution, its trace at half
  renderer.post.ssr_material = create_target(
    device, width, height, "rgba16float",
  )
  renderer.post.ssr_frame = create_target(device, width, height, "rgba16float")
  renderer.post.ssr_shading = create_target(
    device, width, height, "rgba16float",
  )
  // the share of its shading a transmissive surface keeps, zero on an opaque one
  renderer.post.ssr_extra = create_target(device, width, height, "r16float")
  renderer.post.ssr_trace = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  renderer.post.ssr_trace_meta = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  // the lens blur is gathered at half resolution and laid over the sharp frame
  renderer.post.lens = create_target(
    device,
    half_size(width),
    half_size(height),
    "rgba16float",
  )
  // the depth the lens reads, per texel of the full frame
  renderer.post.lens_depth = create_target(device, width, height, "rgba16float")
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
  lens : JsValue,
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
        bind_group_entry(8, lens),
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
fn ssr_zero() -> JsObject {
  let zero = js_object_new()
  js_set(zero, "r", to_js(0.0F))
  js_set(zero, "g", to_js(0.0F))
  js_set(zero, "b", to_js(0.0F))
  js_set(zero, "a", to_js(0.0F))
  zero
}

///|
// the two reflection passes share one set of values: the camera, the frame, the
// light and the ambient the main shader reads, and the aerial perspective that
// follows them
fn ssr_values(
  renderer : GpuRenderer,
  plan : JsValue,
  light : JsArray,
  ssr : Float,
) -> Array[Float] {
  let camera = js_get(plan, "camera")
  let position = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let light_position = js_vec3(js_get(js_get(plan, "light"), "position"))
  let environment = js_get(plan, "environment")
  // the scene carries the exposure, so does the analytic sky it is compared with
  let exposure = js_float(environment, "exposure")
  let ambient = linear_color_values(js_string(environment, "ambientColor"))
  let width : Float = from_js(js_get(plan, "width"))
  let height : Float = from_js(js_get(plan, "height"))
  let light_red : Float = from_js(js_array_get(to_js(light), 0))
  let light_green : Float = from_js(js_array_get(to_js(light), 1))
  let light_blue : Float = from_js(js_array_get(to_js(light), 2))
  [
    position.x,
    position.y,
    position.z,
    1.0F,
    target.x,
    target.y,
    target.z,
    1.0F,
    width,
    height,
    js_float(camera, "focal"),
    ssr,
    ambient[0] * exposure,
    ambient[1] * exposure,
    ambient[2] * exposure,
    js_float(environment, "ambientIntensity"),
    light_red * exposure,
    light_green * exposure,
    light_blue * exposure,
    js_float(environment, "skyStrength"),
    renderer.haze,
    renderer.haze_distance,
    0.0F,
    0.0F,
    light_position.x,
    light_position.y,
    light_position.z,
    0.0F,
    width / 2.0F,
    height / 2.0F,
    0.0F,
    0.0F,
  ]
}

///|
// the glossy opaque groups are drawn once more, into the reflection parameters
// only, over the depth of the opaque scene which is read and not written: what
// stands in front of them in a transparent group does not hide their reflection
fn render_webgpu_ssr_params(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  depth_view : JsValue,
) -> Unit raise {
  let zero = ssr_zero()
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "colorAttachments",
    to_js(
      js_array_from([
        color_attachment(
          renderer.post.ssr_material.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_frame.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_shading.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_extra.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
      ]),
    ),
  )
  // a depth attachment that is only read carries no load or store operation
  let depth = js_object_new()
  js_set(depth, "view", depth_view)
  js_set(depth, "depthReadOnly", to_js(true))
  js_set(descriptor, "depthStencilAttachment", to_js(depth))
  let render_pass = gpu_begin_render_pass(encoder, descriptor)
  for index in 0..<opaque_count {
    if group_glossy(groups[index]) {
      draw_color_range(
        renderer,
        render_pass,
        plan,
        light,
        light_vp,
        groups,
        index,
        index + 1,
        "fallback-\{renderer.scene_version}",
        to_js(renderer.white_texture.view),
        0.0F,
        true,
        true,
      )
    }
  }
  // a transmissive surface at full opacity is written after them: it stands the
  // same test wherever no opaque surface is in front of it, and in front of another
  // such surface wherever it is nearer
  for index in opaque_count..<groups.length() {
    if group_refractive(groups[index]) {
      draw_color_range(
        renderer,
        render_pass,
        plan,
        light,
        light_vp,
        groups,
        index,
        index + 1,
        "fallback-\{renderer.scene_version}",
        to_js(renderer.white_texture.view),
        0.0F,
        true,
        true,
      )
    }
  }
  gpu_pass_end(render_pass)
}

///|
// a reflection is traced for one texel in two along each axis, from the
// parameters of the nearest of the four it covers
fn render_webgpu_ssr_trace(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  source_view : JsValue,
  source_key : String,
  ssr : Float,
) -> Unit {
  post_write(
    renderer,
    POST_PASS_SSR_TRACE,
    ssr_values(renderer, plan, light, ssr),
  )
  let zero = ssr_zero()
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "colorAttachments",
    to_js(
      js_array_from([
        color_attachment(
          renderer.post.ssr_trace.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
        color_attachment(
          renderer.post.ssr_trace_meta.view,
          js_null(),
          zero,
          "clear",
          "store",
        ),
      ]),
    ),
  )
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.ssr_trace_pipeline)
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SSR_TRACE].bind_group,
  )
  let white = white_view(renderer)
  gpu_pass_set_bind_group(
    pass,
    1,
    post_textures(
      renderer,
      "ssr-trace-\{source_key}",
      source_view,
      renderer.post.ssr_material.view,
      renderer.post.ssr_frame.view,
      renderer.post.ssr_extra.view,
      white,
      white_view(renderer),
    ),
  )
  gpu_pass_draw(pass, 3)
  gpu_pass_end(pass)
}

///|
// the reflection's radiance takes the analytic sky's place where something was
// hit: the difference, times the specular share, is added to the scene
fn render_webgpu_ssr_replace(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  source_key : String,
  ssr : Float,
  transmissive~ : Bool = false,
) -> Unit {
  post_write(
    renderer,
    POST_PASS_SSR_REPLACE,
    ssr_values(renderer, plan, light, ssr),
  )
  // the transmissive surfaces are replaced where the composite pass left them, in
  // the resolved frame; the opaque ones in the multisampled scene, before that pass
  let attachment = color_attachment(
    if transmissive {
      renderer.post.final_frame.view
    } else {
      renderer.hdr_color_view
    },
    js_null(),
    ssr_zero(),
    "load",
    "store",
  )
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(
    pass,
    if transmissive {
      renderer.post.ssr_replace_single_pipeline
    } else {
      renderer.post.ssr_replace_pipeline
    },
  )
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SSR_REPLACE].bind_group,
  )
  gpu_pass_set_bind_group(
    pass,
    1,
    post_textures(
      renderer,
      "ssr-replace-\{source_key}",
      renderer.post.ssr_trace.view,
      renderer.post.ssr_trace_meta.view,
      renderer.post.ssr_material.view,
      renderer.post.ssr_frame.view,
      renderer.post.ssr_shading.view,
      white_view(renderer),
    ),
  )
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
    post_textures(
      renderer,
      "ssao",
      white,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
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
      white_view(renderer),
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
      white_view(renderer),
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
      white_view(renderer),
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
    post_textures(
      renderer,
      key,
      source.view,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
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
    post_textures(
      renderer,
      "extract",
      source,
      white,
      white,
      white,
      white,
      white_view(renderer),
    ),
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
// the depth the lens reads: one pass over the depth pre-pass, before anything gathers
fn render_webgpu_lens_depth(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
) -> Unit {
  let white = white_view(renderer)
  post_write(renderer, POST_PASS_LENS_DEPTH, [
    Float::from_int(renderer.post.width),
    Float::from_int(renderer.post.height),
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.lens_depth_pipeline,
    POST_PASS_LENS_DEPTH,
    post_textures(
      renderer, "lens-depth", white, white, white, white, white, white,
    ),
    renderer.post.lens_depth.view,
    "clear",
    "store",
  )
}

///|
// the lens blur of one frame, gathered at half resolution from the resolved frame
// and the depth the lens reads
fn render_webgpu_dof(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  source : JsValue,
  source_key : String,
) -> Unit {
  let environment = js_get(plan, "environment")
  let white = white_view(renderer)
  post_write(renderer, POST_PASS_DOF, [
    Float::from_int(renderer.post.width),
    Float::from_int(renderer.post.height),
    Float::from_int(renderer.post.lens.width),
    Float::from_int(renderer.post.lens.height),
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
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    js_float(environment, "aperture"),
    js_float(environment, "focus"),
    0.0F,
    0.0F,
    js_float(js_get(plan, "camera"), "focal"),
    0.0F,
    0.0F,
    0.0F,
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.dof_pipeline,
    POST_PASS_DOF,
    post_textures(
      renderer,
      "dof-\{source_key}",
      source,
      renderer.post.lens_depth.view,
      white,
      white,
      white,
      white,
    ),
    renderer.post.lens.view,
    "clear",
    "store",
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
  lens~ : Bool = false,
) -> Unit {
  let environment = js_get(plan, "environment")
  let white = white_view(renderer)
  let lit_ao = ao_strength > 0.0001
  let lit_bloom = bloom_strength > 0.0001
  let auto_exposure : Float = from_js(js_get(environment, "autoExposure"))
  let has_auto_exposure = auto_exposure > 0.0001
  if has_auto_exposure {
    post_write(renderer, POST_PASS_LUMA_DOWN, [])
    run_post_pass(
      renderer,
      encoder,
      renderer.post.luma_down_pipeline,
      POST_PASS_LUMA_DOWN,
      post_textures(
        renderer,
        "lumaDown-\{source_key}",
        source,
        white,
        white,
        white,
        white,
        white,
      ),
      renderer.post.luma_down.view,
      "clear",
      "store",
    )
    post_write(renderer, POST_PASS_LUMA_AVG, [
      js_float(environment, "exposure"),
      auto_exposure,
    ])
    run_post_pass(
      renderer,
      encoder,
      renderer.post.luma_avg_pipeline,
      POST_PASS_LUMA_AVG,
      post_textures(
        renderer,
        "lumaAvg",
        renderer.post.luma_down.view,
        white,
        white,
        white,
        white,
        white,
      ),
      renderer.post.luma_avg.view,
      "clear",
      "store",
    )
  }
  // with the lens open the frame's size, the aperture, the focus and the focal join
  let frame_width = if lens {
    Float::from_int(renderer.post.width)
  } else {
    0.0F
  }
  let frame_height = if lens {
    Float::from_int(renderer.post.height)
  } else {
    0.0F
  }
  post_write(renderer, POST_PASS_PRESENT, [
    frame_width,
    frame_height,
    if has_auto_exposure {
      1.0F
    } else {
      0.0F
    },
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
    js_float(environment, "aperture"),
    js_float(environment, "focus"),
    0.0F,
    0.0F,
    js_float(js_get(plan, "camera"), "focal"),
    0.0F,
    0.0F,
    0.0F,
  ])
  let ae_tag = if has_auto_exposure { "-ae" } else { "" }
  run_post_pass(
    renderer,
    encoder,
    if lens {
      renderer.post.present_lens_pipeline
    } else {
      renderer.post.present_pipeline
    },
    POST_PASS_PRESENT,
    post_textures(
      renderer,
      if lens {
        "presentLens-\{source_key}\{ae_tag}"
      } else {
        "present-\{source_key}\{ae_tag}"
      },
      source,
      if has_auto_exposure {
        renderer.post.luma_avg.view
      } else if lit_ao {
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
      if lens {
        renderer.post.lens.view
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
// the table of the frame's probe, indexed by world azimuth and height: the texel keeps
// the probe's samples off the seams of its faces. The probe was drawn by encoders of its
// own, so it is complete before this one runs; the table holds radiance without the
// exposure the probe carries
fn render_webgpu_scene_table(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
) -> Unit {
  let data = renderer.post.scene_table_data
  float_set(data, 0, 0.5F / Float::from_int(renderer.probe_face))
  float_set(data, 1, js_float(js_get(plan, "environment"), "exposure"))
  float_set(data, 2, 0.0F)
  float_set(data, 3, 0.0F)
  gpu_queue_write_buffer_float(
    renderer.device,
    renderer.post.scene_table_buffer,
    0,
    data,
  )
  let blank = js_object_new()
  js_set(blank, "r", to_js(0.0F))
  js_set(blank, "g", to_js(0.0F))
  js_set(blank, "b", to_js(0.0F))
  js_set(blank, "a", to_js(0.0F))
  let attachment = color_attachment(
    renderer.post.scene_table.view,
    js_null(),
    blank,
    "clear",
    "store",
  )
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.scene_table_pipeline)
  gpu_pass_set_bind_group(pass, 0, renderer.post.probe_group)
  gpu_pass_set_bind_group(pass, 1, renderer.post.scene_table_group)
  gpu_pass_draw(pass, 3)
  gpu_pass_end(pass)
}

///|
// the far surface of what the transmissive draws enclose: the depth pre-pass's own
// draw, with the greater compare over a buffer cleared to zero, so a pixel keeps the
// farthest face whatever the winding of the mesh
fn render_webgpu_back_depth(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  groups : Array[DrawGroup],
  from : Int32,
) -> Unit raise {
  let camera_vp = camera_view_projection(plan)
  for index in 0..<16 {
    float_set(renderer.post.depth_data, index, float_get(camera_vp, index))
  }
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([js_null()])))
  js_set(
    descriptor,
    "depthStencilAttachment",
    to_js(depth_attachment(renderer.back_depth_view, "store", clear=0.0F)),
  )
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.far_depth_pipeline)
  for index in from..<groups.length() {
    let group = groups[index]
    if js_float(group.first, "transmission") > 0.0001 {
      let slot = draw_slot(renderer, index)
      let instance = ensure_gpu_instance(renderer, plan, group)
      write_shadow_uniform(
        renderer,
        slot,
        renderer.post.depth_data,
        draw_bone_base(group.first),
        SHADOW_SLOT_COUNT - 1,
      )
      gpu_pass_set_bind_group_at(
        pass,
        0,
        slot.shadow_bind_group,
        (SHADOW_SLOT_COUNT - 1) * SHADOW_SLOT_BYTES,
      )
      let mesh = gpu_renderer_mesh(renderer, group.first)
      if mesh.is_lines {
        continue
      }
      gpu_pass_set_vertex_buffer(pass, 0, mesh.vertex_buffer)
      gpu_pass_set_vertex_buffer(pass, 1, instance.buffer)
      gpu_pass_set_index_buffer(pass, mesh.index_buffer, "uint32")
      gpu_pass_draw_indexed_instanced(pass, mesh.index_count, instance.count)
    }
  }
  gpu_pass_end(pass)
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
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([js_null()])))
  js_set(
    descriptor,
    "depthStencilAttachment",
    to_js(depth_attachment(target, "store")),
  )
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.depth_pipeline)
  for index in 0..<count {
    let group = groups[index]
    let slot = draw_slot(renderer, index)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_shadow_uniform(
      renderer,
      slot,
      renderer.post.depth_data,
      draw_bone_base(group.first),
      SHADOW_SLOT_COUNT - 1,
    )
    gpu_pass_set_bind_group_at(
      pass,
      0,
      slot.shadow_bind_group,
      (SHADOW_SLOT_COUNT - 1) * SHADOW_SLOT_BYTES,
    )
    let mesh = gpu_renderer_mesh(renderer, group.first)
    gpu_pass_set_vertex_buffer(pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(pass, mesh.index_buffer, "uint32")
    gpu_pass_draw_indexed_instanced(pass, mesh.index_count, instance.count)
  }
  gpu_pass_end(pass)
}
