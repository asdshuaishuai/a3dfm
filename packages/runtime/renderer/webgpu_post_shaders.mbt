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
  #|fn aaSample(uv: vec2f) -> vec3f {
  #|  return textureSampleLevel(source, postSampler, textureUv(clamp(uv, vec2f(0.0), vec2f(1.0))), 0.0).rgb;
  #|}
  #|
  #|fn aaLuma(c: vec3f) -> f32 {
  #|  return dot(c, vec3f(0.299, 0.587, 0.114));
  #|}
  #|
  #|fn aaStep(index: i32) -> f32 {
  #|  if (index <= 3) { return 1.0; }
  #|  if (index == 4) { return 1.5; }
  #|  if (index <= 7) { return 2.0; }
  #|  if (index == 8) { return 4.0; }
  #|  return 8.0;
  #|}
  #|
  #|@fragment
  #|fn postAAMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let uv = input.uv;
  #|  let texel = post.value0.xy;
  #|  let rgbM = aaSample(uv);
  #|  let lumaM = aaLuma(rgbM);
  #|  let lumaN = aaLuma(aaSample(uv + vec2f(0.0, texel.y)));
  #|  let lumaS = aaLuma(aaSample(uv - vec2f(0.0, texel.y)));
  #|  let lumaE = aaLuma(aaSample(uv + vec2f(texel.x, 0.0)));
  #|  let lumaW = aaLuma(aaSample(uv - vec2f(texel.x, 0.0)));
  #|  let lumaMin = min(lumaM, min(min(lumaN, lumaS), min(lumaW, lumaE)));
  #|  let lumaMax = max(lumaM, max(max(lumaN, lumaS), max(lumaW, lumaE)));
  #|  let lumaRange = lumaMax - lumaMin;
  #|  if (lumaRange < max(0.0312, lumaMax * 0.125)) {
  #|    return vec4f(rgbM, 1.0);
  #|  }
  #|  let lumaNW = aaLuma(aaSample(uv + vec2f(-texel.x, texel.y)));
  #|  let lumaNE = aaLuma(aaSample(uv + vec2f(texel.x, texel.y)));
  #|  let lumaSW = aaLuma(aaSample(uv + vec2f(-texel.x, -texel.y)));
  #|  let lumaSE = aaLuma(aaSample(uv + vec2f(texel.x, -texel.y)));
  #|  let edgeHorz = abs(0.25 * lumaNW - 0.5 * lumaW + 0.25 * lumaSW) + abs(0.5 * lumaN - lumaM + 0.5 * lumaS) + abs(0.25 * lumaNE - 0.5 * lumaE + 0.25 * lumaSE);
  #|  let edgeVert = abs(0.25 * lumaNW - 0.5 * lumaN + 0.25 * lumaNE) + abs(0.5 * lumaW - lumaM + 0.5 * lumaE) + abs(0.25 * lumaSW - 0.5 * lumaS + 0.25 * lumaSE);
  #|  let isHorizontal = edgeHorz >= edgeVert;
  #|  let luma1 = select(lumaW, lumaS, isHorizontal);
  #|  let luma2 = select(lumaE, lumaN, isHorizontal);
  #|  let grad1 = abs(luma1 - lumaM);
  #|  let grad2 = abs(luma2 - lumaM);
  #|  var stepLen = select(texel.x, texel.y, isHorizontal);
  #|  var lumaLocalAvg = 0.0;
  #|  if (grad1 >= grad2) {
  #|    stepLen = -stepLen;
  #|    lumaLocalAvg = 0.5 * (luma1 + lumaM);
  #|  } else {
  #|    lumaLocalAvg = 0.5 * (luma2 + lumaM);
  #|  }
  #|  let gradScaled = 0.25 * max(grad1, grad2);
  #|  let currentUv = uv + select(vec2f(stepLen * 0.5, 0.0), vec2f(0.0, stepLen * 0.5), isHorizontal);
  #|  let offset = select(vec2f(0.0, texel.y), vec2f(texel.x, 0.0), isHorizontal);
  #|  var uvNeg = currentUv - offset;
  #|  var uvPos = currentUv + offset;
  #|  var lumaEndNeg = aaLuma(aaSample(uvNeg)) - lumaLocalAvg;
  #|  var lumaEndPos = aaLuma(aaSample(uvPos)) - lumaLocalAvg;
  #|  var reachedNeg = abs(lumaEndNeg) >= gradScaled;
  #|  var reachedPos = abs(lumaEndPos) >= gradScaled;
  #|  for (var i: i32 = 1; i < 10; i = i + 1) {
  #|    if (reachedNeg && reachedPos) { break; }
  #|    let s = aaStep(i);
  #|    if (!reachedNeg) {
  #|      uvNeg = uvNeg - offset * s;
  #|      lumaEndNeg = aaLuma(aaSample(uvNeg)) - lumaLocalAvg;
  #|      reachedNeg = abs(lumaEndNeg) >= gradScaled;
  #|    }
  #|    if (!reachedPos) {
  #|      uvPos = uvPos + offset * s;
  #|      lumaEndPos = aaLuma(aaSample(uvPos)) - lumaLocalAvg;
  #|      reachedPos = abs(lumaEndPos) >= gradScaled;
  #|    }
  #|  }
  #|  let distNeg = select(uv.y - uvNeg.y, uv.x - uvNeg.x, isHorizontal);
  #|  let distPos = select(uvPos.y - uv.y, uvPos.x - uv.x, isHorizontal);
  #|  let isNegCloser = distNeg < distPos;
  #|  let distMin = min(distNeg, distPos);
  #|  let span = max(distNeg + distPos, 1e-6);
  #|  let lumaCenterSmaller = lumaM < lumaLocalAvg;
  #|  let goodSpan = (select(lumaEndPos, lumaEndNeg, isNegCloser) < 0.0) != lumaCenterSmaller;
  #|  var edgeOffset = select(0.0, 0.5 - distMin / span, goodSpan);
  #|  let lumaAvg = (2.0 * (lumaN + lumaS + lumaE + lumaW) + lumaNW + lumaNE + lumaSW + lumaSE) / 12.0;
  #|  let subpix = clamp(abs(lumaAvg - lumaM) / lumaRange, 0.0, 1.0);
  #|  let subpixBlend = (-2.0 * subpix + 3.0) * subpix * subpix;
  #|  var subpixOffset = subpixBlend * subpixBlend * 0.75;
  #|  // the sub-pixel trim. A sample of an edge lies between its two neighbours along the
  #|  // edge's normal and on an edge that runs on. A peak, or a pixel on an edge only a few
  #|  // pixels long, belongs to something a pixel or three wide (a star point's blob), and
  #|  // blending it with its neighbours would only dim it
  #|  let lumaA = select(lumaW, lumaN, isHorizontal);
  #|  let lumaB = select(lumaE, lumaS, isHorizontal);
  #|  let peak = max(max(lumaM - max(lumaA, lumaB), min(lumaA, lumaB) - lumaM), 0.0);
  #|  let band = max(0.25 * lumaRange, 1e-4);
  #|  let spanPx = span / max(select(texel.x, texel.y, isHorizontal), 1e-6);
  #|  let edgeLength = clamp((spanPx - 5.0) / 4.0, 0.0, 1.0);
  #|  let trim = (1.0 - clamp(peak / band, 0.0, 1.0)) * edgeLength;
  #|  subpixOffset = subpixOffset * trim;
  #|  edgeOffset = edgeOffset * edgeLength;
  #|  let finalOffset = max(edgeOffset, subpixOffset);
  #|  let finalUv = uv + select(vec2f(finalOffset * stepLen, 0.0), vec2f(0.0, finalOffset * stepLen), isHorizontal);
  #|  return vec4f(aaSample(finalUv), 1.0);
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
  #|  if (roughness > 0.6) {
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
// The reflection's spatial filter, over the half resolution trace, in its own
// module: the trace, the replacement and the parameters they read are not
// touched. value0 the camera's position, value1 its target, value2 the
// frame's width, height and focal, value3 the step, half resolution texels
// per radian, and the lobe widths (in texels, per texel of reach) where the
// filter starts and where it is whole.
// ssrRoughnessMain: the roughness of every trace texel's surface, read once:
// the material of the nearest of the four texels it covers, chosen as the
// trace chose it, so that a tap of the filter reads one texel for it.
// ssrDenoiseMain: one iteration, a 3x3 b-spline kernel, [1, 2, 1] squared,
// whose taps are stopped by the surface that traced them (its plane, its
// normal, its roughness), and whose reach is value3.x texels. The colour goes
// in weighted by its coverage and comes out divided by it. A surface whose
// reflection lobe is narrower than several times the reach is left as it is:
// the lobe leaves its reflection sharp
const SSR_DENOISE_SHADER : String =
  #|struct PostUniforms {
  #|  value0: vec4f,
  #|  value1: vec4f,
  #|  value2: vec4f,
  #|  value3: vec4f,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> post: PostUniforms;
  #|@group(1) @binding(1) var trace: texture_2d<f32>;
  #|@group(1) @binding(2) var traced: texture_2d<f32>;
  #|@group(1) @binding(3) var material: texture_2d<f32>;
  #|@group(1) @binding(4) var frame: texture_2d<f32>;
  #|@group(1) @binding(5) var roughnessMap: texture_2d<f32>;
  #|
  #|struct PostVertexOutput {
  #|  @builtin(position) position: vec4f,
  #|};
  #|
  #|@vertex
  #|fn postVertex(@builtin(vertex_index) index: u32) -> PostVertexOutput {
  #|  let p = vec2f(f32((index << 1) & 2), f32(index & 2));
  #|  var output: PostVertexOutput;
  #|  output.position = vec4f(p * 2.0 - 1.0, 0.0, 1.0);
  #|  return output;
  #|}
  #|
  #|// the world position a trace texel's surface stands at: the centre of the
  #|// four texels it covers gives the direction, the traced depth the length; a
  #|// texel counts down from the top of the frame
  #|fn denoiseWorld(texel: vec2i, depth: f32) -> vec3f {
  #|  let forward = normalize(post.value1.xyz - post.value0.xyz);
  #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
  #|  let up = cross(right, forward);
  #|  let uv = (vec2f(texel) + 0.5) / (post.value2.xy * 0.5);
  #|  let ndc = vec2f(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
  #|  let aspect = post.value2.x / post.value2.y;
  #|  return post.value0.xyz + normalize(forward + right * (ndc.x * aspect / post.value2.z) + up * (ndc.y / post.value2.z)) * depth;
  #|}
  #|
  #|@fragment
  #|fn ssrRoughnessMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let texel = vec2i(position.xy);
  #|  let corner = texel * 2;
  #|  var found = false;
  #|  var nearest = 0.0;
  #|  var chosen = corner;
  #|  for (var j: i32 = 0; j < 2; j = j + 1) {
  #|    for (var i: i32 = 0; i < 2; i = i + 1) {
  #|      let at = corner + vec2i(i, j);
  #|      let candidate = textureLoad(frame, at, 0);
  #|      if (dot(candidate.xyz, candidate.xyz) > 0.5 && (!found || candidate.w < nearest)) {
  #|        found = true;
  #|        nearest = candidate.w;
  #|        chosen = at;
  #|      }
  #|    }
  #|  }
  #|  return vec4f(select(textureLoad(material, chosen, 0).w, 0.0, !found));
  #|}
  #|
  #|fn denoiseKernel(index: i32) -> f32 {
  #|  return select(select(1.0, 2.0, abs(index) == 1), 4.0, index == 0);
  #|}
  #|
  #|fn denoiseWeighted(tap: vec4f) -> vec4f {
  #|  return vec4f(tap.rgb * tap.a, tap.a);
  #|}
  #|
  #|@fragment
  #|fn ssrDenoiseMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let texel = vec2i(position.xy);
  #|  let centre = textureLoad(trace, texel, 0);
  #|  let here = textureLoad(traced, texel, 0);
  #|  // nothing glossy was traced here: it stays nothing
  #|  if (here.x < 0.0) {
  #|    return centre;
  #|  }
  #|  let depth = here.x;
  #|  let normal = normalize(here.yzw);
  #|  let roughness = textureLoad(roughnessMap, texel, 0).r;
  #|  // the lobe is roughness^2 wide, value3.y turns an angle into half
  #|  // resolution texels, and it has to be a few times this iteration's reach
  #|  let strength = smoothstep(post.value3.z * post.value3.x, post.value3.w * post.value3.x, roughness * roughness * post.value3.y);
  #|  if (strength <= 0.0) {
  #|    return centre;
  #|  }
  #|  let world = denoiseWorld(texel, depth);
  #|  // a half resolution texel's size on the surface
  #|  let footprint = depth * 2.0 / (post.value2.z * post.value2.y * 0.5);
  #|  let limit = vec2i(textureDimensions(trace)) - vec2i(1);
  #|  var sum = vec4f(0.0);
  #|  var weights = 0.0;
  #|  for (var j: i32 = -1; j <= 1; j = j + 1) {
  #|    for (var i: i32 = -1; i <= 1; i = i + 1) {
  #|      var weight = denoiseKernel(i) * denoiseKernel(j);
  #|      if (i == 0 && j == 0) {
  #|        sum = sum + denoiseWeighted(centre) * weight;
  #|        weights = weights + weight;
  #|        continue;
  #|      }
  #|      let at = clamp(texel + vec2i(i, j) * i32(post.value3.x), vec2i(0), limit);
  #|      let tapMeta = textureLoad(traced, at, 0);
  #|      weight = weight * strength;
  #|      if (tapMeta.x >= 0.0) {
  #|        // the tap's surface against the centre's plane, its normal and its roughness
  #|        let tapWorld = denoiseWorld(at, tapMeta.x);
  #|        let plane = dot(normal, tapWorld - world);
  #|        let sigma = 1.5 * footprint;
  #|        let tapRoughness = textureLoad(roughnessMap, at, 0).r;
  #|        weight = weight * exp(-(plane * plane) / (sigma * sigma));
  #|        weight = weight * pow(max(dot(normal, normalize(tapMeta.yzw)), 0.0), 64.0);
  #|        weight = weight * exp(-abs(roughness - tapRoughness) / 0.08);
  #|      } else {
  #|        weight = 0.0;
  #|      }
  #|      sum = sum + denoiseWeighted(textureLoad(trace, at, 0)) * weight;
  #|      weights = weights + weight;
  #|    }
  #|  }
  #|  let mean = sum / weights;
  #|  return vec4f(mean.rgb / max(mean.a, 0.0001), mean.a);
  #|}
  #|

///|
// The occlusion without its halo, in its own module so that the default
// occlusion pass, its plain blur and the main shaders that read the result are
// not touched. The stages share the occlusion pass's uniforms: value0 the
// frame's width and height then the half resolution's, value1 the aspect, the
// focal, the radius; binding 1 is the occlusion an entry reads, binding 6 the
// scene's depth. The occlusion pass reads the depth of the full resolution
// pixel (2i + 1, 2j) for its half resolution texel (i, j), rows counted from
// the top, and so do all three. The default pass rebuilds a texel's normal
// from the four pixels on its diagonals. Next to a silhouette two of them lie
// on the other surface, and the normal turns sideways, away from the nearer
// surface: a texel of the surface behind takes its own surface for an occluder
// and comes out dark, and a texel of the surface in front misses what really
// occludes it and comes out bright. The blur and the linear upsampling then
// spread both onto the other surface. Here a pixel's normal comes from two of
// its four neighbours, on each axis the one whose depth is closer to its own.
// aoOcclusionMain is the default pass with that normal.
// aoJointMain: each half resolution texel takes the raw occlusion of its 3x3
// neighbourhood, weighted by the kernel the plain blur uses and by the distance
// of every tap's surface from the texel's own tangent plane, so an occluder's
// dark edge does not spread onto what stands behind it.
// aoUpsampleMain writes the frame's pixels: a pixel weighs the four texels
// round it by their bilinear place and by the depth of their surfaces against
// its own, and takes the nearest of them when it shares a surface with none
const AO_BILATERAL_SHADER : String =
  #|struct PostUniforms {
  #|  value0: vec4f,
  #|  value1: vec4f,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> post: PostUniforms;
  #|@group(1) @binding(1) var occlusion: texture_2d<f32>;
  #|@group(1) @binding(6) var sceneDepth: texture_depth_2d;
  #|
  #|struct PostVertexOutput {
  #|  @builtin(position) position: vec4f,
  #|};
  #|
  #|@vertex
  #|fn postVertex(@builtin(vertex_index) index: u32) -> PostVertexOutput {
  #|  let p = vec2f(f32((index << 1) & 2), f32(index & 2));
  #|  var output: PostVertexOutput;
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
  #|fn clampPixel(pixel: vec2i) -> vec2i {
  #|  return clamp(pixel, vec2i(0), vec2i(post.value0.xy) - vec2i(1));
  #|}
  #|
  #|fn rawDepth(pixel: vec2i) -> f32 {
  #|  return textureLoad(sceneDepth, clampPixel(pixel), 0);
  #|}
  #|
  #|// the full resolution pixel whose depth the occlusion of texel (i, j) is computed
  #|// from: ssaoMain reads it through fetchDepth, whose row runs the other way
  #|fn samplePixel(texel: vec2i) -> vec2i {
  #|  return texel * 2 + vec2i(1, 0);
  #|}
  #|
  #|// the sky counts as the far plane
  #|fn surfaceDepth(d: f32) -> f32 {
  #|  return select(transmissionDepth(d), 200.0, d >= 0.9999);
  #|}
  #|
  #|fn viewPoint(pixel: vec2i, depth: f32) -> vec3f {
  #|  let ndc = (vec2f(pixel) + 0.5) / post.value0.xy * 2.0 - 1.0;
  #|  return vec3f(ndc.x * post.value1.x * depth / post.value1.y, ndc.y * depth / post.value1.y, depth);
  #|}
  #|
  #|// a neighbour's point: the sky lies in the pixel's own plane and turns nothing
  #|fn neighbourPoint(pixel: vec2i, depth: f32) -> vec3f {
  #|  let clamped = clampPixel(pixel);
  #|  let d = rawDepth(clamped);
  #|  return viewPoint(clamped, select(depth, transmissionDepth(d), d < 0.9999));
  #|}
  #|
  #|fn planeNormal(pixel: vec2i, depth: f32) -> vec3f {
  #|  let left = surfaceDepth(rawDepth(pixel + vec2i(-1, 0)));
  #|  let right = surfaceDepth(rawDepth(pixel + vec2i(1, 0)));
  #|  let down = surfaceDepth(rawDepth(pixel + vec2i(0, -1)));
  #|  let up = surfaceDepth(rawDepth(pixel + vec2i(0, 1)));
  #|  let acrossX = select(-1, 1, abs(right - depth) <= abs(left - depth));
  #|  let alongY = select(-1, 1, abs(up - depth) <= abs(down - depth));
  #|  let across = neighbourPoint(pixel + vec2i(acrossX, 0), depth) - viewPoint(pixel, depth);
  #|  let along = neighbourPoint(pixel + vec2i(0, alongY), depth) - viewPoint(pixel, depth);
  #|  let raw = cross(across, along);
  #|  let size = length(raw);
  #|  if (size < 1.0e-9) {
  #|    return vec3f(0.0, 0.0, -1.0);
  #|  }
  #|  var normal = raw / size;
  #|  if (normal.z > 0.0) {
  #|    normal = -normal;
  #|  }
  #|  return normal;
  #|}
  #|
  #|fn hashRotation(p: vec2f) -> f32 {
  #|  return fract(sin(dot(p, vec2f(12.9898, 78.233))) * 43758.5453);
  #|}
  #|
  #|fn aoKernel(index: i32) -> f32 {
  #|  return select(0.5, 1.0, index == 0);
  #|}
  #|
  #|@fragment
  #|fn aoOcclusionMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let texel = vec2i(position.xy);
  #|  let pixel = samplePixel(texel);
  #|  let d = rawDepth(pixel);
  #|  if (d >= 0.9999) {
  #|    return vec4f(1.0);
  #|  }
  #|  let depth = transmissionDepth(d);
  #|  let center = viewPoint(pixel, depth);
  #|  let normal = planeNormal(pixel, depth);
  #|  // the rows of this target run the other way here: GLSL hashes gl_FragCoord.xy, which is
  #|  // counted from the bottom, so the pixel is (position.x, height - position.y)
  #|  let angle = hashRotation(vec2f(position.x, post.value0.w - position.y)) * 6.2831853;
  #|  var occlusion = 0.0;
  #|  for (var i: i32 = 0; i < 24; i = i + 1) {
  #|    let fi = f32(i);
  #|    let a = angle + fi * 2.3999632;
  #|    let r = sqrt((fi + 0.5) / 24.0) * post.value1.z;
  #|    let offsetX = cos(a) * r * post.value1.y / (post.value1.x * depth) * 0.5;
  #|    let offsetY = sin(a) * r * post.value1.y / depth * 0.5;
  #|    // the frame's rows run down here, so the offset's row is not turned round
  #|    let probe = pixel + vec2i(i32(round(offsetX * post.value0.x)), i32(round(offsetY * post.value0.y)));
  #|    let sd = rawDepth(probe);
  #|    if (sd < 0.9999) {
  #|      let clamped = clampPixel(probe);
  #|      let samplePoint = viewPoint(clamped, transmissionDepth(sd));
  #|      let delta = samplePoint - center;
  #|      let sampleDistance = length(delta);
  #|      let bias = 0.03 + depth * 0.003;
  #|      if (sampleDistance < post.value1.z && dot(delta, normal) > bias) {
  #|        occlusion = occlusion + 1.0 - sampleDistance / post.value1.z;
  #|      }
  #|    }
  #|  }
  #|  return vec4f(clamp(1.0 - occlusion / 8.0, 0.0, 1.0));
  #|}
  #|
  #|@fragment
  #|fn aoJointMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let texel = vec2i(position.xy);
  #|  let pixel = samplePixel(texel);
  #|  if (rawDepth(pixel) >= 0.9999) {
  #|    return vec4f(1.0);
  #|  }
  #|  let depth = transmissionDepth(rawDepth(pixel));
  #|  let center = viewPoint(pixel, depth);
  #|  let normal = planeNormal(pixel, depth);
  #|  // a half resolution texel's size on the surface
  #|  let sigma = max(depth * 2.0 / (post.value1.y * post.value0.y * 0.5), 0.01);
  #|  let limit = vec2i(post.value0.zw) - vec2i(1);
  #|  var sum = 0.0;
  #|  var weights = 0.0;
  #|  for (var j: i32 = -1; j <= 1; j = j + 1) {
  #|    for (var i: i32 = -1; i <= 1; i = i + 1) {
  #|      let at = clamp(texel + vec2i(i, j), vec2i(0), limit);
  #|      let tapPixel = samplePixel(at);
  #|      var weight = aoKernel(i) * aoKernel(j);
  #|      // the sky occludes nothing and takes nothing from what does
  #|      if (rawDepth(tapPixel) < 0.9999) {
  #|        let tapPoint = viewPoint(tapPixel, transmissionDepth(rawDepth(tapPixel)));
  #|        let plane = dot(normal, tapPoint - center);
  #|        weight = weight * exp(-(plane * plane) / (sigma * sigma));
  #|      } else {
  #|        weight = 0.0;
  #|      }
  #|      sum = sum + textureLoad(occlusion, at, 0).r * weight;
  #|      weights = weights + weight;
  #|    }
  #|  }
  #|  return vec4f(select(textureLoad(occlusion, texel, 0).r, sum / weights, weights > 1e-5));
  #|}
  #|
  #|@fragment
  #|fn aoUpsampleMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let pixel = vec2i(position.xy);
  #|  if (rawDepth(pixel) >= 0.9999) {
  #|    return vec4f(1.0);
  #|  }
  #|  let depth = transmissionDepth(rawDepth(pixel));
  #|  // texel (i, j) stands for the depth of pixel (2i + 1, 2j): in x its sample sits a
  #|  // quarter texel in from the corner, in y on the pixel's own row
  #|  let centre = vec2f((vec2f(pixel) - vec2f(1.0, 0.0)) * 0.5);
  #|  let base = vec2i(floor(centre));
  #|  let fraction = centre - vec2f(base);
  #|  let sigma = max(0.08 * depth, 0.25);
  #|  let limit = vec2i(post.value0.zw) - vec2i(1);
  #|  var sum = 0.0;
  #|  var weights = 0.0;
  #|  var nearest = 1.0;
  #|  var gap = 1.0e9;
  #|  for (var j: i32 = 0; j < 2; j = j + 1) {
  #|    for (var i: i32 = 0; i < 2; i = i + 1) {
  #|      let at = clamp(base + vec2i(i, j), vec2i(0), limit);
  #|      let value = textureLoad(occlusion, at, 0).r;
  #|      let tapDepth = surfaceDepth(rawDepth(samplePixel(at)));
  #|      let wx = select(1.0 - fraction.x, fraction.x, i == 1);
  #|      let wy = select(1.0 - fraction.y, fraction.y, j == 1);
  #|      let weight = wx * wy * exp(-abs(depth - tapDepth) / sigma);
  #|      sum = sum + value * weight;
  #|      weights = weights + weight;
  #|      if (abs(depth - tapDepth) < gap) {
  #|        gap = abs(depth - tapDepth);
  #|        nearest = value;
  #|      }
  #|    }
  #|  }
  #|  return vec4f(select(nearest, sum / weights, weights > 1e-4));
  #|}
  #|

///|
// The half resolution noise volume, filtered where the volume continues, in its
// own module so that the volume's and its upsampling's shaders are not touched.
// value0 the half resolution's width and height;
// binding 1 is the volume, premultiplied. volumeDenoiseMain: each texel takes
// the colour of its 3x3 neighbourhood, weighted by the same kernel the
// reflection's filter uses and by how far the tap's light is from the texel's
// own, in proportion to the larger of the two, so the pattern the stepping's
// jitter leaves is smoothed while a thin wisp or a surface's silhouette stays.
// A texel outside the volume, or hidden behind geometry, is zero and takes no
// part. Two passes, both among the nearest texels: the first alone leaves half
// the pattern, and a second pass reaching twice as far takes more of the
// volume's own detail than of the pattern
const VOLUME_DENOISE_SHADER : String =
  #|struct PostUniforms {
  #|  value0: vec4f,
  #|  value1: vec4f,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> post: PostUniforms;
  #|@group(1) @binding(1) var source: texture_2d<f32>;
  #|
  #|struct PostVertexOutput {
  #|  @builtin(position) position: vec4f,
  #|};
  #|
  #|@vertex
  #|fn postVertex(@builtin(vertex_index) index: u32) -> PostVertexOutput {
  #|  let p = vec2f(f32((index << 1) & 2), f32(index & 2));
  #|  var output: PostVertexOutput;
  #|  output.position = vec4f(p * 2.0 - 1.0, 0.0, 1.0);
  #|  return output;
  #|}
  #|
  #|fn kernel(index: i32) -> f32 {
  #|  return select(0.5, 1.0, index == 0);
  #|}
  #|
  #|fn light(value: vec4f) -> f32 {
  #|  return dot(value.rgb, vec3f(0.2126, 0.7152, 0.0722));
  #|}
  #|
  #|@fragment
  #|fn volumeDenoiseMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let texel = vec2i(position.xy);
  #|  let centre = textureLoad(source, texel, 0);
  #|  if (centre.a < 1e-4) {
  #|    return centre;
  #|  }
  #|  let centreLight = light(centre);
  #|  let limit = vec2i(post.value0.xy) - vec2i(1);
  #|  var sum = vec4f(0.0);
  #|  var weights = 0.0;
  #|  for (var j: i32 = -1; j <= 1; j = j + 1) {
  #|    for (var i: i32 = -1; i <= 1; i = i + 1) {
  #|      let at = clamp(texel + vec2i(i, j), vec2i(0), limit);
  #|      let tap = textureLoad(source, at, 0);
  #|      // nothing stands in the tap: outside the volume, or behind geometry
  #|      if (tap.a < 1e-4) {
  #|        continue;
  #|      }
  #|      var weight = kernel(i) * kernel(j);
  #|      // the light of the tap against the texel's own, the larger of the two taken for the whole
  #|      weight = weight * exp(-abs(light(tap) - centreLight) / (0.35 * max(light(tap), centreLight) + 0.01));
  #|      sum = sum + tap * weight;
  #|      weights = weights + weight;
  #|    }
  #|  }
  #|  return select(centre, sum / weights, weights > 1e-5);
  #|}
  #|

///|
// The declared history's pass on WebGPU (temporal.mbt has its rules; the WebGL2
// twin is TEMPORAL_FRAGMENT_SOURCE). It reads the shaded frame at the plan's size,
// the camera depth the depth pre-pass laid down, and the frame before this one at
// the output size; it writes the frame as it is shown. The depth pre-pass projects
// the way the shadow program does, at the pixel centres and without the frame's
// shift, so the texel nearest a pixel is the one whose depth stands for it
const TEMPORAL_SHADER : String =
  #|struct TemporalUniform {
  #|  previousViewProjection: mat4x4f,
  #|  inverseViewProjection: mat4x4f,
  #|  sceneTexel: vec2f,
  #|  jitter: vec2f,
  #|  weight: f32,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> temporal: TemporalUniform;
  #|
  #|@group(1) @binding(1) var source: texture_2d<f32>;
  #|@group(1) @binding(6) var sceneDepth: texture_depth_2d;
  #|@group(1) @binding(7) var postSampler: sampler;
  #|@group(1) @binding(8) var history: texture_2d<f32>;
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
  #|fn temporalWeight(distance: f32) -> f32 {
  #|  let d = abs(distance);
  #|  if (d < 1.0) {
  #|    return 1.5 * d * d * d - 2.5 * d * d + 1.0;
  #|  }
  #|  if (d < 2.0) {
  #|    return -0.5 * d * d * d + 2.5 * d * d - 4.0 * d + 2.0;
  #|  }
  #|  return 0.0;
  #|}
  #|
  #|fn sceneColour(uv: vec2f) -> vec3f {
  #|  // the post convention: the frame's rows run the other way here
  #|  return textureSampleLevel(source, postSampler, vec2f(uv.x, 1.0 - uv.y), 0.0).rgb;
  #|}
  #|
  #|@fragment
  #|fn temporalFragment(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let uv = input.uv;
  #|  // where the output pixel truly sits on the shaded grid, the frame's own shift taken off
  #|  let place = uv / temporal.sceneTexel - vec2f(0.5) + temporal.jitter;
  #|  let cell = floor(place);
  #|  let within = fract(place);
  #|  var current = vec3f(0.0);
  #|  var total = 0.0;
  #|  for (var y: i32 = -1; y <= 2; y += 1) {
  #|    for (var x: i32 = -1; x <= 2; x += 1) {
  #|      let weight = temporalWeight(f32(x) - within.x) * temporalWeight(f32(y) - within.y);
  #|      current += sceneColour((cell + vec2f(f32(x), f32(y)) + vec2f(0.5)) * temporal.sceneTexel) * weight;
  #|      total += weight;
  #|    }
  #|  }
  #|  current = current / total;
  #|  // the shaded samples round the one this pixel reads may not let the frame before it out of their range
  #|  var low = current;
  #|  var high = current;
  #|  for (var y: i32 = -1; y <= 1; y += 1) {
  #|    for (var x: i32 = -1; x <= 1; x += 1) {
  #|      let held = sceneColour((cell + vec2f(f32(x), f32(y)) + vec2f(0.5)) * temporal.sceneTexel);
  #|      low = min(low, held);
  #|      high = max(high, held);
  #|    }
  #|  }
  #|  // the depth is laid down at the pixel centres, unshifted, one texel to a shaded
  #|  // sample: the texel this pixel lies in is the one whose depth stands for it
  #|  let depthSize = vec2i(textureDimensions(sceneDepth));
  #|  let depthPixel = clamp(
  #|    vec2i(floor(uv * vec2f(depthSize))),
  #|    vec2i(0),
  #|    depthSize - vec2i(1),
  #|  );
  #|  let depth = textureLoad(
  #|    sceneDepth,
  #|    vec2i(depthPixel.x, depthSize.y - 1 - depthPixel.y),
  #|    0,
  #|  );
  #|  // the pixel is put back into the world where it is shown, with the depth of the sample nearest it
  #|  let world = temporal.inverseViewProjection * vec4f(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
  #|  let before = temporal.previousViewProjection * vec4f(world.xyz / world.w, 1.0);
  #|  var beforeUv = before.xy / before.w * 0.5 + 0.5;
  #|  if (depth >= 0.99999 || before.w <= 0.0 || beforeUv.x < 0.0 || beforeUv.x > 1.0 || beforeUv.y < 0.0 || beforeUv.y > 1.0) {
  #|    beforeUv = uv;
  #|  }
  #|  var colour = current;
  #|  // the first frame after a reset keeps nothing, and does not read what it would keep
  #|  if (temporal.weight > 0.0) {
  #|    let held = textureSampleLevel(history, postSampler, vec2f(beforeUv.x, 1.0 - beforeUv.y), 0.0).rgb;
  #|    colour = mix(current, clamp(held, low, high), temporal.weight);
  #|  }
  #|  return vec4f(colour, 1.0);
  #|}
  #|
