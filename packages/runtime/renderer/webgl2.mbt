///|
#external
priv type Gl

///|
#external
priv type GlShader

///|
#external
priv type GlProgram

///|
#external
priv type GlBuffer

///|
#external
priv type GlVao

///|
#external
priv type GlTexture

///|
#external
priv type GlFramebuffer

///|
// the skin of a vertex: the blend of its bones' matrices, a matrix being four
// texels of the palette texture in the row and column of its slot
const SKIN_VERTEX_GLSL : String =
  #|mat4 boneAt(int slot) {
  #|  int column = (slot & 127) * 4;
  #|  int row = slot >> 7;
  #|  return mat4(
  #|    texelFetch(uBones, ivec2(column, row), 0),
  #|    texelFetch(uBones, ivec2(column + 1, row), 0),
  #|    texelFetch(uBones, ivec2(column + 2, row), 0),
  #|    texelFetch(uBones, ivec2(column + 3, row), 0)
  #|  );
  #|}
  #|mat4 skinMatrix(int base) {
  #|  float total = max(dot(aWeights, vec4(1.0)), 1e-6);
  #|  mat4 skin = mat4(0.0);
  #|  for (int corner = 0; corner < 4; corner++) {
  #|    float weight = aWeights[corner] / total;
  #|    if (weight > 0.0) {
  #|      skin += boneAt(base + int(aBones[corner])) * weight;
  #|    }
  #|  }
  #|  return skin;
  #|}

///|
const VERTEX_HEAD : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 aPosition;
  #|layout(location = 1) in vec3 aNormal;
  #|layout(location = 2) in vec2 aUv;
  #|layout(location = 3) in vec4 aModel0;
  #|layout(location = 4) in vec4 aModel1;
  #|layout(location = 5) in vec4 aModel2;
  #|layout(location = 6) in vec4 aModel3;
  #|layout(location = 7) in vec3 aNormal0;
  #|layout(location = 8) in vec3 aNormal1;
  #|layout(location = 9) in vec3 aNormal2;
  #|layout(location = 10) in vec4 aColour;
  #|layout(location = 11) in vec4 aBones;
  #|layout(location = 12) in vec4 aWeights;
  #|uniform highp sampler2D uBones;
  #|uniform vec4 uPattern;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform mat4 uLightVP;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|uniform vec4 uUvTransform;
  #|uniform vec2 uJitter;
  #|uniform vec4 uLens;
  #|out vec3 vWorldPosition;
  #|out vec3 vNormal;
  #|out vec2 vUv;
  #|out vec4 vShadowCoord;
  #|out vec4 vColour;

///|
const VERTEX_MAIN : String =
  #|void main() {
  #|  mat4 model = mat4(aModel0, aModel1, aModel2, aModel3);
  #|  mat3 normalMatrix = mat3(aNormal0, aNormal1, aNormal2);
  #|  vec3 position = aPosition;
  #|  vec3 normal = aNormal;
  #|  if (uPattern.z >= 0.0) {
  #|    mat4 skin = skinMatrix(int(uPattern.z));
  #|    position = (skin * vec4(aPosition, 1.0)).xyz;
  #|    normal = mat3(skin) * aNormal;
  #|  }
  #|  vec3 world = (model * vec4(position, 1.0)).xyz;
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec3 relative = world - uCameraPosition;
  #|  float cameraX = dot(relative, right);
  #|  float cameraY = dot(relative, up);
  #|  float cameraZ = dot(relative, forward);
  #|  float aspect = uViewport.x / uViewport.y;
  #|  float nearPlane = 0.05;
  #|  float farPlane = 200.0;
  #|  float depth = ((farPlane + nearPlane) / (farPlane - nearPlane)) * cameraZ - (2.0 * farPlane * nearPlane / (farPlane - nearPlane));
  #|  gl_Position = vec4(cameraX * uFocal / aspect, cameraY * uFocal, depth, cameraZ);
  #|  gl_Position.xy += uJitter * 2.0 / uViewport * cameraZ + uLens.xy * (cameraZ - uLens.z) * uFocal / uLens.z * vec2(1.0 / aspect, 1.0);
  #|  vWorldPosition = world;
  #|  vNormal = normalize(normalMatrix * normal);
  #|  vUv = aUv * uUvTransform.xy + uUvTransform.zw;
  #|  vColour = aColour;
  #|  vShadowCoord = uLightVP * vec4(world, 1.0);
  #|}

///|

///|
const FRAGMENT_HEAD : String =
  #|#version 300 es
  #|precision highp float;

///|
// the height map is a volume under the macro surface, and a ray that reads it
// meets the field's own surface first: with parallax occlusion on the ray sinks a
// texel of the way at a time until its depth passes the map's height, a secant
// step and three bisections find where it passed, and every lookup reads the
// hit; off, one
// step keeps the map's height at the macro point. Both main programs share it
const HEIGHT_SEARCH_SOURCE : String =
  #|uniform sampler2D uHeightMap;
  #|uniform float uHeightScale;
  #|uniform float uParallaxOcclusion;
  #|vec3 heightLookup(vec2 uv, vec3 nGeo, vec3 tangent, vec3 bitangent, float tLen2, float bLen2, vec3 toEye) {
  #|  float facing = max(dot(toEye, nGeo), 0.05);
  #|  float height = textureLod(uHeightMap, uv, 0.0).r * uHeightScale;
  #|  vec3 slide = (toEye - nGeo * facing) * (height / facing);
  #|  vec2 shifted = uv - vec2(dot(slide, tangent) / tLen2, dot(slide, bitangent) / bLen2);
  #|  if (uParallaxOcclusion < 0.5) return vec3(shifted, height);
  #|  if (height <= 0.0) return vec3(uv, 0.0);
  #|  vec3 eye = normalize(toEye);
  #|  float slope = max(dot(eye, nGeo), 0.05);
  #|  vec2 eyeUv = vec2(dot(eye, tangent) / tLen2, dot(eye, bitangent) / bLen2);
  #|  vec2 texelStep = 1.0 / max(vec2(textureSize(uHeightMap, 0)), vec2(1.0));
  #|  float travel = max(abs(eyeUv.x) / texelStep.x, abs(eyeUv.y) / texelStep.y) * uHeightScale / slope;
  #|  int samples = int(clamp(ceil(travel), 8.0, 32.0));
  #|  float stride = uHeightScale / float(samples);
  #|  float before = 0.0;
  #|  float gapBefore = -height;
  #|  float after = stride;
  #|  float gapAfter = 0.0;
  #|  bool crossed = false;
  #|  for (int k = 1; k <= 32; k++) {
  #|    if (k > samples) break;
  #|    after = stride * float(k);
  #|    gapAfter = after - textureLod(uHeightMap, uv - eyeUv * (after / slope), 0.0).r * uHeightScale;
  #|    if (gapAfter >= 0.0) { crossed = true; break; }
  #|    before = after;
  #|    gapBefore = gapAfter;
  #|  }
  #|  if (!crossed) return vec3(uv - eyeUv * (uHeightScale / slope), uHeightScale);
  #|  vec2 uvBefore = uv - eyeUv * (before / slope);
  #|  vec2 uvAfter = uv - eyeUv * (after / slope);
  #|  // a secant step first (the root of a linear field in one go), then three of bisection: where the
  #|  // ray grazes the field the secant alone stands still on one end of the bracket
  #|  for (int r = 0; r < 4; r++) {
  #|    float share = r == 0 ? gapBefore / (gapBefore - gapAfter) : 0.5;
  #|    float middle = mix(before, after, share);
  #|    vec2 uvMiddle = mix(uvBefore, uvAfter, share);
  #|    float gapMiddle = middle - textureLod(uHeightMap, uvMiddle, 0.0).r * uHeightScale;
  #|    if (gapMiddle < 0.0) { before = middle; gapBefore = gapMiddle; uvBefore = uvMiddle; } else { after = middle; gapAfter = gapMiddle; uvAfter = uvMiddle; }
  #|  }
  #|  // the point above the field is the hit, so no hit starts under the surface it is lit from
  #|  return vec3(uvBefore, before);
  #|}
  #|// whether the key light reaches a point of the height field: eight samples from
  #|// there up to the macro surface's plane, and the deepest that lies under the
  #|// field's own surface, against one sample's rise
  #|float heightShadow(vec2 uv, float depth, vec3 nGeo, vec3 tangent, vec3 bitangent, float tLen2, float bLen2, vec3 lightPosition, vec3 worldPosition) {
  #|  vec3 light = normalize(lightPosition - worldPosition);
  #|  float lift = dot(light, nGeo);
  #|  if (lift <= 0.0) return 1.0;
  #|  vec2 lightUv = vec2(dot(light, tangent) / tLen2, dot(light, bitangent) / bLen2);
  #|  float rise = depth / (8.0 * lift);
  #|  float deepest = 0.0;
  #|  for (int j = 1; j <= 8; j++) {
  #|    float along = rise * float(j);
  #|    float gap = (depth - along * lift) - textureLod(uHeightMap, uv + lightUv * along, 0.0).r * uHeightScale;
  #|    deepest = max(deepest, gap);
  #|  }
  #|  return 1.0 - clamp(deepest / max(depth / 8.0, 1e-6), 0.0, 1.0);
  #|}

///|
// the far surface of the transmissive volumes at a pixel, and the march through a closed
// volume: the view ray bends into the front surface, meets the far surface and bends out
// again. Only the program that carries refraction compiles it, so the main shader of every
// other frame holds none of the search: the functions are a sixth of that shader, and on
// the machine's real GPU a module that carried them ran every draw a few per cent slower
const REFRACTION_SOURCE : String =
  #|uniform sampler2D uBackDepth;
  #|// the far surface of the transmissive volumes at a pixel: zero where there is none
  #|float farDepth(vec2 uv) {
  #|  return transmission_depth(textureLod(uBackDepth, uv, 0.0).r);
  #|}
  #|// from the camera through a pixel, as far as one unit of view depth along its forward axis
  #|vec3 viewRay(vec2 uv) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec2 ndc = uv * 2.0 - 1.0;
  #|  return forward + right * (ndc.x * uViewport.x / uViewport.y / uFocal) + up * (ndc.y / uFocal);
  #|}
  #|// the pixel a ray is seen at where it meets the scene behind it: it marches against
  #|// the scene's depth until it passes behind it; one that leaves the frame or outruns
  #|// the scene is read where it leaves
  #|vec2 sceneHit(vec3 origin, vec3 dir) {
  #|  vec2 last = ssrProject(origin).xy * 0.5 + 0.5;
  #|  float behind = 0.0;
  #|  float ahead = 0.0;
  #|  float stride = 0.05;
  #|  bool found = false;
  #|  for (int k = 0; k < 16; k++) {
  #|    ahead = behind + stride;
  #|    vec3 probe = origin + dir * ahead;
  #|    vec2 uv = ssrProject(probe).xy * 0.5 + 0.5;
  #|    if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) break;
  #|    last = uv;
  #|    if (ssrDepth(probe) >= transmission_depth(textureLod(uSceneDepth, uv, 0.0).r)) { found = true; break; }
  #|    behind = ahead;
  #|    stride *= 1.4;
  #|  }
  #|  if (found) {
  #|    for (int r = 0; r < 4; r++) {
  #|      float middle = (behind + ahead) * 0.5;
  #|      vec3 probe = origin + dir * middle;
  #|      vec2 uv = ssrProject(probe).xy * 0.5 + 0.5;
  #|      if (ssrDepth(probe) >= transmission_depth(textureLod(uSceneDepth, uv, 0.0).r)) { ahead = middle; last = uv; } else { behind = middle; }
  #|    }
  #|  }
  #|  return last;
  #|}
  #|// through a closed transmissive volume: the view ray bends into the surface, meets
  #|// the far surface and bends out again. x and y are where the leaving ray looks on
  #|// screen, z the path's length inside, w whether the volume closed around the ray;
  #|// where it did not (an open sheet, or the ray leaves the silhouette) it is one
  #|// interface: a look along the bent ray, and the scene's own depth says how thick
  #|vec4 refractThrough(vec3 world, vec3 n, vec3 v) {
  #|  vec3 inside = refract(-v, n, 1.0 / 1.5);
  #|  float behind = 0.0;
  #|  float ahead = 0.0;
  #|  float stride = 0.04;
  #|  bool found = false;
  #|  for (int k = 0; k < 16; k++) {
  #|    ahead = behind + stride;
  #|    vec3 probe = world + inside * ahead;
  #|    vec2 uv = ssrProject(probe).xy * 0.5 + 0.5;
  #|    float far = farDepth(uv);
  #|    if (far <= 0.0 || uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) break;
  #|    if (ssrDepth(probe) >= far) { found = true; break; }
  #|    behind = ahead;
  #|    stride *= 1.4;
  #|  }
  #|  if (found) {
  #|    for (int r = 0; r < 5; r++) {
  #|      float middle = (behind + ahead) * 0.5;
  #|      vec3 probe = world + inside * middle;
  #|      if (ssrDepth(probe) >= farDepth(ssrProject(probe).xy * 0.5 + 0.5)) ahead = middle;
  #|      else behind = middle;
  #|    }
  #|    // nearer than this, the far surface is the one the ray started on: an open sheet
  #|    found = ahead > 0.02;
  #|  }
  #|  if (found) {
  #|    vec3 exitPoint = world + inside * ahead;
  #|    vec2 uvExit = ssrProject(exitPoint).xy * 0.5 + 0.5;
  #|    // the far surface's own normal from its two neighbours, the entry normal's mirror where a neighbour lies outside
  #|    vec2 texel = 1.0 / uViewport;
  #|    float depthX = farDepth(uvExit + vec2(texel.x, 0.0));
  #|    float depthY = farDepth(uvExit + vec2(0.0, texel.y));
  #|    vec3 outward = -n;
  #|    if (depthX > 0.0 && depthY > 0.0) {
  #|      vec3 around = uCameraPosition + viewRay(uvExit) * farDepth(uvExit);
  #|      vec3 sideX = uCameraPosition + viewRay(uvExit + vec2(texel.x, 0.0)) * depthX;
  #|      vec3 sideY = uCameraPosition + viewRay(uvExit + vec2(0.0, texel.y)) * depthY;
  #|      vec3 across = normalize(cross(sideX - around, sideY - around));
  #|      outward = dot(across, inside) >= 0.0 ? across : -across;
  #|    }
  #|    vec3 outDir = refract(inside, -outward, 1.5);
  #|    if (dot(outDir, outDir) < 0.5) outDir = inside;
  #|    return vec4(sceneHit(exitPoint, outDir), ahead, 1.0);
  #|  }
  #|  return vec4(sceneHit(world, inside), 0.0, 0.0);
  #|}

///|
const FRAGMENT_SOURCE : String =
  #|in vec3 vWorldPosition;
  #|in vec3 vNormal;
  #|uniform mat4 uLightVP;
  #|in vec2 vUv;
  #|uniform sampler2D uTexture;
  #|uniform sampler2D uNormalTexture;
  #|uniform sampler2D uRoughnessTexture;
  #|uniform sampler2D uEmissiveTexture;
  #|uniform sampler2D uMetallicTexture;
  #|uniform sampler2D uAoMap;
  #|uniform float uAoMapFlag;
  #|uniform vec4 uHaze;
  #|uniform float uScatter;
  #|uniform vec2 uShell;
  #|uniform float uMetallicFlag;
  #|uniform float uOpacity;
  #|uniform float uTransmission;
  #|uniform float uSky;
  #|uniform float uShadowSoftness;
  #|uniform int uFillCount;
  #|uniform vec3 uFillPosition[3];
  #|uniform vec3 uFillColor[3];
  #|uniform float uFillIntensity[3];
  #|uniform float uSsr;
  #|uniform vec3 uCameraTarget;
  #|uniform float uFocal;
  #|uniform float uAbsorption;
  #|uniform sampler2D uSceneColor;
  #|uniform sampler2D uSceneDepth;
  #|uniform vec4 uTextureFlags;
  #|in vec4 vShadowCoord;
  #|in vec4 vColour;
  #|uniform sampler2D uShadowMap;
  #|uniform sampler2D uFieldShadow;
  #|uniform float uFieldShadowOn;
  #|uniform vec3 uBaseColor;
  #|uniform vec4 uMaterial;
  #|uniform vec4 uPattern;
  #|uniform vec3 uLightPosition;
  #|uniform vec3 uLightColor;
  #|uniform vec3 uAmbientColor;
  #|uniform float uAmbientIntensity;
  #|uniform vec3 uCameraPosition;
  #|uniform float uExposure;
  #|uniform vec2 uViewport;
  #|uniform float uLinear;
  #|uniform sampler2D uSkyTable;
  #|uniform sampler2D uSceneTable;
  #|uniform float uSkyModel;
  #|uniform float uSkyScale;
  #|uniform highp sampler2DArray uLampShadow;
  #|uniform mat4 uLampVP[3];
  #|uniform float uLampShadows;
  #|uniform sampler2D uAoTexture;
  #|uniform float uAoStrength;
  #|uniform float uSpecular;
  #|uniform int uOpacityMode;
  #|out vec4 outColor;
  #|const float PI = 3.14159265359;
  #|float transmission_depth(float d) {
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * 0.05 * 200.0) / ((200.0 + 0.05) - z * (200.0 - 0.05));
  #|}
  #|float ssrDepth(vec3 world) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  return dot(world - uCameraPosition, forward);
  #|}
  #|vec3 ssrProject(vec3 world) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec3 relative = world - uCameraPosition;
  #|  float cameraZ = max(dot(relative, forward), 0.0001);
  #|  return vec3(dot(relative, right) * uFocal * uViewport.y / uViewport.x, dot(relative, up) * uFocal, cameraZ) / cameraZ;
  #|}
  #|float ssrGap(vec3 world) {
  #|  return ssrDepth(world) - transmission_depth(texture(uSceneDepth, ssrProject(world).xy * 0.5 + 0.5).r);
  #|}
  #|vec4 ssrTrace(vec3 world, vec3 n, vec3 r, int steps, float start, int bisection) {
  #|  float stride = start;
  #|  vec3 p = world + n * 0.02 + r * stride;
  #|  for (int i = 0; i < steps; i++) {
  #|    float depth = ssrDepth(p);
  #|    vec2 uv = ssrProject(p).xy * 0.5 + 0.5;
  #|    if (depth <= 0.06 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
  #|      return vec4(0.0);
  #|    }
  #|    float gap = depth - transmission_depth(texture(uSceneDepth, uv).r);
  #|    if (gap > 0.02 && gap < 0.8) {
  #|      vec3 low = p - r * stride;
  #|      vec3 high = p;
  #|      for (int j = 0; j < bisection; j++) {
  #|        vec3 middle = (low + high) * 0.5;
  #|        if (ssrGap(middle) > 0.02) {
  #|          high = middle;
  #|        } else {
  #|          low = middle;
  #|        }
  #|      }
  #|      return vec4(high, 1.0);
  #|    }
  #|    stride = min(stride * 1.1, 0.3);
  #|    p += r * stride;
  #|  }
  #|  return vec4(0.0);
  #|}
  #|vec3 fresnelSchlick(float cosTheta, vec3 f0) {
  #|  return f0 + (1.0 - f0) * pow(clamp(1.0 - cosTheta, 0.0, 1.0), 5.0);
  #|}
  #|float distributionGGX(vec3 n, vec3 h, float roughness) {
  #|  float a = roughness * roughness;
  #|  float a2 = a * a;
  #|  float nDotH = max(dot(n, h), 0.0);
  #|  float denom = nDotH * nDotH * (a2 - 1.0) + 1.0;
  #|  return a2 / max(PI * denom * denom, 0.0001);
  #|}
  #|float geometrySchlickGGX(float nDotV, float roughness) {
  #|  float r = roughness + 1.0;
  #|  float k = (r * r) / 8.0;
  #|  return nDotV / max(nDotV * (1.0 - k) + k, 0.0001);
  #|}
  #|float geometrySmith(vec3 n, vec3 v, vec3 l, float roughness) {
  #|  return geometrySchlickGGX(max(dot(n, v), 0.0), roughness) * geometrySchlickGGX(max(dot(n, l), 0.0), roughness);
  #|}
  #|vec2 envBRDFApprox(float roughness, float nDotV) {
  #|  const vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
  #|  const vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
  #|  vec4 r = roughness * c0 + c1;
  #|  float a004 = min(r.x * r.x, exp2(-9.28 * nDotV)) * r.x + r.y;
  #|  return vec2(-1.04, 1.04) * a004 + r.zw;
  #|}
  #|float shadowRotation(vec2 p) {
  #|  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
  #|}
  #|float ssrEdge(vec2 uv) {
  #|  return smoothstep(0.0, 0.15, uv.x) * smoothstep(0.0, 0.15, 1.0 - uv.x) * smoothstep(0.0, 0.15, uv.y) * smoothstep(0.0, 0.15, 1.0 - uv.y);
  #|}
  #|vec4 ssrSample(vec4 hit) {
  #|  vec2 uv = ssrProject(hit.xyz).xy * 0.5 + 0.5;
  #|  float weight = ssrEdge(uv);
  #|  return vec4(textureLod(uSceneColor, uv, 0.0).rgb * weight, weight);
  #|}
  #|vec4 ssrCone(vec3 world, vec3 n, vec3 v, float roughness) {
  #|  vec3 r = reflect(-v, n);
  #|  vec4 centre = ssrTrace(world, n, r, 56, 0.08, 5);
  #|  vec4 sum = vec4(0.0);
  #|  float reach = 1.0;
  #|  if (centre.w > 0.5) {
  #|    sum = ssrSample(centre);
  #|    reach = length(centre.xyz - world) / max(length(centre.xyz - uCameraPosition), 0.0001);
  #|  }
  #|  float spread = roughness * roughness;
  #|  float taps = 1.0 + floor(clamp(spread * uFocal * uViewport.y * 0.5 * reach / 16.0, 0.0, 7.0));
  #|  vec3 reference = abs(r.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
  #|  vec3 tangent = normalize(cross(reference, r));
  #|  vec3 bitangent = cross(r, tangent);
  #|  float rotation = shadowRotation(gl_FragCoord.xy) * 6.2831853;
  #|  for (int i = 1; i < 8; i++) {
  #|    if (float(i) >= taps) {
  #|      break;
  #|    }
  #|    float radius = spread * sqrt((float(i) + 0.5) / taps);
  #|    float angle = float(i) * 2.3999632 + rotation;
  #|    vec3 direction = normalize(r + (tangent * cos(angle) + bitangent * sin(angle)) * radius);
  #|    vec4 tap = ssrTrace(world, n, direction, 28, 0.16, 3);
  #|    if (tap.w > 0.5) {
  #|      sum += ssrSample(tap);
  #|    }
  #|  }
  #|  return vec4(sum.rgb / max(sum.a, 0.0001), sum.a / taps);
  #|}
  #|const vec4 shadowDisk[16] = vec4[16](
  #|  vec4(0.064059438f, 0.164761611f, 0.176776695f, 0.031250000f),
  #|  vec4(-0.274582547f, -0.135478504f, 0.306186218f, 0.093750000f),
  #|  vec4(0.379530468f, -0.110483591f, 0.395284708f, 0.156250000f),
  #|  vec4(-0.242823545f, 0.399733319f, 0.467707173f, 0.218750000f),
  #|  vec4(-0.103145143f, -0.520202921f, 0.530330086f, 0.281250000f),
  #|  vec4(0.472561602f, 0.347038229f, 0.586301970f, 0.343750000f),
  #|  vec4(-0.633649943f, 0.068831318f, 0.637377439f, 0.406250000f),
  #|  vec4(0.451946018f, -0.514290576f, 0.684653197f, 0.468750000f),
  #|  vec4(0.015061041f, 0.728713363f, 0.728868987f, 0.531250000f),
  #|  vec4(-0.532129760f, -0.557304152f, 0.770551750f, 0.593750000f),
  #|  vec4(0.808281930f, 0.054132445f, 0.810092587f, 0.656250000f),
  #|  vec4(-0.662005194f, 0.529621679f, 0.847791248f, 0.718750000f),
  #|  vec4(0.135938573f, -0.873367451f, 0.883883476f, 0.781250000f),
  #|  vec4(0.508926118f, 0.764685691f, 0.918558654f, 0.843750000f),
  #|  vec4(-0.924243824f, -0.228086287f, 0.951971638f, 0.906250000f),
  #|  vec4(0.863911398f, -0.471600568f, 0.984250984f, 0.968750000f)
  #|);
  #|// the shadow box's own measures, read off its matrix: its first row is the
  #|// light's right axis times 2 / the box's width, its third the light's axis
  #|// times -2 / the box's depth. One lateral texel in world units and the
  #|// depth range: the box is fitted to what the frame shows, so the soft path
  #|// is written in these two
  #|vec2 shadowMeasures() {
  #|  return vec2(
  #|    2.0 / (length(vec3(uLightVP[0][0], uLightVP[1][0], uLightVP[2][0])) * 1024.0),
  #|    2.0 / length(vec3(uLightVP[0][2], uLightVP[1][2], uLightVP[2][2]))
  #|  );
  #|}
  #|float softShadow(vec3 projected, float bias, vec2 grad, float facing) {
  #|  vec2 box = shadowMeasures();
  #|  float softness = uShadowSoftness * 0.3;
  #|  float slopeBias = sqrt(max(1.0 - facing * facing, 0.0)) / facing * box.x * 1.2 / box.y;
  #|  float angle = shadowRotation(gl_FragCoord.xy) * 6.2831853;
  #|  // the penumbra and the search are a reach in world units, counted in texels
  #|  float reach = softness * 2.5;
  #|  float searchRadius = reach / box.x;
  #|  float cosS = cos(angle) * searchRadius;
  #|  float sinS = sin(angle) * searchRadius;
  #|  float curvedK = 2.0 * box.x * box.x / (box.y * facing);
  #|  float linearK = reach * 0.3522 / box.y;
  #|  float squareK = searchRadius * searchRadius * curvedK;
  #|  float slopeK = searchRadius * slopeBias;
  #|  // the bias the kernel adds for its width is capped at 0.8 world units
  #|  float cap = 0.798 / box.y;
  #|  vec2 texel = projected.xy * 1024.0;
  #|  float blockerSum = 0.0;
  #|  float blockerCount = 0.0;
  #|  for (int i = 0; i < 16; i++) {
  #|    vec4 tap = shadowDisk[i];
  #|    vec2 offset = vec2(tap.x * cosS - tap.y * sinS, tap.x * sinS + tap.y * cosS);
  #|    vec2 index = floor(clamp(texel + offset, vec2(0.0), vec2(1023.9999)));
  #|    float depth = texelFetch(uShadowMap, ivec2(index), 0).r;
  #|    vec2 uv = (index + 0.5) * 0.0009765625;
  #|    float curved = tap.z * linearK + tap.w * squareK;
  #|    if (depth < projected.z + dot(uv - projected.xy, grad) - bias - min(min(curved, cap), tap.z * slopeK)) {
  #|      blockerSum += depth;
  #|      blockerCount += 1.0;
  #|    }
  #|  }
  #|  if (blockerCount < 0.5) {
  #|    return 1.0;
  #|  }
  #|  float blocker = blockerSum / blockerCount;
  #|  // the penumbra is as wide, in world units, as softness times the caster's distance along the light
  #|  float radius = clamp((projected.z - blocker) * box.y * softness / box.x, 1.0, searchRadius);
  #|  float filterBias = bias + min(min(radius * box.x * 0.3522 / box.y + radius * radius * curvedK, cap), radius * slopeBias);
  #|  float cosF = cos(angle) * radius;
  #|  float sinF = sin(angle) * radius;
  #|  float visibility = 0.0;
  #|  for (int i = 0; i < 16; i++) {
  #|    vec4 tap = shadowDisk[i];
  #|    vec2 offset = vec2(tap.x * cosF - tap.y * sinF, tap.x * sinF + tap.y * cosF);
  #|    vec2 index = floor(clamp(texel + offset, vec2(0.0), vec2(1023.9999)));
  #|    float depth = texelFetch(uShadowMap, ivec2(index), 0).r;
  #|    vec2 uv = (index + 0.5) * 0.0009765625;
  #|    visibility += projected.z + dot(uv - projected.xy, grad) - filterBias <= depth ? 1.0 : 0.0;
  #|  }
  #|  return visibility / 16.0;
  #|}
  #|float shadowInBox(vec3 projected, vec3 normal, vec3 lightDirection);
  #|float shadowFactor(vec3 normal, vec3 lightDirection) {
  #|  vec3 projected = vShadowCoord.xyz / vShadowCoord.w * 0.5 + 0.5;
  #|  if (projected.z > 1.0 || projected.x < 0.0 || projected.x > 1.0 || projected.y < 0.0 || projected.y > 1.0) {
  #|    return 1.0;
  #|  }
  #|  float visibility = shadowInBox(projected, normal, lightDirection);
  #|  // what the fields that cast keep of the key light on their way to this
  #|  // point, read where the map above was read
  #|  if (uFieldShadowOn > 0.5) {
  #|    visibility *= textureLod(uFieldShadow, projected.xy, 0.0).r;
  #|  }
  #|  return visibility;
  #|}
  #|float shadowInBox(vec3 projected, vec3 normal, vec3 lightDirection) {
  #|  // the bias is five texels on a grazing face and under two on a frontal one:
  #|  // 0.12 and 0.04 world units at the widest box, finer as the box tightens
  #|  vec2 box = shadowMeasures();
  #|  float bias = box.x * max(5.1072 * (1.0 - dot(normal, lightDirection)), 1.7013) / box.y;
  #|  if (uShadowSoftness > 0.0001) {
  #|    vec3 geometric = normalize(vNormal);
  #|    // the light's own axes: the matrix's first two rows, each the axis times 2 / the box's width
  #|    vec3 rowRight = vec3(uLightVP[0][0], uLightVP[1][0], uLightVP[2][0]);
  #|    vec3 rowUp = vec3(uLightVP[0][1], uLightVP[1][1], uLightVP[2][1]);
  #|    vec3 lightRight = rowRight / max(length(rowRight), 0.000001);
  #|    vec3 lightUp = rowUp / max(length(rowUp), 0.000001);
  #|    float facing = max(dot(geometric, lightDirection), 0.05);
  #|    // the receiver's slope across the map: a texel step is box.x of the world, and the plane lies a sixth of the way it truly does (all of it turned into acne)
  #|    vec2 grad = (box.x * 1024.0 / (6.0 * box.y)) * vec2(dot(lightRight, geometric), dot(lightUp, geometric)) / facing;
  #|    return softShadow(projected, bias, grad, facing);
  #|  }
  #|  float visibility = 0.0;
  #|  vec2 texel = vec2(1.0 / 1024.0);
  #|  for (int x = -1; x <= 1; x += 1) {
  #|    for (int y = -1; y <= 1; y += 1) {
  #|      float depth = texture(uShadowMap, projected.xy + vec2(float(x), float(y)) * texel).r;
  #|      visibility += projected.z - bias <= depth ? 1.0 : 0.0;
  #|    }
  #|  }
  #|  return visibility / 9.0;
  #|}
  #|vec3 acesFilm(vec3 x) {
  #|  float a = 2.51;
  #|  float b = 0.03;
  #|  float c = 2.43;
  #|  float d = 0.59;
  #|  float e = 0.14;
  #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + 0.0001), 0.0, 1.0);
  #|}
  #|vec3 toSrgb(vec3 value) {
  #|  vec3 low = value * 12.92;
  #|  vec3 high = 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
  #|  return mix(high, low, lessThanEqual(value, vec3(0.0031308)));
  #|}
  #|float patternFactor(vec3 position, vec3 normal, vec4 pattern) {
  #|  if (pattern.x < 0.5) return 1.0;
  #|  if (pattern.x > 2.5) return 1.0;
  #|  vec3 p = position * pattern.y;
  #|  vec3 n = abs(normal);
  #|  vec2 uv = n.y >= n.x && n.y >= n.z ? p.xz : (n.x >= n.z ? p.yz : p.xy);
  #|  if (pattern.x < 1.5) {
  #|    vec2 cell = floor(uv);
  #|    float parity = mod(cell.x + cell.y, 2.0);
  #|    return parity < 1.0 ? 0.58 : 1.0;
  #|  }
  #|  vec2 f = fract(uv);
  #|  float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
  #|  return mix(0.32, 1.0, smoothstep(0.0, 0.09, edge));
  #|}
  #|vec3 perturbNormal(vec3 normal, vec3 worldPosition, vec2 uv) {
  #|  vec3 dp1 = dFdx(worldPosition);
  #|  vec3 dp2 = dFdy(worldPosition);
  #|  vec2 duv1 = dFdx(uv);
  #|  vec2 duv2 = dFdy(uv);
  #|  float determinant = duv1.x * duv2.y - duv2.x * duv1.y;
  #|  if (abs(determinant) < 0.0000001) return normal;
  #|  vec3 tangent = normalize(dp1 * duv2.y - dp2 * duv1.y);
  #|  vec3 bitangent = normalize(-dp1 * duv2.x + dp2 * duv1.x);
  #|  vec3 mapped = texture(uNormalTexture, uv).xyz * 2.0 - 1.0;
  #|  return normalize(mat3(tangent, bitangent, normal) * mapped);
  #|}
  #|

///|
const FRAGMENT_TAIL : String =
  #|void main() {
  #|  vec2 uv = vUv;
  #|  vec3 n = normalize(mix(vNormal, perturbNormal(normalize(vNormal), vWorldPosition, uv), uTextureFlags.y));
  #|  float heightVisibility = 1.0;
  #|  if (uHeightScale > 0.0) {
  #|    vec3 nGeo = normalize(vNormal);
  #|    vec3 dp1 = dFdx(vWorldPosition);
  #|    vec3 dp2 = dFdy(vWorldPosition);
  #|    vec2 duv1 = dFdx(vUv);
  #|    vec2 duv2 = dFdy(vUv);
  #|    float jacobian = duv1.x * duv2.y - duv1.y * duv2.x;
  #|    if (abs(jacobian) > 1e-8) {
  #|      vec3 tangent = (dp1 * duv2.y - dp2 * duv1.y) / jacobian;
  #|      vec3 bitangent = (dp2 * duv1.x - dp1 * duv2.x) / jacobian;
  #|      vec3 toEye = uCameraPosition - vWorldPosition;
  #|      float tLen2 = max(dot(tangent, tangent), 1e-8);
  #|      float bLen2 = max(dot(bitangent, bitangent), 1e-8);
  #|      vec3 looked = heightLookup(vUv, nGeo, tangent, bitangent, tLen2, bLen2, toEye);
  #|      uv = looked.xy;
  #|      if (uParallaxOcclusion > 0.5) {
  #|        heightVisibility = heightShadow(uv, looked.z, nGeo, tangent, bitangent, tLen2, bLen2, uLightPosition, vWorldPosition);
  #|      }
  #|      vec2 texelStep = 1.0 / max(vec2(textureSize(uHeightMap, 0)), vec2(1.0));
  #|      float hL = textureLod(uHeightMap, uv - vec2(texelStep.x, 0.0), 0.0).r;
  #|      float hR = textureLod(uHeightMap, uv + vec2(texelStep.x, 0.0), 0.0).r;
  #|      float hD = textureLod(uHeightMap, uv - vec2(0.0, texelStep.y), 0.0).r;
  #|      float hU = textureLod(uHeightMap, uv + vec2(0.0, texelStep.y), 0.0).r;
  #|      float dhdu = (hR - hL) / (2.0 * texelStep.x);
  #|      float dhdv = (hU - hD) / (2.0 * texelStep.y);
  #|      vec3 bumped = normalize(nGeo - (tangent / tLen2) * (dhdu * uHeightScale) - (bitangent / bLen2) * (dhdv * uHeightScale));
  #|      n = normalize(mix(bumped, perturbNormal(bumped, vWorldPosition, uv), uTextureFlags.y));
  #|    }
  #|  }
  #|  vec3 v = normalize(uCameraPosition - vWorldPosition);
  #|  vec3 patternBase = uBaseColor * patternFactor(vWorldPosition, n, uPattern);
  #|  vec4 texel = texture(uTexture, uv);
  #|  if (uOpacityMode == 2 && uOpacity * texel.a < 0.5) discard;
  #|  vec3 base = patternBase * mix(vec3(1.0), pow(max(texel.rgb, vec3(0.0)), vec3(2.2)), uTextureFlags.x) * mix(vec3(1.0), vColour.rgb, uPattern.w);
  #|  float metallic = clamp(uMaterial.x * mix(1.0, texture(uMetallicTexture, uv).b, uMetallicFlag), 0.0, 1.0);
  #|  float roughness = clamp(uMaterial.y * mix(1.0, texture(uRoughnessTexture, uv).g, uTextureFlags.z), 0.04, 1.0);
  #|  float emissive = uMaterial.z;
  #|  float clearcoat = uMaterial.w;
  #|  float foam = 0.0;
  #|  if (uPattern.x > 2.5) {
  #|    foam = smoothstep(0.12, 0.4, 1.0 - normalize(vNormal).y);
  #|    base = mix(base, vec3(1.0), foam * 0.85);
  #|  }
  #|  vec3 f0 = mix(vec3(0.04 * uSpecular), base, metallic);
  #|  vec3 l = normalize(uLightPosition - vWorldPosition);
  #|  vec3 hv = v + l;
  #|  vec3 h = dot(hv, hv) < 1e-8 ? n : normalize(hv);
  #|  float nDotL = max(dot(n, l), 0.0);
  #|  float nDotV = max(dot(n, v), 0.0);
  #|  float distanceToLight = length(uLightPosition - vWorldPosition);
  #|  float attenuation = 1.0 / max(1.0 + 0.12 * distanceToLight * distanceToLight, 0.001);
  #|  vec3 radiance = uLightColor * 180.0 * attenuation;
  #|  float d = distributionGGX(n, h, roughness);
  #|  float g = geometrySmith(n, v, l, roughness);
  #|  vec3 f = fresnelSchlick(max(dot(h, v), 0.0), f0);
  #|  vec3 specular = (d * g * f) / max(4.0 * nDotV * nDotL, 0.001);
  #|  vec3 kd = (vec3(1.0) - f) * (1.0 - metallic);
  #|  vec3 direct = (kd * base / PI + specular) * radiance * nDotL;
  #|  if (uScatter > 0.0001) {
  #|    float wrap = clamp((dot(n, l) + 0.5 * uScatter) / (1.0 + 0.5 * uScatter), 0.0, 1.0);
  #|    float behind = clamp(dot(-l, v), 0.0, 1.0);
  #|    float behind2 = behind * behind;
  #|    direct += kd * base / PI * radiance * uScatter * (wrap - nDotL);
  #|    direct += base * (1.0 - metallic) / PI * radiance * uScatter * behind2 * behind2;
  #|  }
  #|  float clearcoatRoughness = clamp(roughness * 0.35 + 0.04, 0.04, 1.0);
  #|  float clearcoatD = distributionGGX(n, h, clearcoatRoughness);
  #|  float clearcoatG = geometrySmith(n, v, l, clearcoatRoughness);
  #|  vec3 clearcoatF = fresnelSchlick(max(dot(h, v), 0.0), vec3(0.04));
  #|  vec3 clearcoatSpecular = (clearcoatD * clearcoatG * clearcoatF) / max(4.0 * nDotV * nDotL, 0.001);
  #|  direct += clearcoatSpecular * radiance * nDotL * clearcoat;
  #|  // a surface the light does not reach has no direct light left to shade, and
  #|  // so no shadow to look up; the scatter terms are shaded with it and keep it
  #|  if (nDotL > 0.0 || uScatter > 0.0001) {
  #|    direct *= mix(0.25, 1.0, shadowFactor(n, l));
  #|    direct *= heightVisibility;
  #|  }
  #|  for (int i = 0; i < 3; i++) {
  #|    if (i >= uFillCount) break;
  #|    vec3 fl = normalize(uFillPosition[i] - vWorldPosition);
  #|    float fillDistance = length(uFillPosition[i] - vWorldPosition);
  #|    float fillAttenuation = 1.0 / max(1.0 + 0.12 * fillDistance * fillDistance, 0.001);
  #|    vec3 fillRadiance = uFillColor[i] * 30.0 * fillAttenuation * uFillIntensity[i];
  #|    float fillNDotL = max(dot(n, fl), 0.0);
  #|    // the same for a lamp: no light on the surface, no shadow to look up
  #|    if (fillNDotL > 0.0 && uLampShadows > 0.0001) {
  #|      float drop = uFillPosition[i].y - vWorldPosition.y;
  #|      vec4 lampClip = uLampVP[i] * vec4(vWorldPosition + n * drop * 0.0219, 1.0);
  #|      vec3 lampProjected = lampClip.xyz / lampClip.w * 0.5 + 0.5;
  #|      if (lampProjected.z < 1.0 && lampProjected.x > 0.0 && lampProjected.x < 1.0 && lampProjected.y > 0.0 && lampProjected.y < 1.0) {
  #|        float lampVisibility = 0.0;
  #|        for (int sx = -1; sx <= 1; sx++) {
  #|          for (int sy = -1; sy <= 1; sy++) {
  #|            float lampDepth = textureLod(uLampShadow, vec3(lampProjected.xy + vec2(float(sx), float(sy)) / 512.0, float(i)), 0.0).r;
  #|            lampVisibility += lampProjected.z - 0.0004 <= lampDepth ? 1.0 : 0.0;
  #|          }
  #|        }
  #|        fillRadiance *= mix(1.0, lampVisibility / 9.0, uLampShadows);
  #|      }
  #|    }
  #|    vec3 fhv = v + fl;
  #|    vec3 fh = dot(fhv, fhv) < 1e-8 ? n : normalize(fhv);
  #|    float fillD = distributionGGX(n, fh, roughness);
  #|    float fillG = geometrySmith(n, v, fl, roughness);
  #|    vec3 fillF = fresnelSchlick(max(dot(fh, v), 0.0), f0);
  #|    vec3 fillSpecular = (fillD * fillG * fillF) / max(4.0 * nDotV * fillNDotL, 0.001);
  #|    vec3 fillKd = (vec3(1.0) - fillF) * (1.0 - metallic);
  #|    float fillCoatD = distributionGGX(n, fh, clearcoatRoughness);
  #|    float fillCoatG = geometrySmith(n, v, fl, clearcoatRoughness);
  #|    vec3 fillCoatF = fresnelSchlick(max(dot(fh, v), 0.0), vec3(0.04));
  #|    vec3 fillCoat = (fillCoatD * fillCoatG * fillCoatF) / max(4.0 * nDotV * fillNDotL, 0.001);
  #|    direct += (fillKd * base / PI + fillSpecular + fillCoat * clearcoat) * fillRadiance * fillNDotL;
  #|  }
  #|  vec3 r = reflect(-v, n);
  #|  vec3 sky = mix(uAmbientColor * 0.6, uAmbientColor * 1.4, smoothstep(-0.15, 0.65, r.y));
  #|  vec3 ground = uAmbientColor * 0.32;
  #|  vec3 environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * uAmbientIntensity;
  #|  if (uSky > 0.0001) {
  #|    vec3 zenith = uAmbientColor * vec3(0.55, 0.72, 1.0);
  #|    vec3 horizon = uAmbientColor * 1.25;
  #|    vec3 bounce = uAmbientColor * vec3(0.5, 0.4, 0.32);
  #|    vec3 dome = mix(horizon, zenith, pow(smoothstep(0.0, 1.0, r.y), 0.55));
  #|    vec3 physical = mix(bounce, dome, smoothstep(-0.06, 0.05, r.y));
  #|    float sunglow = pow(max(dot(r, l), 0.0), 160.0);
  #|    environment = mix(environment, (physical + uLightColor * sunglow * 2.5) * uAmbientIntensity, uSky);
  #|  }
  #|  vec2 envAB = envBRDFApprox(roughness, nDotV);
  #|  vec3 fenv = clamp(f0 * envAB.x + envAB.y, 0.0, 1.0);
  #|  vec3 diffuseLight = environment;
  #|  vec3 specularLight = environment;
  #|  if (uSkyModel > 0.5) {
  #|    vec2 level = n.xz;
  #|    vec2 toward = normalize((uLightPosition - uCameraPosition).xz + vec2(1e-5, 0.0));
  #|    float phi = length(level) > 1e-4 ? atan(level.y * toward.x - level.x * toward.y, level.x * toward.x + level.y * toward.y) : 0.0;
  #|    vec2 tableUv = vec2((16.0 * (phi + PI) / (2.0 * PI) + 0.5) / 17.0, n.y * 0.5 + 0.5);
  #|    diffuseLight = texture(uSkyTable, tableUv).rgb * uSkyScale;
  #|  }
  #|#ifdef SCENE_INDIRECT
  #|  // the scene's own light by normal, from the table the probe was integrated into,
  #|  // indexed by world azimuth and height: it takes the sky term's place by the share
  #|  // of the directions round this normal that found geometry
  #|  vec2 indirectLevel = n.xz;
  #|  float indirectPhi = length(indirectLevel) > 1e-4 ? atan(indirectLevel.y, indirectLevel.x) : 0.0;
  #|  vec4 indirect = texture(uSceneTable, vec2((16.0 * (indirectPhi + PI) / (2.0 * PI) + 0.5) / 17.0, n.y * 0.5 + 0.5));
  #|  diffuseLight = mix(diffuseLight, indirect.rgb, indirect.a);
  #|#endif
  #|  if (uSsr > 0.0001 && roughness < 0.7) {
  #|    vec4 cone = ssrCone(vWorldPosition, normalize(vNormal), v, roughness);
  #|    // the scene the ray read already carries the exposure, and this colour is
  #|    // scaled by it below: the hit goes back to the exposure's own units
  #|    float carried = uLinear > 0.5 ? max(uExposure, 0.0001) : 1.0;
  #|    specularLight = mix(environment, cone.rgb / carried, clamp(uSsr * cone.a, 0.0, 1.0));
  #|  }
  #|  vec3 diffuseAlbedo = base * (1.0 - metallic) * 0.65 * (vec3(1.0) - fenv);
  #|  float screenOcclusion = mix(1.0, texture(uAoTexture, gl_FragCoord.xy / uViewport).r, uAoStrength);
  #|  float occlusion = screenOcclusion;
  #|  if (uAoMapFlag > 0.5) {
  #|    occlusion = min(screenOcclusion, texture(uAoMap, uv).r);
  #|  }
  #|  diffuseAlbedo *= occlusion;
  #|#ifdef SCENE_INDIRECT
  #|  // the diffuse part reads the table, the specular one keeps the analytic sky
  #|  vec3 ambient = diffuseLight * diffuseAlbedo + specularLight * fenv;
  #|#else
  #|  vec3 ambient = uSkyModel > 0.5 || uSsr > 0.0001 ? diffuseLight * diffuseAlbedo + specularLight * fenv : environment * (diffuseAlbedo + fenv);
  #|#endif
  #|  vec2 clearcoatAB = envBRDFApprox(clearcoatRoughness, nDotV);
  #|  ambient += environment * clamp(vec3(0.04) * clearcoatAB.x + clearcoatAB.y, 0.0, 1.0) * clearcoat;
  #|  vec3 emission = mix(base, texture(uEmissiveTexture, uv).rgb, uTextureFlags.w);
  #|  vec3 color = direct + ambient + emission * emissive * 2.0;
  #|  if (uHaze.x > 0.0001) {
  #|    float viewDepth = length(uCameraPosition - vWorldPosition);
  #|    float amount = uHaze.x * (1.0 - exp(-viewDepth / max(uHaze.y, 0.001)));
  #|    vec3 dir = normalize(vWorldPosition - uCameraPosition);
  #|    vec3 sunDir = normalize(uLightPosition - uCameraPosition);
  #|    float sunAlign = max(dot(dir, sunDir), 0.0);
  #|    float lowSun = 1.0 - clamp(sunDir.y, 0.0, 1.0);
  #|    float warmMix = clamp((pow(sunAlign, 3.0) * 0.72 + lowSun * 0.35) * exp(-clamp(dir.y, 0.0, 1.0) * 3.0), 0.0, 1.0);
  #|    vec3 amb = uAmbientColor * uAmbientIntensity;
  #|    vec3 horizon = mix(amb * 1.45 + vec3(0.18, 0.24, 0.34), uLightColor * 1.15, warmMix);
  #|    vec3 zenith = amb * vec3(0.28, 0.50, 1.18);
  #|    vec3 hazeColour = mix(horizon, zenith, pow(clamp(dir.y, 0.0, 1.0), 0.48));
  #|    hazeColour += uLightColor * (0.30 * pow(sunAlign, 12.0) + 1.60 * pow(sunAlign, 96.0));
  #|    color = mix(color, hazeColour, amount);
  #|  } else {
  #|    float fog = smoothstep(24.0, 90.0, length(uCameraPosition - vWorldPosition));
  #|    color = mix(color, uAmbientColor * 0.06, fog);
  #|  }
  #|  vec3 lit = color * uExposure;
  #|  vec3 surface = uLinear > 0.5 ? lit : toSrgb(acesFilm(lit));
  #|  if (uTransmission > 0.0001) {
  #|    vec2 offset = n.xy * uTransmission * 24.0 / uViewport;
  #|    vec2 sceneUv = clamp(gl_FragCoord.xy / uViewport + offset, 0.001, 0.999);
  #|    float fragmentDepth = transmission_depth(gl_FragCoord.z);
  #|    float behindDepth = transmission_depth(texture(uSceneDepth, sceneUv).r);
  #|    float thickness = clamp(behindDepth - fragmentDepth, 0.0, 16.0);
  #|#ifdef REFRACTION
  #|    // a closed volume bends the ray in, through its own thickness, and out again
  #|    vec4 through = refractThrough(vWorldPosition, n, v);
  #|    sceneUv = clamp(through.xy, 0.001, 0.999);
  #|    if (through.w > 0.5) thickness = through.z;
  #|#endif
  #|    vec3 transmittance = exp(-uAbsorption * thickness * (vec3(1.0) - base));
  #|    vec3 tinted = texture(uSceneColor, sceneUv).rgb * mix(vec3(1.0), base, 0.35) * transmittance;
  #|#ifdef REFRACTION
  #|    // what the medium stops and scatters back out, lit as the surface itself is
  #|    tinted += (vec3(1.0) - transmittance) * uScatter * diffuseLight * base;
  #|#endif
  #|    float weight = uTransmission * 0.85;
  #|    if (foam > 0.0) {
  #|      weight *= 1.0 - foam * 0.8;
  #|    }
  #|    if (uSky > 0.0001) {
  #|      float fresnel = 0.02 + 0.98 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
  #|      weight *= 1.0 - fresnel * uSky;
  #|    }
  #|    surface = mix(surface, tinted, weight);
  #|  }
  #|  float outOpacity = uOpacity;
  #|#ifdef SHELL
  #|  if (uShell.x > 0.0001 || uShell.y > 0.0001) {
  #|    // front-facing by outward geometric normal: independent of triangle winding, removes
  #|    // double blending on closed transparent shells and aligns smoothly with mu -> 0 at the limb
  #|    float mu = dot(normalize(vNormal), v);
  #|    if (mu <= 0.0) { discard; }
  #|    float m = clamp(mu, 0.0, 1.0);
  #|    float e = uShell.x;
  #|    float r = uShell.y;
  #|    float peak = 1.0;
  #|    if (e > 0.0001 && r > 0.0001) {
  #|      float muStar = e / (e + r);
  #|      peak = pow(muStar, e) * pow(1.0 - muStar, r);
  #|    }
  #|    float edgeTerm = e > 0.0001 ? (m <= 1e-5 ? 0.0 : pow(max(m, 1e-6), e)) : 1.0;
  #|    float rimTerm = r > 0.0001 ? (1.0 - m <= 1e-5 ? 0.0 : pow(max(1.0 - m, 1e-6), r)) : 1.0;
  #|    outOpacity *= clamp(edgeTerm * rimTerm / max(peak, 1e-6), 0.0, 1.0);
  #|  }
  #|#endif
  #|  if (uOpacityMode == 3) {
  #|    outColor = vec4(surface * outOpacity, 1.0);
  #|  } else {
  #|    outColor = vec4(surface, outOpacity);
  #|  }
  #|}

///|
const VOLUME_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|precision highp sampler3D;
  #|uniform sampler3D uDensity;
  #|uniform sampler3D uColour;
  #|uniform sampler2D uSceneDepth;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|uniform vec3 uCentre;
  #|uniform vec3 uHalfExtent;
  #|uniform float uMaxDensity;
  #|uniform float uExtinction;
  #|uniform float uEmission;
  #|uniform vec3 uAmbientColor;
  #|uniform float uAmbientIntensity;
  #|uniform vec3 uLightColor;
  #|uniform float uExposure;
  #|uniform float uLinear;
  #|uniform vec3 uLightPosition;
  #|uniform float uAnisotropy;
  #|uniform int uLightSteps;
  #|uniform float uEdgeFade;
  #|uniform sampler3D uNoise;
  #|uniform vec4 uNoiseA;
  #|uniform vec4 uNoiseB;
  #|uniform vec4 uNoiseC;
  #|uniform vec4 uNoiseD;
  #|uniform vec2 uHaze;
  #|uniform vec2 uVolumeConfig;
  #|#ifdef VOLUME_NORMALS
  #|uniform vec4 uNormal;
  #|#endif
  #|#ifdef VOLUME_GEOMETRY_SHADOW
  #|uniform mat4 uLightVP;
  #|uniform sampler2D uShadowMap;
  #|uniform vec4 uVolumeShadow;
  #|#endif
  #|#ifdef VOLUME_FIELD_SHADOW
  #|uniform mat4 uInvLightVP;
  #|uniform vec4 uCastShadow;
  #|#endif
  #|out vec4 outColor;
  #|float volumeEdge(vec3 uvw, float fade) {
  #|  if (fade <= 0.0001) return 1.0;
  #|  float m = min(min(min(uvw.x, 1.0 - uvw.x), min(uvw.y, 1.0 - uvw.y)), min(uvw.z, 1.0 - uvw.z));
  #|  return smoothstep(0.0, fade, m);
  #|}
  #|float transmission_depth(float d) {
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * 0.05 * 200.0) / ((200.0 + 0.05) - z * (200.0 - 0.05));
  #|}
  #|vec3 acesFilm(vec3 x) {
  #|  float a = 2.51;
  #|  float b = 0.03;
  #|  float c = 2.43;
  #|  float d = 0.59;
  #|  float e = 0.14;
  #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + 0.0001), 0.0, 1.0);
  #|}
  #|vec3 toSrgb(vec3 value) {
  #|  vec3 low = value * 12.92;
  #|  vec3 high = 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
  #|  return mix(high, low, lessThanEqual(value, vec3(0.0031308)));
  #|}
  #|float noiseDensity(vec3 position, bool lightPass) {
  #|  vec3 q = position * uNoiseA.y + vec3(uNoiseC.x, uNoiseC.y, 0.0);
  #|  if (uNoiseB.y > 0.0) {
  #|    vec3 s = q * 0.5 + vec3(13.1, 7.7, 3.3);
  #|    vec2 w = textureLod(uNoise, s, 0.0).ba * 2.0 - 1.0;
  #|    q += vec3(w.x, w.y, (w.x + w.y) * 0.5) * (uNoiseB.y * 1.5);
  #|  }
  #|  int octaves = int(uNoiseA.x + 0.5);
  #|  if (lightPass) {
  #|    octaves = min(octaves, 2);
  #|  }
  #|  float sum = 0.0;
  #|  float weightSum = 0.0;
  #|  float weight = 1.0;
  #|  float scale = 1.0;
  #|  for (int octave = 0; octave < 6; octave++) {
  #|    if (octave >= octaves) break;
  #|    vec4 c = textureLod(uNoise, q * scale + float(octave) * vec3(0.37, 0.61, 0.23), 0.0);
  #|    vec2 pair = c.rg;
  #|    if (octave % 2 == 1) pair = c.ba;
  #|    float value = pair.x * 2.0 - 1.0;
  #|    sum += ((1.0 - abs(value)) * 0.35 + pair.y * 0.65) * weight;
  #|    weightSum += weight;
  #|    weight *= 0.5;
  #|    if (octave % 2 == 1) scale *= 2.0;
  #|  }
  #|  float shape = sum / weightSum;
  #|  float h = clamp((position.y - (uCentre.y - uHalfExtent.y)) / (2.0 * uHalfExtent.y), 0.0, 1.0);
  #|  float rise = max(0.0, h - 0.3) * 1.2;
  #|  float d = clamp((shape - (1.0 - uNoiseA.z) - rise) / 0.2, 0.0, 1.0);
  #|  d *= smoothstep(0.15, 0.15 + uNoiseB.z, h);
  #|  if (uNoiseB.x > 0.0 && !lightPass) {
  #|    vec4 e = textureLod(uNoise, q * scale + vec3(5.2, 1.3, 9.7), 0.0);
  #|    float erosion = e.g;
  #|    if (int(uNoiseA.x) % 2 == 1) erosion = e.a;
  #|    d = clamp(d - erosion * uNoiseB.x * (0.3 + 0.7 * h), 0.0, 1.0);
  #|  }
  #|  return d * uNoiseA.w;
  #|}
  #|float volumeDensity(vec3 position, vec3 uvw, bool lightPass) {
  #|  if (uNoiseB.w > 0.5) return noiseDensity(position, lightPass) * volumeEdge(uvw, uEdgeFade);
  #|  // the march samples textures that have one level: an explicit one spares the
  // derivatives an implicit level would take in a loop every pixel leaves elsewhere
  #|  return textureLod(uDensity, uvw, 0.0).r * uMaxDensity * volumeEdge(uvw, uEdgeFade);
  #|}
  #|#ifdef VOLUME_GEOMETRY_SHADOW
  #|// the shadow box's own measures, as the main shader reads them off the
  #|// light's matrix: one lateral texel in world units, and the depth range
  #|vec2 volumeShadowMeasures() {
  #|  return vec2(
  #|    2.0 / (length(vec3(uLightVP[0][0], uLightVP[1][0], uLightVP[2][0])) * 1024.0),
  #|    2.0 / length(vec3(uLightVP[0][2], uLightVP[1][2], uLightVP[2][2]))
  #|  );
  #|}
  #|// the key light's shadow at a sample: the lookup a surface would get at the
  #|// same point. The map holds the first caster along the light's axis, so one
  #|// lookup says whether geometry stands between the sample and the light. A
  #|// sample has no surface: the frontal face's bias, no slope, the plain
  #|// 3x3 filter
  #|float volumeShadowAt(vec3 position) {
  #|  vec4 clip = uLightVP * vec4(position, 1.0);
  #|  vec3 projected = clip.xyz / clip.w * 0.5 + 0.5;
  #|  if (projected.z > 1.0 || projected.x < 0.0 || projected.x > 1.0 || projected.y < 0.0 || projected.y > 1.0) {
  #|    return 1.0;
  #|  }
  #|  vec2 box = volumeShadowMeasures();
  #|  float bias = box.x * 1.7013 / box.y;
  #|  float visibility = 0.0;
  #|  for (int x = -1; x <= 1; x += 1) {
  #|    for (int y = -1; y <= 1; y += 1) {
  #|      float depth = textureLod(uShadowMap, projected.xy + vec2(float(x), float(y)) / 1024.0, 0.0).r;
  #|      visibility += projected.z - bias <= depth ? 1.0 : 0.0;
  #|    }
  #|  }
  #|  return visibility / 9.0;
  #|}
  #|#endif
  #|#ifdef VOLUME_NORMALS
  #|
  #|// the normal of a sample: against the density's gradient, so it points out
  #|// of a dense part; and how much the sample is like a surface, by the share
  #|// of its density the gradient takes across one cell (a quarter and it is one)
  #|void volumeNormal(vec3 position, vec3 uvw, float density, vec3 size, out vec3 normal, out float surface) {
  #|  float step = 1.0 / uNormal.z;
  #|  vec3 cell = size * step;
  #|  vec3 gradient;
  #|  if (uNoiseB.w > 0.5) {
  #|    // the density of a noise field is a function of several texture reads:
  #|    // three more of them, forward from the sample, not six
  #|    gradient = vec3(
  #|      (volumeDensity(position + vec3(cell.x, 0.0, 0.0), uvw + vec3(step, 0.0, 0.0), false) - density) / cell.x,
  #|      (volumeDensity(position + vec3(0.0, cell.y, 0.0), uvw + vec3(0.0, step, 0.0), false) - density) / cell.y,
  #|      (volumeDensity(position + vec3(0.0, 0.0, cell.z), uvw + vec3(0.0, 0.0, step), false) - density) / cell.z
  #|    );
  #|  } else {
  #|    gradient = vec3(
  #|      (volumeDensity(position + vec3(cell.x, 0.0, 0.0), uvw + vec3(step, 0.0, 0.0), false) - volumeDensity(position - vec3(cell.x, 0.0, 0.0), uvw - vec3(step, 0.0, 0.0), false)) * 0.5 / cell.x,
  #|      (volumeDensity(position + vec3(0.0, cell.y, 0.0), uvw + vec3(0.0, step, 0.0), false) - volumeDensity(position - vec3(0.0, cell.y, 0.0), uvw - vec3(0.0, step, 0.0), false)) * 0.5 / cell.y,
  #|      (volumeDensity(position + vec3(0.0, 0.0, cell.z), uvw + vec3(0.0, 0.0, step), false) - volumeDensity(position - vec3(0.0, 0.0, cell.z), uvw - vec3(0.0, 0.0, step), false)) * 0.5 / cell.z
  #|    );
  #|  }
  #|  float length = length(gradient);
  #|  surface = clamp(length * min(cell.x, min(cell.y, cell.z)) * 4.0 / max(density, 1e-5), 0.0, 1.0);
  #|  normal = length > 1e-6 ? -gradient / length : vec3(0.0);
  #|}
  #|
  #|#endif
  #|vec3 volumeShadeSample(
  #|  vec3 position,
  #|  vec3 uvw,
  #|  vec3 direction,
  #|  vec3 corner,
  #|  vec3 size,
  #|  float density,
  #|  vec3 ambientLight,
  #|  vec3 light,
  #|  bool shaped,
  #|  int scatterOctaves,
  #|  float powder,
  #|  float ambientGrad
  #|) {
  #|  vec3 localAmbient = ambientGrad > 0.0001 ? ambientLight * mix(1.0, 0.45 + 0.55 * clamp(uvw.y, 0.0, 1.0), ambientGrad) : ambientLight;
  #|  vec3 sampleLight = ambientGrad > 0.0001 ? localAmbient + uLightColor * 0.5 : light;
  #|#ifdef VOLUME_NORMALS
  #|  float lightShadow = 1.0;
  #|#endif
  #|  if (shaped) {
  #|    vec3 toLight = uLightPosition - position;
  #|    float lightDistance = length(toLight);
  #|    vec3 lightDirection = toLight / max(lightDistance, 1e-4);
  #|    float opticalDepth = 0.0;
  #|    if (uLightSteps > 0) {
  #|      vec3 lightSafe = sign(lightDirection + vec3(1e-9)) * max(abs(lightDirection), vec3(1e-5));
  #|      vec3 lightNear = (corner - position) / lightSafe;
  #|      vec3 lightFar = (corner + size - position) / lightSafe;
  #|      vec3 lightLarge = max(lightNear, lightFar);
  #|      float lightMarch = min(min(min(lightLarge.x, lightLarge.y), lightLarge.z), lightDistance);
  #|      float lightStep = lightMarch / float(uLightSteps);
  #|      for (int j = 0; j < uLightSteps; j++) {
  #|        vec3 lightPoint = position + lightDirection * ((float(j) + 0.5) * lightStep);
  #|        vec3 luvw = (lightPoint - corner) / size;
  #|        if (uNoiseB.w > 0.5) {
  #|          opticalDepth += volumeDensity(lightPoint, luvw, true) * lightStep;
  #|        } else {
  #|          opticalDepth += textureLod(uDensity, luvw, 0.0).r * uMaxDensity * volumeEdge(luvw, uEdgeFade) * lightStep;
  #|        }
  #|      }
  #|    }
  #|    float cosTheta = dot(direction, lightDirection);
  #|#ifdef VOLUME_NORMALS
  #|    lightShadow = exp(-opticalDepth * uExtinction);
  #|#endif
  #|    if (scatterOctaves <= 1 && powder <= 0.0001) {
  #|      float shadow = exp(-opticalDepth * uExtinction);
  #|      float g = uAnisotropy;
  #|      float phase = (1.0 - g * g) / pow(max(1.0 + g * g - 2.0 * g * cosTheta, 1e-4), 1.5);
  #|      sampleLight = localAmbient + uLightColor * (0.5 * shadow * phase);
  #|    } else {
  #|      float scatter = 0.0;
  #|      float energy = 1.0;
  #|      float atten = 1.0;
  #|      float gOct = uAnisotropy;
  #|      for (int o = 0; o < 4; o++) {
  #|        if (o >= scatterOctaves) break;
  #|        float shadowO = exp(-opticalDepth * uExtinction * atten);
  #|        float phaseO = (1.0 - gOct * gOct) / pow(max(1.0 + gOct * gOct - 2.0 * gOct * cosTheta, 1e-4), 1.5);
  #|        scatter += energy * shadowO * phaseO;
  #|        energy *= 0.6;
  #|        atten *= 0.6;
  #|        gOct *= uAnisotropy;
  #|      }
  #|      if (powder > 0.0001) {
  #|        float powderTerm = 1.0 - powder * (1.0 - exp(-2.0 * density * uExtinction)) * (1.0 - max(cosTheta, 0.0));
  #|        scatter *= powderTerm;
  #|      }
  #|      sampleLight = localAmbient + uLightColor * (0.5 * scatter);
  #|    }
  #|  }
  #|#ifdef VOLUME_NORMALS
  #|  // the normal shading came later and stands in its own branch: with both
  #|  // knobs at nothing the sample is lit exactly as it was. The key light's
  #|  // share of the sample is wrapped by where the normal faces, and the rim
  #|  // adds to it where the view grazes the surface of a volume lit from behind,
  #|  // and what the field puts between that surface and the light dims the rim
  #|  if (uNormal.x > 0.0001 || uNormal.y > 0.0001) {
  #|    vec3 normal;
  #|    float surface;
  #|    volumeNormal(position, uvw, density, size, normal, surface);
  #|    vec3 toLight = uLightPosition - position;
  #|    vec3 lightDirection = toLight / max(length(toLight), 1e-4);
  #|    vec3 baseAmbient = ambientGrad > 0.0001 ? localAmbient : ambientLight;
  #|    vec3 key = sampleLight - baseAmbient;
  #|    float wrap = clamp((dot(normal, lightDirection) + 0.5) / 1.5, 0.0, 1.0);
  #|    // a normal says a sample faces away from the light; that only keeps the
  #|    // light off it where the field between them is opaque, which the march
  #|    // through the field knows and, without it, a surface-like sample is taken to be
  #|    float gate = uNormal.x * surface * (uLightSteps > 0 ? clamp(1.0 - lightShadow, 0.0, 1.0) : 1.0);
  #|    key *= mix(1.0, wrap, gate);
  #|    float grazing = 1.0 - abs(dot(normal, direction));
  #|    float facing = max(dot(direction, lightDirection), 0.0);
  #|    key += uLightColor * (0.5 * uNormal.y * surface * grazing * grazing * facing * lightShadow);
  #|    sampleLight = baseAmbient + key;
  #|  }
  #|#endif
  #|#ifdef VOLUME_GEOMETRY_SHADOW
  #|  // the key light's shadow map says whether geometry stands between this
  #|  // sample and the light; the rim is the key light's too, so it is dimmed with it
  #|  if (uVolumeShadow.x > 0.0001) {
  #|    vec3 baseAmbient = ambientGrad > 0.0001 ? localAmbient : ambientLight;
  #|    sampleLight = baseAmbient + (sampleLight - baseAmbient) * mix(1.0, volumeShadowAt(position), uVolumeShadow.x);
  #|  }
  #|#endif
  #|  return sampleLight;
  #|}
  #|#ifdef VOLUME_FIELD_SHADOW
  #|// the key light's transmittance through this field, seen from the light: a
  #|// texel is a line along the light's axis through a frame with the shadow
  #|// map's sides and the casting fields' own depth, from its near face to its
  #|// far one, and what the field takes out along it is integrated in a fixed
  #|// number of steps. The knob is mixed in here; fields that cast multiply
  #|// into one map through the blend
  #|void main() {
  #|  vec2 uv = gl_FragCoord.xy / uViewport;
  #|  vec4 nearPoint = uInvLightVP * vec4(uv * 2.0 - 1.0, -1.0, 1.0);
  #|  vec4 farPoint = uInvLightVP * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
  #|  vec3 start = nearPoint.xyz / nearPoint.w;
  #|  vec3 end = farPoint.xyz / farPoint.w;
  #|  float march = length(end - start);
  #|  vec3 direction = (end - start) / max(march, 1e-5);
  #|  float stepLength = march / 32.0;
  #|  float opticalDepth = 0.0;
  #|  for (int i = 0; i < 32; i += 1) {
  #|    vec3 point = start + direction * ((float(i) + 0.5) * stepLength);
  #|    vec3 uvw = (point - (uCentre - uHalfExtent)) / (2.0 * uHalfExtent);
  #|    if (all(greaterThanEqual(uvw, vec3(0.0))) && all(lessThanEqual(uvw, vec3(1.0)))) {
  #|      opticalDepth += volumeDensity(point, uvw, true) * stepLength;
  #|    }
  #|  }
  #|  outColor = vec4(mix(1.0, exp(-opticalDepth * uExtinction), uCastShadow.x), 0.0, 0.0, 1.0);
  #|}
  #|#else
  #|void main() {
  #|  vec2 ndc = (gl_FragCoord.xy / uViewport) * 2.0 - 1.0;
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec3 direction = normalize(forward + right * (ndc.x * uViewport.x / uViewport.y / uFocal) + up * (ndc.y / uFocal));
  #|  vec3 safe = sign(direction + vec3(1e-9, 1e-9, 1e-9)) * max(abs(direction), vec3(1e-5));
  #|  vec3 corner = uCentre - uHalfExtent;
  #|  vec3 size = 2.0 * uHalfExtent;
  #|  vec3 nearPlane = (corner - uCameraPosition) / safe;
  #|  vec3 farPlane = (corner + size - uCameraPosition) / safe;
  #|  vec3 small = min(nearPlane, farPlane);
  #|  vec3 large = max(nearPlane, farPlane);
  #|  float entry = max(max(small.x, small.y), small.z);
  #|  float stop = min(min(large.x, large.y), large.z);
  #|  float depth = textureLod(uSceneDepth, gl_FragCoord.xy / uViewport, 0.0).r;
  #|  float surface = 1e9;
  #|  if (depth < 1.0) {
  #|    surface = transmission_depth(depth) / max(dot(direction, forward), 1e-4);
  #|  }
  #|  float start = max(entry, 0.0);
  #|  float end = min(stop, surface);
  #|  if (end <= start) discard;
  #|  vec3 light = uAmbientColor * uAmbientIntensity * 0.6 + uLightColor * 0.5;
  #|  vec3 ambientLight = uAmbientColor * uAmbientIntensity * 0.6;
  #|  int scatterOctaves = max(int(uNoiseD.y + 0.5), 1);
  #|  float powder = uNoiseD.z;
  #|  float ambientGrad = uNoiseD.w;
  #|  bool shaped = uLightSteps > 0 || uAnisotropy > 0.0 || scatterOctaves > 1 || powder > 0.0001;
  #|  vec3 hazeColour = vec3(0.0);
  #|  if (uHaze.x > 0.0001) {
  #|    vec3 sunDir = normalize(uLightPosition - uCameraPosition);
  #|    float sunAlign = max(dot(direction, sunDir), 0.0);
  #|    float lowSun = 1.0 - clamp(sunDir.y, 0.0, 1.0);
  #|    float warmMix = clamp((pow(sunAlign, 3.0) * 0.72 + lowSun * 0.35) * exp(-clamp(direction.y, 0.0, 1.0) * 3.0), 0.0, 1.0);
  #|    vec3 amb = uAmbientColor * uAmbientIntensity;
  #|    vec3 horizon = mix(amb * 1.45 + vec3(0.18, 0.24, 0.34), uLightColor * 1.15, warmMix);
  #|    vec3 zenith = amb * vec3(0.28, 0.50, 1.18);
  #|    hazeColour = mix(horizon, zenith, pow(clamp(direction.y, 0.0, 1.0), 0.48));
  #|    hazeColour += uLightColor * (0.30 * pow(sunAlign, 12.0) + 1.60 * pow(sunAlign, 96.0));
  #|  }
  #|  float transmit = 1.0;
  #|  vec3 accumulated = vec3(0.0);
  #|  if (uNoiseB.w > 0.5) {
  #|    float span = end - start;
  #|    int maxSteps = max(int(uVolumeConfig.x + 0.5), 16);
  #|    float stepBase = span / float(maxSteps);
  #|    float maxSkip = min(span / 8.0, 0.25 / max(uNoiseA.y * 6.0, 0.25));
  #|    float jitter = fract(52.9829189 * fract(0.06711056 * gl_FragCoord.x + 0.00583715 * gl_FragCoord.y));
  #|    float t = start + jitter * (stepBase * 0.68);
  #|    float stride = 1.0;
  #|    float lastJump = 0.0;
  #|    int emptyStreak = 0;
  #|    vec3 colour = vec3(uNoiseC.z, uNoiseC.w, uNoiseD.x);
  #|    for (int i = 0; i < 128; i++) {
  #|      if (i >= maxSteps || t >= end) break;
  #|      float progress = clamp((t - start) / max(span, 1e-4), 0.0, 1.0);
  #|      float rawStep = stepBase * (0.68 + 0.72 * progress);
  #|      float stepHere = min(rawStep, end - t);
  #|      float sampleT = t + 0.5 * stepHere;
  #|      vec3 position = uCameraPosition + direction * sampleT;
  #|      vec3 uvw = (position - corner) / size;
  #|      float density = volumeDensity(position, uvw, false);
  #|      if (density <= 0.0001) {
  #|        emptyStreak += 1;
  #|        if (emptyStreak >= 2) {
  #|          stride = min(stride * 2.0, 8.0);
  #|        }
  #|        float jump = max(stepHere, min(stepHere * stride, maxSkip));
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
  #|        float alpha = 1.0 - exp(-density * uExtinction * stepHere);
  #|        vec3 sampleLight = volumeShadeSample(position, uvw, direction, corner, size, density, ambientLight, light, shaped, scatterOctaves, powder, ambientGrad);
  #|        vec3 radiance = colour * sampleLight * uEmission;
  #|        if (uHaze.x > 0.0001) {
  #|          float hazeAmount = uHaze.x * (1.0 - exp(-sampleT / max(uHaze.y, 0.001)));
  #|          radiance = mix(radiance, hazeColour, hazeAmount);
  #|        }
  #|        vec3 lit = radiance * uExposure;
  #|        if (uLinear < 0.5) {
  #|          lit = toSrgb(acesFilm(lit));
  #|        }
  #|        accumulated += transmit * alpha * lit;
  #|        transmit *= 1.0 - alpha;
  #|        t += stepHere;
  #|        if (transmit < 0.01) break;
  #|      }
  #|    }
  #|  } else {
  #|    float stepLength = (end - start) / 48.0;
  #|    for (int i = 0; i < 48; i++) {
  #|      float t = start + (float(i) + 0.5) * stepLength;
  #|      vec3 position = uCameraPosition + direction * t;
  #|      vec3 uvw = (position - corner) / size;
  #|      float density = volumeDensity(position, uvw, false);
  #|      if (density > 0.0) {
  #|        float alpha = 1.0 - exp(-density * uExtinction * stepLength);
  #|        vec3 colour = textureLod(uColour, uvw, 0.0).rgb;
  #|        vec3 sampleLight = volumeShadeSample(position, uvw, direction, corner, size, density, ambientLight, light, shaped, scatterOctaves, powder, ambientGrad);
  #|        vec3 radiance = colour * sampleLight * uEmission;
  #|        if (uHaze.x > 0.0001) {
  #|          float hazeAmount = uHaze.x * (1.0 - exp(-t / max(uHaze.y, 0.001)));
  #|          radiance = mix(radiance, hazeColour, hazeAmount);
  #|        }
  #|        vec3 lit = radiance * uExposure;
  #|        if (uLinear < 0.5) {
  #|          lit = toSrgb(acesFilm(lit));
  #|        }
  #|        accumulated += transmit * alpha * lit;
  #|        transmit *= 1.0 - alpha;
  #|        if (transmit < 0.01) break;
  #|      }
  #|    }
  #|  }
  #|  float alphaTotal = 1.0 - transmit;
  #|  if (uVolumeConfig.y > 0.5) {
  #|    outColor = vec4(accumulated, alphaTotal);
  #|  } else {
  #|    if (alphaTotal < 0.004) discard;
  #|    outColor = vec4(accumulated / alphaTotal, alphaTotal);
  #|  }
  #|}
  #|#endif

///|
const VOLUME_UPSAMPLE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uVolumeHalf;
  #|uniform sampler2D uSceneDepth;
  #|uniform vec2 uFullViewport;
  #|uniform vec2 uHalfViewport;
  #|out vec4 outColor;
  #|float linearDepth(float d) {
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * 0.05 * 200.0) / ((200.0 + 0.05) - z * (200.0 - 0.05));
  #|}
  #|void main() {
  #|  vec2 uv = gl_FragCoord.xy / uFullViewport;
  #|  float dFullRaw = texture(uSceneDepth, uv).r;
  #|  float dFull = dFullRaw >= 0.99999 ? 200.0 : linearDepth(dFullRaw);
  #|  vec2 hc = uv * uHalfViewport - vec2(0.5);
  #|  vec2 base = floor(hc);
  #|  vec2 f = clamp(hc - base, vec2(0.0), vec2(1.0));
  #|  vec4 sum = vec4(0.0);
  #|  vec4 fallback = vec4(0.0);
  #|  float wSum = 0.0;
  #|  for (int oy = 0; oy < 2; oy++) {
  #|    for (int ox = 0; ox < 2; ox++) {
  #|      vec2 coord = clamp(base + vec2(float(ox), float(oy)), vec2(0.0), uHalfViewport - vec2(1.0));
  #|      vec2 tuv = (coord + vec2(0.5)) / uHalfViewport;
  #|      vec4 tap = texture(uVolumeHalf, tuv);
  #|      float dTapRaw = texture(uSceneDepth, tuv).r;
  #|      float dTap = dTapRaw >= 0.99999 ? 200.0 : linearDepth(dTapRaw);
  #|      float wx = ox == 1 ? f.x : 1.0 - f.x;
  #|      float wy = oy == 1 ? f.y : 1.0 - f.y;
  #|      float wb = wx * wy;
  #|      float wd = exp(-abs(dFull - dTap) / max(0.08 * dFull, 0.25));
  #|      float w = wb * wd;
  #|      sum += tap * w;
  #|      wSum += w;
  #|      fallback += tap * wb;
  #|    }
  #|  }
  #|  outColor = wSum > 1e-4 ? sum / wSum : fallback;
  #|}

///|
// The reflection parameters of a glossy opaque surface, the surface read the way
// FRAGMENT_SOURCE reads it down to f0 and roughness, into three targets: what the
// reflection trace needs to send a ray, and what the pass after it needs to put
// the ray's colour where the analytic sky stood. The vertex stage projects the way
// the depth pre-pass does, without the still path's jitter, so a fragment meets
// exactly the depth the pre-pass wrote for its pixel. The main shaders stay what
// they were: a frame without the reflection is drawn by them alone
const SSR_PARAM_VERTEX_MAIN : String =
  #|void main() {
  #|  mat4 model = mat4(aModel0, aModel1, aModel2, aModel3);
  #|  mat3 normalMatrix = mat3(aNormal0, aNormal1, aNormal2);
  #|  vec3 position = aPosition;
  #|  vec3 normal = aNormal;
  #|  if (uPattern.z >= 0.0) {
  #|    mat4 skin = skinMatrix(int(uPattern.z));
  #|    position = (skin * vec4(aPosition, 1.0)).xyz;
  #|    normal = mat3(skin) * aNormal;
  #|  }
  #|  vec3 world = (model * vec4(position, 1.0)).xyz;
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec3 relative = world - uCameraPosition;
  #|  float cameraX = dot(relative, right);
  #|  float cameraY = dot(relative, up);
  #|  float cameraZ = dot(relative, forward);
  #|  float aspect = uViewport.x / uViewport.y;
  #|  float nearPlane = 0.05;
  #|  float farPlane = 200.0;
  #|  float depth = ((farPlane + nearPlane) / (farPlane - nearPlane)) * cameraZ - (2.0 * farPlane * nearPlane / (farPlane - nearPlane));
  #|  gl_Position = vec4(cameraX * uFocal / aspect, cameraY * uFocal, depth, cameraZ);
  #|  // the depth pre-pass reaches the same depth by other arithmetic, and a fragment
  #|  // must not lose to its own depth by a rounding step: it is moved a touch nearer,
  #|  // about a millimetre at five units, and still loses to anything further in front
  #|  gl_Position.z -= gl_Position.w * 4.0e-6;
  #|  vWorldPosition = world;
  #|  vNormal = normalize(normalMatrix * normal);
  #|  vUv = aUv * uUvTransform.xy + uUvTransform.zw;
  #|  vColour = aColour;
  #|}

///|
const SSR_PARAM_FRAGMENT_SOURCE : String =
  #|in vec3 vWorldPosition;
  #|in vec3 vNormal;
  #|in vec2 vUv;
  #|in vec4 vColour;
  #|uniform sampler2D uTexture;
  #|uniform sampler2D uNormalTexture;
  #|uniform sampler2D uRoughnessTexture;
  #|uniform sampler2D uMetallicTexture;
  #|uniform vec4 uTextureFlags;
  #|uniform float uMetallicFlag;
  #|uniform float uOpacity;
  #|uniform vec3 uBaseColor;
  #|uniform vec4 uMaterial;
  #|uniform vec4 uPattern;
  #|uniform vec3 uCameraPosition;
  #|uniform float uSpecular;
  #|uniform float uTransmission;
  #|uniform float uSky;
  #|uniform int uOpacityMode;
  #|layout(location = 0) out vec4 outMaterial;
  #|layout(location = 1) out vec4 outFrame;
  #|layout(location = 2) out vec4 outShading;
  #|layout(location = 3) out float outExtra;
  #|float patternFactor(vec3 position, vec3 normal, vec4 pattern) {
  #|  if (pattern.x < 0.5) return 1.0;
  #|  if (pattern.x > 2.5) return 1.0;
  #|  vec3 p = position * pattern.y;
  #|  vec3 n = abs(normal);
  #|  vec2 uv = n.y >= n.x && n.y >= n.z ? p.xz : (n.x >= n.z ? p.yz : p.xy);
  #|  if (pattern.x < 1.5) {
  #|    vec2 cell = floor(uv);
  #|    float parity = mod(cell.x + cell.y, 2.0);
  #|    return parity < 1.0 ? 0.58 : 1.0;
  #|  }
  #|  vec2 f = fract(uv);
  #|  float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
  #|  return mix(0.32, 1.0, smoothstep(0.0, 0.09, edge));
  #|}
  #|vec3 perturbNormal(vec3 normal, vec3 worldPosition, vec2 uv) {
  #|  vec3 dp1 = dFdx(worldPosition);
  #|  vec3 dp2 = dFdy(worldPosition);
  #|  vec2 duv1 = dFdx(uv);
  #|  vec2 duv2 = dFdy(uv);
  #|  float determinant = duv1.x * duv2.y - duv2.x * duv1.y;
  #|  if (abs(determinant) < 0.0000001) return normal;
  #|  vec3 tangent = normalize(dp1 * duv2.y - dp2 * duv1.y);
  #|  vec3 bitangent = normalize(-dp1 * duv2.x + dp2 * duv1.x);
  #|  vec3 mapped = texture(uNormalTexture, uv).xyz * 2.0 - 1.0;
  #|  return normalize(mat3(tangent, bitangent, normal) * mapped);
  #|}
  #|// outMaterial is f0 and the roughness; outFrame the vertex normal the ray leaves
  #|// along and the surface's distance from the camera; outShading the view ray
  #|// reflected about the shaded normal, where the analytic sky is read, and that
  #|// normal's dot with the view; outExtra the share of its own shading a transmissive
  #|// surface keeps, and zero for an opaque one
  #|void main() {
  #|  vec2 uv = vUv;
  #|  vec3 n = normalize(mix(vNormal, perturbNormal(normalize(vNormal), vWorldPosition, uv), uTextureFlags.y));
  #|  if (uHeightScale > 0.0) {
  #|    vec3 nGeo = normalize(vNormal);
  #|    vec3 dp1 = dFdx(vWorldPosition);
  #|    vec3 dp2 = dFdy(vWorldPosition);
  #|    vec2 duv1 = dFdx(vUv);
  #|    vec2 duv2 = dFdy(vUv);
  #|    float jacobian = duv1.x * duv2.y - duv1.y * duv2.x;
  #|    if (abs(jacobian) > 1e-8) {
  #|      vec3 tangent = (dp1 * duv2.y - dp2 * duv1.y) / jacobian;
  #|      vec3 bitangent = (dp2 * duv1.x - dp1 * duv2.x) / jacobian;
  #|      vec3 toEye = uCameraPosition - vWorldPosition;
  #|      float tLen2 = max(dot(tangent, tangent), 1e-8);
  #|      float bLen2 = max(dot(bitangent, bitangent), 1e-8);
  #|      vec3 looked = heightLookup(vUv, nGeo, tangent, bitangent, tLen2, bLen2, toEye);
  #|      uv = looked.xy;
  #|      vec2 texelStep = 1.0 / max(vec2(textureSize(uHeightMap, 0)), vec2(1.0));
  #|      float hL = textureLod(uHeightMap, uv - vec2(texelStep.x, 0.0), 0.0).r;
  #|      float hR = textureLod(uHeightMap, uv + vec2(texelStep.x, 0.0), 0.0).r;
  #|      float hD = textureLod(uHeightMap, uv - vec2(0.0, texelStep.y), 0.0).r;
  #|      float hU = textureLod(uHeightMap, uv + vec2(0.0, texelStep.y), 0.0).r;
  #|      float dhdu = (hR - hL) / (2.0 * texelStep.x);
  #|      float dhdv = (hU - hD) / (2.0 * texelStep.y);
  #|      vec3 bumped = normalize(nGeo - (tangent / tLen2) * (dhdu * uHeightScale) - (bitangent / bLen2) * (dhdv * uHeightScale));
  #|      n = normalize(mix(bumped, perturbNormal(bumped, vWorldPosition, uv), uTextureFlags.y));
  #|    }
  #|  }
  #|  vec3 v = normalize(uCameraPosition - vWorldPosition);
  #|  vec3 patternBase = uBaseColor * patternFactor(vWorldPosition, n, uPattern);
  #|  vec4 texel = texture(uTexture, uv);
  #|  if (uOpacityMode == 2 && uOpacity * texel.a < 0.5) discard;
  #|  vec3 base = patternBase * mix(vec3(1.0), pow(max(texel.rgb, vec3(0.0)), vec3(2.2)), uTextureFlags.x) * mix(vec3(1.0), vColour.rgb, uPattern.w);
  #|  float metallic = clamp(uMaterial.x * mix(1.0, texture(uMetallicTexture, uv).b, uMetallicFlag), 0.0, 1.0);
  #|  float roughness = clamp(uMaterial.y * mix(1.0, texture(uRoughnessTexture, uv).g, uTextureFlags.z), 0.04, 1.0);
  #|  float foam = 0.0;
  #|  if (uPattern.x > 2.5) {
  #|    foam = smoothstep(0.12, 0.4, 1.0 - normalize(vNormal).y);
  #|    base = mix(base, vec3(1.0), foam * 0.85);
  #|  }
  #|  vec3 f0 = mix(vec3(0.04 * uSpecular), base, metallic);
  #|  bool through = uTransmission > 0.0001;
  #|  // a transmissive surface mixes its own shading with the scene behind it, and its
  #|  // reflection with it: what is left of the shading is the weight of the main shader
  #|  // read the same way, taken from one
  #|  float weight = uTransmission * 0.85;
  #|  if (foam > 0.0) {
  #|    weight *= 1.0 - foam * 0.8;
  #|  }
  #|  if (uSky > 0.0001) {
  #|    float fresnel = 0.02 + 0.98 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
  #|    weight *= 1.0 - fresnel * uSky;
  #|  }
  #|  outMaterial = vec4(f0, roughness);
  #|  outFrame = vec4(normalize(vNormal), length(uCameraPosition - vWorldPosition));
  #|  // the dot with the view sits two higher on a transmissive surface, which is how
  #|  // the two replacements tell the surfaces apart
  #|  outShading = vec4(reflect(-v, n), max(dot(n, v), 0.0) + (through ? 2.0 : 0.0));
  #|  outExtra = through ? 1.0 - weight : 0.0;
  #|}

///|
// The reflection of a glossy opaque surface, in two passes over the parameters the
// scene wrote for it. The trace runs at half resolution: for one of the four texels
// it covers it sends the same cone FRAGMENT_SOURCE sends, up to eight rays on a
// disc of the reflection's own width, and returns the hits' mean colour with their
// share. The replacement runs at full resolution, weighs the four texels around a
// pixel by their bilinear place, their distance and their normal, and adds the
// difference between what was hit and the analytic sky, times the specular share
const SSR_TRACE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uSceneColor;
  #|uniform sampler2D uMaterial;
  #|uniform sampler2D uFrame;
  #|uniform sampler2D uExtra;
  #|uniform sampler2D uSceneDepth;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|layout(location = 0) out vec4 outRadiance;
  #|layout(location = 1) out vec4 outMeta;
  #|float transmission_depth(float d) {
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * 0.05 * 200.0) / ((200.0 + 0.05) - z * (200.0 - 0.05));
  #|}
  #|float ssrDepth(vec3 world) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  return dot(world - uCameraPosition, forward);
  #|}
  #|vec3 ssrProject(vec3 world) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec3 relative = world - uCameraPosition;
  #|  float cameraZ = max(dot(relative, forward), 0.0001);
  #|  return vec3(dot(relative, right) * uFocal * uViewport.y / uViewport.x, dot(relative, up) * uFocal, cameraZ) / cameraZ;
  #|}
  #|float ssrGap(vec3 world) {
  #|  return ssrDepth(world) - transmission_depth(texture(uSceneDepth, ssrProject(world).xy * 0.5 + 0.5).r);
  #|}
  #|vec4 ssrTrace(vec3 world, vec3 n, vec3 r, int steps, float start, int bisection) {
  #|  float stride = start;
  #|  vec3 p = world + n * 0.02 + r * stride;
  #|  for (int i = 0; i < steps; i++) {
  #|    float depth = ssrDepth(p);
  #|    vec2 uv = ssrProject(p).xy * 0.5 + 0.5;
  #|    if (depth <= 0.06 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
  #|      return vec4(0.0);
  #|    }
  #|    float gap = depth - transmission_depth(texture(uSceneDepth, uv).r);
  #|    if (gap > 0.02 && gap < 0.8) {
  #|      vec3 low = p - r * stride;
  #|      vec3 high = p;
  #|      for (int j = 0; j < bisection; j++) {
  #|        vec3 middle = (low + high) * 0.5;
  #|        if (ssrGap(middle) > 0.02) {
  #|          high = middle;
  #|        } else {
  #|          low = middle;
  #|        }
  #|      }
  #|      return vec4(high, 1.0);
  #|    }
  #|    stride = min(stride * 1.1, 0.3);
  #|    p += r * stride;
  #|  }
  #|  return vec4(0.0);
  #|}
  #|float shadowRotation(vec2 p) {
  #|  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
  #|}
  #|float ssrEdge(vec2 uv) {
  #|  return smoothstep(0.0, 0.15, uv.x) * smoothstep(0.0, 0.15, 1.0 - uv.x) * smoothstep(0.0, 0.15, uv.y) * smoothstep(0.0, 0.15, 1.0 - uv.y);
  #|}
  #|vec4 ssrSample(vec4 hit) {
  #|  vec2 uv = ssrProject(hit.xyz).xy * 0.5 + 0.5;
  #|  float weight = ssrEdge(uv);
  #|  return vec4(textureLod(uSceneColor, uv, 0.0).rgb * weight, weight);
  #|}
  #|vec4 ssrCone(vec3 world, vec3 n, vec3 v, float roughness, vec2 pixel) {
  #|  vec3 r = reflect(-v, n);
  #|  vec4 centre = ssrTrace(world, n, r, 56, 0.08, 5);
  #|  vec4 sum = vec4(0.0);
  #|  float reach = 1.0;
  #|  if (centre.w > 0.5) {
  #|    sum = ssrSample(centre);
  #|    reach = length(centre.xyz - world) / max(length(centre.xyz - uCameraPosition), 0.0001);
  #|  }
  #|  float spread = roughness * roughness;
  #|  float taps = 1.0 + floor(clamp(spread * uFocal * uViewport.y * 0.5 * reach / 16.0, 0.0, 7.0));
  #|  vec3 reference = abs(r.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
  #|  vec3 tangent = normalize(cross(reference, r));
  #|  vec3 bitangent = cross(r, tangent);
  #|  float rotation = shadowRotation(pixel) * 6.2831853;
  #|  for (int i = 1; i < 8; i++) {
  #|    if (float(i) >= taps) {
  #|      break;
  #|    }
  #|    float radius = spread * sqrt((float(i) + 0.5) / taps);
  #|    float angle = float(i) * 2.3999632 + rotation;
  #|    vec3 direction = normalize(r + (tangent * cos(angle) + bitangent * sin(angle)) * radius);
  #|    vec4 tap = ssrTrace(world, n, direction, 28, 0.16, 3);
  #|    if (tap.w > 0.5) {
  #|      sum += ssrSample(tap);
  #|    }
  #|  }
  #|  return vec4(sum.rgb / max(sum.a, 0.0001), sum.a / taps);
  #|}
  #|// the world position the parameter pass wrote for a full resolution texel: the
  #|// texel's centre gives the direction, the surface's distance the length; a texel
  #|// and gl_FragCoord both count from the bottom of the frame
  #|vec3 ssrWorld(ivec2 texel, float distance) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec2 ndc = (vec2(texel) + 0.5) / uViewport * 2.0 - 1.0;
  #|  float aspect = uViewport.x / uViewport.y;
  #|  return uCameraPosition + normalize(forward + right * (ndc.x * aspect / uFocal) + up * (ndc.y / uFocal)) * distance;
  #|}
  #|void main() {
  #|  outRadiance = vec4(0.0);
  #|  outMeta = vec4(-1.0, 0.0, 0.0, 0.0);
  #|  // the nearest of the four full resolution texels this one covers: the pixels of a
  #|  // surface behind it weigh the tap low in the pass that follows, and keep the sky
  #|  ivec2 corner = ivec2(gl_FragCoord.xy) * 2;
  #|  bool found = false;
  #|  vec4 chosen = vec4(0.0);
  #|  ivec2 texel = corner;
  #|  for (int j = 0; j < 2; j++) {
  #|    for (int i = 0; i < 2; i++) {
  #|      ivec2 at = corner + ivec2(i, j);
  #|      vec4 candidate = texelFetch(uFrame, at, 0);
  #|      if (dot(candidate.xyz, candidate.xyz) > 0.5 && (!found || candidate.w < chosen.w)) {
  #|        found = true;
  #|        chosen = candidate;
  #|        texel = at;
  #|      }
  #|    }
  #|  }
  #|  // nothing glossy was drawn here
  #|  if (!found) return;
  #|  // the sky is rough: such a pixel keeps the analytic term
  #|  float roughness = texelFetch(uMaterial, texel, 0).w;
  #|  if (roughness >= 0.7) return;
  #|  vec3 world = ssrWorld(texel, chosen.w);
  #|  vec3 v = normalize(uCameraPosition - world);
  #|  // the share of its shading the traced surface keeps goes into the coverage: a
  #|  // transmissive surface replaces the sky in that proportion, an opaque one in all
  #|  float kept = texelFetch(uExtra, texel, 0).r;
  #|  outRadiance = ssrCone(world, normalize(chosen.xyz), v, roughness, vec2(float(texel.x), uViewport.y - float(texel.y)));
  #|  outRadiance.a *= kept > 0.0 ? kept : 1.0;
  #|  outMeta = vec4(chosen.w, chosen.xyz);
  #|}

///|
const SSR_REPLACE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uTrace;
  #|uniform sampler2D uMeta;
  #|uniform sampler2D uMaterial;
  #|uniform sampler2D uFrame;
  #|uniform sampler2D uShading;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|uniform float uSsr;
  #|uniform vec3 uAmbientColor;
  #|uniform float uAmbientIntensity;
  #|uniform vec3 uLightColor;
  #|uniform vec3 uLightPosition;
  #|uniform float uSky;
  #|uniform float uHaze;
  #|uniform float uHazeDistance;
  #|uniform float uTransmissive;
  #|out vec4 outColor;
  #|vec3 ssrWorld(ivec2 texel, float distance) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec2 ndc = (vec2(texel) + 0.5) / uViewport * 2.0 - 1.0;
  #|  float aspect = uViewport.x / uViewport.y;
  #|  return uCameraPosition + normalize(forward + right * (ndc.x * aspect / uFocal) + up * (ndc.y / uFocal)) * distance;
  #|}
  #|vec2 envBRDFApprox(float roughness, float nDotV) {
  #|  const vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
  #|  const vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
  #|  vec4 r = roughness * c0 + c1;
  #|  float a004 = min(r.x * r.x, exp2(-9.28 * nDotV)) * r.x + r.y;
  #|  return vec2(-1.04, 1.04) * a004 + r.zw;
  #|}
  #|// the main shader's specular environment, the term the reflection replaces
  #|vec3 analyticEnvironment(vec3 r, vec3 world) {
  #|  vec3 sky = mix(uAmbientColor * 0.6, uAmbientColor * 1.4, smoothstep(-0.15, 0.65, r.y));
  #|  vec3 ground = uAmbientColor * 0.32;
  #|  vec3 environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * uAmbientIntensity;
  #|  if (uSky > 0.0001) {
  #|    vec3 zenith = uAmbientColor * vec3(0.55, 0.72, 1.0);
  #|    vec3 horizon = uAmbientColor * 1.25;
  #|    vec3 bounce = uAmbientColor * vec3(0.5, 0.4, 0.32);
  #|    vec3 dome = mix(horizon, zenith, pow(smoothstep(0.0, 1.0, r.y), 0.55));
  #|    vec3 physical = mix(bounce, dome, smoothstep(-0.06, 0.05, r.y));
  #|    vec3 l = normalize(uLightPosition - world);
  #|    float sunglow = pow(max(dot(r, l), 0.0), 160.0);
  #|    environment = mix(environment, (physical + uLightColor * sunglow * 2.5) * uAmbientIntensity, uSky);
  #|  }
  #|  return environment;
  #|}
  #|float ssrTapWeight(ivec2 offset, vec2 fraction, float distance, vec3 normal, vec4 traced) {
  #|  float across = offset.x == 0 ? fraction.x : 1.0 - fraction.x;
  #|  float down = offset.y == 0 ? fraction.y : 1.0 - fraction.y;
  #|  float near = exp(-abs(distance - traced.x) / max(0.08 * distance, 0.25));
  #|  float facing = pow(max(dot(normal, traced.yzw), 0.0), 32.0);
  #|  return across * down * near * facing;
  #|}
  #|void main() {
  #|  outColor = vec4(0.0);
  #|  ivec2 pixel = ivec2(gl_FragCoord.xy);
  #|  vec4 frame = texelFetch(uFrame, pixel, 0);
  #|  // nothing glossy was drawn at this texel
  #|  if (dot(frame.xyz, frame.xyz) < 0.5) return;
  #|  vec4 material = texelFetch(uMaterial, pixel, 0);
  #|  // the sky is rough: such a pixel keeps the analytic term
  #|  if (material.w >= 0.7) return;
  #|  // the parameter pass moves the dot with the view up by two on a transmissive
  #|  // surface, which is how the two replacements tell the surfaces apart
  #|  vec4 shaded = texelFetch(uShading, pixel, 0);
  #|  if ((shaded.w > 1.5) != (uTransmissive > 0.5)) return;
  #|  // this pixel's centre against the centres of the trace's texels, which sit half
  #|  // way between the four texels each of them covers
  #|  vec2 centre = (gl_FragCoord.xy - 1.0) * 0.5;
  #|  ivec2 base = ivec2(floor(centre));
  #|  vec2 fraction = fract(centre);
  #|  ivec2 size = textureSize(uTrace, 0);
  #|  // the hits' colour goes in weighted by its coverage and comes out divided by
  #|  // that same weight: what replaces the sky is the colour, times the coverage once
  #|  vec3 radiance = vec3(0.0);
  #|  float covered = 0.0;
  #|  float weights = 0.0;
  #|  for (int j = 0; j < 2; j++) {
  #|    for (int i = 0; i < 2; i++) {
  #|      ivec2 at = clamp(base + ivec2(i, j), ivec2(0), size - 1);
  #|      vec4 tap = texelFetch(uTrace, at, 0);
  #|      vec4 traced = texelFetch(uMeta, at, 0);
  #|      float weight = ssrTapWeight(ivec2(i, j), fraction, frame.w, normalize(frame.xyz), traced);
  #|      radiance += tap.rgb * tap.a * weight;
  #|      covered += tap.a * weight;
  #|      weights += weight;
  #|    }
  #|  }
  #|  // no tap of this pixel's own surface hit anything: the analytic sky stays
  #|  if (covered < 0.0001) return;
  #|  radiance /= covered;
  #|  float coverage = covered / weights;
  #|  vec3 world = ssrWorld(pixel, frame.w);
  #|  vec2 ab = envBRDFApprox(material.w, shaded.w - (uTransmissive > 0.5 ? 2.0 : 0.0));
  #|  vec3 fenv = clamp(material.xyz * ab.x + ab.y, 0.0, 1.0);
  #|  vec3 difference = (radiance - analyticEnvironment(normalize(shaded.xyz), world)) * fenv * clamp(uSsr * coverage, 0.0, 1.0);
  #|  // aerial perspective follows the main shader: it applies to the whole colour
  #|  if (uHaze > 0.0001) {
  #|    difference *= 1.0 - uHaze * (1.0 - exp(-frame.w / max(uHazeDistance, 0.001)));
  #|  } else {
  #|    difference *= 1.0 - smoothstep(24.0, 90.0, frame.w);
  #|  }
  #|  outColor = vec4(difference, 0.0);
  #|}

///|
const SKY_BG_HEAD : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|uniform vec3 uAmbientColor;
  #|uniform float uAmbientIntensity;
  #|uniform vec3 uLightColor;
  #|uniform vec3 uLightPosition;
  #|uniform float uSkyBackground;
  #|uniform float uStarField;
  #|uniform float uExposure;
  #|uniform float uLinear;
  #|out vec4 outColor;
  #|

///|
// the scene's own background along a direction, shared by the sky background
// pass and the space-time pass: the analytic sky, and the stars and the galaxy
// band when the environment has a star field
const SKY_FUNCTIONS : String =
  #|vec3 acesFilm(vec3 x) {
  #|  float a = 2.51;
  #|  float b = 0.03;
  #|  float c = 2.43;
  #|  float d = 0.59;
  #|  float e = 0.14;
  #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + 0.0001), 0.0, 1.0);
  #|}
  #|
  #|vec3 toSrgb(vec3 value) {
  #|  vec3 low = value * 12.92;
  #|  vec3 high = 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
  #|  return mix(high, low, lessThanEqual(value, vec3(0.0031308)));
  #|}
  #|
  #|float hash31(vec3 p) {
  #|  vec3 q = fract(p * vec3(0.1031, 0.1030, 0.0973));
  #|  q += dot(q, q.yzx + 33.33);
  #|  return fract((q.x + q.y) * q.z);
  #|}
  #|
  #|vec3 blackbody(float t) {
  #|  float tt = t * t;
  #|  float u = (0.860117757 + 1.54118254e-4 * t + 1.28641212e-7 * tt) /
  #|    (1.0 + 8.42420235e-4 * t + 7.08145163e-7 * tt);
  #|  float v = (0.317398726 + 4.22806245e-5 * t + 4.20481691e-8 * tt) /
  #|    (1.0 - 2.89741816e-5 * t + 1.61456053e-7 * tt);
  #|  float d = 2.0 * u - 8.0 * v + 4.0;
  #|  float x = 3.0 * u / d;
  #|  float y = 2.0 * v / d;
  #|  float bigX = x / y;
  #|  float bigZ = (1.0 - x - y) / y;
  #|  vec3 colour = vec3(
  #|    3.2406 * bigX - 1.5372 - 0.4986 * bigZ,
  #|    -0.9689 * bigX + 1.8758 + 0.0415 * bigZ,
  #|    0.0557 * bigX - 0.2040 + 1.0570 * bigZ
  #|  );
  #|  colour = max(colour, vec3(0.0));
  #|  return colour / max(max(colour.r, colour.g), max(colour.b, 1e-4));
  #|}
  #|
  #|float noise3(vec3 p, float seed) {
  #|  vec3 i = floor(p);
  #|  vec3 f = p - i;
  #|  vec3 u = f * f * (3.0 - 2.0 * f);
  #|  vec3 base = i + vec3(0.0, 0.0, seed);
  #|  float c000 = hash31(base);
  #|  float c100 = hash31(base + vec3(1.0, 0.0, 0.0));
  #|  float c010 = hash31(base + vec3(0.0, 1.0, 0.0));
  #|  float c110 = hash31(base + vec3(1.0, 1.0, 0.0));
  #|  float c001 = hash31(base + vec3(0.0, 0.0, 1.0));
  #|  float c101 = hash31(base + vec3(1.0, 0.0, 1.0));
  #|  float c011 = hash31(base + vec3(0.0, 1.0, 1.0));
  #|  float c111 = hash31(base + vec3(1.0, 1.0, 1.0));
  #|  return mix(
  #|    mix(mix(c000, c100, u.x), mix(c010, c110, u.x), u.y),
  #|    mix(mix(c001, c101, u.x), mix(c011, c111, u.x), u.y),
  #|    u.z
  #|  );
  #|}
  #|
  #|vec3 cubeFaceDir(int face, vec2 uv) {
  #|  if (face == 0) {
  #|    return vec3(1.0, uv.y, uv.x);
  #|  }
  #|  if (face == 1) {
  #|    return vec3(-1.0, uv.y, uv.x);
  #|  }
  #|  if (face == 2) {
  #|    return vec3(uv.x, 1.0, uv.y);
  #|  }
  #|  if (face == 3) {
  #|    return vec3(uv.x, -1.0, uv.y);
  #|  }
  #|  if (face == 4) {
  #|    return vec3(uv.x, uv.y, 1.0);
  #|  }
  #|  return vec3(uv.x, uv.y, -1.0);
  #|}
  #|
  #|vec3 starLayer(vec3 dir, float cells, float seed, float sigma, vec3 radialDir, float compression) {
  #|  vec3 a = abs(dir);
  #|  int face = 0;
  #|  vec2 uv = vec2(0.0);
  #|  if (a.x >= a.y && a.x >= a.z) {
  #|    face = dir.x < 0.0 ? 1 : 0;
  #|    uv = vec2(dir.z, dir.y) / a.x;
  #|  } else if (a.y >= a.z) {
  #|    face = dir.y < 0.0 ? 3 : 2;
  #|    uv = vec2(dir.x, dir.z) / a.y;
  #|  } else {
  #|    face = dir.z < 0.0 ? 5 : 4;
  #|    uv = vec2(dir.x, dir.y) / a.z;
  #|  }
  #|  vec2 cell = floor(uv * cells);
  #|  vec3 key = vec3(cell, float(face) * 13.0 + seed);
  #|  float r1 = hash31(key);
  #|  float r2 = hash31(key + vec3(0.37, 0.11, 0.53));
  #|  float r3 = hash31(key + vec3(0.71, 0.93, 0.29));
  #|  vec2 starUv = (cell + 0.5 + (vec2(r1, r2) - 0.5) * 0.5) / cells;
  #|  vec3 starDir = normalize(cubeFaceDir(face, starUv));
  #|  float cosg = clamp(dot(dir, starDir), -1.0, 1.0);
  #|  vec3 offset = starDir - dir * cosg;
  #|  float dr = dot(offset, radialDir);
  #|  float dt = sqrt(max(dot(offset, offset) - dr * dr, 0.0));
  #|  float sigmaR = max(sigma * compression, sigma * 0.5);
  #|  float flux = pow(r3, 24.0) * 14.0 + pow(r3, 5.0) * 0.1;
  #|  float shape = exp(-0.5 * (dr * dr / (sigmaR * sigmaR) + dt * dt / (sigma * sigma)));
  #|  return blackbody(mix(3000.0, 12000.0, r1 * r1)) * (flux * (sigma / sigmaR) * shape);
  #|}
  #|
  #|vec3 galaxyBand(vec3 dir, float compression) {
  #|  vec3 pole = normalize(vec3(0.8, 0.6, 0.0));
  #|  float lat = dot(dir, pole);
  #|  float band = exp(-lat * lat * 39.0);
  #|  float cloud = noise3(dir * 3.1, 1.0);
  #|  float dust = noise3(dir * 5.3 + vec3(2.7, 1.3, 0.9), 2.0);
  #|  if (compression > 0.3) {
  #|    cloud = mix(cloud, noise3(dir * 9.7 + vec3(0.4, 3.1, 1.7), 3.0), 0.35);
  #|    dust = mix(dust, noise3(dir * 14.0 + vec3(3.3, 0.2, 2.8), 4.0), 0.35);
  #|  }
  #|  float lanes = smoothstep(0.3, 0.62, dust);
  #|  float glow = band * (0.1 + 0.9 * cloud) * (0.35 + 0.65 * lanes);
  #|  return mix(vec3(0.45, 0.52, 0.82), vec3(0.95, 0.82, 0.66), band) * (glow * 0.5 + 0.012);
  #|}
  #|
  #|vec3 starLight(vec3 dir, float compression, vec3 radialDir) {
  #|  float focalPx = uFocal * uViewport.y * 0.5;
  #|  float sigma = 0.6 / focalPx;
  #|  vec3 stars = starLayer(dir, 26.0, 1.0, sigma, radialDir, compression) +
  #|    starLayer(dir, 44.0, 5.0, sigma, radialDir, compression) +
  #|    galaxyBand(dir, compression);
  #|  return stars * uStarField;
  #|}
  #|
  #|vec3 skyTone(vec3 dir) {
  #|  vec3 sunDir = normalize(uLightPosition - uCameraPosition);
  #|  float h = clamp(dir.y, 0.0, 1.0);
  #|  vec3 amb = uAmbientColor * uAmbientIntensity;
  #|  vec3 zenith = amb * vec3(0.28, 0.50, 1.18);
  #|  float sunAlign = max(dot(dir, sunDir), 0.0);
  #|  float lowSun = 1.0 - clamp(sunDir.y, 0.0, 1.0);
  #|  float warmMix = clamp((pow(sunAlign, 3.0) * 0.72 + lowSun * 0.35) * exp(-h * 3.0), 0.0, 1.0);
  #|  vec3 horizon = mix(amb * 1.45 + vec3(0.18, 0.24, 0.34), uLightColor * 1.15, warmMix);
  #|  vec3 sky = mix(horizon, zenith, pow(h, 0.48));
  #|  vec3 mie = uLightColor * (0.30 * pow(sunAlign, 12.0) + 1.60 * pow(sunAlign, 96.0) + 7.0 * smoothstep(0.9985, 0.9996, sunAlign));
  #|  vec3 below = mix(horizon, amb * 0.35, smoothstep(0.0, 0.32, -dir.y));
  #|  return dir.y >= 0.0 ? (sky + mie) : (below + mie * exp(-max(-dir.y, 0.0) * 18.0));
  #|}
  #|
  #|// the sky as it reaches the frame: the background strength picks between the
  #|// clear colour and the lit sky
  #|vec3 skyLit(vec3 dir) {
  #|  vec3 baseClear = vec3(0.0020, 0.0031, 0.0060);
  #|  return mix(baseClear, skyTone(dir) * uExposure, uSkyBackground);
  #|}
  #|

///|
const SKY_BG_MAIN : String =
  #|void main() {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec2 ndc = vUv * 2.0 - 1.0;
  #|  float aspect = uViewport.x / max(uViewport.y, 1.0);
  #|  vec3 dir = normalize(forward + right * (ndc.x * aspect / uFocal) + up * (ndc.y / uFocal));
  #|  vec3 lit = skyLit(dir);
  #|  if (uStarField > 0.0) {
  #|    lit = lit + starLight(dir, 1.0, right);
  #|  }
  #|  outColor = vec4(uLinear > 0.5 ? lit : toSrgb(acesFilm(lit)), 1.0);
  #|}

///|
fn sky_bg_fragment_source() -> String {
  SKY_BG_HEAD + SKY_FUNCTIONS + SKY_BG_MAIN
}

///|
const SPACE_TIME_HEAD : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|uniform vec3 uStructureCentre;
  #|uniform float uStructureRadius;
  #|uniform vec3 uMatterAxis;
  #|uniform vec4 uDisk;
  #|uniform vec4 uField;
  #|uniform vec3 uAmbientColor;
  #|uniform float uAmbientIntensity;
  #|uniform vec3 uLightColor;
  #|uniform vec3 uLightPosition;
  #|uniform float uSkyBackground;
  #|uniform float uStarField;
  #|uniform float uExposure;
  #|uniform float uLinear;
  #|uniform sampler2D uProbe;
  #|uniform float uProbeOn;
  #|uniform float uProbeTexel;
  #|out vec4 outColor;
  #|

///|
// light through a space-time structure: each pixel's ray is integrated along a
// null geodesic, meets whatever matter lies in the structure on the way, and
// ends on the scene's own background along the direction it leaves by. A ray
// that never leaves brings nothing back, and that is the black hole
const SPACE_TIME_FUNCTIONS : String =
  #|struct GeodesicRay {
  #|  vec3 p;
  #|  vec3 v;
  #|};
  #|
  #|struct GeodesicTrace {
  #|  vec3 outDir;
  #|  float bend;
  #|  vec3 hitPos;
  #|  int state;
  #|};
  #|
  #|vec3 geodesicAccelerate(vec3 x, float h2) {
  #|  float r2 = dot(x, x);
  #|  return x * (-1.5 * h2 / (r2 * r2 * sqrt(r2)));
  #|}
  #|
  #|GeodesicRay geodesicAdvance(GeodesicRay ray, float h2, float stride) {
  #|  float halfStride = 0.5 * stride;
  #|  vec3 a1 = geodesicAccelerate(ray.p, h2);
  #|  vec3 v2 = ray.v + a1 * halfStride;
  #|  vec3 a2 = geodesicAccelerate(ray.p + ray.v * halfStride, h2);
  #|  vec3 v3 = ray.v + a2 * halfStride;
  #|  vec3 a3 = geodesicAccelerate(ray.p + v2 * halfStride, h2);
  #|  vec3 v4 = ray.v + a3 * stride;
  #|  vec3 a4 = geodesicAccelerate(ray.p + v3 * stride, h2);
  #|  float sixth = stride / 6.0;
  #|  GeodesicRay result;
  #|  result.p = ray.p + sixth * (ray.v + 2.0 * v2 + 2.0 * v3 + v4);
  #|  result.v = ray.v + sixth * (a1 + 2.0 * a2 + 2.0 * a3 + a4);
  #|  return result;
  #|}
  #|
  #|vec3 frameToShapeDir(vec3 o, vec3 dir) {
  #|  float dist = length(o);
  #|  vec3 radial = o / dist;
  #|  float along = dot(dir, radial);
  #|  vec3 tangent = dir - radial * along;
  #|  float sinA = length(tangent);
  #|  if (sinA < 1e-6) {
  #|    return dir;
  #|  }
  #|  float sinP = sinA * sqrt(dist / (dist - 1.0 + sinA * sinA));
  #|  float cosP = sign(along) * sqrt(max(1.0 - sinP * sinP, 0.0));
  #|  return normalize(tangent * (sinP / sinA) + radial * cosP);
  #|}
  #|
  #|GeodesicTrace geodesicTrace(vec3 o, vec3 dir, vec3 n, float rIn, float rOut) {
  #|  vec3 start = frameToShapeDir(o, dir);
  #|  vec3 cross0 = cross(o, start);
  #|  float h2 = dot(cross0, cross0);
  #|  float farOut = max(6.0 * sqrt(h2), 8.0);
  #|  GeodesicRay ray = GeodesicRay(o, start);
  #|  GeodesicTrace result = GeodesicTrace(dir, 0.0, vec3(0.0), 0);
  #|  for (int i = 0; i < 448; i++) {
  #|    float r2 = dot(ray.p, ray.p);
  #|    if (r2 < 1.0) {
  #|      result.state = 1;
  #|      return result;
  #|    }
  #|    if (r2 > farOut * farOut && dot(ray.p, ray.v) > 0.0) {
  #|      break;
  #|    }
  #|    float r = sqrt(r2);
  #|    float kappa = 1.5 * h2 / (r2 * r2);
  #|    float stride = min(0.2 * r, max(0.012, 0.05 / kappa));
  #|    GeodesicRay next = geodesicAdvance(ray, h2, stride);
  #|    float s0 = dot(ray.p, n);
  #|    float s1 = dot(next.p, n);
  #|    if (s0 * s1 < 0.0) {
  #|      vec3 crossing = ray.p + (next.p - ray.p) * (s0 / (s0 - s1));
  #|      float rc = length(crossing);
  #|      if (rc >= rIn && rc <= rOut) {
  #|        result.state = 2;
  #|        result.hitPos = crossing;
  #|        return result;
  #|      }
  #|    }
  #|    ray = next;
  #|  }
  #|  float r2 = dot(ray.p, ray.p);
  #|  float residual = 1.5 * h2 / (r2 * sqrt(r2));
  #|  vec3 outward = ray.p - ray.v * dot(ray.p, ray.v);
  #|  vec3 shapeDir = normalize(ray.v - outward * (residual / max(length(outward), 1e-6)));
  #|  // the sky and the scene are looked up by coordinate direction, as the ray leaves for them: in the frame of the place it stopped they would depend on where that is
  #|  result.outDir = shapeDir;
  #|  result.bend = acos(clamp(dot(dir, result.outDir), -1.0, 1.0));
  #|  return result;
  #|}
  #|
  #|float noise2(float x, float y, float period, float seed) {
  #|  float ix = floor(x);
  #|  float iy = floor(y);
  #|  float fx = x - ix;
  #|  float fy = y - iy;
  #|  float x0 = ix - floor(ix / period) * period;
  #|  float x1 = x0 + (x0 + 1.0 >= period ? 1.0 - period : 1.0);
  #|  float sx = fx * fx * (3.0 - 2.0 * fx);
  #|  float sy = fy * fy * (3.0 - 2.0 * fy);
  #|  float a = hash31(vec3(x0, iy, seed));
  #|  float b = hash31(vec3(x1, iy, seed));
  #|  float c = hash31(vec3(x0, iy + 1.0, seed));
  #|  float d = hash31(vec3(x1, iy + 1.0, seed));
  #|  return mix(mix(a, b, sx), mix(c, d, sx), sy);
  #|}
  #|
  #|float diskBandNoise(float band, float w, float phi, float span, float time, float loopSeconds, float radius) {
  #|  float uBand = exp((band + 0.5) / 12.0 * span);
  #|  float speed = 4.0 / (radius * sqrt(2.0 * uBand * uBand * uBand));
  #|  if (loopSeconds > 0.0) {
  #|    speed = 6.2831853 * max(1.0, floor(speed * loopSeconds / 6.2831853 + 0.5)) / loopSeconds;
  #|  }
  #|  float turn = fract((phi - speed * time) / 6.2831853);
  #|  float y = w * 2.0 + band * 3.7;
  #|  float seed = 1.0 + band * 0.173;
  #|  float coarse = noise2(turn * 6.0, y, 6.0, seed);
  #|  float fine = noise2(turn * 12.0 + 0.37, y * 2.0 + 1.3, 12.0, seed + 0.5);
  #|  return 0.62 * coarse + 0.38 * fine;
  #|}
  #|
  #|vec4 accretionDisk(vec3 pos, vec3 n, vec3 axisA, vec3 axisB, float lm, float camDist, float rIn, float rOut, float time, float loopSeconds, float radius, float temperature) {
  #|  float r = length(pos);
  #|  float omega = 1.0 / sqrt(2.0 * r * r * r);
  #|  float ut = 1.0 / sqrt(max(1.0 - 1.5 / r, 0.05));
  #|  float observer = sqrt(max(1.0 - 1.0 / max(camDist, 1.02), 0.01));
  #|  float shift = min(1.0 / (ut * observer * max(1.0 - omega * lm, 0.05)), 8.0);
  #|  float u = r / rIn;
  #|  float tau = pow(u, -0.75) * pow(max(1.0 - 1.0 / sqrt(u), 0.0), 0.25) / 0.488;
  #|  vec3 planar = pos - n * dot(pos, n);
  #|  float phi = atan(dot(planar, axisB), dot(planar, axisA));
  #|  float span = log(rOut / rIn);
  #|  float w = log(u) / span * 12.0;
  #|  float band = floor(w);
  #|  float blend = smoothstep(0.0, 1.0, w - band);
  #|  float pattern = mix(
  #|    diskBandNoise(band, w, phi, span, time, loopSeconds, radius),
  #|    diskBandNoise(band + 1.0, w, phi, span, time, loopSeconds, radius),
  #|    blend
  #|  );
  #|  float fade = 1.0 - smoothstep(0.9 * rOut, rOut, r);
  #|  float energy = min(pow(tau * shift, 4.0) * mix(1.1, 0.55 + pattern, uField.z) * fade, 4096.0);
  #|  return vec4(blackbody(temperature * tau * shift), energy);
  #|}
  #|

///|
// the scene probe by direction: six square faces in one atlas, three columns
// and two rows, each drawn from the structure's centre along an axis of an
// orthonormal basis with a focal length of one, so the six tile the sphere. A face's own
// right and up are found by the rule the vertex shader that drew it uses: a
// cross by the upright axis, so the basis has no axis upright. The colour is
// what the frame shows there and the alpha says whether anything is there
const SPACE_TIME_PROBE : String =
  #|const vec3 PROBE_A = vec3(0.57735026919, 0.57735026919, 0.57735026919);
  #|const vec3 PROBE_B = vec3(0.70710678118, -0.70710678118, 0.0);
  #|const vec3 PROBE_C = vec3(0.40824829046, 0.40824829046, -0.81649658093);
  #|
  #|vec4 probeSample(vec3 d) {
  #|  float a = dot(d, PROBE_A);
  #|  float b = dot(d, PROBE_B);
  #|  float c = dot(d, PROBE_C);
  #|  float aa = abs(a);
  #|  float ab = abs(b);
  #|  float ac = abs(c);
  #|  vec3 n = PROBE_A * sign(a);
  #|  float face = a > 0.0 ? 0.0 : 1.0;
  #|  if (ab > aa && ab >= ac) {
  #|    n = PROBE_B * sign(b);
  #|    face = b > 0.0 ? 2.0 : 3.0;
  #|  } else if (ac > aa) {
  #|    n = PROBE_C * sign(c);
  #|    face = c > 0.0 ? 4.0 : 5.0;
  #|  }
  #|  vec3 right = normalize(cross(n, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, n);
  #|  vec2 uv = vec2(dot(d, right), dot(d, up)) / max(dot(d, n), 1e-4);
  #|  uv = clamp(vec2(0.5) + 0.5 * uv, uProbeTexel, 1.0 - uProbeTexel);
  #|  return textureLod(uProbe, vec2((mod(face, 3.0) + uv.x) / 3.0, ((1.0 - floor(face / 3.0)) + uv.y) / 2.0), 0.0);
  #|}
  #|

///|
// the scene's indirect light as a table, with the convention of the sky's: sixteen
// azimuths round the light and thirty-two heights, a cell to a direction. A cell takes
// sixteen cosine-weighted directions round its own normal (a fixed spiral, so there is no
// noise) and reads the probe at them; the colour is what the probe shows where it shows
// anything, the exposure it carries divided out, and the alpha the share of the directions
// that found geometry. A frame shades by this table where it reads the sky's
const SCENE_TABLE_HEAD : String =
  #|uniform sampler2D uProbe;
  #|uniform float uProbeTexel;
  #|uniform float uExposure;
  #|in vec2 vUv;
  #|out vec4 outColor;
  #|const float PI = 3.14159265359;

///|
const SCENE_TABLE_MAIN : String =
  #|vec4 sceneCell(vec2 uv) {
  #|  float height = uv.y * 2.0 - 1.0;
  #|  float around = sqrt(max(1.0 - height * height, 0.0));
  #|  float azimuth = (uv.x * 17.0 - 0.5) * 6.28318530718 / 16.0 - PI;
  #|  vec3 n = vec3(around * cos(azimuth), height, around * sin(azimuth));
  #|  vec3 reference = abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
  #|  vec3 tangent = normalize(cross(reference, n));
  #|  vec3 bitangent = cross(n, tangent);
  #|  vec3 sum = vec3(0.0);
  #|  float covered = 0.0;
  #|  for (int i = 0; i < 16; i++) {
  #|    float fi = float(i);
  #|    float cosine = sqrt((fi + 0.5) / 16.0);
  #|    float sine = sqrt(1.0 - cosine * cosine);
  #|    float angle = fi * 2.39996323;
  #|    vec3 direction = tangent * (sine * cos(angle)) + bitangent * (sine * sin(angle)) + n * cosine;
  #|    vec4 scene = probeSample(direction);
  #|    if (scene.a > 1e-4) {
  #|      sum += scene.rgb / scene.a * (1.0 / 16.0);
  #|      covered += 1.0 / 16.0;
  #|    }
  #|  }
  #|  return vec4(sum / max(covered, 1e-4) / max(uExposure, 1e-4), covered);
  #|}
  #|void main() {
  #|  outColor = sceneCell(vUv);
  #|}

///|
const SPACE_TIME_MAIN : String =
  #|void main() {
  #|  vec2 ndc = vUv * 2.0 - 1.0;
  #|  float aspect = uViewport.x / max(uViewport.y, 1.0);
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec3 dir = normalize(forward + right * (ndc.x * aspect / uFocal) + up * (ndc.y / uFocal));
  #|  vec3 n = normalize(uMatterAxis);
  #|  float rIn = uDisk.x;
  #|  float rOut = uDisk.y;
  #|  vec3 raw = (uCameraPosition - uStructureCentre) / uStructureRadius;
  #|  float camDist = max(length(raw), 1.02);
  #|  vec3 o = raw * (camDist / max(length(raw), 1e-6));
  #|  vec3 axisA = normalize(cross(n, abs(n.z) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0)));
  #|  vec3 axisB = cross(n, axisA);
  #|  vec3 start = frameToShapeDir(o, dir);
  #|  vec3 cross0 = cross(o, start);
  #|  float h2 = dot(cross0, cross0);
  #|  float lm = -dot(cross0, n) / sqrt(max(1.0 - h2 / (camDist * camDist * camDist), 0.01));
  #|  float b = sqrt(h2);
  #|  float reach = uField.w / uStructureRadius;
  #|  vec3 outDir = dir;
  #|  float bend = 0.0;
  #|  vec4 disk = vec4(0.0);
  #|  bool captured = false;
  #|  bool hit = false;
  #|  vec3 hitPos = vec3(0.0);
  #|  if (b > reach) {
  #|    // far from the structure the field is weak: the deflection of a straight ray is closed form, four over the impact parameter and its next term, turned in coordinate directions like the traced branch
  #|    vec3 outward = o - start * dot(o, start);
  #|    float deflection = 2.0 / b + 2.9452431 / (b * b);
  #|    outDir = normalize(start - outward * (deflection / max(length(outward), 1e-6)));
  #|    bend = deflection;
  #|  } else {
  #|    GeodesicTrace trace = geodesicTrace(o, dir, n, rIn, rOut);
  #|    captured = trace.state == 1;
  #|    hit = trace.state == 2;
  #|    if (trace.state == 2) {
  #|      hitPos = trace.hitPos;
  #|      disk = accretionDisk(trace.hitPos, n, axisA, axisB, lm, camDist, rIn, rOut, uField.x, uField.y, uStructureRadius, uDisk.z);
  #|    }
  #|    outDir = trace.outDir;
  #|    bend = trace.bend;
  #|  }
  #|  vec3 lit = vec3(0.0);
  #|  if (!captured) {
  #|    float compression = clamp(1.0 / (1.0 + 1.5 * bend / max(b, 0.5)), 0.15, 1.0);
  #|    vec3 toCentre = -o / length(o);
  #|    vec3 radialRaw = toCentre - outDir * dot(toCentre, outDir);
  #|    vec3 radialDir = length(radialRaw) < 1e-5 ? right : radialRaw / length(radialRaw);
  #|    float open = hit ? 0.0 : 1.0;
  #|    // what the scene itself shows along the way out, where the probe holds it; the sky behind it elsewhere
  #|    vec4 scene = uProbeOn > 0.5 ? probeSample(outDir) : vec4(0.0);
  #|    float seen = step(1e-4, scene.a);
  #|    vec3 sceneLit = scene.rgb / max(scene.a, 1e-4);
  #|    lit = (skyLit(outDir) * (1.0 - seen) + sceneLit * seen) * open + (starLight(outDir, compression, radialDir) * (1.0 - seen) * open + disk.rgb * disk.a * uDisk.w) * uExposure;
  #|  }
  #|  outColor = vec4(uLinear > 0.5 ? lit : toSrgb(acesFilm(lit)), 1.0);
  #|  // where the structure stands along this ray: the matter that was hit, else the plane through the centre. The scene's own geometry is drawn first, so what stands nearer than this stays in front and what stands farther gives way to the bent image
  #|  float standZ = dot(uStructureCentre + hitPos * uStructureRadius - uCameraPosition, forward);
  #|  float standDepth = 0.5 + 0.5 * (1.0005002501 - 0.0999749937 / standZ);
  #|  gl_FragDepth = standZ > 1e-6 ? clamp(standDepth, 0.0, 1.0) : 1.0;
  #|}

///|
fn space_time_fragment_source() -> String {
  SPACE_TIME_HEAD +
  SKY_FUNCTIONS +
  SPACE_TIME_FUNCTIONS +
  SPACE_TIME_PROBE +
  SPACE_TIME_MAIN
}

///|
const PRESENT_VERTEX_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|out vec2 vUv;
  #|void main() {
  #|  vec2 p = vec2(float((gl_VertexID << 1) & 2), float(gl_VertexID & 2));
  #|  vUv = p;
  #|  gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
  #|}

///|
const PRESENT_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uSceneColor;
  #|uniform sampler2D uAoTexture;
  #|uniform sampler2D uBloomTexture;
  #|uniform sampler2D uBloomTexture1;
  #|uniform sampler2D uBloomTexture2;
  #|uniform float uAoStrength;
  #|uniform float uBloomStrength;
  #|uniform float uGradeSaturation;
  #|uniform float uGradeContrast;
  #|uniform float uGradeVignette;
  #|uniform float uGradeLift;
  #|uniform float uGradeGamma;
  #|uniform float uGradeGain;
  #|uniform float uGradeTone;
  #|uniform float uLinear;
  #|uniform float uAutoExposure;
  #|out vec4 outColor;
  #|vec3 acesFilm(vec3 x) {
  #|  float a = 2.51;
  #|  float b = 0.03;
  #|  float c = 2.43;
  #|  float d = 0.59;
  #|  float e = 0.14;
  #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + 0.0001), 0.0, 1.0);
  #|}
  #|vec3 toSrgb(vec3 value) {
  #|  vec3 low = value * 12.92;
  #|  vec3 high = 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
  #|  return mix(high, low, lessThanEqual(value, vec3(0.0031308)));
  #|}
  #|void main() {
  #|  vec2 uv = clamp(vUv, 0.001, 0.999);
  #|  vec3 color = texture(uSceneColor, uv).rgb;
  #|  float ao = texture(uAoTexture, uv).r;
  #|  vec3 bloom = texture(uBloomTexture, uv).rgb * 0.5
  #|    + texture(uBloomTexture1, uv).rgb * 0.3
  #|    + texture(uBloomTexture2, uv).rgb * 0.2;
  #|  vec3 graded = color * mix(1.0, ao, uAoStrength) + bloom * uBloomStrength;
  #|  if (uAutoExposure > 0.5) {
  #|    graded *= texture(uAoTexture, vec2(0.5)).r;
  #|  }
  #|  if (uLinear > 0.5) {
  #|    graded = toSrgb(acesFilm(graded));
  #|  }
  #|  if (uGradeTone > 0.5) {
  #|    graded = clamp((graded * (2.51 * graded + vec3(0.03))) / (graded * (2.43 * graded + vec3(0.59)) + vec3(0.14)), 0.0, 1.0);
  #|  }
  #|  if (uGradeLift != 0.0 || uGradeGamma != 1.0 || uGradeGain != 1.0) {
  #|    graded = pow(clamp(graded * uGradeGain + vec3(uGradeLift), 0.0, 1.0), vec3(1.0 / uGradeGamma));
  #|  }
  #|  if (uGradeSaturation != 1.0) {
  #|    float luma = dot(graded, vec3(0.2126, 0.7152, 0.0722));
  #|    graded = mix(vec3(luma), graded, uGradeSaturation);
  #|  }
  #|  if (uGradeContrast != 1.0) {
  #|    graded = clamp((graded - vec3(0.5)) * uGradeContrast + vec3(0.5), 0.0, 1.0);
  #|  }
  #|  if (uGradeVignette > 0.0) {
  #|    float d = distance(uv, vec2(0.5)) * 1.41421356;
  #|    graded *= 1.0 - uGradeVignette * smoothstep(0.4, 1.0, d);
  #|  }
  #|  outColor = vec4(graded, 1.0);
  #|}

///|
const LENS_DEPTH_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform highp sampler2D uDepth;
  #|uniform vec2 uFull;
  #|out vec4 outColor;
  #|float linearDepth(float d) {
  #|  float nearPlane = 0.05;
  #|  float farPlane = 200.0;
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * nearPlane * farPlane) / ((farPlane + nearPlane) - z * (farPlane - nearPlane));
  #|}
  #|float depthAt(ivec2 p) {
  #|  return linearDepth(texelFetch(uDepth, clamp(p, ivec2(0), ivec2(uFull) - 1), 0).r);
  #|}
  #|void main() {
  #|  ivec2 p = ivec2(gl_FragCoord.xy);
  #|  float around = min(
  #|    min(depthAt(p + ivec2(1, 0)), depthAt(p - ivec2(1, 0))),
  #|    min(depthAt(p + ivec2(0, 1)), depthAt(p - ivec2(0, 1)))
  #|  );
  #|  // a texel that straddles a silhouette is resolved at its pixel centre alone while its
  #|  // colour averages every sample: the lens reads it as near as the nearest surface it
  #|  // touches. The view depth over 200 units sits in sixteen bits split over two channels,
  #|  // so that a context without float colour buffers keeps it
  #|  float scaled = clamp(min(depthAt(p), around), 0.0, 200.0) / 200.0 * 65535.0;
  #|  float high = floor(scaled / 256.0);
  #|  outColor = vec4(high / 255.0, (scaled - high * 256.0) / 255.0, 0.0, 1.0);
  #|}

///|
const DOF_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uSource;
  #|uniform sampler2D uLensDepth;
  #|uniform vec2 uFull;
  #|uniform vec2 uHalf;
  #|uniform vec2 uLens;
  #|uniform float uFocal;
  #|out vec4 outColor;
  #|float lensCircle(float z) {
  #|  return uLens.x * uFocal * (uFull.y * 0.5) / uLens.y * abs(1.0 - uLens.y / z);
  #|}
  #|float lensDepth(ivec2 p) {
  #|  vec2 pair = round(texelFetch(uLensDepth, clamp(p, ivec2(0), ivec2(uFull) - 1), 0).rg * 255.0);
  #|  return (pair.x * 256.0 + pair.y) / 65535.0 * 200.0;
  #|}
  #|void main() {
  #|  vec2 point = floor(gl_FragCoord.xy) + 0.5;
  #|  vec2 centre = point * 2.0;
  #|  vec2 uv = point / uHalf;
  #|  // the disc is gathered at half resolution, one lens sample per tap. The texel's colour
  #|  // is the average of the four full-resolution texels under it, so its depth is the
  #|  // nearest the lens reads among them: a texel holding part of a nearer surface is
  #|  // blurred by that surface's disc, whichever of its rows the surface covers
  #|  ivec2 corner = ivec2(centre);
  #|  float depth = min(
  #|    min(lensDepth(corner), lensDepth(corner + ivec2(-1, 0))),
  #|    min(lensDepth(corner + ivec2(0, -1)), lensDepth(corner + ivec2(-1, -1)))
  #|  );
  #|  // no wider than the tap budget covers: beyond it the disc would be a scatter of points
  #|  float radius = min(lensCircle(depth) * 0.5, 7.0);
  #|  vec3 sum = texture(uSource, clamp(uv, 0.001, 0.999)).rgb;
  #|  if (radius > 0.75) {
  #|    int taps = int(clamp(ceil(radius * radius * 1.5), 6.0, 64.0));
  #|    // a golden-angle spiral turned per pixel; each tap is the last one turned by the
  #|    // golden angle again, so the loop carries no trigonometry
  #|    float turn = 6.2831853 * fract(52.9829189 * fract(dot(point, vec2(0.06711056, 0.00583715))));
  #|    vec2 direction = vec2(cos(turn), sin(turn));
  #|    float spread = radius * 2.0 / sqrt(float(taps));
  #|    vec3 total = sum;
  #|    for (int index = 0; index < 64; index++) {
  #|      if (index >= taps) {
  #|        break;
  #|      }
  #|      vec2 offset = direction * (spread * sqrt(float(index) + 0.5));
  #|      // the tap is one texel, colour and depth alike: a filtered colour would carry the
  #|      // far side of a silhouette into a tap whose depth is on the near side
  #|      ivec2 tapTexel = clamp(ivec2(floor(centre + offset)), ivec2(0), ivec2(uFull) - 1);
  #|      float tapDepth = lensDepth(tapTexel);
  #|      // a lens sample's ray is read where it meets the depth it finds: a sharper layer's
  #|      // footprint around this pixel is the smaller, so the sample is drawn in by the
  #|      // ratio of the two discs; a blurrier one is read where it lies. A surface in focus
  #|      // therefore neither bleeds nor takes colour, whatever side of a silhouette its
  #|      // pixel centre falls
  #|      float scale = min(1.0, min(lensCircle(tapDepth) * 0.5, 7.0) / radius);
  #|      ivec2 sampleTexel = clamp(ivec2(floor(centre + offset * scale)), ivec2(0), ivec2(uFull) - 1);
  #|      total += texelFetch(uSource, sampleTexel, 0).rgb;
  #|      direction = vec2(
  #|        direction.x * -0.73736888 - direction.y * 0.67549029,
  #|        direction.x * 0.67549029 + direction.y * -0.73736888
  #|      );
  #|    }
  #|    sum = total / (1.0 + float(taps));
  #|  }
  #|  // premultiplied by its share of the blur: a texel in focus adds nothing to a blurred neighbour
  #|  float blend = clamp(radius * 2.0 - 1.0, 0.0, 1.0);
  #|  outColor = vec4(sum * blend, blend);
  #|}

///|
const PRESENT_LENS_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uSceneColor;
  #|uniform sampler2D uAoTexture;
  #|uniform sampler2D uBloomTexture;
  #|uniform sampler2D uBloomTexture1;
  #|uniform sampler2D uBloomTexture2;
  #|uniform float uAoStrength;
  #|uniform float uBloomStrength;
  #|uniform float uGradeSaturation;
  #|uniform float uGradeContrast;
  #|uniform float uGradeVignette;
  #|uniform float uGradeLift;
  #|uniform float uGradeGamma;
  #|uniform float uGradeGain;
  #|uniform float uGradeTone;
  #|uniform float uLinear;
  #|uniform float uAutoExposure;
  #|uniform sampler2D uDofTexture;
  #|uniform highp sampler2D uDepth;
  #|uniform vec2 uFull;
  #|uniform vec2 uLens;
  #|uniform float uFocal;
  #|out vec4 outColor;
  #|vec3 acesFilm(vec3 x) {
  #|  float a = 2.51;
  #|  float b = 0.03;
  #|  float c = 2.43;
  #|  float d = 0.59;
  #|  float e = 0.14;
  #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + 0.0001), 0.0, 1.0);
  #|}
  #|vec3 toSrgb(vec3 value) {
  #|  vec3 low = value * 12.92;
  #|  vec3 high = 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
  #|  return mix(high, low, lessThanEqual(value, vec3(0.0031308)));
  #|}
  #|float linearDepth(float d) {
  #|  float nearPlane = 0.05;
  #|  float farPlane = 200.0;
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * nearPlane * farPlane) / ((farPlane + nearPlane) - z * (farPlane - nearPlane));
  #|}
  #|float lensCircle(float z) {
  #|  return uLens.x * uFocal * (uFull.y * 0.5) / uLens.y * abs(1.0 - uLens.y / z);
  #|}
  #|void main() {
  #|  vec2 uv = clamp(vUv, 0.001, 0.999);
  #|  vec3 color = texture(uSceneColor, uv).rgb;
  #|  // in focus is a disc under a pixel wide; the blur takes over from there
  #|  float disc = lensCircle(linearDepth(texelFetch(uDepth, ivec2(floor(uv * uFull)), 0).r));
  #|  vec4 gathered = texture(uDofTexture, uv);
  #|  vec3 blurred = gathered.a > 0.0001 ? gathered.rgb / gathered.a : color;
  #|  color = mix(color, blurred, clamp(disc - 1.0, 0.0, 1.0));
  #|  float ao = texture(uAoTexture, uv).r;
  #|  vec3 bloom = texture(uBloomTexture, uv).rgb * 0.5
  #|    + texture(uBloomTexture1, uv).rgb * 0.3
  #|    + texture(uBloomTexture2, uv).rgb * 0.2;
  #|  vec3 graded = color * mix(1.0, ao, uAoStrength) + bloom * uBloomStrength;
  #|  if (uAutoExposure > 0.5) {
  #|    graded *= texture(uAoTexture, vec2(0.5)).r;
  #|  }
  #|  if (uLinear > 0.5) {
  #|    graded = toSrgb(acesFilm(graded));
  #|  }
  #|  if (uGradeTone > 0.5) {
  #|    graded = clamp((graded * (2.51 * graded + vec3(0.03))) / (graded * (2.43 * graded + vec3(0.59)) + vec3(0.14)), 0.0, 1.0);
  #|  }
  #|  if (uGradeLift != 0.0 || uGradeGamma != 1.0 || uGradeGain != 1.0) {
  #|    graded = pow(clamp(graded * uGradeGain + vec3(uGradeLift), 0.0, 1.0), vec3(1.0 / uGradeGamma));
  #|  }
  #|  if (uGradeSaturation != 1.0) {
  #|    float luma = dot(graded, vec3(0.2126, 0.7152, 0.0722));
  #|    graded = mix(vec3(luma), graded, uGradeSaturation);
  #|  }
  #|  if (uGradeContrast != 1.0) {
  #|    graded = clamp((graded - vec3(0.5)) * uGradeContrast + vec3(0.5), 0.0, 1.0);
  #|  }
  #|  if (uGradeVignette > 0.0) {
  #|    float d = distance(uv, vec2(0.5)) * 1.41421356;
  #|    graded *= 1.0 - uGradeVignette * smoothstep(0.4, 1.0, d);
  #|  }
  #|  outColor = vec4(graded, 1.0);
  #|}

///|
const LUMA_DOWN_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uSceneColor;
  #|out vec4 outColor;
  #|void main() {
  #|  vec2 cell = floor(vUv * 16.0);
  #|  float sum = 0.0;
  #|  for (int oy = 0; oy < 4; oy++) {
  #|    for (int ox = 0; ox < 4; ox++) {
  #|      vec2 sampleUv = (cell * 4.0 + vec2(float(ox), float(oy)) + 0.5) / 64.0;
  #|      vec3 rgb = max(texture(uSceneColor, sampleUv).rgb, vec3(0.0));
  #|      float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
  #|      sum += log(max(luma, 1e-4));
  #|    }
  #|  }
  #|  outColor = vec4(sum / 16.0, 0.0, 0.0, 1.0);
  #|}

///|
const LUMA_AVG_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uLumaDown;
  #|uniform float uExposure;
  #|uniform float uAutoExposure;
  #|out vec4 outColor;
  #|void main() {
  #|  float sum = 0.0;
  #|  for (int y = 0; y < 16; y++) {
  #|    for (int x = 0; x < 16; x++) {
  #|      sum += texelFetch(uLumaDown, ivec2(x, y), 0).r;
  #|    }
  #|  }
  #|  float avgLuma = exp(sum / 256.0);
  #|  float target = 0.18 * uExposure;
  #|  float autoGain = clamp(target / max(avgLuma, 1e-4), 0.125, 8.0);
  #|  float gain = mix(1.0, autoGain, uAutoExposure);
  #|  outColor = vec4(gain, avgLuma, 0.0, 1.0);
  #|}

///|
const LINE_VERTEX_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 aPosition;
  #|layout(location = 1) in vec3 aOther;
  #|layout(location = 2) in vec2 aUv;
  #|layout(location = 3) in vec4 aModel0;
  #|layout(location = 4) in vec4 aModel1;
  #|layout(location = 5) in vec4 aModel2;
  #|layout(location = 6) in vec4 aModel3;
  #|layout(location = 10) in vec4 aColour;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|uniform vec2 uJitter;
  #|uniform vec4 uLens;
  #|uniform float uLineWidth;
  #|out vec4 vColour;
  #|void main() {
  #|  mat4 model = mat4(aModel0, aModel1, aModel2, aModel3);
  #|  vec3 worldP = (model * vec4(aPosition, 1.0)).xyz;
  #|  vec3 worldQ = (model * vec4(aOther, 1.0)).xyz;
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec3 relP = worldP - uCameraPosition;
  #|  vec3 relQ = worldQ - uCameraPosition;
  #|  vec3 camP = vec3(dot(relP, right), dot(relP, up), dot(relP, forward));
  #|  vec3 camQ = vec3(dot(relQ, right), dot(relQ, up), dot(relQ, forward));
  #|  float nearPlane = 0.05;
  #|  float farPlane = 200.0;
  #|  vColour = aColour;
  #|  if (camP.z < nearPlane && camQ.z < nearPlane) {
  #|    gl_Position = vec4(0.0, 0.0, 2.0, 1.0);
  #|    return;
  #|  }
  #|  if (camP.z < nearPlane) {
  #|    float alpha = (nearPlane - camP.z) / max(camQ.z - camP.z, 1e-6);
  #|    camP = mix(camP, camQ, alpha);
  #|  } else if (camQ.z < nearPlane) {
  #|    float alpha = (nearPlane - camQ.z) / max(camP.z - camQ.z, 1e-6);
  #|    camQ = mix(camQ, camP, alpha);
  #|  }
  #|  float aspect = uViewport.x / uViewport.y;
  #|  float depthP = ((farPlane + nearPlane) / (farPlane - nearPlane)) * camP.z - (2.0 * farPlane * nearPlane / (farPlane - nearPlane));
  #|  float depthQ = ((farPlane + nearPlane) / (farPlane - nearPlane)) * camQ.z - (2.0 * farPlane * nearPlane / (farPlane - nearPlane));
  #|  vec4 clipP = vec4(camP.x * uFocal / aspect, camP.y * uFocal, depthP, camP.z);
  #|  vec4 clipQ = vec4(camQ.x * uFocal / aspect, camQ.y * uFocal, depthQ, camQ.z);
  #|  clipP.xy += uJitter * 2.0 / uViewport * camP.z + uLens.xy * (camP.z - uLens.z) * uFocal / uLens.z * vec2(1.0 / aspect, 1.0);
  #|  clipQ.xy += uJitter * 2.0 / uViewport * camQ.z + uLens.xy * (camQ.z - uLens.z) * uFocal / uLens.z * vec2(1.0 / aspect, 1.0);
  #|  vec2 screenP = (clipP.xy / clipP.w) * (0.5 * uViewport);
  #|  vec2 screenQ = (clipQ.xy / clipQ.w) * (0.5 * uViewport);
  #|  vec2 diff = screenQ - screenP;
  #|  float segLen = length(diff);
  #|  vec2 dir = segLen > 1e-4 ? diff / segLen : vec2(1.0, 0.0);
  #|  vec2 perp = vec2(-dir.y, dir.x);
  #|  float widthPx = max(uLineWidth, 0.5);
  #|  clipP.xy += perp * (aUv.y * widthPx / uViewport) * clipP.w;
  #|  gl_Position = clipP;
  #|}

///|
const LINE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec4 vColour;
  #|uniform vec3 uBaseColor;
  #|uniform float uEmissive;
  #|uniform float uExposure;
  #|uniform float uOpacity;
  #|uniform int uOpacityMode;
  #|uniform float uLinear;
  #|uniform float uColoured;
  #|out vec4 outColor;
  #|vec3 acesFilm(vec3 x) {
  #|  float a = 2.51;
  #|  float b = 0.03;
  #|  float c = 2.43;
  #|  float d = 0.59;
  #|  float e = 0.14;
  #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + 0.0001), 0.0, 1.0);
  #|}
  #|vec3 toSrgb(vec3 value) {
  #|  vec3 low = value * 12.92;
  #|  vec3 high = 1.055 * pow(max(value, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055;
  #|  return mix(high, low, lessThanEqual(value, vec3(0.0031308)));
  #|}
  #|void main() {
  #|  if (uOpacityMode == 2 && uOpacity < 0.5) {
  #|    discard;
  #|  }
  #|  vec3 base = uBaseColor * mix(vec3(1.0), vColour.rgb, uColoured);
  #|  vec3 lit = base * (1.0 + uEmissive) * uExposure;
  #|  vec3 surface = uLinear > 0.5 ? lit : toSrgb(acesFilm(lit));
  #|  if (uOpacityMode == 3) {
  #|    outColor = vec4(surface * uOpacity, 1.0);
  #|  } else {
  #|    float alpha = uOpacityMode == 1 ? 1.0 : uOpacity;
  #|    outColor = vec4(surface, alpha);
  #|  }
  #|}

///|
const BLOOM_EXTRACT_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uScene;
  #|uniform float uThreshold;
  #|out vec4 outColor;
  #|void main() {
  #|  vec2 uv = clamp(vUv, 0.001, 0.999);
  #|  vec3 color = texture(uScene, uv).rgb;
  #|  float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
  #|  float excess = max(luminance - uThreshold, 0.0);
  #|  outColor = vec4(color * (excess / max(luminance, 0.0001)), 1.0);
  #|}

///|
const BLOOM_BLUR_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uBloom;
  #|uniform vec2 uDirection;
  #|out vec4 outColor;
  #|void main() {
  #|  vec2 uv = clamp(vUv, 0.001, 0.999);
  #|  vec3 sum = texture(uBloom, uv).rgb * 0.227027;
  #|  sum += texture(uBloom, clamp(uv + uDirection, 0.001, 0.999)).rgb * 0.1945946;
  #|  sum += texture(uBloom, clamp(uv - uDirection, 0.001, 0.999)).rgb * 0.1945946;
  #|  sum += texture(uBloom, clamp(uv + uDirection * 2.0, 0.001, 0.999)).rgb * 0.1216216;
  #|  sum += texture(uBloom, clamp(uv - uDirection * 2.0, 0.001, 0.999)).rgb * 0.1216216;
  #|  sum += texture(uBloom, clamp(uv + uDirection * 3.0, 0.001, 0.999)).rgb * 0.054054;
  #|  sum += texture(uBloom, clamp(uv - uDirection * 3.0, 0.001, 0.999)).rgb * 0.054054;
  #|  sum += texture(uBloom, clamp(uv + uDirection * 4.0, 0.001, 0.999)).rgb * 0.016216;
  #|  sum += texture(uBloom, clamp(uv - uDirection * 4.0, 0.001, 0.999)).rgb * 0.016216;
  #|  outColor = vec4(sum, 1.0);
  #|}

///|
const BLOOM_DOWNSAMPLE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uSource;
  #|uniform vec2 uTexel;
  #|out vec4 outColor;
  #|void main() {
  #|  vec2 uv = clamp(vUv, 0.001, 0.999);
  #|  vec2 offset = uTexel * 0.5;
  #|  vec3 sum = texture(uSource, clamp(uv + vec2(-offset.x, offset.y), 0.001, 0.999)).rgb;
  #|  sum += texture(uSource, clamp(uv + vec2(offset.x, offset.y), 0.001, 0.999)).rgb;
  #|  sum += texture(uSource, clamp(uv + vec2(-offset.x, -offset.y), 0.001, 0.999)).rgb;
  #|  sum += texture(uSource, clamp(uv + vec2(offset.x, -offset.y), 0.001, 0.999)).rgb;
  #|  outColor = vec4(sum * 0.25, 1.0);
  #|}

///|
const AO_BLUR_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uAo;
  #|uniform vec2 uTexel;
  #|out vec4 outColor;
  #|void main() {
  #|  vec2 uv = clamp(vUv, 0.001, 0.999);
  #|  float sum = texture(uAo, uv).r * 0.25;
  #|  sum += texture(uAo, clamp(uv + vec2(uTexel.x, 0.0), 0.001, 0.999)).r * 0.125;
  #|  sum += texture(uAo, clamp(uv - vec2(uTexel.x, 0.0), 0.001, 0.999)).r * 0.125;
  #|  sum += texture(uAo, clamp(uv + vec2(0.0, uTexel.y), 0.001, 0.999)).r * 0.125;
  #|  sum += texture(uAo, clamp(uv - vec2(0.0, uTexel.y), 0.001, 0.999)).r * 0.125;
  #|  sum += texture(uAo, clamp(uv + uTexel, 0.001, 0.999)).r * 0.0625;
  #|  sum += texture(uAo, clamp(uv - uTexel, 0.001, 0.999)).r * 0.0625;
  #|  sum += texture(uAo, clamp(uv + vec2(uTexel.x, -uTexel.y), 0.001, 0.999)).r * 0.0625;
  #|  sum += texture(uAo, clamp(uv + vec2(-uTexel.x, uTexel.y), 0.001, 0.999)).r * 0.0625;
  #|  outColor = vec4(vec3(sum), 1.0);
  #|}

///|
const ACCUM_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uScene;
  #|uniform float uWeight;
  #|out vec4 outColor;
  #|void main() {
  #|  outColor = vec4(texture(uScene, vUv).rgb * uWeight, uWeight);
  #|}

///|
const AO_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uDepth;
  #|uniform vec2 uSize;
  #|uniform float uAspect;
  #|uniform float uFocal;
  #|uniform float uRadius;
  #|out vec4 outColor;
  #|float linear_depth(float d) {
  #|  float near_plane = 0.05;
  #|  float far_plane = 200.0;
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * near_plane * far_plane) / ((far_plane + near_plane) - z * (far_plane - near_plane));
  #|}
  #|vec3 view_point(vec2 uv, float d) {
  #|  float z = linear_depth(d);
  #|  vec2 ndc = uv * 2.0 - 1.0;
  #|  return vec3(ndc.x * uAspect * z / uFocal, ndc.y * z / uFocal, z);
  #|}
  #|float hash_rotation(vec2 p) {
  #|  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
  #|}
  #|ivec2 clamp_pixel(ivec2 p) {
  #|  return clamp(p, ivec2(0), ivec2(uSize) - ivec2(1));
  #|}
  #|float fetch_depth(ivec2 p) {
  #|  return texelFetch(uDepth, clamp_pixel(p), 0).r;
  #|}
  #|vec3 tap_point(ivec2 p, float fallback_d) {
  #|  ivec2 clamped = clamp_pixel(p);
  #|  float d = fetch_depth(clamped);
  #|  vec2 uv = (vec2(clamped) + 0.5) / uSize;
  #|  return view_point(uv, d >= 0.9999 ? fallback_d : d);
  #|}
  #|vec3 view_normal(ivec2 px, float d) {
  #|  vec3 plus = tap_point(px + ivec2(1, 1), d);
  #|  vec3 minus = tap_point(px - ivec2(1, 1), d);
  #|  vec3 cross_a = tap_point(px + ivec2(1, -1), d);
  #|  vec3 cross_b = tap_point(px - ivec2(1, -1), d);
  #|  vec3 normal = normalize(cross(plus - minus, cross_a - cross_b));
  #|  if (any(isnan(normal)) || any(isinf(normal))) {
  #|    normal = vec3(0.0, 0.0, -1.0);
  #|  }
  #|  if (normal.z > 0.0) {
  #|    normal = -normal;
  #|  }
  #|  return normal;
  #|}
  #|void main() {
  #|  ivec2 px = clamp_pixel(ivec2(round(vUv * uSize)));
  #|  float d = fetch_depth(px);
  #|  if (d >= 0.9999) {
  #|    outColor = vec4(1.0);
  #|    return;
  #|  }
  #|  vec2 uv = (vec2(px) + 0.5) / uSize;
  #|  vec3 center = view_point(uv, d);
  #|  vec3 normal = view_normal(px, d);
  #|  float angle = hash_rotation(gl_FragCoord.xy) * 6.2831853;
  #|  float occlusion = 0.0;
  #|  for (int i = 0; i < 24; i++) {
  #|    float fi = float(i);
  #|    float a = angle + fi * 2.3999632;
  #|    float r = sqrt((fi + 0.5) / 24.0) * uRadius;
  #|    vec2 offset = vec2(
  #|      cos(a) * r * uFocal / (uAspect * center.z) * 0.5,
  #|      sin(a) * r * uFocal / center.z * 0.5
  #|    );
  #|    ivec2 sample_px = px + ivec2(round(offset * uSize));
  #|    float sd = fetch_depth(sample_px);
  #|    if (sd < 0.9999) {
  #|      vec2 suv = (vec2(clamp_pixel(sample_px)) + 0.5) / uSize;
  #|      vec3 sample_point = view_point(suv, sd);
  #|      vec3 delta = sample_point - center;
  #|      float sample_distance = length(delta);
  #|      float bias = 0.03 + center.z * 0.003;
  #|      if (sample_distance < uRadius && dot(delta, normal) > bias) {
  #|        occlusion += 1.0 - sample_distance / uRadius;
  #|      }
  #|    }
  #|  }
  #|  float ao = clamp(1.0 - occlusion / 8.0, 0.0, 1.0);
  #|  outColor = vec4(vec3(ao), 1.0);
  #|}

///|
const SHADOW_VERTEX_HEAD : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 aPosition;
  #|layout(location = 3) in vec4 aModel0;
  #|layout(location = 4) in vec4 aModel1;
  #|layout(location = 5) in vec4 aModel2;
  #|layout(location = 6) in vec4 aModel3;
  #|layout(location = 11) in vec4 aBones;
  #|layout(location = 12) in vec4 aWeights;
  #|uniform highp sampler2D uBones;
  #|uniform mat4 uLightVP;
  #|uniform int uBoneBase;

///|
const SHADOW_VERTEX_MAIN : String =
  #|void main() {
  #|  mat4 model = mat4(aModel0, aModel1, aModel2, aModel3);
  #|  vec3 position = aPosition;
  #|  if (uBoneBase >= 0) {
  #|    position = (skinMatrix(uBoneBase) * vec4(aPosition, 1.0)).xyz;
  #|  }
  #|  vec3 world = (model * vec4(position, 1.0)).xyz;
  #|  gl_Position = uLightVP * vec4(world, 1.0);
  #|}

///|
const SHADOW_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|void main() {}

///|
extern "js" fn webgl2_context(canvas : JsValue) -> JsValue =
  #| (canvas) => canvas.getContext("webgl2", { alpha: false, antialias: true, preserveDrawingBuffer: false, powerPreference: "high-performance" })

///|
extern "js" fn webgl2_finish_async(canvas : JsObject) -> JsPromise[JsValue] =
  #| (canvas) => new Promise((resolve) => requestAnimationFrame(() => resolve(undefined)))

///|
extern "js" fn gl_const(gl : Gl, name : String) -> Int32 =
  #| (gl, name) => gl[name]

///|
extern "js" fn gl_create_shader(gl : Gl, shader_type : Int32) -> GlShader =
  #| (gl, shaderType) => gl.createShader(shaderType)

///|
extern "js" fn gl_shader_source(
  gl : Gl,
  shader : GlShader,
  source : String,
) -> Unit =
  #| (gl, shader, source) => gl.shaderSource(shader, source)

///|
extern "js" fn gl_compile_shader(gl : Gl, shader : GlShader) -> Unit =
  #| (gl, shader) => gl.compileShader(shader)

///|
extern "js" fn gl_get_shader_parameter(
  gl : Gl,
  shader : GlShader,
  parameter : Int32,
) -> Bool =
  #| (gl, shader, parameter) => gl.getShaderParameter(shader, parameter)

///|
extern "js" fn gl_get_shader_info_log(gl : Gl, shader : GlShader) -> String =
  #| (gl, shader) => gl.getShaderInfoLog(shader)

///|
extern "js" fn gl_delete_shader(gl : Gl, shader : GlShader) -> Unit =
  #| (gl, shader) => gl.deleteShader(shader)

///|
extern "js" fn gl_create_program(gl : Gl) -> GlProgram =
  #| (gl) => gl.createProgram()

///|
extern "js" fn gl_attach_shader(
  gl : Gl,
  program : GlProgram,
  shader : GlShader,
) -> Unit =
  #| (gl, program, shader) => gl.attachShader(program, shader)

///|
extern "js" fn gl_link_program(gl : Gl, program : GlProgram) -> Unit =
  #| (gl, program) => gl.linkProgram(program)

///|
extern "js" fn gl_get_program_parameter(
  gl : Gl,
  program : GlProgram,
  parameter : Int32,
) -> Bool =
  #| (gl, program, parameter) => gl.getProgramParameter(program, parameter)

///|
extern "js" fn gl_get_program_info_log(gl : Gl, program : GlProgram) -> String =
  #| (gl, program) => gl.getProgramInfoLog(program)

///|
extern "js" fn gl_get_uniform_location(
  gl : Gl,
  program : GlProgram,
  name : String,
) -> JsValue =
  #| (gl, program, name) => gl.getUniformLocation(program, name)

///|
extern "js" fn gl_create_vao(gl : Gl) -> GlVao =
  #| (gl) => gl.createVertexArray()

///|
extern "js" fn gl_bind_vao(gl : Gl, vao : JsValue) -> Unit =
  #| (gl, vao) => gl.bindVertexArray(vao)

///|
extern "js" fn gl_create_buffer(gl : Gl) -> GlBuffer =
  #| (gl) => gl.createBuffer()

///|
extern "js" fn gl_bind_buffer(
  gl : Gl,
  target : Int32,
  buffer : JsValue,
) -> Unit =
  #| (gl, target, buffer) => gl.bindBuffer(target, buffer)

///|
extern "js" fn gl_buffer_sub_data_float(
  gl : Gl,
  target : Int32,
  offset : Int32,
  data : JsFloat32Array,
) -> Unit =
  #| (gl, target, offset, data) => gl.bufferSubData(target, offset, data)

///|
extern "js" fn gl_buffer_data_float(
  gl : Gl,
  target : Int32,
  data : JsFloat32Array,
  usage : Int32,
) -> Unit =
  #| (gl, target, data, usage) => gl.bufferData(target, data, usage)

///|
extern "js" fn gl_buffer_data_u32(
  gl : Gl,
  target : Int32,
  data : JsUint32Array,
  usage : Int32,
) -> Unit =
  #| (gl, target, data, usage) => gl.bufferData(target, data, usage)

///|
extern "js" fn gl_enable_vertex_attrib_array(gl : Gl, index : Int32) -> Unit =
  #| (gl, index) => gl.enableVertexAttribArray(index)

///|
extern "js" fn gl_vertex_attrib_pointer(
  gl : Gl,
  index : Int32,
  size : Int32,
  value_type : Int32,
  normalized : Bool,
  stride : Int32,
  offset : Int32,
) -> Unit =
  #| (gl, index, size, valueType, normalized, stride, offset) => gl.vertexAttribPointer(index, size, valueType, normalized, stride, offset)

///|
extern "js" fn gl_create_texture(gl : Gl) -> GlTexture =
  #| (gl) => gl.createTexture()

///|
extern "js" fn gl_active_texture(gl : Gl, texture : Int32) -> Unit =
  #| (gl, texture) => gl.activeTexture(texture)

///|
extern "js" fn gl_bind_texture(
  gl : Gl,
  target : Int32,
  texture : JsValue,
) -> Unit =
  #| (gl, target, texture) => gl.bindTexture(target, texture)

///|
extern "js" fn f32_words_view(array : JsFloat32Array) -> JsUint32Array =
  #| (array) => new Uint32Array(array.buffer, array.byteOffset, array.length)

///|
// a word of a packed array as an unsigned 32-bit number
extern "js" fn f32_set_array(target : JsFloat32Array, source : JsValue) -> Unit =
  #| (target, source) => target.set(source)

///|
extern "js" fn js_u32_at(value : JsValue, index : Int32) -> UInt32 =
  #| (value, index) => value[index] >>> 0

///|
extern "js" fn gl_tex_image_2d_depth(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, null)

///|
extern "js" fn gl_tex_image_2d_rgba(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType, pixels) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, pixels)

///|
extern "js" fn gl_tex_image_3d(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  depth : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, depth, border, format, pixelType, pixels) => gl.texImage3D(target, level, internalFormat, width, height, depth, border, format, pixelType, pixels)

///|
extern "js" fn gl_tex_sub_image_3d(
  gl : Gl,
  target : Int32,
  level : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  width : Int32,
  height : Int32,
  depth : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (gl, target, level, x, y, z, width, height, depth, format, pixelType, pixels) => gl.texSubImage3D(target, level, x, y, z, width, height, depth, format, pixelType, pixels)

///|
extern "js" fn gl_pixel_storei(
  gl : Gl,
  parameter : Int32,
  value : Int32,
) -> Unit =
  #| (gl, parameter, value) => gl.pixelStorei(parameter, value)

///|
extern "js" fn gl_read_pixel_sync(gl : Gl, target : GlFramebuffer) -> Unit =
  #| (gl, target) => {
  #|   gl.bindFramebuffer(gl.READ_FRAMEBUFFER, target);
  #|   gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array(4));
  #|   gl.bindFramebuffer(gl.READ_FRAMEBUFFER, null);
  #| }

///|
extern "js" fn gl_tex_image_2d_null(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, null)

///|
extern "js" fn gl_colour_buffer_float(gl : Gl) -> Bool =
  #| (gl) => Boolean(gl.getExtension("EXT_color_buffer_float") || gl.getExtension("EXT_color_buffer_half_float"))

///|
extern "js" fn gl_tex_image_2d_float_null(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, border, format, pixelType) => gl.texImage2D(target, level, internalFormat, width, height, border, format, pixelType, null)

///|
extern "js" fn gl_tex_sub_image_2d_float(
  gl : Gl,
  target : Int32,
  level : Int32,
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
  format : Int32,
  pixel_type : Int32,
  pixels : JsFloat32Array,
) -> Unit =
  #| (gl, target, level, x, y, width, height, format, pixelType, pixels) => gl.texSubImage2D(target, level, x, y, width, height, format, pixelType, pixels)

///|
extern "js" fn gl_tex_parameteri(
  gl : Gl,
  target : Int32,
  parameter : Int32,
  value : Int32,
) -> Unit =
  #| (gl, target, parameter, value) => gl.texParameteri(target, parameter, value)

///|
extern "js" fn gl_blit_framebuffer(
  gl : Gl,
  src_x0 : Int32,
  src_y0 : Int32,
  src_x1 : Int32,
  src_y1 : Int32,
  dst_x0 : Int32,
  dst_y0 : Int32,
  dst_x1 : Int32,
  dst_y1 : Int32,
  mask : Int32,
  filter : Int32,
) -> Unit =
  #| (gl, sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1, mask, filter) => gl.blitFramebuffer(sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1, mask, filter)

///|
extern "js" fn gl_create_framebuffer(gl : Gl) -> GlFramebuffer =
  #| (gl) => gl.createFramebuffer()

///|
extern "js" fn gl_bind_framebuffer(
  gl : Gl,
  target : Int32,
  framebuffer : JsValue,
) -> Unit =
  #| (gl, target, framebuffer) => gl.bindFramebuffer(target, framebuffer)

///|
extern "js" fn gl_framebuffer_texture_2d(
  gl : Gl,
  target : Int32,
  attachment : Int32,
  textarget : Int32,
  texture : JsValue,
  level : Int32,
) -> Unit =
  #| (gl, target, attachment, textarget, texture, level) => gl.framebufferTexture2D(target, attachment, textarget, texture, level)

///|
extern "js" fn gl_tex_image_3d_depth(
  gl : Gl,
  target : Int32,
  level : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
  depth : Int32,
  border : Int32,
  format : Int32,
  pixel_type : Int32,
) -> Unit =
  #| (gl, target, level, internalFormat, width, height, depth, border, format, pixelType) => gl.texImage3D(target, level, internalFormat, width, height, depth, border, format, pixelType, null)

///|
extern "js" fn gl_framebuffer_texture_layer(
  gl : Gl,
  target : Int32,
  attachment : Int32,
  texture : JsValue,
  level : Int32,
  layer : Int32,
) -> Unit =
  #| (gl, target, attachment, texture, level, layer) => gl.framebufferTextureLayer(target, attachment, texture, level, layer)

///|
extern "js" fn gl_anisotropy_extension(gl : Gl) -> JsValue =
  #| (gl) => gl.getExtension("EXT_texture_filter_anisotropic")

///|
extern "js" fn gl_max_anisotropy(gl : Gl, extension : JsValue) -> Int32 =
  #| (gl, extension) => gl.getParameter(extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT)

///|
extern "js" fn gl_tex_max_anisotropy(
  gl : Gl,
  target : Int32,
  extension : JsValue,
  level : Int32,
) -> Unit =
  #| (gl, target, extension, level) => gl.texParameterf(target, extension.TEXTURE_MAX_ANISOTROPY_EXT, level)

///|
extern "js" fn gl_draw_buffers(gl : Gl, buffers : JsArray) -> Unit =
  #| (gl, buffers) => gl.drawBuffers(buffers)

///|
extern "js" fn gl_read_buffer(gl : Gl, mode : Int32) -> Unit =
  #| (gl, mode) => gl.readBuffer(mode)

///|
extern "js" fn gl_check_framebuffer_status(gl : Gl, target : Int32) -> Int32 =
  #| (gl, target) => gl.checkFramebufferStatus(target)

///|
extern "js" fn gl_create_renderbuffer(gl : Gl) -> JsValue =
  #| (gl) => gl.createRenderbuffer()

///|
extern "js" fn gl_bind_renderbuffer(
  gl : Gl,
  target : Int32,
  renderbuffer : JsValue,
) -> Unit =
  #| (gl, target, renderbuffer) => gl.bindRenderbuffer(target, renderbuffer)

///|
extern "js" fn gl_renderbuffer_storage_multisample(
  gl : Gl,
  target : Int32,
  samples : Int32,
  internal_format : Int32,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (gl, target, samples, internalFormat, width, height) => gl.renderbufferStorageMultisample(target, samples, internalFormat, width, height)

///|
extern "js" fn gl_framebuffer_renderbuffer(
  gl : Gl,
  target : Int32,
  attachment : Int32,
  renderbuffer_target : Int32,
  renderbuffer : JsValue,
) -> Unit =
  #| (gl, target, attachment, renderbufferTarget, renderbuffer) => gl.framebufferRenderbuffer(target, attachment, renderbufferTarget, renderbuffer)

///|
extern "js" fn gl_draw_arrays(
  gl : Gl,
  mode : Int32,
  first : Int32,
  count : Int32,
) -> Unit =
  #| (gl, mode, first, count) => gl.drawArrays(mode, first, count)

///|
extern "js" fn gl_get_extension(gl : Gl, name : String) -> JsValue =
  #| (gl, name) => gl.getExtension(name)

///|
extern "js" fn gl_get_parameter(gl : Gl, parameter : Int32) -> JsValue =
  #| (gl, parameter) => gl.getParameter(parameter)

///|
extern "js" fn gl_enable(gl : Gl, capability : Int32) -> Unit =
  #| (gl, capability) => gl.enable(capability)

///|
extern "js" fn gl_disable(gl : Gl, capability : Int32) -> Unit =
  #| (gl, capability) => gl.disable(capability)

///|
extern "js" fn gl_depth_func(gl : Gl, comparator : Int32) -> Unit =
  #| (gl, comparator) => gl.depthFunc(comparator)

///|
extern "js" fn gl_clear_depth(gl : Gl, depth : Float) -> Unit =
  #| (gl, depth) => gl.clearDepth(depth)

///|
extern "js" fn gl_clear_color(
  gl : Gl,
  red : Float,
  green : Float,
  blue : Float,
  alpha : Float,
) -> Unit =
  #| (gl, red, green, blue, alpha) => gl.clearColor(red, green, blue, alpha)

///|
extern "js" fn gl_viewport(
  gl : Gl,
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (gl, x, y, width, height) => gl.viewport(x, y, width, height)

///|
extern "js" fn gl_clear(gl : Gl, mask : Int32) -> Unit =
  #| (gl, mask) => gl.clear(mask)

///|
extern "js" fn gl_use_program(gl : Gl, program : GlProgram) -> Unit =
  #| (gl, program) => gl.useProgram(program)

///|
extern "js" fn gl_uniform_matrix4fv(
  gl : Gl,
  location : JsValue,
  transpose : Bool,
  value : JsFloat32Array,
) -> Unit =
  #| (gl, location, transpose, value) => gl.uniformMatrix4fv(location, transpose, value)

///|
extern "js" fn gl_uniform3fv(
  gl : Gl,
  location : JsValue,
  value : JsValue,
) -> Unit =
  #| (gl, location, value) => gl.uniform3fv(location, value)

///|
extern "js" fn gl_uniform4f(
  gl : Gl,
  location : JsValue,
  x : Float,
  y : Float,
  z : Float,
  w : Float,
) -> Unit =
  #| (gl, location, x, y, z, w) => gl.uniform4f(location, x, y, z, w)

///|
extern "js" fn gl_uniform2f(
  gl : Gl,
  location : JsValue,
  x : Float,
  y : Float,
) -> Unit =
  #| (gl, location, x, y) => gl.uniform2f(location, x, y)

///|
extern "js" fn gl_uniform1f(gl : Gl, location : JsValue, value : Float) -> Unit =
  #| (gl, location, value) => gl.uniform1f(location, value)

///|
extern "js" fn gl_uniform1i(gl : Gl, location : JsValue, value : Int32) -> Unit =
  #| (gl, location, value) => gl.uniform1i(location, value)

///|
extern "js" fn gl_depth_mask(gl : Gl, flag : Bool) -> Unit =
  #| (gl, flag) => gl.depthMask(flag)

///|
extern "js" fn gl_blend_func(
  gl : Gl,
  source : Int32,
  destination : Int32,
) -> Unit =
  #| (gl, source, destination) => gl.blendFunc(source, destination)

///|
extern "js" fn gl_polygon_offset(
  gl : Gl,
  factor : Float,
  units : Float,
) -> Unit =
  #| (gl, factor, units) => gl.polygonOffset(factor, units)

///|
extern "js" fn gl_vertex_attrib_divisor(
  gl : Gl,
  index : Int32,
  divisor : Int32,
) -> Unit =
  #| (gl, index, divisor) => gl.vertexAttribDivisor(index, divisor)

///|
extern "js" fn gl_draw_elements_instanced(
  gl : Gl,
  mode : Int32,
  count : Int32,
  element_type : Int32,
  offset : Int32,
  instance_count : Int32,
) -> Unit =
  #| (gl, mode, count, elementType, offset, instanceCount) => gl.drawElementsInstanced(mode, count, elementType, offset, instanceCount)

///|
extern "js" fn gl_delete_vertex_array(gl : Gl, vao : GlVao) -> Unit =
  #| (gl, vao) => gl.deleteVertexArray(vao)

///|
extern "js" fn gl_delete_buffer(gl : Gl, buffer : GlBuffer) -> Unit =
  #| (gl, buffer) => gl.deleteBuffer(buffer)

///|
extern "js" fn gl_delete_texture(gl : Gl, texture : GlTexture) -> Unit =
  #| (gl, texture) => gl.deleteTexture(texture)

///|
extern "js" fn gl_read_pixel(gl : Gl, out : JsUint8Array) -> Unit =
  #| (gl, out) => gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, out)

///|
extern "js" fn gl_get_error(gl : Gl) -> Int32 =
  #| (gl) => gl.getError()

///|
extern "js" fn gl_fence(gl : Gl) -> JsValue =
  #| (gl) => gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0)

///|
extern "js" fn gl_fence_pending(gl : Gl, fence : JsValue) -> Bool =
  #| (gl, fence) => gl.clientWaitSync(fence, 0, 0) === gl.TIMEOUT_EXPIRED

///|
extern "js" fn gl_delete_fence(gl : Gl, fence : JsValue) -> Unit =
  #| (gl, fence) => gl.deleteSync(fence)

///|
priv struct GpuMesh {
  vao : GlVao
  vertex_buffer : GlBuffer
  index_buffer : GlBuffer
  vertex_count : Int32
  index_count : Int32
  index_source : JsValue
  mut digest : String
  mut coloured : Bool
  is_lines : Bool
  half : (Float, Float, Float)
}

///|
priv struct GlInstance {
  vao : GlVao
  buffer : GlBuffer
  count : Int32
  mut snapshot : String
}

///|
priv struct GlVolumeVariant {
  flags : Int32
  program : GlProgram
  uniforms : JsObject
}

///|
priv struct GlRenderer {
  canvas : JsObject
  gl : Gl
  // the main program of the frame and its uniform locations; the four programs by
  // the two defines, the lean one first
  mut program : GlProgram
  main_variants : FixedArray[MainVariant?]
  mut line_program : GlProgram?
  mut line_uniforms : JsObject?
  mut frame_linear : Bool
  mut in_probe : Bool
  shadow_program : GlProgram
  mut uniforms : JsObject
  shadow_uniforms : JsObject
  scene_table_program : GlProgram
  scene_table_uniforms : JsObject
  mut scene_table_texture : GlTexture?
  mut scene_table_framebuffer : GlFramebuffer?
  // the probe the table on hand was made from
  mut scene_table_key : String
  palette_texture : GlTexture
  palette_data : JsFloat32Array
  gpu_meshes : Array[GpuMesh]
  particle_orb_mesh : GpuMesh
  custom_meshes : FixedArray[GpuMesh?]
  custom_textures : FixedArray[GlTexture?]
  custom_texture_digests : FixedArray[String]
  white_texture : GlTexture
  // a texel of nothing, alpha zero: what the scene table's unit holds while no table is made
  blank_texture : GlTexture
  flat_normal_texture : GlTexture
  shadow_texture : GlTexture
  shadow_framebuffer : GlFramebuffer
  shadow_size : Int32
  lamp_shadow_texture : GlTexture
  lamp_shadow_framebuffer : GlFramebuffer
  lamp_matrices : JsFloat32Array
  mut ao_bound : Bool
  mut quality_ssr : Float
  mut quality_ao : Float
  mut quality_bloom : Float
  mut quality_parallax : Float
  mut quality_refraction : Float
  mut quality_indirect : Float
  mut volume_resolution : Float
  mut volume_steps : Int32
  volume_upsample_program : GlProgram
  volume_upsample_uniforms : JsObject
  mut volume_half_texture : GlTexture?
  mut volume_half_framebuffer : GlFramebuffer?
  mut volume_half_width : Int32
  mut volume_half_height : Int32
  mut field_shadow_texture : GlTexture?
  mut field_shadow_framebuffer : GlFramebuffer?
  // the scene probe: the opaque scene from the structure's centre in six
  // directions, in one atlas, for the space-time structure to read by direction
  mut probe_texture : GlTexture?
  mut probe_framebuffer : GlFramebuffer?
  mut probe_face : Int32
  mut probe_key : String
  ssr_param_program : GlProgram
  ssr_param_uniforms : JsObject
  ssr_trace_program : GlProgram
  ssr_trace_uniforms : JsObject
  ssr_replace_program : GlProgram
  ssr_replace_uniforms : JsObject
  mut ssr_material_texture : GlTexture?
  mut ssr_frame_texture : GlTexture?
  mut ssr_shading_texture : GlTexture?
  mut ssr_extra_texture : GlTexture?
  mut ssr_opaque_depth_texture : GlTexture?
  mut ssr_param_framebuffer : GlFramebuffer?
  mut ssr_trace_texture : GlTexture?
  mut ssr_trace_meta_texture : GlTexture?
  mut ssr_trace_framebuffer : GlFramebuffer?
  mut ssr_width : Int32
  mut ssr_height : Int32
  anisotropy_extension : JsValue
  anisotropy_max : Int32
  mut anisotropy : Int32
  mut jitter_x : Float
  mut jitter_y : Float
  mut lens_x : Float
  mut lens_y : Float
  mut lens_focus : Float
  mut still : Bool
  mut still_weight : Float
  mut present_only : Bool
  accum_program : GlProgram
  accum_uniforms : JsObject
  mut accum_texture : GlTexture?
  mut accum_framebuffer : GlFramebuffer?
  mut accum_width : Int32
  mut accum_height : Int32
  still_probe : JsUint8Array
  features : JsObject
  mut scene_texture : GlTexture?
  mut scene_framebuffer : GlFramebuffer?
  mut scene_width : Int32
  mut scene_height : Int32
  present_program : GlProgram
  present_uniforms : JsObject
  present_lens_program : GlProgram
  present_lens_uniforms : JsObject
  dof_program : GlProgram
  dof_uniforms : JsObject
  lens_depth_program : GlProgram
  lens_depth_uniforms : JsObject
  ao_program : GlProgram
  ao_uniforms : JsObject
  ao_blur_program : GlProgram
  ao_blur_uniforms : JsObject
  bloom_program : GlProgram
  bloom_uniforms : JsObject
  bloom_blur_program : GlProgram
  bloom_blur_uniforms : JsObject
  bloom_downsample_program : GlProgram
  bloom_downsample_uniforms : JsObject
  luma_down_program : GlProgram
  luma_down_uniforms : JsObject
  luma_avg_program : GlProgram
  luma_avg_uniforms : JsObject
  mut luma_down_texture : GlTexture?
  mut luma_down_framebuffer : GlFramebuffer?
  mut luma_avg_texture : GlTexture?
  mut luma_avg_framebuffer : GlFramebuffer?
  present_vao : GlVao
  mut msaa_framebuffer : JsValue
  mut msaa_color_renderbuffer : JsValue
  mut msaa_depth_renderbuffer : JsValue
  mut depth_texture : GlTexture?
  mut depth_framebuffer : GlFramebuffer?
  mut overlay_texture : GlTexture?
  mut overlay_depth_texture : GlTexture?
  mut ssr_depth_texture : GlTexture?
  mut ssr_depth_framebuffer : GlFramebuffer?
  mut back_depth_texture : GlTexture?
  mut back_depth_framebuffer : GlFramebuffer?
  mut back_depth_width : Int32
  mut back_depth_height : Int32
  mut overlay_framebuffer : GlFramebuffer?
  mut overlay_width : Int32
  mut overlay_height : Int32
  mut ao_texture : GlTexture?
  mut ao_framebuffer : GlFramebuffer?
  mut ao_blur_texture : GlTexture?
  mut ao_blur_framebuffer : GlFramebuffer?
  mut ao_width : Int32
  mut ao_height : Int32
  mut bloom_texture : GlTexture?
  mut bloom_framebuffer : GlFramebuffer?
  mut bloom_blur_texture : GlTexture?
  mut bloom_blur_framebuffer : GlFramebuffer?
  mut bloom_width : Int32
  mut bloom_height : Int32
  mut lens_texture : GlTexture?
  mut lens_framebuffer : GlFramebuffer?
  mut lens_width : Int32
  mut lens_height : Int32
  mut lens_depth_texture : GlTexture?
  mut lens_depth_framebuffer : GlFramebuffer?
  mut lens_depth_width : Int32
  mut lens_depth_height : Int32
  mut bloom_level1_texture : GlTexture?
  mut bloom_level1_framebuffer : GlFramebuffer?
  mut bloom_level1_blur_texture : GlTexture?
  mut bloom_level1_blur_framebuffer : GlFramebuffer?
  mut bloom_level1_width : Int32
  mut bloom_level1_height : Int32
  mut bloom_level2_texture : GlTexture?
  mut bloom_level2_framebuffer : GlFramebuffer?
  mut bloom_level2_blur_texture : GlTexture?
  mut bloom_level2_blur_framebuffer : GlFramebuffer?
  mut bloom_level2_width : Int32
  mut bloom_level2_height : Int32
  volume_program : GlProgram
  volume_uniforms : JsObject
  volume_variants : Array[GlVolumeVariant]
  sky_bg_program : GlProgram
  sky_bg_uniforms : JsObject
  space_time_program : GlProgram
  space_time_uniforms : JsObject
  frame_keys : Array[String]
  frame_textures : Array[GlTexture]
  frame_shapes : Array[Int32]
  hdr : Bool
  linear_clear : Array[Float]
  profile_target : GlFramebuffer
  mut profile : Bool
  frame_fences : Array[JsValue]
  profile_marks : Array[String]
  profile_times : Array[Float]
  installation_cache : InstallationCache
  instance_entries : JsObject
  instance_order : Array[String]
}

///|
// the volume program's uniforms; a specialised one has those of its switches:
// 1 the normal shading, 2 the geometry shadow a field receives, 4 the map of
// what a field keeps of the key light on its way to the scene
fn volume_uniform_names(flags : Int32) -> Array[String] {
  let names : Array[String] = [
    "uDensity", "uColour", "uSceneDepth", "uCameraPosition", "uCameraTarget", "uViewport",
    "uFocal", "uCentre", "uHalfExtent", "uMaxDensity", "uExtinction", "uEmission",
    "uAmbientColor", "uAmbientIntensity", "uLightColor", "uExposure", "uLinear",
    "uLightPosition", "uAnisotropy", "uLightSteps", "uEdgeFade", "uNoise", "uNoiseA",
    "uNoiseB", "uNoiseC", "uNoiseD", "uHaze", "uVolumeConfig",
  ]
  if (flags & 1) != 0 {
    names.push("uNormal")
  }
  if (flags & 2) != 0 {
    names.push("uLightVP")
    names.push("uShadowMap")
    names.push("uVolumeShadow")
  }
  if (flags & 4) != 0 {
    names.push("uInvLightVP")
    names.push("uCastShadow")
  }
  names
}

///|
// the volume fragment shader, specialised by its switches: the defines go
// after the version line, which has to stay first
fn volume_fragment_source(flags : Int32) -> String {
  if flags == 0 {
    return VOLUME_FRAGMENT_SOURCE
  }
  let version = "#version 300 es\n"
  let mut defines = ""
  if (flags & 1) != 0 {
    defines = defines + "#define VOLUME_NORMALS\n"
  }
  if (flags & 2) != 0 {
    defines = defines + "#define VOLUME_GEOMETRY_SHADOW\n"
  }
  if (flags & 4) != 0 {
    defines = defines + "#define VOLUME_FIELD_SHADOW\n"
  }
  version + defines + VOLUME_FRAGMENT_SOURCE[version.length():].to_owned()
}

///|
// the main fragment shader by its two defines: refraction's two branches and the scene's
// indirect light, each behind its own, which go after the version line; the search's
// functions come with refraction's. The lean program has neither and is what the frame
// had before either lever existed
fn variant_fragment_source(
  refractive : Bool,
  indirect : Bool,
  shell : Bool,
) -> String {
  let version = "#version 300 es\n"
  let mut defines = ""
  if refractive {
    defines = defines + "#define REFRACTION\n"
  }
  if indirect {
    defines = defines + "#define SCENE_INDIRECT\n"
  }
  if shell {
    defines = defines + "#define SHELL\n"
  }
  // the search's functions come after the ones they read (the projection, the depth, the
  // far depth's) and before the main that reads them
  version +
  defines +
  FRAGMENT_HEAD[version.length():].to_owned() +
  HEIGHT_SEARCH_SOURCE +
  FRAGMENT_SOURCE +
  (if refractive { REFRACTION_SOURCE } else { "" }) +
  FRAGMENT_TAIL
}

///|

///|
priv struct MainVariant {
  program : GlProgram
  uniforms : JsObject
}

///|
// the main program of the frame: eight differ by the three defines (refraction, scene
// indirect light, and grazing-angle shell attenuation); each is made the first time a
// frame asks for it. All are asked for their uniforms by the same names, and the frame's
// per-frame uploads go to whichever is current
fn select_main_program(
  renderer : GlRenderer,
  refractive : Bool,
  indirect : Bool,
  shell : Bool,
) -> Unit raise {
  let index = (if shell { 4 } else { 0 }) +
    (if indirect { 2 } else { 0 }) +
    (if refractive { 1 } else { 0 })
  if renderer.main_variants[index] is None {
    let gl = renderer.gl
    let program = create_program(
      gl,
      vertex_source(),
      variant_fragment_source(refractive, indirect, shell),
    )
    let uniforms = uniform_map(gl, program, colour_uniform_names())
    gl_use_program(gl, program)
    gl_uniform1i(gl, js_get(to_js(uniforms), "uBones"), 13)
    renderer.main_variants[index] = Some(MainVariant::{ program, uniforms, })
  }
  let variant = renderer.main_variants[index].unwrap()
  renderer.program = variant.program
  renderer.uniforms = variant.uniforms
}

///|
fn ensure_line_program(renderer : GlRenderer) -> (GlProgram, JsObject) raise {
  match (renderer.line_program, renderer.line_uniforms) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(gl, LINE_VERTEX_SOURCE, LINE_FRAGMENT_SOURCE)
      let uniforms = uniform_map(gl, program, [
        "uCameraPosition", "uCameraTarget", "uViewport", "uFocal", "uJitter", "uLens",
        "uLineWidth", "uBaseColor", "uEmissive", "uExposure", "uOpacity", "uOpacityMode",
        "uLinear", "uColoured",
      ])
      renderer.line_program = Some(program)
      renderer.line_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
// the scene's indirect light as a table: every cell one normal, the probe's radiance over
// the cosine lobe round it, by the table program into a texture of seventeen by thirty-two.
// The probe it reads is the one the frame's probe pass drew, from the unit the structure
// pass reads it on; the table goes to the unit the main program reads it from
fn ensure_scene_table(renderer : GlRenderer) -> Unit raise {
  if renderer.scene_table_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  let texture = gl_create_texture(gl)
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA16F"),
    17,
    32,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene table framebuffer is incomplete: \{status}",
    )
  }
  renderer.scene_table_texture = Some(texture)
  renderer.scene_table_framebuffer = Some(framebuffer)
}

///|
// the table of the frame's probe, indexed by world azimuth and height: the texel keeps
// the probe's samples off the seams of its faces
fn render_gl_scene_table(renderer : GlRenderer, plan : JsValue) -> Unit raise {
  ensure_scene_table(renderer)
  let gl = renderer.gl
  let framebuffer = renderer.scene_table_framebuffer.unwrap()
  let uniforms = to_js(renderer.scene_table_uniforms)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_viewport(gl, 0, 0, 17, 32)
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_use_program(gl, renderer.scene_table_program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.probe_texture.unwrap()),
  )
  gl_uniform1i(gl, js_get(uniforms, "uProbe"), 15)
  gl_uniform1f(
    gl,
    js_get(uniforms, "uProbeTexel"),
    0.5F / Float::from_int(renderer.probe_face),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uExposure"),
    js_float(js_get(plan, "environment"), "exposure"),
  )
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  // the table on the unit the main program reads it from, for as long as it is this table
  gl_active_texture(gl, gl_const(gl, "TEXTURE17"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.scene_table_texture.unwrap()),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|
fn compile_shader(
  gl : Gl,
  shader_type : Int32,
  source : String,
) -> GlShader raise {
  let shader = gl_create_shader(gl, shader_type)
  gl_shader_source(gl, shader, source)
  gl_compile_shader(gl, shader)
  if !gl_get_shader_parameter(gl, shader, gl_const(gl, "COMPILE_STATUS")) {
    let message = gl_get_shader_info_log(gl, shader)
    gl_delete_shader(gl, shader)
    raise bridge_error("WebGL2 shader compilation failed: \{message}")
  }
  shader
}

///|
fn create_program(
  gl : Gl,
  vertex : String,
  fragment : String,
) -> GlProgram raise {
  let vertex_shader = compile_shader(gl, gl_const(gl, "VERTEX_SHADER"), vertex)
  let fragment_shader = compile_shader(
    gl,
    gl_const(gl, "FRAGMENT_SHADER"),
    fragment,
  )
  let program = gl_create_program(gl)
  gl_attach_shader(gl, program, vertex_shader)
  gl_attach_shader(gl, program, fragment_shader)
  gl_link_program(gl, program)
  gl_delete_shader(gl, vertex_shader)
  gl_delete_shader(gl, fragment_shader)
  if !gl_get_program_parameter(gl, program, gl_const(gl, "LINK_STATUS")) {
    let message = gl_get_program_info_log(gl, program)
    raise bridge_error("WebGL2 program link failed: \{message}")
  }
  program
}

///|
fn uniform_map(gl : Gl, program : GlProgram, names : Array[String]) -> JsObject {
  let uniforms = js_object_new()
  for name in names {
    js_set(uniforms, name, to_js(gl_get_uniform_location(gl, program, name)))
  }
  uniforms
}

///|
// the main program's uniforms, which the reflection's parameter program shares
fn colour_uniform_names() -> Array[String] {
  [
    "uBaseColor", "uMaterial", "uCameraPosition", "uCameraTarget", "uLightPosition",
    "uLightColor", "uAmbientColor", "uAmbientIntensity", "uViewport", "uFocal", "uUvTransform",
    "uJitter", "uLens", "uExposure", "uLightVP", "uShadowMap", "uPattern", "uTexture",
    "uNormalTexture", "uRoughnessTexture", "uEmissiveTexture", "uMetallicTexture",
    "uAoMap", "uAoMapFlag", "uHeightMap", "uHeightScale", "uParallaxOcclusion", "uMetallicFlag",
    "uOpacity", "uTransmission", "uAbsorption", "uSpecular", "uOpacityMode", "uSceneColor",
    "uSceneDepth", "uTextureFlags", "uSky", "uShadowSoftness", "uFieldShadow", "uFieldShadowOn",
    "uFillCount", "uFillPosition[0]", "uFillPosition[1]", "uFillPosition[2]", "uFillColor[0]",
    "uFillColor[1]", "uFillColor[2]", "uFillIntensity[0]", "uFillIntensity[1]", "uFillIntensity[2]",
    "uSsr", "uLinear", "uSkyTable", "uSkyModel", "uSkyScale", "uLampShadow", "uLampShadows",
    "uLampVP", "uAoTexture", "uAoStrength", "uHaze", "uScatter", "uShell", "uBones",
    "uBackDepth", "uSceneTable",
  ]
}

///|
// the skin snippet sits after the inputs it reads and before the main it serves
fn vertex_source() -> String {
  VERTEX_HEAD + SKIN_VERTEX_GLSL + VERTEX_MAIN
}

///|
fn shadow_vertex_source() -> String {
  SHADOW_VERTEX_HEAD + SKIN_VERTEX_GLSL + SHADOW_VERTEX_MAIN
}

///|
fn create_palette_texture(gl : Gl) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE13"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_float_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA32F"),
    PALETTE_TEXELS_PER_ROW,
    @core.MAX_PALETTE_SLOTS / PALETTE_SLOTS_PER_ROW,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "FLOAT"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  texture
}

///|
// the frame's palettes go up once, before the first pass that skins
fn upload_palette(renderer : GlRenderer, plan : JsValue) -> Unit {
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE13"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.palette_texture),
  )
  let bones = js_get(plan, "bones")
  if !js_is_null(bones) &&
    !js_is_undefined(bones) &&
    js_array_length(bones) > 0 &&
    true {
    let slots = js_array_length(bones) / 16
    let rows = (slots + PALETTE_SLOTS_PER_ROW - 1) / PALETTE_SLOTS_PER_ROW
    f32_set_array(renderer.palette_data, bones)
    gl_tex_sub_image_2d_float(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      0,
      0,
      0,
      PALETTE_TEXELS_PER_ROW,
      rows,
      gl_const(gl, "RGBA"),
      gl_const(gl, "FLOAT"),
      renderer.palette_data,
    )
  }
}

///|
fn enable_mesh_attributes(gl : Gl) -> Unit {
  gl_enable_vertex_attrib_array(gl, 10)
  gl_vertex_attrib_pointer(
    gl,
    10,
    4,
    gl_const(gl, "UNSIGNED_BYTE"),
    true,
    VERTEX_STRIDE,
    32,
  )
  gl_enable_vertex_attrib_array(gl, 11)
  gl_vertex_attrib_pointer(
    gl,
    11,
    4,
    gl_const(gl, "UNSIGNED_BYTE"),
    false,
    VERTEX_STRIDE,
    36,
  )
  gl_enable_vertex_attrib_array(gl, 12)
  gl_vertex_attrib_pointer(
    gl,
    12,
    4,
    gl_const(gl, "UNSIGNED_BYTE"),
    true,
    VERTEX_STRIDE,
    40,
  )
}

///|
fn create_gpu_mesh(gl : Gl, mesh : JsValue, source_stride : Int32) -> GpuMesh {
  let vao = gl_create_vao(gl)
  gl_bind_vao(gl, to_js(vao))
  let is_lines = mesh_is_lines(mesh)
  let (vertices, indices) = if is_lines {
    line_ribbon_geometry(mesh)
  } else {
    (mesh_vertices(mesh, source_stride), mesh_indices(mesh))
  }
  let vertex_buffer = gl_create_buffer(gl)
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(vertex_buffer))
  gl_buffer_data_float(
    gl,
    gl_const(gl, "ARRAY_BUFFER"),
    vertices,
    gl_const(gl, "STATIC_DRAW"),
  )
  gl_enable_vertex_attrib_array(gl, 0)
  gl_vertex_attrib_pointer(
    gl,
    0,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    0,
  )
  gl_enable_vertex_attrib_array(gl, 1)
  gl_vertex_attrib_pointer(
    gl,
    1,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    12,
  )
  gl_enable_vertex_attrib_array(gl, 2)
  gl_vertex_attrib_pointer(
    gl,
    2,
    2,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    24,
  )
  enable_mesh_attributes(gl)
  let index_buffer = gl_create_buffer(gl)
  gl_bind_buffer(gl, gl_const(gl, "ELEMENT_ARRAY_BUFFER"), to_js(index_buffer))
  gl_buffer_data_u32(
    gl,
    gl_const(gl, "ELEMENT_ARRAY_BUFFER"),
    indices,
    gl_const(gl, "STATIC_DRAW"),
  )
  gl_bind_vao(gl, js_null())
  GpuMesh::{
    vao,
    vertex_buffer,
    index_buffer,
    vertex_count: js_array_length(to_js(vertices)),
    index_count: js_array_length(to_js(indices)),
    index_source: js_get(mesh, "indices"),
    digest: "",
    coloured: mesh_coloured(mesh),
    is_lines,
    half: mesh_half(vertices),
  }
}

///|
fn create_gl_texture(gl : Gl, resource : JsValue) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  let width = js_int(resource, "width")
  let height = js_int(resource, "height")
  let pixels = rgba_pixels(js_get(resource, "pixels"))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    width,
    height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    pixels,
  )
  let filtered = js_int(resource, "filter") != @core.TEXTURE_FILTER_NEAREST
  let mips = if filtered { mip_chain(pixels, width, height) } else { [] }
  for index in 0..<mips.length() {
    gl_tex_image_2d_rgba(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      index + 1,
      gl_const(gl, "RGBA8"),
      mips[index].width,
      mips[index].height,
      0,
      gl_const(gl, "RGBA"),
      gl_const(gl, "UNSIGNED_BYTE"),
      mips[index].pixels,
    )
  }
  let wrap = if js_int(resource, "wrap") == @core.TEXTURE_WRAP_CLAMP {
    gl_const(gl, "CLAMP_TO_EDGE")
  } else {
    gl_const(gl, "REPEAT")
  }
  let filter = if filtered {
    gl_const(gl, "LINEAR")
  } else {
    gl_const(gl, "NEAREST")
  }
  let min_filter = if mips.length() > 0 {
    gl_const(gl, "LINEAR_MIPMAP_LINEAR")
  } else {
    filter
  }
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    wrap,
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    wrap,
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    min_filter,
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    filter,
  )
  texture
}

///|
fn create_white_texture(gl : Gl) -> GlTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_REPEAT))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([255, 255, 255, 255])))
  create_gl_texture(gl, to_js(resource))
}

///|
// a texel of nothing, alpha zero
fn create_blank_texture(gl : Gl) -> GlTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_REPEAT))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([0, 0, 0, 0])))
  create_gl_texture(gl, to_js(resource))
}

///|
fn create_flat_normal_texture(gl : Gl) -> GlTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_CLAMP))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([128, 128, 255, 255])))
  create_gl_texture(gl, to_js(resource))
}

///|
// a GPU record is kept for what the manifest lists and nothing else: a texture
// that was released, or whose last entity went away, gives its memory back
fn sweep_custom_textures(renderer : GlRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_TEXTURES + 1, false)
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
        gl_delete_texture(renderer.gl, texture)
        renderer.custom_textures[id] = None
        renderer.custom_texture_digests[id] = ""
      }
      None => ()
    }
  }
}

///|
fn sync_custom_textures(
  renderer : GlRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "textures")
  sweep_custom_textures(renderer, resources)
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
          if renderer.custom_textures[id] is Some(_) &&
            renderer.custom_texture_digests[id] == hash {
            break
          }
          let texture = create_gl_texture(renderer.gl, resource)
          set_gl_anisotropy(renderer, texture, renderer.anisotropy)
          match renderer.custom_textures[id] {
            // the id may hold another texture now
            Some(old) => gl_delete_texture(renderer.gl, old)
            None => ()
          }
          renderer.custom_textures[id] = Some(texture)
          renderer.custom_texture_digests[id] = hash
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
fn renderer_texture(renderer : GlRenderer, draw : JsValue) -> GlTexture raise {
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
fn renderer_normal_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn create_shadow_resources(gl : Gl) -> (GlTexture, GlFramebuffer, Int32) raise {
  let size = 1024
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    size,
    size,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  if gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER")) !=
    gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 shadow framebuffer is incomplete")
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  (texture, framebuffer, size)
}

///|
// every cached instance VAO points at the buffers of the mesh its group drew:
// once one of those is gone none of them can be told apart, so all go
fn flush_gl_instances(renderer : GlRenderer) -> Unit {
  for key in renderer.instance_order {
    let value = js_get(to_js(renderer.instance_entries), key)
    if !js_is_undefined(value) && !js_is_null(value) {
      retire_gl_instance(renderer, from_js(value))
    }
    js_delete(renderer.instance_entries, key)
  }
  renderer.instance_order.clear()
}

///|
fn retire_gl_mesh(renderer : GlRenderer, mesh : GpuMesh) -> Unit {
  gl_delete_vertex_array(renderer.gl, mesh.vao)
  gl_delete_buffer(renderer.gl, mesh.vertex_buffer)
  gl_delete_buffer(renderer.gl, mesh.index_buffer)
  flush_gl_instances(renderer)
}

///|
// a GPU record is kept for what the manifest lists and nothing else: a mesh
// that was released, or whose last entity went away, gives its buffers back
fn sweep_custom_meshes(renderer : GlRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_MESHES + 1, false)
  let mut swept = false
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
        gl_delete_vertex_array(renderer.gl, mesh.vao)
        gl_delete_buffer(renderer.gl, mesh.vertex_buffer)
        gl_delete_buffer(renderer.gl, mesh.index_buffer)
        renderer.custom_meshes[id] = None
        swept = true
      }
      None => ()
    }
  }
  if swept {
    flush_gl_instances(renderer)
  }
}

///|
fn sync_custom_meshes(renderer : GlRenderer, manifest : JsValue) -> Unit raise {
  let resources = js_get(manifest, "meshes")
  sweep_custom_meshes(renderer, resources)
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
              gl_bind_buffer(
                renderer.gl,
                gl_const(renderer.gl, "ARRAY_BUFFER"),
                to_js(mesh.vertex_buffer),
              )
              gl_buffer_sub_data_float(
                renderer.gl,
                gl_const(renderer.gl, "ARRAY_BUFFER"),
                0,
                vertices,
              )
              mesh.digest = js_string(resource, "hashHex")
            } else {
              retire_gl_mesh(renderer, mesh)
              renderer.custom_meshes[id] = Some(
                create_gpu_mesh(renderer.gl, resource, 8),
              )
            }
          }
        None =>
          renderer.custom_meshes[id] = Some(
            create_gpu_mesh(renderer.gl, resource, 8),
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
fn renderer_mesh(renderer : GlRenderer, draw : JsValue) -> GpuMesh raise {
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
fn renderer_roughness_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn renderer_emissive_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn renderer_metallic_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn renderer_ao_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn renderer_height_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn create_gl_instance(
  renderer : GlRenderer,
  mesh : GpuMesh,
  group : DrawGroup,
  snapshot : String,
) -> GlInstance {
  let gl = renderer.gl
  let values = instance_matrices(group)
  let buffer = gl_create_buffer(gl)
  let vao = gl_create_vao(gl)
  gl_bind_vao(gl, to_js(vao))
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(mesh.vertex_buffer))
  gl_enable_vertex_attrib_array(gl, 0)
  gl_vertex_attrib_pointer(
    gl,
    0,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    0,
  )
  gl_enable_vertex_attrib_array(gl, 1)
  gl_vertex_attrib_pointer(
    gl,
    1,
    3,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    12,
  )
  gl_enable_vertex_attrib_array(gl, 2)
  gl_vertex_attrib_pointer(
    gl,
    2,
    2,
    gl_const(gl, "FLOAT"),
    false,
    VERTEX_STRIDE,
    24,
  )
  enable_mesh_attributes(gl)
  gl_bind_buffer(
    gl,
    gl_const(gl, "ELEMENT_ARRAY_BUFFER"),
    to_js(mesh.index_buffer),
  )
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(buffer))
  gl_buffer_data_float(
    gl,
    gl_const(gl, "ARRAY_BUFFER"),
    values,
    gl_const(gl, "STATIC_DRAW"),
  )
  for column in 0..<4 {
    let location = 3 + column
    gl_enable_vertex_attrib_array(gl, location)
    gl_vertex_attrib_pointer(
      gl,
      location,
      4,
      gl_const(gl, "FLOAT"),
      false,
      INSTANCE_FLOATS * 4,
      column * 16,
    )
    gl_vertex_attrib_divisor(gl, location, 1)
  }
  for column in 0..<3 {
    let location = 7 + column
    gl_enable_vertex_attrib_array(gl, location)
    gl_vertex_attrib_pointer(
      gl,
      location,
      3,
      gl_const(gl, "FLOAT"),
      false,
      INSTANCE_FLOATS * 4,
      64 + column * 12,
    )
    gl_vertex_attrib_divisor(gl, location, 1)
  }
  gl_bind_vao(gl, js_null())
  GlInstance::{ vao, buffer, count: group_instance_count(group), snapshot, }
}

///|
fn retire_gl_instance(renderer : GlRenderer, instance : GlInstance) -> Unit {
  gl_delete_vertex_array(renderer.gl, instance.vao)
  gl_delete_buffer(renderer.gl, instance.buffer)
}

///|
fn ensure_gl_instance(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
) -> GlInstance raise {
  let gl = renderer.gl
  let key = "\{js_string(plan, "installHashHex")}|\{group.key}"
  let snapshot = group_snapshot_hash(group)
  let cached = js_get(to_js(renderer.instance_entries), key)
  if !js_is_undefined(cached) && !js_is_null(cached) {
    let instance : GlInstance = from_js(cached)
    for index in 0..<renderer.instance_order.length() {
      if renderer.instance_order[index] == key {
        ignore(renderer.instance_order.remove(index))
        break
      }
    }
    renderer.instance_order.push(key)
    if instance.count != group_instance_count(group) {
      retire_gl_instance(renderer, instance)
      js_delete(renderer.instance_entries, key)
      ignore(
        renderer.instance_order.remove(renderer.instance_order.length() - 1),
      )
    } else {
      if instance.snapshot != snapshot {
        gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(instance.buffer))
        gl_buffer_data_float(
          gl,
          gl_const(gl, "ARRAY_BUFFER"),
          instance_matrices(group),
          gl_const(gl, "DYNAMIC_DRAW"),
        )
        instance.snapshot = snapshot
      }
      return instance
    }
  }
  let instance = create_gl_instance(
    renderer,
    renderer_mesh(renderer, group.first),
    group,
    snapshot,
  )
  js_set(renderer.instance_entries, key, to_js(instance))
  renderer.instance_order.push(key)
  if renderer.instance_order.length() > INSTANCE_CACHE_LIMIT {
    let oldest = renderer.instance_order.remove(0)
    let value = js_get(to_js(renderer.instance_entries), oldest)
    if !js_is_undefined(value) && !js_is_null(value) {
      retire_gl_instance(renderer, from_js(value))
    }
    js_delete(renderer.instance_entries, oldest)
  }
  instance
}

///|
fn prepare_installation(
  renderer : GlRenderer,
  manifest : JsValue,
) -> JsPromise[JsValue] {
  match
    (Ok(
      {
        sync_custom_meshes(renderer, manifest)
        sync_custom_textures(renderer, manifest)
      },
    ) catch {
      error => Err(error)
    }) {
    Ok(_) =>
      cache_prepare(
        renderer.installation_cache,
        manifest,
        "webgl2",
        @core.MAX_ENTITIES,
      )
    Err(error) => js_promise_reject(js_error(error.to_string()))
  }
}

///|
fn adapter_info(gl : Gl) -> JsObject {
  let info = js_object_new()
  let debug = gl_get_extension(gl, "WEBGL_debug_renderer_info")
  if js_is_null(debug) || js_is_undefined(debug) {
    info
  } else {
    let vendor : String = from_js(
      gl_get_parameter(gl, from_js(js_get(debug, "UNMASKED_VENDOR_WEBGL"))),
    )
    let renderer : String = from_js(
      gl_get_parameter(gl, from_js(js_get(debug, "UNMASKED_RENDERER_WEBGL"))),
    )
    js_set(info, "vendor", to_js(vendor))
    js_set(info, "architecture", to_js(renderer))
    js_set(info, "description", to_js(renderer))
    info
  }
}

///|
fn create_renderer(canvas : JsValue) -> JsValue raise {
  let context = webgl2_context(canvas)
  if js_is_null(context) || js_is_undefined(context) {
    return js_null()
  }
  let gl : Gl = from_js(context)
  let program = create_program(
    gl,
    vertex_source(),
    variant_fragment_source(false, false, false),
  )
  let shadow_program = create_program(
    gl,
    shadow_vertex_source(),
    SHADOW_FRAGMENT_SOURCE,
  )
  let present_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    PRESENT_FRAGMENT_SOURCE,
  )
  let present_lens_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    PRESENT_LENS_FRAGMENT_SOURCE,
  )
  let luma_down_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    LUMA_DOWN_FRAGMENT_SOURCE,
  )
  let luma_avg_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    LUMA_AVG_FRAGMENT_SOURCE,
  )
  let dof_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    DOF_FRAGMENT_SOURCE,
  )
  let lens_depth_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    LENS_DEPTH_FRAGMENT_SOURCE,
  )
  let accum_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    ACCUM_FRAGMENT_SOURCE,
  )
  let ao_program = create_program(gl, PRESENT_VERTEX_SOURCE, AO_FRAGMENT_SOURCE)
  let ao_blur_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    AO_BLUR_FRAGMENT_SOURCE,
  )
  let bloom_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    BLOOM_EXTRACT_FRAGMENT_SOURCE,
  )
  let bloom_blur_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    BLOOM_BLUR_FRAGMENT_SOURCE,
  )
  let bloom_downsample_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    BLOOM_DOWNSAMPLE_FRAGMENT_SOURCE,
  )
  let volume_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    VOLUME_FRAGMENT_SOURCE,
  )
  let volume_upsample_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    VOLUME_UPSAMPLE_FRAGMENT_SOURCE,
  )
  let uniforms = uniform_map(gl, program, colour_uniform_names())
  let scene_table_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    FRAGMENT_HEAD + SCENE_TABLE_HEAD + SPACE_TIME_PROBE + SCENE_TABLE_MAIN,
  )
  let scene_table_uniforms = uniform_map(gl, scene_table_program, [
    "uProbe", "uProbeTexel", "uExposure",
  ])
  let shadow_uniforms = uniform_map(gl, shadow_program, [
    "uLightVP", "uBones", "uBoneBase",
  ])
  let palette_texture = create_palette_texture(gl)
  let palette_data = js_f32_array_new(
    PALETTE_TEXELS_PER_ROW *
    4 *
    (@core.MAX_PALETTE_SLOTS / PALETTE_SLOTS_PER_ROW),
  )
  gl_use_program(gl, program)
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBones"), 13)
  gl_use_program(gl, shadow_program)
  gl_uniform1i(gl, js_get(to_js(shadow_uniforms), "uBones"), 13)
  // the reflection's parameter program draws with the main pass's per-draw uniforms,
  // so it looks them up by the same names; the ones it does not have come back null
  let ssr_param_program = create_program(
    gl,
    VERTEX_HEAD + SKIN_VERTEX_GLSL + SSR_PARAM_VERTEX_MAIN,
    FRAGMENT_HEAD + HEIGHT_SEARCH_SOURCE + SSR_PARAM_FRAGMENT_SOURCE,
  )
  let ssr_trace_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    SSR_TRACE_FRAGMENT_SOURCE,
  )
  let ssr_replace_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    SSR_REPLACE_FRAGMENT_SOURCE,
  )
  let ssr_param_uniforms = uniform_map(
    gl,
    ssr_param_program,
    colour_uniform_names(),
  )
  let ssr_trace_uniforms = uniform_map(gl, ssr_trace_program, [
    "uSceneColor", "uMaterial", "uFrame", "uExtra", "uSceneDepth", "uCameraPosition",
    "uCameraTarget", "uViewport", "uFocal",
  ])
  let ssr_replace_uniforms = uniform_map(gl, ssr_replace_program, [
    "uTrace", "uMeta", "uMaterial", "uFrame", "uShading", "uCameraPosition", "uCameraTarget",
    "uViewport", "uFocal", "uSsr", "uAmbientColor", "uAmbientIntensity", "uLightColor",
    "uLightPosition", "uSky", "uHaze", "uHazeDistance", "uTransmissive",
  ])
  gl_use_program(gl, ssr_param_program)
  for
    (name, unit) in [
      ("uBones", 13),
      ("uTexture", 1),
      ("uNormalTexture", 2),
      ("uRoughnessTexture", 3),
      ("uMetallicTexture", 5),
      ("uHeightMap", 12),
    ] {
    gl_uniform1i(gl, js_get(to_js(ssr_param_uniforms), name), unit)
  }
  gl_use_program(gl, ssr_trace_program)
  for
    (name, unit) in [
      ("uSceneColor", 6),
      ("uMaterial", 1),
      ("uFrame", 2),
      ("uExtra", 3),
      ("uSceneDepth", 7),
    ] {
    gl_uniform1i(gl, js_get(to_js(ssr_trace_uniforms), name), unit)
  }
  gl_use_program(gl, ssr_replace_program)
  for
    (name, unit) in [
      ("uTrace", 1),
      ("uMeta", 2),
      ("uMaterial", 3),
      ("uFrame", 4),
      ("uShading", 5),
    ] {
    gl_uniform1i(gl, js_get(to_js(ssr_replace_uniforms), name), unit)
  }
  let present_uniforms = uniform_map(gl, present_program, [
    "uSceneColor", "uAoTexture", "uBloomTexture", "uBloomTexture1", "uBloomTexture2",
    "uAoStrength", "uBloomStrength", "uGradeSaturation", "uGradeContrast", "uGradeVignette",
    "uGradeLift", "uGradeGamma", "uGradeGain", "uGradeTone", "uLinear", "uAutoExposure",
  ])
  let present_lens_uniforms = uniform_map(gl, present_lens_program, [
    "uSceneColor", "uAoTexture", "uBloomTexture", "uBloomTexture1", "uBloomTexture2",
    "uAoStrength", "uBloomStrength", "uGradeSaturation", "uGradeContrast", "uGradeVignette",
    "uGradeLift", "uGradeGamma", "uGradeGain", "uGradeTone", "uLinear", "uAutoExposure",
    "uDofTexture", "uDepth", "uFull", "uLens", "uFocal",
  ])
  let luma_down_uniforms = uniform_map(gl, luma_down_program, ["uSceneColor"])
  let luma_avg_uniforms = uniform_map(gl, luma_avg_program, [
    "uLumaDown", "uExposure", "uAutoExposure",
  ])
  let dof_uniforms = uniform_map(gl, dof_program, [
    "uSource", "uLensDepth", "uFull", "uHalf", "uLens", "uFocal",
  ])
  let lens_depth_uniforms = uniform_map(gl, lens_depth_program, [
    "uDepth", "uFull",
  ])
  let accum_uniforms = uniform_map(gl, accum_program, ["uScene", "uWeight"])
  let ao_uniforms = uniform_map(gl, ao_program, [
    "uDepth", "uSize", "uAspect", "uFocal", "uRadius",
  ])
  let ao_blur_uniforms = uniform_map(gl, ao_blur_program, ["uAo", "uTexel"])
  let bloom_uniforms = uniform_map(gl, bloom_program, ["uScene", "uThreshold"])
  let bloom_blur_uniforms = uniform_map(gl, bloom_blur_program, [
    "uBloom", "uDirection",
  ])
  let bloom_downsample_uniforms = uniform_map(gl, bloom_downsample_program, [
    "uSource", "uTexel",
  ])
  let volume_uniforms = uniform_map(gl, volume_program, volume_uniform_names(0))
  let volume_upsample_uniforms = uniform_map(gl, volume_upsample_program, [
    "uVolumeHalf", "uSceneDepth", "uFullViewport", "uHalfViewport",
  ])
  let sky_bg_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    sky_bg_fragment_source(),
  )
  let sky_bg_uniforms = uniform_map(gl, sky_bg_program, [
    "uCameraPosition", "uCameraTarget", "uViewport", "uFocal", "uAmbientColor", "uAmbientIntensity",
    "uLightColor", "uLightPosition", "uSkyBackground", "uStarField", "uExposure",
    "uLinear",
  ])
  let space_time_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    space_time_fragment_source(),
  )
  let space_time_uniforms = uniform_map(gl, space_time_program, [
    "uCameraPosition", "uCameraTarget", "uViewport", "uFocal", "uStructureCentre",
    "uStructureRadius", "uMatterAxis", "uDisk", "uField", "uAmbientColor", "uAmbientIntensity",
    "uLightColor", "uLightPosition", "uSkyBackground", "uStarField", "uExposure",
    "uLinear", "uProbe", "uProbeOn", "uProbeTexel",
  ])
  gl_pixel_storei(gl, gl_const(gl, "UNPACK_ALIGNMENT"), 1)
  let (_, profile_target) = create_color_target(gl, 1, 1, false)
  let hdr = gl_colour_buffer_float(gl)
  let linear_clear = [
    aces_inverse(display_to_linear(0.025F)),
    aces_inverse(display_to_linear(0.035F)),
    aces_inverse(display_to_linear(0.06F)),
  ]
  let gpu_meshes : Array[GpuMesh] = []
  let meshes = create_meshes()
  for index in 0..<js_array_length(to_js(meshes)) {
    gpu_meshes.push(create_gpu_mesh(gl, js_array_get(to_js(meshes), index), 6))
  }
  let particle_orb_mesh = create_gpu_mesh(gl, to_js(particle_orb_mesh()), 6)
  let (shadow_texture, shadow_framebuffer, shadow_size) = create_shadow_resources(
    gl,
  )
  let (lamp_shadow_texture, lamp_shadow_framebuffer) = create_lamp_shadow_resources(
    gl,
  )
  let info = adapter_info(gl)
  let white_texture = create_white_texture(gl)
  let blank_texture = create_blank_texture(gl)
  let flat_normal_texture = create_flat_normal_texture(gl)
  let anisotropy_extension = gl_anisotropy_extension(gl)
  let anisotropy_max = gl_anisotropy_max(gl, anisotropy_extension)
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_func(gl, gl_const(gl, "LEQUAL"))
  gl_clear_color(gl, 0.025F, 0.035F, 0.06F, 1.0F)
  let renderer = GlRenderer::{
    canvas: from_js(canvas),
    gl,
    program,
    main_variants: FixedArray::makei(8, fn(index) {
      if index == 0 {
        Some(MainVariant::{ program, uniforms, })
      } else {
        None
      }
    }),
    line_program: None,
    line_uniforms: None,
    frame_linear: false,
    in_probe: false,
    shadow_program,
    uniforms,
    shadow_uniforms,
    scene_table_program,
    scene_table_uniforms,
    scene_table_texture: None,
    scene_table_framebuffer: None,
    scene_table_key: "",
    palette_texture,
    palette_data,
    gpu_meshes,
    particle_orb_mesh,
    custom_meshes: FixedArray::make(@core.MAX_MESHES + 1, None),
    custom_textures: FixedArray::make(@core.MAX_TEXTURES + 1, None),
    custom_texture_digests: FixedArray::make(@core.MAX_TEXTURES + 1, ""),
    white_texture,
    blank_texture,
    flat_normal_texture,
    shadow_texture,
    shadow_framebuffer,
    shadow_size,
    lamp_shadow_texture,
    lamp_shadow_framebuffer,
    lamp_matrices: js_f32_array_new(48),
    ao_bound: false,
    quality_ssr: 1.0,
    quality_ao: 1.0,
    quality_bloom: 1.0,
    quality_parallax: 0.0,
    quality_refraction: 0.0,
    quality_indirect: 0.0,
    volume_resolution: 1.0,
    volume_steps: 48,
    volume_upsample_program,
    volume_upsample_uniforms,
    volume_half_texture: None,
    volume_half_framebuffer: None,
    volume_half_width: 0,
    volume_half_height: 0,
    field_shadow_texture: None,
    field_shadow_framebuffer: None,
    probe_texture: None,
    probe_framebuffer: None,
    probe_face: 0,
    probe_key: "",
    ssr_param_program,
    ssr_param_uniforms,
    ssr_trace_program,
    ssr_trace_uniforms,
    ssr_replace_program,
    ssr_replace_uniforms,
    ssr_material_texture: None,
    ssr_frame_texture: None,
    ssr_shading_texture: None,
    ssr_extra_texture: None,
    ssr_opaque_depth_texture: None,
    ssr_param_framebuffer: None,
    ssr_trace_texture: None,
    ssr_trace_meta_texture: None,
    ssr_trace_framebuffer: None,
    ssr_width: 0,
    ssr_height: 0,
    anisotropy_extension,
    anisotropy_max,
    anisotropy: 1,
    jitter_x: 0.0,
    jitter_y: 0.0,
    lens_x: 0.0,
    lens_y: 0.0,
    lens_focus: 1.0,
    still: false,
    still_weight: 1.0,
    present_only: false,
    accum_program,
    accum_uniforms,
    accum_texture: None,
    accum_framebuffer: None,
    accum_width: 0,
    accum_height: 0,
    still_probe: js_u8_array_new(4),
    features: js_object_new(),
    scene_texture: None,
    scene_framebuffer: None,
    scene_width: 0,
    scene_height: 0,
    present_program,
    present_uniforms,
    present_lens_program,
    present_lens_uniforms,
    dof_program,
    dof_uniforms,
    lens_depth_program,
    lens_depth_uniforms,
    ao_program,
    ao_uniforms,
    ao_blur_program,
    ao_blur_uniforms,
    bloom_program,
    bloom_uniforms,
    bloom_blur_program,
    bloom_blur_uniforms,
    bloom_downsample_program,
    bloom_downsample_uniforms,
    luma_down_program,
    luma_down_uniforms,
    luma_avg_program,
    luma_avg_uniforms,
    luma_down_texture: None,
    luma_down_framebuffer: None,
    luma_avg_texture: None,
    luma_avg_framebuffer: None,
    present_vao: gl_create_vao(gl),
    msaa_framebuffer: js_null(),
    msaa_color_renderbuffer: js_null(),
    msaa_depth_renderbuffer: js_null(),
    depth_texture: None,
    depth_framebuffer: None,
    overlay_texture: None,
    overlay_depth_texture: None,
    ssr_depth_texture: None,
    ssr_depth_framebuffer: None,
    back_depth_texture: None,
    back_depth_framebuffer: None,
    back_depth_width: 0,
    back_depth_height: 0,
    overlay_framebuffer: None,
    overlay_width: 0,
    overlay_height: 0,
    ao_texture: None,
    ao_framebuffer: None,
    ao_blur_texture: None,
    ao_blur_framebuffer: None,
    ao_width: 0,
    ao_height: 0,
    bloom_texture: None,
    bloom_framebuffer: None,
    bloom_blur_texture: None,
    bloom_blur_framebuffer: None,
    bloom_width: 0,
    bloom_height: 0,
    lens_texture: None,
    lens_framebuffer: None,
    lens_width: 0,
    lens_height: 0,
    lens_depth_texture: None,
    lens_depth_framebuffer: None,
    lens_depth_width: 0,
    lens_depth_height: 0,
    bloom_level1_texture: None,
    bloom_level1_framebuffer: None,
    bloom_level1_blur_texture: None,
    bloom_level1_blur_framebuffer: None,
    bloom_level1_width: 0,
    bloom_level1_height: 0,
    bloom_level2_texture: None,
    bloom_level2_framebuffer: None,
    bloom_level2_blur_texture: None,
    bloom_level2_blur_framebuffer: None,
    bloom_level2_width: 0,
    bloom_level2_height: 0,
    volume_program,
    volume_uniforms,
    volume_variants: [],
    sky_bg_program,
    sky_bg_uniforms,
    space_time_program,
    space_time_uniforms,
    frame_keys: [],
    frame_textures: [],
    frame_shapes: [],
    hdr,
    linear_clear,
    profile_target,
    profile: false,
    frame_fences: [],
    profile_marks: [],
    profile_times: [],
    installation_cache: InstallationCache::new(),
    instance_entries: js_object_new(),
    instance_order: [],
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
  // without float colour targets the reflection is drawn the old way, at full resolution
  js_set(
    features,
    "screenSpaceReflectionModel",
    to_js(if renderer.hdr { "specular-cone-half-res" } else { "specular-cone" }),
  )
  js_set(
    features,
    "screenSpaceReflectionMaxRoughness",
    to_js(if renderer.hdr { 0.6F } else { 0.7F }),
  )
  js_set(features, "depthOfField", to_js("thin-lens-gather-half-res"))
  js_set(features, "scatterVolumes", to_js("raymarch-r8-rgba8"))
  js_set(features, "spaceTimeModel", to_js("schwarzschild-null-geodesics"))
  js_set(
    features,
    "hdrScene",
    to_js(if renderer.hdr { "rgba16float" } else { "rgba8-display" }),
  )
  js_set(features, "skyIrradiance", to_js("lut-17x32"))
  js_set(features, "lampShadows", to_js("pcf3-512-down"))
  js_set(features, "shadowFit", to_js("visible-content"))
  js_set(
    features,
    "sceneProbe",
    to_js(if renderer.hdr { "atlas-6-face" } else { "none" }),
  )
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
  js_set(features, "maxAnisotropy", to_js(anisotropy_max))
  js_set(features, "anisotropy", to_js(1))
  js_set(features, "volumeResolution", to_js(1.0))
  js_set(features, "volumeSteps", to_js(48))
  js_set(features, "parallaxOcclusion", to_js("off"))
  js_set(features, "refraction", to_js("off"))
  js_set(features, "sceneIndirect", to_js("off"))
  js_set(features, "linePrimitives", to_js("screen-space-quad"))
  js_set(features, "autoExposure", to_js("frame-log-average"))
  js_set(features, "still", to_js("accumulate-rgba16float"))
  js_set(api, "backend", to_js("webgl2"))
  js_set(api, "features", to_js(features))
  js_set(api, "adapterInfo", to_js(info))
  js_set(api, "gl", to_js(gl))
  js_set(api, "installation", to_js(js_null()))
  js_set(
    api,
    "ensureInstallation",
    to_js(fn(manifest : JsValue) -> JsValue {
      let installation = js_result(
        Ok(
          {
            sync_custom_meshes(renderer, manifest)
            sync_custom_textures(renderer, manifest)
            cache_ensure(
              renderer.installation_cache,
              manifest,
              "webgl2",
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
      let pending = prepare_installation(renderer, manifest)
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
            sync_custom_meshes(renderer, manifest)
            sync_custom_textures(renderer, manifest)
            cache_publish(
              renderer.installation_cache,
              manifest,
              "webgl2",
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
      render_webgl2_plan(renderer, plan, resolved) catch {
        error => js_throw(js_error(error.to_string()))
      }
      gl_frame_mark(renderer)
    }),
  )
  js_set(
    api,
    "framePending",
    to_js(fn() -> Bool { gl_frame_pending(renderer) }),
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
      render_still_gl(renderer, plan, resolved, samples, aperture, focus) catch {
        error => js_throw(js_error(error.to_string()))
      }
    }),
  )
  js_set(
    api,
    "finish",
    to_js(fn() -> JsPromise[JsValue] { webgl2_finish_async(renderer.canvas) }),
  )
  js_set(api, "getError", to_js(fn() -> Int32 { gl_get_error(renderer.gl) }))
  js_set(
    api,
    "setProfile",
    to_js(fn(enabled : Bool) -> Unit { renderer.profile = enabled }),
  )
  js_set(
    api,
    "profileReport",
    to_js(fn() -> JsArray { profile_report(renderer) }),
  )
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
      let level = quality_anisotropy(config, renderer.anisotropy_max)
      if level != renderer.anisotropy {
        apply_gl_anisotropy(renderer, level)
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
        "parallaxOcclusion",
        to_js(
          if renderer.quality_parallax > 0.5 {
            "texel-march-shadow8"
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
    }),
  )
  to_js(api)
}

///|
fn gl_anisotropy_max(gl : Gl, extension : JsValue) -> Int32 {
  if js_is_null(extension) || js_is_undefined(extension) {
    1
  } else {
    gl_max_anisotropy(gl, extension)
  }
}

///|
fn set_gl_anisotropy(
  renderer : GlRenderer,
  texture : GlTexture,
  level : Int32,
) -> Unit {
  if js_is_null(renderer.anisotropy_extension) ||
    js_is_undefined(renderer.anisotropy_extension) ||
    level <= 1 {
    return
  }
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_max_anisotropy(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    renderer.anisotropy_extension,
    level,
  )
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}

///|
fn apply_gl_anisotropy(renderer : GlRenderer, level : Int32) -> Unit {
  renderer.anisotropy = level
  set_gl_anisotropy(renderer, renderer.white_texture, level)
  set_gl_anisotropy(renderer, renderer.flat_normal_texture, level)
  for index in 0..<renderer.custom_textures.length() {
    if renderer.custom_textures[index] is Some(texture) {
      set_gl_anisotropy(renderer, texture, level)
    }
  }
  let features : JsObject = from_js(js_get(to_js(renderer), "features"))
  js_set(features, "anisotropy", to_js(level))
}

///|
fn raw_vec3(value : JsValue) -> JsArray {
  let vector = js_vec3(value)
  js_array_from([vector.x, vector.y, vector.z])
}

///|
fn create_lamp_shadow_resources(gl : Gl) -> (GlTexture, GlFramebuffer) raise {
  let target = gl_const(gl, "TEXTURE_2D_ARRAY")
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, target, to_js(texture))
  gl_tex_image_3d_depth(
    gl,
    target,
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    LAMP_SHADOW_SIZE,
    LAMP_SHADOW_SIZE,
    @core.MAX_LAMPS,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(gl, target, gl_const(gl, name), gl_const(gl, "NEAREST"))
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      target,
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_layer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    to_js(texture),
    0,
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 lamp shadow framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  (texture, framebuffer)
}

///|
fn draw_shadow_casters(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
) -> Unit raise {
  let gl = renderer.gl
  gl_enable(gl, gl_const(gl, "POLYGON_OFFSET_FILL"))
  gl_polygon_offset(gl, 2.0F, 4.0F)
  for caster in shadow_casters(groups) {
    let mesh = renderer_mesh(renderer, caster.1.first)
    if mesh.is_lines {
      continue
    }
    let instance = ensure_gl_instance(renderer, plan, caster.1)
    gl_uniform1i(
      gl,
      js_get(to_js(renderer.shadow_uniforms), "uBoneBase"),
      draw_bone_base(caster.1.first),
    )
    gl_bind_vao(gl, to_js(instance.vao))
    gl_draw_elements_instanced(
      gl,
      gl_const(gl, "TRIANGLES"),
      mesh.index_count,
      gl_const(gl, "UNSIGNED_INT"),
      0,
      instance.count,
    )
  }
  gl_disable(gl, gl_const(gl, "POLYGON_OFFSET_FILL"))
  gl_bind_vao(gl, js_null())
}

///|
fn render_lamp_shadow(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  lamp : Int32,
) -> Unit raise {
  let gl = renderer.gl
  profile_mark(renderer, "lampShadow")
  // the array is bound for the main pass: it must not stay on a unit while one of its layers is drawn into
  gl_active_texture(gl, gl_const(gl, "TEXTURE9"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D_ARRAY"), js_null())
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.lamp_shadow_framebuffer),
  )
  gl_framebuffer_texture_layer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    to_js(renderer.lamp_shadow_texture),
    0,
    lamp,
  )
  gl_viewport(gl, 0, 0, LAMP_SHADOW_SIZE, LAMP_SHADOW_SIZE)
  gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
  gl_use_program(gl, renderer.shadow_program)
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
    false,
    lamp_view_projection(plan, lamp),
  )
  draw_shadow_casters(renderer, plan, groups)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  profile_mark(renderer, "lampShadowed")
}

///|
fn render_shadow(
  renderer : GlRenderer,
  plan : JsValue,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
) -> Unit raise {
  let gl = renderer.gl
  profile_mark(renderer, "shadow")
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.shadow_framebuffer),
  )
  gl_viewport(gl, 0, 0, renderer.shadow_size, renderer.shadow_size)
  gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
  gl_use_program(gl, renderer.shadow_program)
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
    false,
    light_vp,
  )
  draw_shadow_casters(renderer, plan, groups)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  profile_mark(renderer, "shadowed")
}

///|
fn colour_storage(gl : Gl, width : Int32, height : Int32, hdr : Bool) -> Unit {
  if hdr {
    gl_tex_image_2d_null(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      0,
      gl_const(gl, "RGBA16F"),
      width,
      height,
      0,
      gl_const(gl, "RGBA"),
      gl_const(gl, "HALF_FLOAT"),
    )
  } else {
    gl_tex_image_2d_rgba(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      0,
      gl_const(gl, "RGBA8"),
      width,
      height,
      0,
      gl_const(gl, "RGBA"),
      gl_const(gl, "UNSIGNED_BYTE"),
      js_u8_array_new(width * height * 4),
    )
  }
}

///|
fn aces_curve(x : Float) -> Float {
  let top = x * (2.51 * x + 0.03)
  let mut value = top / (top + 2.43 * (0.14 * x + 0.59) + 0.0001)
  if value < 0.0F {
    value = 0.0F
  }
  if value > 1.0F {
    value = 1.0F
  }
  value
}

///|
fn aces_inverse(y : Float) -> Float {
  let mut low = 0.0F
  let mut high = 8.0F
  for _ in 0..<48 {
    let middle = (low + high) * 0.5F
    if aces_curve(middle) < y {
      low = middle
    } else {
      high = middle
    }
  }
  (low + high) * 0.5F
}

///|
fn display_to_linear(value : Float) -> Float {
  if value <= 0.04045F {
    value / 12.92F
  } else {
    @math.powf((value + 0.055F) / 1.055F, 2.4F)
  }
}

///|
fn create_color_target(
  gl : Gl,
  width : Int32,
  height : Int32,
  hdr : Bool,
) -> (GlTexture, GlFramebuffer) raise {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 bloom level framebuffer is incomplete: \{status}",
    )
  }
  (texture, framebuffer)
}

///|
fn ensure_scene_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.scene_width == width &&
    renderer.scene_height == height &&
    renderer.scene_texture is Some(_) &&
    renderer.depth_texture is Some(_) &&
    renderer.ao_texture is Some(_) &&
    renderer.ao_blur_texture is Some(_) &&
    renderer.bloom_texture is Some(_) &&
    renderer.bloom_blur_texture is Some(_) &&
    renderer.bloom_level1_texture is Some(_) &&
    renderer.bloom_level1_blur_texture is Some(_) &&
    renderer.bloom_level2_texture is Some(_) &&
    renderer.bloom_level2_blur_texture is Some(_) &&
    !js_is_null(renderer.msaa_framebuffer) {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, renderer.hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene capture framebuffer is incomplete: \{status}",
    )
  }
  let msaa_framebuffer = gl_create_framebuffer(gl)
  let color_renderbuffer = gl_create_renderbuffer(gl)
  gl_bind_renderbuffer(gl, gl_const(gl, "RENDERBUFFER"), color_renderbuffer)
  gl_renderbuffer_storage_multisample(
    gl,
    gl_const(gl, "RENDERBUFFER"),
    4,
    if renderer.hdr {
      gl_const(gl, "RGBA16F")
    } else {
      gl_const(gl, "RGBA8")
    },
    width,
    height,
  )
  let depth_renderbuffer = gl_create_renderbuffer(gl)
  gl_bind_renderbuffer(gl, gl_const(gl, "RENDERBUFFER"), depth_renderbuffer)
  gl_renderbuffer_storage_multisample(
    gl,
    gl_const(gl, "RENDERBUFFER"),
    4,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(msaa_framebuffer))
  gl_framebuffer_renderbuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "RENDERBUFFER"),
    color_renderbuffer,
  )
  gl_framebuffer_renderbuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "RENDERBUFFER"),
    depth_renderbuffer,
  )
  let msaa_status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if msaa_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene MSAA framebuffer is incomplete: \{msaa_status}",
    )
  }
  let depth_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_texture))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  let depth_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(depth_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(depth_texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let depth_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if depth_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene depth framebuffer is incomplete: \{depth_status}",
    )
  }
  let ao_width = if width / 2 < 1 { 1 } else { width / 2 }
  let ao_height = if height / 2 < 1 { 1 } else { height / 2 }
  let ao_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(ao_texture))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    ao_width,
    ao_height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    js_u8_array_new(ao_width * ao_height * 4),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let ao_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(ao_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(ao_texture),
    0,
  )
  let ao_status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if ao_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene AO framebuffer is incomplete: \{ao_status}",
    )
  }
  let ao_blur_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(ao_blur_texture))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    ao_width,
    ao_height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    js_u8_array_new(ao_width * ao_height * 4),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let ao_blur_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(ao_blur_framebuffer),
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(ao_blur_texture),
    0,
  )
  let ao_blur_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if ao_blur_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene AO blur framebuffer is incomplete: \{ao_blur_status}",
    )
  }
  let bloom_width = if width / 4 < 1 { 1 } else { width / 4 }
  let bloom_height = if height / 4 < 1 { 1 } else { height / 4 }
  let bloom_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(bloom_texture))
  colour_storage(gl, bloom_width, bloom_height, renderer.hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let bloom_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(bloom_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(bloom_texture),
    0,
  )
  let bloom_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if bloom_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene bloom framebuffer is incomplete: \{bloom_status}",
    )
  }
  let bloom_blur_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(bloom_blur_texture))
  colour_storage(gl, bloom_width, bloom_height, renderer.hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let bloom_blur_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(bloom_blur_framebuffer),
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(bloom_blur_texture),
    0,
  )
  let bloom_blur_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if bloom_blur_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene bloom blur framebuffer is incomplete: \{bloom_blur_status}",
    )
  }
  renderer.scene_texture = Some(texture)
  renderer.scene_framebuffer = Some(framebuffer)
  renderer.scene_width = width
  renderer.scene_height = height
  renderer.msaa_framebuffer = to_js(msaa_framebuffer)
  renderer.msaa_color_renderbuffer = color_renderbuffer
  renderer.msaa_depth_renderbuffer = depth_renderbuffer
  renderer.depth_texture = Some(depth_texture)
  renderer.depth_framebuffer = Some(depth_framebuffer)
  renderer.ao_texture = Some(ao_texture)
  renderer.ao_framebuffer = Some(ao_framebuffer)
  renderer.ao_blur_texture = Some(ao_blur_texture)
  renderer.ao_blur_framebuffer = Some(ao_blur_framebuffer)
  renderer.ao_width = ao_width
  renderer.ao_height = ao_height
  let bloom_level1_width = if width / 8 < 1 { 1 } else { width / 8 }
  let bloom_level1_height = if height / 8 < 1 { 1 } else { height / 8 }
  let (bloom_level1_texture, bloom_level1_framebuffer) = create_color_target(
    gl,
    bloom_level1_width,
    bloom_level1_height,
    renderer.hdr,
  )
  let (bloom_level1_blur_texture, bloom_level1_blur_framebuffer) = create_color_target(
    gl,
    bloom_level1_width,
    bloom_level1_height,
    renderer.hdr,
  )
  let bloom_level2_width = if width / 16 < 1 { 1 } else { width / 16 }
  let bloom_level2_height = if height / 16 < 1 { 1 } else { height / 16 }
  let (bloom_level2_texture, bloom_level2_framebuffer) = create_color_target(
    gl,
    bloom_level2_width,
    bloom_level2_height,
    renderer.hdr,
  )
  let (bloom_level2_blur_texture, bloom_level2_blur_framebuffer) = create_color_target(
    gl,
    bloom_level2_width,
    bloom_level2_height,
    renderer.hdr,
  )
  renderer.bloom_texture = Some(bloom_texture)
  renderer.bloom_framebuffer = Some(bloom_framebuffer)
  renderer.bloom_blur_texture = Some(bloom_blur_texture)
  renderer.bloom_blur_framebuffer = Some(bloom_blur_framebuffer)
  renderer.bloom_width = bloom_width
  renderer.bloom_height = bloom_height
  renderer.bloom_level1_texture = Some(bloom_level1_texture)
  renderer.bloom_level1_framebuffer = Some(bloom_level1_framebuffer)
  renderer.bloom_level1_blur_texture = Some(bloom_level1_blur_texture)
  renderer.bloom_level1_blur_framebuffer = Some(bloom_level1_blur_framebuffer)
  renderer.bloom_level1_width = bloom_level1_width
  renderer.bloom_level1_height = bloom_level1_height
  renderer.bloom_level2_texture = Some(bloom_level2_texture)
  renderer.bloom_level2_framebuffer = Some(bloom_level2_framebuffer)
  renderer.bloom_level2_blur_texture = Some(bloom_level2_blur_texture)
  renderer.bloom_level2_blur_framebuffer = Some(bloom_level2_blur_framebuffer)
  renderer.bloom_level2_width = bloom_level2_width
  renderer.bloom_level2_height = bloom_level2_height
}

///|
fn draw_line_group(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
  mesh : GpuMesh,
  depth_write : Bool,
) -> Unit raise {
  let gl = renderer.gl
  let draw = group.first
  let opacity : Float = from_js(js_get(draw, "opacity"))
  let mode = js_string(draw, "opacityMode")
  if mode == "additive" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
    gl_depth_mask(gl, false)
  } else if opacity < 0.9999 && mode == "auto" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(
      gl,
      gl_const(gl, "SRC_ALPHA"),
      gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
    )
    gl_depth_mask(gl, false)
  } else {
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_depth_mask(gl, depth_write)
  }
  let (program, line_u) = ensure_line_program(renderer)
  let u = to_js(line_u)
  gl_use_program(gl, program)
  let camera = js_get(plan, "camera")
  let environment = js_get(plan, "environment")
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(u, "uViewport"),
    Float::from_int(js_int(plan, "width")),
    Float::from_int(js_int(plan, "height")),
  )
  gl_uniform1f(gl, js_get(u, "uFocal"), js_float(camera, "focal"))
  gl_uniform2f(gl, js_get(u, "uJitter"), renderer.jitter_x, renderer.jitter_y)
  gl_uniform4f(
    gl,
    js_get(u, "uLens"),
    renderer.lens_x,
    renderer.lens_y,
    renderer.lens_focus,
    0.0,
  )
  gl_uniform1f(gl, js_get(u, "uLineWidth"), js_float(draw, "lineWidth"))
  gl_uniform3fv(gl, js_get(u, "uBaseColor"), to_js(draw_base_color(draw, plan)))
  gl_uniform1f(gl, js_get(u, "uEmissive"), from_js(js_get(draw, "emissive")))
  gl_uniform1f(gl, js_get(u, "uExposure"), js_float(environment, "exposure"))
  gl_uniform1f(gl, js_get(u, "uOpacity"), opacity)
  gl_uniform1i(gl, js_get(u, "uOpacityMode"), opacity_mode_code(mode))
  gl_uniform1f(
    gl,
    js_get(u, "uLinear"),
    if renderer.frame_linear {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(u, "uColoured"),
    if mesh.coloured {
      1.0F
    } else {
      0.0F
    },
  )
  let instance = ensure_gl_instance(renderer, plan, group)
  gl_bind_vao(gl, to_js(instance.vao))
  gl_draw_elements_instanced(
    gl,
    gl_const(gl, "TRIANGLES"),
    mesh.index_count,
    gl_const(gl, "UNSIGNED_INT"),
    0,
    instance.count,
  )
  gl_use_program(gl, renderer.program)
}

///|
fn draw_color_group(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
  ssr : Float,
  uniforms~ : JsObject = renderer.uniforms,
  depth_write~ : Bool = true,
) -> Unit raise {
  let gl = renderer.gl
  let draw = group.first
  let mesh = renderer_mesh(renderer, draw)
  if mesh.is_lines {
    if !renderer.in_probe &&
      mesh.index_count > 0 &&
      js_same_object(to_js(uniforms), to_js(renderer.uniforms)) {
      draw_line_group(renderer, plan, group, mesh, depth_write)
    }
    return
  }
  gl_uniform1f(gl, js_get(to_js(uniforms), "uSsr"), ssr)
  let opacity : Float = from_js(js_get(draw, "opacity"))
  let mode = js_string(draw, "opacityMode")
  if mode == "additive" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
    gl_depth_mask(gl, false)
  } else if (opacity < 0.9999 || draw_is_shell(draw)) && mode == "auto" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(
      gl,
      gl_const(gl, "SRC_ALPHA"),
      gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
    )
    gl_depth_mask(gl, false)
  } else {
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_depth_mask(gl, depth_write)
  }
  gl_uniform1f(gl, js_get(to_js(uniforms), "uOpacity"), opacity)
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uSpecular"),
    js_float(draw, "specular"),
  )
  gl_uniform1i(
    gl,
    js_get(to_js(uniforms), "uOpacityMode"),
    opacity_mode_code(js_string(draw, "opacityMode")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uTransmission"),
    from_js(js_get(draw, "transmission")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uAbsorption"),
    from_js(js_get(draw, "absorption")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uSky"),
    from_js(js_get(js_get(plan, "environment"), "skyStrength")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uShadowSoftness"),
    from_js(js_get(js_get(plan, "environment"), "shadowSoftness")),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(uniforms), "uBaseColor"),
    to_js(draw_base_color(draw, plan)),
  )
  let metallic : Float = from_js(js_get(draw, "metallic"))
  let roughness : Float = from_js(js_get(draw, "roughness"))
  let emissive : Float = from_js(js_get(draw, "emissive"))
  let clearcoat : Float = from_js(js_get(draw, "clearcoat"))
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uMaterial"),
    metallic,
    roughness,
    emissive,
    clearcoat,
  )
  let texture_id = js_int(draw, "textureId")
  let normal_id = js_int(draw, "normalTextureId")
  let roughness_id = js_int(draw, "roughnessTextureId")
  let emissive_id = js_int(draw, "emissiveTextureId")
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uPattern"),
    Float::from_int(js_int(draw, "pattern")),
    js_float(draw, "patternScale"),
    Float::from_int(draw_bone_base(draw)),
    if renderer_mesh(renderer, draw).coloured {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uTextureFlags"),
    if texture_id > 0 {
      1.0F
    } else {
      0.0F
    },
    if normal_id > 0 {
      1.0F
    } else {
      0.0F
    },
    if roughness_id > 0 {
      1.0F
    } else {
      0.0F
    },
    if emissive_id > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  let uv_scale = js_vec2(js_get(draw, "uvScale"))
  let uv_offset = js_vec2(js_get(draw, "uvOffset"))
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uUvTransform"),
    uv_scale.x,
    uv_scale.y,
    uv_offset.x,
    uv_offset.y,
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uMetallicFlag"),
    if js_int(draw, "metallicTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_normal_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_roughness_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_emissive_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_metallic_texture(renderer, draw)),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uAoMapFlag"),
    if js_int(draw, "aoTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uHeightScale"),
    js_float(draw, "heightScale"),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uScatter"),
    js_float(draw, "scatter"),
  )
  gl_uniform2f(
    gl,
    js_get(to_js(uniforms), "uShell"),
    js_float(draw, "shellEdge"),
    js_float(draw, "shellRim"),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE11"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_ao_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE12"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_height_texture(renderer, draw)),
  )
  let instance = ensure_gl_instance(renderer, plan, group)
  let mesh = renderer_mesh(renderer, draw)
  gl_bind_vao(gl, to_js(instance.vao))
  gl_draw_elements_instanced(
    gl,
    gl_const(gl, "TRIANGLES"),
    mesh.index_count,
    gl_const(gl, "UNSIGNED_INT"),
    0,
    instance.count,
  )
}

///|
fn resolve_color(renderer : GlRenderer, width : Int32, height : Int32) -> Unit {
  if renderer.scene_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "READ_FRAMEBUFFER"),
      renderer.msaa_framebuffer,
    )
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "DRAW_FRAMEBUFFER"),
      to_js(framebuffer),
    )
    gl_blit_framebuffer(
      gl,
      0,
      0,
      width,
      height,
      0,
      0,
      width,
      height,
      gl_const(gl, "COLOR_BUFFER_BIT"),
      gl_const(gl, "NEAREST"),
    )
  }
}

///|
fn resolve_depth(renderer : GlRenderer, width : Int32, height : Int32) -> Unit {
  if renderer.depth_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "READ_FRAMEBUFFER"),
      renderer.msaa_framebuffer,
    )
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "DRAW_FRAMEBUFFER"),
      to_js(framebuffer),
    )
    gl_blit_framebuffer(
      gl,
      0,
      0,
      width,
      height,
      0,
      0,
      width,
      height,
      gl_const(gl, "DEPTH_BUFFER_BIT"),
      gl_const(gl, "NEAREST"),
    )
  }
}

///|
fn run_ssao(renderer : GlRenderer, plan : JsValue, depth : GlTexture) -> Unit {
  let gl = renderer.gl
  let radius : Float = from_js(js_get(js_get(plan, "environment"), "aoRadius"))
  if renderer.ao_framebuffer is Some(framebuffer) {
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, renderer.ao_width, renderer.ao_height)
    gl_use_program(gl, renderer.ao_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
    gl_uniform1i(gl, js_get(to_js(renderer.ao_uniforms), "uDepth"), 0)
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.ao_uniforms), "uSize"),
      Float::from_int(renderer.scene_width),
      Float::from_int(renderer.scene_height),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.ao_uniforms), "uAspect"),
      Float::from_int(renderer.scene_width) /
      Float::from_int(renderer.scene_height),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.ao_uniforms), "uFocal"),
      js_float(js_get(plan, "camera"), "focal"),
    )
    gl_uniform1f(gl, js_get(to_js(renderer.ao_uniforms), "uRadius"), radius)
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    if renderer.ao_blur_framebuffer is Some(blur_framebuffer) {
      gl_bind_framebuffer(
        gl,
        gl_const(gl, "FRAMEBUFFER"),
        to_js(blur_framebuffer),
      )
      gl_use_program(gl, renderer.ao_blur_program)
      gl_bind_vao(gl, to_js(renderer.present_vao))
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.ao_texture is Some(texture) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      }
      gl_uniform1i(gl, js_get(to_js(renderer.ao_blur_uniforms), "uAo"), 0)
      gl_uniform2f(
        gl,
        js_get(to_js(renderer.ao_blur_uniforms), "uTexel"),
        1.0F / Float::from_int(renderer.ao_width),
        1.0F / Float::from_int(renderer.ao_height),
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    }
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
fn run_bloom(renderer : GlRenderer, plan : JsValue) -> Unit {
  let gl = renderer.gl
  let threshold : Float = from_js(
    js_get(js_get(plan, "environment"), "bloomThreshold"),
  )
  if renderer.bloom_framebuffer is Some(framebuffer) {
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, renderer.bloom_width, renderer.bloom_height)
    gl_use_program(gl, renderer.bloom_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    if renderer.scene_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.bloom_uniforms), "uScene"), 0)
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.bloom_uniforms), "uThreshold"),
      threshold,
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    if renderer.bloom_blur_framebuffer is Some(blur_framebuffer) {
      gl_bind_framebuffer(
        gl,
        gl_const(gl, "FRAMEBUFFER"),
        to_js(blur_framebuffer),
      )
      gl_use_program(gl, renderer.bloom_blur_program)
      gl_bind_vao(gl, to_js(renderer.present_vao))
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.bloom_texture is Some(texture) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      }
      gl_uniform1i(gl, js_get(to_js(renderer.bloom_blur_uniforms), "uBloom"), 0)
      gl_uniform2f(
        gl,
        js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
        1.0F / Float::from_int(renderer.bloom_width),
        0.0F,
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.bloom_blur_texture is Some(texture) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      }
      gl_uniform2f(
        gl,
        js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
        0.0F,
        1.0F / Float::from_int(renderer.bloom_height),
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    }
    match
      (
        renderer.bloom_level1_framebuffer,
        renderer.bloom_level1_texture,
        renderer.bloom_level1_blur_framebuffer,
        renderer.bloom_level1_blur_texture,
      ) {
      (
        Some(level_framebuffer),
        Some(level_texture),
        Some(level_blur_framebuffer),
        Some(level_blur_texture),
      ) => {
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_viewport(
          gl,
          0,
          0,
          renderer.bloom_level1_width,
          renderer.bloom_level1_height,
        )
        gl_use_program(gl, renderer.bloom_downsample_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        if renderer.bloom_texture is Some(texture) {
          gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
        }
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uSource"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uTexel"),
          1.0F / Float::from_int(renderer.bloom_width),
          1.0F / Float::from_int(renderer.bloom_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_blur_framebuffer),
        )
        gl_use_program(gl, renderer.bloom_blur_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(level_texture))
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uBloom"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          1.0F / Float::from_int(renderer.bloom_level1_width),
          0.0F,
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(
          gl,
          gl_const(gl, "TEXTURE_2D"),
          to_js(level_blur_texture),
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          0.0F,
          1.0F / Float::from_int(renderer.bloom_level1_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
      }
      _ => ()
    }
    match
      (
        renderer.bloom_level2_framebuffer,
        renderer.bloom_level2_texture,
        renderer.bloom_level2_blur_framebuffer,
        renderer.bloom_level2_blur_texture,
      ) {
      (
        Some(level_framebuffer),
        Some(level_texture),
        Some(level_blur_framebuffer),
        Some(level_blur_texture),
      ) => {
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_viewport(
          gl,
          0,
          0,
          renderer.bloom_level2_width,
          renderer.bloom_level2_height,
        )
        gl_use_program(gl, renderer.bloom_downsample_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        if renderer.bloom_level1_texture is Some(texture) {
          gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
        }
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uSource"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uTexel"),
          1.0F / Float::from_int(renderer.bloom_level1_width),
          1.0F / Float::from_int(renderer.bloom_level1_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_blur_framebuffer),
        )
        gl_use_program(gl, renderer.bloom_blur_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(level_texture))
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uBloom"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          1.0F / Float::from_int(renderer.bloom_level2_width),
          0.0F,
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(
          gl,
          gl_const(gl, "TEXTURE_2D"),
          to_js(level_blur_texture),
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          0.0F,
          1.0F / Float::from_int(renderer.bloom_level2_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
      }
      _ => ()
    }
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
fn ensure_overlay_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.overlay_width == width &&
    renderer.overlay_height == height &&
    renderer.overlay_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, renderer.hdr)
  for axis in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, axis),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for filter in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, filter),
      gl_const(gl, "LINEAR"),
    )
  }
  let depth = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for axis in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, axis),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for filter in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, filter),
      gl_const(gl, "NEAREST"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(depth),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 overlay framebuffer is incomplete: \{status}")
  }
  let ssr_depth = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(ssr_depth))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for filter in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, filter),
      gl_const(gl, "NEAREST"),
    )
  }
  for axis in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, axis),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let ssr_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(ssr_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(ssr_depth),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let ssr_status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if ssr_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 depth pre-pass framebuffer is incomplete: \{ssr_status}",
    )
  }
  renderer.ssr_depth_texture = Some(ssr_depth)
  renderer.ssr_depth_framebuffer = Some(ssr_framebuffer)
  renderer.overlay_texture = Some(texture)
  renderer.overlay_depth_texture = Some(depth)
  renderer.overlay_framebuffer = Some(framebuffer)
  renderer.overlay_width = width
  renderer.overlay_height = height
}

///|
// the far surface of every transmissive volume, frame sized, on its own
fn ensure_back_depth(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.back_depth_framebuffer is Some(_) &&
    renderer.back_depth_width == width &&
    renderer.back_depth_height == height {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE16"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for filter in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, filter),
      gl_const(gl, "NEAREST"),
    )
  }
  for axis in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, axis),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 far-depth framebuffer is incomplete: \{status}")
  }
  renderer.back_depth_texture = Some(texture)
  renderer.back_depth_framebuffer = Some(framebuffer)
  renderer.back_depth_width = width
  renderer.back_depth_height = height
}

///|
// the far surface of what the transmissive draws enclose: the depth pre-pass's own
// draw, with the greater compare over a buffer cleared to zero, so a pixel keeps the
// farthest face whatever the winding of the mesh
fn render_back_depth(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  from : Int32,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_back_depth(renderer, width, height)
  if renderer.back_depth_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    gl_depth_mask(gl, true)
    gl_clear_depth(gl, 0.0F)
    gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
    gl_depth_func(gl, gl_const(gl, "GREATER"))
    gl_use_program(gl, renderer.shadow_program)
    gl_uniform_matrix4fv(
      gl,
      js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
      false,
      camera_view_projection(plan),
    )
    for index in from..<groups.length() {
      if js_float(groups[index].first, "transmission") > 0.0001 {
        let mesh = renderer_mesh(renderer, groups[index].first)
        if mesh.is_lines {
          continue
        }
        let instance = ensure_gl_instance(renderer, plan, groups[index])
        gl_bind_vao(gl, to_js(instance.vao))
        gl_draw_elements_instanced(
          gl,
          gl_const(gl, "TRIANGLES"),
          mesh.index_count,
          gl_const(gl, "UNSIGNED_INT"),
          0,
          instance.count,
        )
      }
    }
    gl_bind_vao(gl, js_null())
    gl_depth_func(gl, gl_const(gl, "LEQUAL"))
    gl_clear_depth(gl, 1.0F)
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
// unit 16 carries the transmissive volumes' far surface, the scene's own depth until there is one
fn bind_back_depth(renderer : GlRenderer) -> Unit {
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE16"))
  if renderer.back_depth_texture is Some(back) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(back))
  } else if renderer.depth_texture is Some(depth) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
}

///|
fn render_depth_prepass(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_overlay_resources(renderer, width, height)
  if renderer.ssr_depth_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    gl_depth_mask(gl, true)
    gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
    gl_use_program(gl, renderer.shadow_program)
    gl_uniform_matrix4fv(
      gl,
      js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
      false,
      camera_view_projection(plan),
    )
    for index in 0..<groups.length() {
      let mesh = renderer_mesh(renderer, groups[index].first)
      if mesh.is_lines {
        continue
      }
      let instance = ensure_gl_instance(renderer, plan, groups[index])
      gl_bind_vao(gl, to_js(instance.vao))
      gl_draw_elements_instanced(
        gl,
        gl_const(gl, "TRIANGLES"),
        mesh.index_count,
        gl_const(gl, "UNSIGNED_INT"),
        0,
        instance.count,
      )
    }
    gl_bind_vao(gl, js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
fn render_overlay(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_overlay_resources(renderer, width, height)
  if renderer.overlay_framebuffer is Some(overlay) {
    let gl = renderer.gl
    if renderer.scene_framebuffer is Some(source) {
      gl_bind_framebuffer(gl, gl_const(gl, "READ_FRAMEBUFFER"), to_js(source))
      gl_bind_framebuffer(gl, gl_const(gl, "DRAW_FRAMEBUFFER"), to_js(overlay))
      gl_blit_framebuffer(
        gl,
        0,
        0,
        width,
        height,
        0,
        0,
        width,
        height,
        gl_const(gl, "COLOR_BUFFER_BIT"),
        gl_const(gl, "NEAREST"),
      )
    }
    if renderer.depth_framebuffer is Some(source) {
      gl_bind_framebuffer(gl, gl_const(gl, "READ_FRAMEBUFFER"), to_js(source))
      gl_bind_framebuffer(gl, gl_const(gl, "DRAW_FRAMEBUFFER"), to_js(overlay))
      gl_blit_framebuffer(
        gl,
        0,
        0,
        width,
        height,
        0,
        0,
        width,
        height,
        gl_const(gl, "DEPTH_BUFFER_BIT"),
        gl_const(gl, "NEAREST"),
      )
    }
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(overlay))
    gl_viewport(gl, 0, 0, width, height)
    gl_use_program(gl, renderer.program)
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.shadow_texture),
    )
    if renderer.scene_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    if renderer.depth_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    for index in opaque_count..<groups.length() {
      draw_color_group(renderer, plan, groups[index], 0.0F)
    }
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "FRAMEBUFFER"),
      renderer.msaa_framebuffer,
    )
  }
}

///|
// one float a texel: the share of its shading a transmissive surface keeps
fn ssr_scalar_texture(gl : Gl, width : Int32, height : Int32) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "R16F"),
    width,
    height,
    0,
    gl_const(gl, "RED"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  texture
}

///|
fn ssr_half(size : Int32) -> Int32 {
  if size / 2 < 1 {
    1
  } else {
    size / 2
  }
}

///|
fn ssr_colour_texture(gl : Gl, width : Int32, height : Int32) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, true)
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  texture
}

///|
// the reflection's parameters at full resolution over a depth of their own, and
// its trace at half resolution; the draw buffers of each are set once, here
fn ensure_ssr_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.ssr_width == width &&
    renderer.ssr_height == height &&
    renderer.ssr_param_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let material = ssr_colour_texture(gl, width, height)
  let frame = ssr_colour_texture(gl, width, height)
  let shading = ssr_colour_texture(gl, width, height)
  let extra = ssr_scalar_texture(gl, width, height)
  let trace = ssr_colour_texture(gl, ssr_half(width), ssr_half(height))
  let meta = ssr_colour_texture(gl, ssr_half(width), ssr_half(height))
  let depth = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "NEAREST"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  for
    (attachment, texture) in [
      ("COLOR_ATTACHMENT0", material),
      ("COLOR_ATTACHMENT1", frame),
      ("COLOR_ATTACHMENT2", shading),
      ("COLOR_ATTACHMENT3", extra),
    ] {
    gl_framebuffer_texture_2d(
      gl,
      gl_const(gl, "FRAMEBUFFER"),
      gl_const(gl, attachment),
      gl_const(gl, "TEXTURE_2D"),
      to_js(texture),
      0,
    )
  }
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(depth),
    0,
  )
  gl_draw_buffers(
    gl,
    js_array_from([
      gl_const(gl, "COLOR_ATTACHMENT0"),
      gl_const(gl, "COLOR_ATTACHMENT1"),
      gl_const(gl, "COLOR_ATTACHMENT2"),
      gl_const(gl, "COLOR_ATTACHMENT3"),
    ]),
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  let trace_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(trace_framebuffer))
  for
    (attachment, texture) in [
      ("COLOR_ATTACHMENT0", trace),
      ("COLOR_ATTACHMENT1", meta),
    ] {
    gl_framebuffer_texture_2d(
      gl,
      gl_const(gl, "FRAMEBUFFER"),
      gl_const(gl, attachment),
      gl_const(gl, "TEXTURE_2D"),
      to_js(texture),
      0,
    )
  }
  gl_draw_buffers(
    gl,
    js_array_from([
      gl_const(gl, "COLOR_ATTACHMENT0"),
      gl_const(gl, "COLOR_ATTACHMENT1"),
    ]),
  )
  let trace_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") ||
    trace_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 reflection framebuffer is incomplete: \{status}, \{trace_status}",
    )
  }
  renderer.ssr_material_texture = Some(material)
  renderer.ssr_frame_texture = Some(frame)
  renderer.ssr_shading_texture = Some(shading)
  renderer.ssr_extra_texture = Some(extra)
  renderer.ssr_opaque_depth_texture = Some(depth)
  renderer.ssr_trace_texture = Some(trace)
  renderer.ssr_trace_meta_texture = Some(meta)
  renderer.ssr_param_framebuffer = Some(framebuffer)
  renderer.ssr_trace_framebuffer = Some(trace_framebuffer)
  renderer.ssr_width = width
  renderer.ssr_height = height
}

///|
// the glossy opaque groups are drawn once more, into the reflection parameters
// only, over a depth of the opaque groups that this pass writes first at every
// pixel's centre: what stands in front of them in a transparent group does not
// hide their reflection. A refractive surface is written after them, over the same
// depth and over the farther of two such surfaces
fn render_ssr_params(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_ssr_resources(renderer, width, height)
  if renderer.ssr_param_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    // the depth pre-pass draws with a program that has no colour output, which this
    // driver refuses while a colour attachment is a draw buffer; the attachments go
    // back to being draw buffers before anything writes them
    gl_draw_buffers(
      gl,
      js_array_from([
        gl_const(gl, "NONE"),
        gl_const(gl, "NONE"),
        gl_const(gl, "NONE"),
        gl_const(gl, "NONE"),
      ]),
    )
    gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
    gl_depth_mask(gl, true)
    gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
    gl_use_program(gl, renderer.shadow_program)
    gl_uniform_matrix4fv(
      gl,
      js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
      false,
      camera_view_projection(plan),
    )
    for index in 0..<groups.length() {
      if index < opaque_count || group_refractive(groups[index]) {
        let instance = ensure_gl_instance(renderer, plan, groups[index])
        let mesh = renderer_mesh(renderer, groups[index].first)
        gl_bind_vao(gl, to_js(instance.vao))
        gl_draw_elements_instanced(
          gl,
          gl_const(gl, "TRIANGLES"),
          mesh.index_count,
          gl_const(gl, "UNSIGNED_INT"),
          0,
          instance.count,
        )
      }
    }
    gl_bind_vao(gl, js_null())
    gl_draw_buffers(
      gl,
      js_array_from([
        gl_const(gl, "COLOR_ATTACHMENT0"),
        gl_const(gl, "COLOR_ATTACHMENT1"),
        gl_const(gl, "COLOR_ATTACHMENT2"),
        gl_const(gl, "COLOR_ATTACHMENT3"),
      ]),
    )
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
    gl_depth_mask(gl, false)
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_use_program(gl, renderer.ssr_param_program)
    let uniforms = to_js(renderer.ssr_param_uniforms)
    let camera = js_get(plan, "camera")
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraPosition"),
      to_js(raw_vec3(js_get(camera, "position"))),
    )
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraTarget"),
      to_js(raw_vec3(js_get(camera, "target"))),
    )
    gl_uniform2f(
      gl,
      js_get(uniforms, "uViewport"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
    gl_uniform1f(
      gl,
      js_get(uniforms, "uParallaxOcclusion"),
      renderer.quality_parallax,
    )
    for index in 0..<opaque_count {
      if group_glossy(groups[index]) {
        draw_color_group(
          renderer,
          plan,
          groups[index],
          0.0F,
          uniforms=renderer.ssr_param_uniforms,
          depth_write=false,
        )
      }
    }
    for index in opaque_count..<groups.length() {
      if group_refractive(groups[index]) {
        draw_color_group(
          renderer,
          plan,
          groups[index],
          0.0F,
          uniforms=renderer.ssr_param_uniforms,
          depth_write=false,
        )
      }
    }
    gl_depth_mask(gl, true)
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
// a reflection is traced for one texel in two along each axis, from the
// parameters of the nearest of the four it covers
fn render_ssr_trace(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  reflect_overlay : Bool,
) -> Unit {
  if renderer.ssr_trace_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, ssr_half(width), ssr_half(height))
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
    gl_use_program(gl, renderer.ssr_trace_program)
    let uniforms = to_js(renderer.ssr_trace_uniforms)
    let camera = js_get(plan, "camera")
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraPosition"),
      to_js(raw_vec3(js_get(camera, "position"))),
    )
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraTarget"),
      to_js(raw_vec3(js_get(camera, "target"))),
    )
    gl_uniform2f(
      gl,
      js_get(uniforms, "uViewport"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
    // the same scene colour and scene depth the inline trace of the transparent
    // groups reads after this
    let source = if reflect_overlay {
      renderer.overlay_texture
    } else {
      renderer.scene_texture
    }
    let depth = if reflect_overlay {
      renderer.ssr_depth_texture
    } else {
      renderer.depth_texture
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
    if source is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
    if renderer.ssr_material_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
    if renderer.ssr_frame_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
    if renderer.ssr_extra_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
    if depth is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
// the reflection's radiance takes the analytic sky's place where something was
// hit: the difference, times the specular share, is added to the scene
fn render_ssr_replace(
  renderer : GlRenderer,
  plan : JsValue,
  target : JsValue,
  width : Int32,
  height : Int32,
  ssr : Float,
  transmissive~ : Bool = false,
) -> Unit {
  let gl = renderer.gl
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), target)
  gl_viewport(gl, 0, 0, width, height)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_enable(gl, gl_const(gl, "BLEND"))
  gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
  gl_use_program(gl, renderer.ssr_replace_program)
  let uniforms = to_js(renderer.ssr_replace_uniforms)
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
  gl_uniform1f(gl, js_get(uniforms, "uSsr"), ssr)
  // the scene carries the exposure, so does the analytic sky it is compared with
  let exposure = js_float(environment, "exposure")
  let ambient = linear_color_values(js_string(environment, "ambientColor"))
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uAmbientColor"),
    to_js(
      js_array_from([
        ambient[0] * exposure,
        ambient[1] * exposure,
        ambient[2] * exposure,
      ]),
    ),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  let light_color : String = from_js(js_get(light, "color"))
  let light_rgb = linear_color_values(light_color)
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightColor"),
    to_js(
      js_array_from([
        light_rgb[0] * exposure,
        light_rgb[1] * exposure,
        light_rgb[2] * exposure,
      ]),
    ),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uSky"),
    from_js(js_get(environment, "skyStrength")),
  )
  gl_uniform1f(gl, js_get(uniforms, "uHaze"), js_float(environment, "haze"))
  gl_uniform1f(
    gl,
    js_get(uniforms, "uHazeDistance"),
    js_float(environment, "hazeDistance"),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uTransmissive"),
    if transmissive {
      1.0F
    } else {
      0.0F
    },
  )
  for
    (unit, texture) in [
      ("TEXTURE1", renderer.ssr_trace_texture),
      ("TEXTURE2", renderer.ssr_trace_meta_texture),
      ("TEXTURE3", renderer.ssr_material_texture),
      ("TEXTURE4", renderer.ssr_frame_texture),
      ("TEXTURE5", renderer.ssr_shading_texture),
    ] {
    gl_active_texture(gl, gl_const(gl, unit))
    if texture is Some(resource) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(resource))
    }
  }
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|
fn profile_mark(renderer : GlRenderer, label : String) -> Unit {
  if renderer.profile {
    gl_read_pixel_sync(renderer.gl, renderer.profile_target)
    renderer.profile_marks.push(label)
    renderer.profile_times.push(performance_now())
  }
}

///|
fn profile_report(renderer : GlRenderer) -> JsArray {
  let names : Array[String] = []
  let totals : Array[Float] = []
  let counts : Array[Int32] = []
  for index in 1..<renderer.profile_marks.length() {
    let label = renderer.profile_marks[index]
    if label == "start" {
      continue
    }
    let spent = renderer.profile_times[index] -
      renderer.profile_times[index - 1]
    let mut found = -1
    for slot in 0..<names.length() {
      if names[slot] == label {
        found = slot
      }
    }
    if found < 0 {
      names.push(label)
      totals.push(0.0F)
      counts.push(0)
      found = names.length() - 1
    }
    totals[found] = totals[found] + spent
    counts[found] = counts[found] + 1
  }
  renderer.profile_marks.clear()
  renderer.profile_times.clear()
  let passes : Array[JsObject] = []
  for slot in 0..<names.length() {
    let entry = js_object_new()
    js_set(entry, "name", to_js(names[slot]))
    js_set(entry, "ms", to_js(totals[slot] / Float::from_int(counts[slot])))
    passes.push(entry)
  }
  js_array_from(passes)
}

///|
fn frame_texture_gl(renderer : GlRenderer, texture : JsValue) -> GlTexture {
  let gl = renderer.gl
  let key : String = from_js(js_get(texture, "key"))
  let width : Int32 = from_js(js_get(texture, "width"))
  let height : Int32 = from_js(js_get(texture, "height"))
  let depth : Int32 = from_js(js_get(texture, "depth"))
  let format : String = from_js(js_get(texture, "format"))
  let pixels : JsUint8Array = from_js(js_get(texture, "pixels"))
  let shape = (width << 20) | (height << 10) | depth
  let (internal, channels) = if format == "r8" {
    (gl_const(gl, "R8"), gl_const(gl, "RED"))
  } else {
    (gl_const(gl, "RGBA8"), gl_const(gl, "RGBA"))
  }
  let repeat = js_string_or(js_get(texture, "wrap"), "clamp") == "repeat"
  let fixed = !(js_is_undefined(js_get(texture, "static")) ||
    js_is_null(js_get(texture, "static"))) &&
    from_js(js_get(texture, "static"))
  let addressing = if repeat {
    gl_const(gl, "REPEAT")
  } else {
    gl_const(gl, "CLAMP_TO_EDGE")
  }
  let target = gl_const(gl, "TEXTURE_3D")
  let bytes = gl_const(gl, "UNSIGNED_BYTE")
  let mut found = -1
  for index in 0..<renderer.frame_keys.length() {
    if renderer.frame_keys[index] == key {
      found = index
    }
  }
  let allocate = fn(texture : GlTexture) -> Unit {
    if depth == 1 {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      gl_tex_image_2d_rgba(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        0,
        internal,
        width,
        height,
        0,
        channels,
        bytes,
        pixels,
      )
    } else {
      gl_bind_texture(gl, target, to_js(texture))
      gl_tex_image_3d(
        gl, target, 0, internal, width, height, depth, 0, channels, bytes, pixels,
      )
    }
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  if found < 0 {
    let handle = gl_create_texture(gl)
    allocate(handle)
    let wrap_target = if depth == 1 {
      gl_const(gl, "TEXTURE_2D")
    } else {
      target
    }
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_MIN_FILTER"),
      gl_const(gl, "LINEAR"),
    )
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_MAG_FILTER"),
      gl_const(gl, "LINEAR"),
    )
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_WRAP_S"),
      addressing,
    )
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_WRAP_T"),
      addressing,
    )
    if depth > 1 {
      gl_tex_parameteri(gl, target, gl_const(gl, "TEXTURE_WRAP_R"), addressing)
    }
    renderer.frame_keys.push(key)
    renderer.frame_textures.push(handle)
    renderer.frame_shapes.push(shape)
    handle
  } else {
    let handle = renderer.frame_textures[found]
    if renderer.frame_shapes[found] != shape {
      allocate(handle)
      renderer.frame_shapes[found] = shape
    } else if fixed {
      let keep = handle
      ignore(keep)
    } else if depth == 1 {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(handle))
      gl_tex_image_2d_rgba(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        0,
        internal,
        width,
        height,
        0,
        channels,
        bytes,
        pixels,
      )
    } else {
      gl_bind_texture(gl, target, to_js(handle))
      gl_tex_sub_image_3d(
        gl, target, 0, 0, 0, 0, width, height, depth, channels, bytes, pixels,
      )
    }
    handle
  }
}

///|
fn render_gl_sky_bg(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  sky_bg : Float,
  star_field : Float,
  linear : Bool,
) -> Unit {
  let gl = renderer.gl
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let u = to_js(renderer.sky_bg_uniforms)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_depth_mask(gl, false)
  gl_use_program(gl, renderer.sky_bg_program)
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(u, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(u, "uFocal"), js_float(camera, "focal"))
  gl_uniform3fv(
    gl,
    js_get(u, "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(u, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightColor"),
    to_js(linear_color(js_string(light, "color"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  gl_uniform1f(gl, js_get(u, "uSkyBackground"), sky_bg)
  gl_uniform1f(gl, js_get(u, "uStarField"), star_field)
  gl_uniform1f(gl, js_get(u, "uExposure"), js_float(environment, "exposure"))
  gl_uniform1f(gl, js_get(u, "uLinear"), if linear { 1.0F } else { 0.0F })
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_depth_mask(gl, true)
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|
// the direction the probe's face `face` looks in: along the axes of an
// orthonormal basis that has no axis upright (the shader's constants,
// SPACE_TIME_PROBE)
fn probe_axis(face : Int32) -> (Float, Float, Float) {
  let a = 0.57735026919F
  let b = 0.70710678118F
  let c = 0.40824829046F
  match face {
    0 => (a, a, a)
    1 => (-a, -a, -a)
    2 => (b, -b, 0.0F)
    3 => (-b, b, 0.0F)
    4 => (c, c, -2.0F * c)
    _ => (-c, -c, 2.0F * c)
  }
}

///|
// one side of a probe face: three quarters of the frame's height, from 96 to
// 384, in steps of 32. The lens near the shadow shows twice as much direction
// in a pixel as the frame does, so a texel of the probe may be about twice as
// wide as a pixel and the image it gives is no coarser than the frame
fn probe_face_size(height : Int32, structure~ : Bool = true) -> Int32 {
  // a structure's lens shows twice as much direction in a pixel as the frame does, so its
  // probe is three quarters of the frame's height; the indirect light goes through a table
  // of sixteen by thirty-two directions and needs a quarter
  let share = if structure { 3 } else { 1 }
  let size = height * share / 4 / 32 * 32
  if size < 96 {
    96
  } else if size > 384 {
    384
  } else {
    size
  }
}

///|
// the probe's atlas: three faces by two of `face` to a side in a float colour
// texture, with a depth of its own
fn ensure_probe_resources(renderer : GlRenderer, face : Int32) -> Unit raise {
  if renderer.probe_framebuffer is Some(_) && renderer.probe_face == face {
    return
  }
  let gl = renderer.gl
  let width = face * 3
  let height = face * 2
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA16F"),
    width,
    height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let depth = gl_create_renderbuffer(gl)
  gl_bind_renderbuffer(gl, gl_const(gl, "RENDERBUFFER"), depth)
  gl_renderbuffer_storage_multisample(
    gl,
    gl_const(gl, "RENDERBUFFER"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_framebuffer_renderbuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "RENDERBUFFER"),
    depth,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene probe framebuffer is incomplete: \{status}",
    )
  }
  renderer.probe_texture = Some(texture)
  renderer.probe_framebuffer = Some(framebuffer)
  renderer.probe_face = face
  renderer.probe_key = ""
}

///|
// where the scene probe stands: at the structure's centre where there is one, else where
// scene_probe_centre puts it
fn probe_position(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
) -> Vec3F {
  let structure = js_get(plan, "spaceTime")
  if !js_is_null(structure) && !js_is_undefined(structure) {
    return js_vec3(js_get(structure, "position"))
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
// the scene probe: the opaque scene drawn from the structure's centre into
// six faces of one atlas, by the main program with the camera put at the
// centre, turned to a face and given a focal length of one. The lens is taken
// to sit where the structure is, so what surrounds it is what a bent ray
// leaves toward; a probe from the camera would move the lens to the eye and
// repeat whatever stands in front of the structure beside its own outline.
// Not drawn again while the scene, the centre and the frame are the ones it
// was drawn for. It holds what stands in each direction, lit the same way and
// with the same exposure, without the frame's own passes that read the frame
// (the occlusion, the reflection, the lens)
fn render_gl_probe(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  width : Int32,
  height : Int32,
  face : Int32,
  ao_strength : Float,
  linear~ : Bool = true,
) -> Bool raise {
  let gl = renderer.gl
  let camera = js_get(plan, "camera")
  let position = probe_position(renderer, plan, groups, opaque_count)
  let snapshot = js_string(plan, "snapshotHashHex")
  let install = js_string(plan, "installHashHex")
  let key = "\{snapshot}|\{install}|\{position.x},\{position.y},\{position.z}|" +
    "\{face}|\{renderer.anisotropy}"
  if renderer.probe_key == key {
    return false
  }
  ensure_probe_resources(renderer, face)
  // the probe is drawn by the frame's program, which may read the table: until this frame's
  // table is made the unit holds a transparent texel, so the table covers no direction
  gl_active_texture(gl, gl_const(gl, "TEXTURE17"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.blank_texture))
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  let framebuffer = renderer.probe_framebuffer.unwrap()
  let uniforms = to_js(renderer.uniforms)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_viewport(gl, 0, 0, face * 3, face * 2)
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, true)
  gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
  gl_clear(
    gl,
    gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
  )
  gl_use_program(gl, renderer.program)
  // the unit the structure pass reads the probe on holds nothing of the probe
  // while the probe is drawn into
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.shadow_texture),
  )
  gl_uniform1f(gl, js_get(uniforms, "uAoStrength"), 0.0F)
  gl_uniform2f(gl, js_get(uniforms, "uJitter"), 0.0F, 0.0F)
  // the probe holds linear radiance with the exposure on it whatever path the frame takes:
  // the indirect light's table divides the exposure out again
  gl_uniform1f(gl, js_get(uniforms, "uLinear"), 1.0F)
  // the lens is off but its focus is not zero: the vertex shader divides by it
  gl_uniform4f(gl, js_get(uniforms, "uLens"), 0.0F, 0.0F, 1.0F, 0.0F)
  gl_uniform2f(
    gl,
    js_get(uniforms, "uViewport"),
    Float::from_int(face),
    Float::from_int(face),
  )
  gl_uniform1f(gl, js_get(uniforms, "uFocal"), 1.0F)
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraPosition"),
    to_js(js_array_from([position.x, position.y, position.z])),
  )
  renderer.in_probe = true
  for face_index in 0..<6 {
    let (x, y, z) = probe_axis(face_index)
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraTarget"),
      to_js(js_array_from([position.x + x, position.y + y, position.z + z])),
    )
    gl_viewport(
      gl,
      face_index % 3 * face,
      (1 - face_index / 3) * face,
      face,
      face,
    )
    for index in 0..<opaque_count {
      draw_color_group(renderer, plan, groups[index], 0.0F)
    }
  }
  renderer.in_probe = false
  // what the frame holds is put back for the passes that follow: the frame's
  // own clear colour and its camera
  gl_clear_color(
    gl,
    renderer.linear_clear[0],
    renderer.linear_clear[1],
    renderer.linear_clear[2],
    1.0F,
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
  gl_uniform1f(gl, js_get(uniforms, "uAoStrength"), ao_strength)
  gl_uniform1f(
    gl,
    js_get(uniforms, "uLinear"),
    if linear {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uJitter"),
    renderer.jitter_x,
    renderer.jitter_y,
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uLens"),
    renderer.lens_x,
    renderer.lens_y,
    renderer.lens_focus,
    0.0F,
  )
  renderer.probe_key = key
  true
}

///|
// the structure's centre, radius and extent come from `plan.spaceTime`; the
// matter's axis, edges, temperature, brightness, time, loop and turbulence from
// `plan.celestial`, or nothing when the structure is a bare lens
fn render_gl_space_time(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  sky_bg : Float,
  star_field : Float,
  linear : Bool,
  probe : Bool,
) -> Unit {
  let gl = renderer.gl
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let structure = js_get(plan, "spaceTime")
  let matter = js_get(plan, "celestial")
  let has_matter = !js_is_null(matter) && !js_is_undefined(matter)
  let u = to_js(renderer.space_time_uniforms)
  let matter_float = fn(name : String, fallback : Float) -> Float {
    if has_matter {
      js_float(matter, name)
    } else {
      fallback
    }
  }
  // the scene's opaque geometry is already there: the structure stays behind what stands nearer than it does and covers what stands farther
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_depth_mask(gl, false)
  gl_use_program(gl, renderer.space_time_program)
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(u, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(u, "uFocal"), js_float(camera, "focal"))
  gl_uniform3fv(
    gl,
    js_get(u, "uStructureCentre"),
    to_js(raw_vec3(js_get(structure, "position"))),
  )
  gl_uniform1f(gl, js_get(u, "uStructureRadius"), js_float(structure, "radius"))
  let axis = if has_matter {
    js_vec3(js_get(matter, "axis"))
  } else {
    Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, }
  }
  let axis_words : Array[Float] = [axis.x, axis.y, axis.z]
  gl_uniform3fv(gl, js_get(u, "uMatterAxis"), to_js(js_array_from(axis_words)))
  gl_uniform4f(
    gl,
    js_get(u, "uDisk"),
    matter_float("inner", 1.0F),
    matter_float("outer", 0.0F),
    if has_matter {
      Float::from_int(js_int(matter, "temperature"))
    } else {
      0.0F
    },
    matter_float("brightness", 0.0F),
  )
  gl_uniform4f(
    gl,
    js_get(u, "uField"),
    matter_float("time", 0.0F),
    matter_float("loop", 0.0F),
    matter_float("turbulence", 0.0F),
    js_float(structure, "extent"),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(u, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightColor"),
    to_js(linear_color(js_string(light, "color"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  gl_uniform1f(gl, js_get(u, "uSkyBackground"), sky_bg)
  gl_uniform1f(gl, js_get(u, "uStarField"), star_field)
  gl_uniform1f(gl, js_get(u, "uExposure"), js_float(environment, "exposure"))
  gl_uniform1f(gl, js_get(u, "uLinear"), if linear { 1.0F } else { 0.0F })
  // the scene probe on a unit nothing else uses while the structure is drawn
  gl_uniform1i(gl, js_get(u, "uProbe"), 15)
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  if probe && renderer.probe_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    gl_uniform1f(gl, js_get(u, "uProbeOn"), 1.0F)
    gl_uniform1f(
      gl,
      js_get(u, "uProbeTexel"),
      0.5F / Float::from_int(renderer.probe_face),
    )
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
    gl_uniform1f(gl, js_get(u, "uProbeOn"), 0.0F)
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_depth_mask(gl, true)
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|
fn ensure_volume_half_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.volume_half_framebuffer is Some(_) &&
    renderer.volume_half_width == width &&
    renderer.volume_half_height == height {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA16F"),
    width,
    height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 half-res volume framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  renderer.volume_half_texture = Some(texture)
  renderer.volume_half_framebuffer = Some(framebuffer)
  renderer.volume_half_width = width
  renderer.volume_half_height = height
}

///|
// what the volume program reads for the whole frame; a second volume program
// is given the same before its first draw of a frame
fn volume_globals(
  gl : Gl,
  renderer : GlRenderer,
  plan : JsValue,
  environment : JsValue,
  camera : JsValue,
  uniforms : JsValue,
  width : Int32,
  height : Int32,
) -> Unit {
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightColor"),
    to_js(linear_color(js_string(js_get(plan, "light"), "color"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uExposure"),
    js_float(environment, "exposure"),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uLinear"),
    if renderer.hdr {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1i(gl, js_get(uniforms, "uSceneDepth"), 0)
  gl_uniform1i(gl, js_get(uniforms, "uDensity"), 1)
  gl_uniform1i(gl, js_get(uniforms, "uColour"), 2)
  gl_uniform1i(gl, js_get(uniforms, "uNoise"), 4)
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightPosition"),
    to_js(raw_vec3(js_get(js_get(plan, "light"), "position"))),
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uHaze"),
    js_float(environment, "haze"),
    js_float(environment, "hazeDistance"),
  )
}

///|
// a specialised volume program, compiled the first time a field that needs
// its switches is drawn (1 the normal shading, 2 the geometry shadow a field
// receives, 4 the field's own shadow)
fn ensure_volume_variant(
  renderer : GlRenderer,
  flags : Int32,
) -> (GlProgram, JsObject) raise {
  for built in renderer.volume_variants {
    if built.flags == flags {
      return (built.program, built.uniforms)
    }
  }
  let gl = renderer.gl
  let program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    volume_fragment_source(flags),
  )
  let uniforms = uniform_map(gl, program, volume_uniform_names(flags))
  renderer.volume_variants.push({ flags, program, uniforms, })
  (program, uniforms)
}

///|
// what one field brings to a volume program: its three textures and the
// uniforms that describe it. flags says which specialised program is current
fn volume_field_state(
  renderer : GlRenderer,
  field : JsValue,
  uniforms : JsValue,
  flags : Int32,
) -> Unit {
  let gl = renderer.gl
  let noise = js_string(field, "source") == "noise"
  let density = if noise {
    frame_texture_gl(renderer, js_get(field, "noise"))
  } else {
    frame_texture_gl(renderer, js_get(field, "density"))
  }
  let colour = if noise {
    density
  } else {
    frame_texture_gl(renderer, js_get(field, "colour"))
  }
  let noise_texture = density
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if renderer.depth_texture is Some(depth_map) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_map))
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_3D"), to_js(density))
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_3D"), to_js(colour))
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_3D"), to_js(noise_texture))
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCentre"),
    to_js(raw_vec3(js_get(field, "centre"))),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uHalfExtent"),
    to_js(raw_vec3(js_get(field, "halfExtent"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uMaxDensity"),
    js_float(field, "maxDensity"),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uExtinction"),
    js_float(field, "extinction"),
  )
  gl_uniform1f(gl, js_get(uniforms, "uEmission"), js_float(field, "emission"))
  gl_uniform1f(
    gl,
    js_get(uniforms, "uAnisotropy"),
    js_float(field, "anisotropy"),
  )
  gl_uniform1i(gl, js_get(uniforms, "uLightSteps"), js_int(field, "lightSteps"))
  gl_uniform1f(gl, js_get(uniforms, "uEdgeFade"), js_float(field, "edgeFade"))
  if (flags & 1) != 0 {
    gl_uniform4f(
      gl,
      js_get(uniforms, "uNormal"),
      js_float(field, "normalShading"),
      js_float(field, "rim"),
      Float::from_int(js_int(field, "resolution")),
      0.0F,
    )
  }
  let noise_offset = js_vec2(js_get(field, "offset"))
  let noise_colour = linear_color(js_string(field, "color"))
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseA"),
    js_float(field, "octaves"),
    js_float(field, "frequency"),
    js_float(field, "coverage"),
    js_float(field, "densityScale"),
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseB"),
    js_float(field, "detail"),
    js_float(field, "warp"),
    js_float(field, "baseFeather"),
    if noise {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseC"),
    noise_offset.x,
    noise_offset.y,
    from_js(js_array_get(to_js(noise_colour), 0)),
    from_js(js_array_get(to_js(noise_colour), 1)),
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseD"),
    from_js(js_array_get(to_js(noise_colour), 2)),
    js_float(field, "scatterOctaves"),
    js_float(field, "powder"),
    js_float(field, "ambientGradient"),
  )
}

///|
// the key light's transmittance through the fields that cast, a square the
// size of a quarter of the shadow map's side, made the first time a field casts
fn ensure_field_shadow_target(renderer : GlRenderer) -> Unit raise {
  if renderer.field_shadow_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA16F"),
    FIELD_SHADOW_SIZE,
    FIELD_SHADOW_SIZE,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 field shadow framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  renderer.field_shadow_texture = Some(texture)
  renderer.field_shadow_framebuffer = Some(framebuffer)
}

///|
// what the fields that cast keep of the key light on its way to the scene: for
// each of them a texel is a line along the light's axis through a frame with
// the shadow map's sides and the casting fields' own depth, and what the field
// takes out along it is integrated; the fields multiply into one map, cleared
// to one
fn render_field_shadow(renderer : GlRenderer, plan : JsValue) -> Unit raise {
  ensure_field_shadow_target(renderer)
  let gl = renderer.gl
  if renderer.field_shadow_framebuffer is Some(framebuffer) {
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  }
  gl_viewport(gl, 0, 0, FIELD_SHADOW_SIZE, FIELD_SHADOW_SIZE)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, false)
  gl_clear_color(gl, 1.0F, 1.0F, 1.0F, 1.0F)
  gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
  gl_enable(gl, gl_const(gl, "BLEND"))
  gl_blend_func(gl, gl_const(gl, "DST_COLOR"), gl_const(gl, "ZERO"))
  let (program, uniform_map) = ensure_volume_variant(renderer, 4)
  gl_use_program(gl, program)
  gl_bind_vao(gl, to_js(renderer.present_vao))
  let uniforms = to_js(uniform_map)
  let size = Float::from_int(FIELD_SHADOW_SIZE)
  gl_uniform2f(gl, js_get(uniforms, "uViewport"), size, size)
  gl_uniform_matrix4fv(
    gl,
    js_get(uniforms, "uInvLightVP"),
    false,
    js_f32_array(invert4(field_shadow_view_projection_words(plan))),
  )
  gl_uniform1i(gl, js_get(uniforms, "uSceneDepth"), 0)
  gl_uniform1i(gl, js_get(uniforms, "uDensity"), 1)
  gl_uniform1i(gl, js_get(uniforms, "uColour"), 2)
  gl_uniform1i(gl, js_get(uniforms, "uNoise"), 4)
  let scatters = js_get(plan, "scatters")
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    if js_float(field, "castShadow") <= 0.0001F {
      continue
    }
    volume_field_state(renderer, field, uniforms, 4)
    gl_uniform4f(
      gl,
      js_get(uniforms, "uCastShadow"),
      js_float(field, "castShadow"),
      0.0F,
      0.0F,
      0.0F,
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  }
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, true)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}

///|
fn render_volumes(
  renderer : GlRenderer,
  plan : JsValue,
  target_fbo : JsValue,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let gl = renderer.gl
  let scatters = js_get(plan, "scatters")
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  gl_use_program(gl, renderer.volume_program)
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, false)
  gl_enable(gl, gl_const(gl, "BLEND"))
  gl_blend_func(
    gl,
    gl_const(gl, "SRC_ALPHA"),
    gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
  )
  volume_globals(
    gl,
    renderer,
    plan,
    environment,
    camera,
    to_js(renderer.volume_uniforms),
    width,
    height,
  )
  // a field that uses the normal shading is drawn by its own program, compiled
  // the first time one is drawn: the default program holds none of that code
  let mut uniforms = to_js(renderer.volume_uniforms)
  let mut program = renderer.volume_program
  let mut flags_now = 0
  let mut shadow_bound = false
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    let noise = js_string(field, "source") == "noise"
    // 1 the normal shading, 2 the geometry shadow a field receives
    let flags = (if js_float(field, "normalShading") > 0.0F ||
        js_float(field, "rim") > 0.0F {
        1
      } else {
        0
      }) |
      (if js_float(field, "receiveShadow") > 0.0F { 2 } else { 0 })
    if flags != flags_now {
      flags_now = flags
      if flags == 0 {
        program = renderer.volume_program
        uniforms = to_js(renderer.volume_uniforms)
        gl_use_program(gl, program)
      } else {
        let (variant_program, variant_uniforms) = ensure_volume_variant(
          renderer, flags,
        )
        program = variant_program
        uniforms = to_js(variant_uniforms)
        gl_use_program(gl, program)
        volume_globals(
          gl, renderer, plan, environment, camera, uniforms, width, height,
        )
        if (flags & 2) != 0 {
          // the light's matrix is the frame's; the depth map is on unit 5
          gl_uniform_matrix4fv(
            gl,
            js_get(uniforms, "uLightVP"),
            false,
            light_view_projection(plan),
          )
          gl_uniform1i(gl, js_get(uniforms, "uShadowMap"), 5)
        }
      }
    }
    if (flags & 2) != 0 {
      // the key light's depth map, for this field's samples to look up
      gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
      gl_bind_texture(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        to_js(renderer.shadow_texture),
      )
      shadow_bound = true
      gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
      gl_uniform4f(
        gl,
        js_get(uniforms, "uVolumeShadow"),
        js_float(field, "receiveShadow"),
        0.0F,
        0.0F,
        0.0F,
      )
    }
    volume_field_state(renderer, field, uniforms, flags)
    let scaled = noise && renderer.volume_resolution < 0.999F
    if scaled {
      let vw = scaled_volume_size(width, renderer.volume_resolution)
      let vh = scaled_volume_size(height, renderer.volume_resolution)
      ensure_volume_half_resources(renderer, vw, vh)
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.depth_texture is Some(depth_map) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_map))
      }
      if renderer.volume_half_framebuffer is Some(half_fbo) &&
        renderer.volume_half_texture is Some(half_tex) {
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(half_fbo))
        gl_viewport(gl, 0, 0, vw, vh)
        gl_disable(gl, gl_const(gl, "BLEND"))
        gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
        gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
        gl_uniform2f(
          gl,
          js_get(uniforms, "uViewport"),
          Float::from_int(vw),
          Float::from_int(vh),
        )
        gl_uniform2f(
          gl,
          js_get(uniforms, "uVolumeConfig"),
          Float::from_int(renderer.volume_steps),
          1.0F,
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), target_fbo)
        gl_viewport(gl, 0, 0, width, height)
        gl_enable(gl, gl_const(gl, "BLEND"))
        gl_blend_func(
          gl,
          gl_const(gl, "ONE"),
          gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
        )
        gl_use_program(gl, renderer.volume_upsample_program)
        let up = to_js(renderer.volume_upsample_uniforms)
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(half_tex))
        gl_uniform1i(gl, js_get(up, "uVolumeHalf"), 0)
        gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
        if renderer.depth_texture is Some(depth_map) {
          gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_map))
        }
        gl_uniform1i(gl, js_get(up, "uSceneDepth"), 1)
        gl_uniform2f(
          gl,
          js_get(up, "uFullViewport"),
          Float::from_int(width),
          Float::from_int(height),
        )
        gl_uniform2f(
          gl,
          js_get(up, "uHalfViewport"),
          Float::from_int(vw),
          Float::from_int(vh),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
        gl_use_program(gl, program)
        gl_blend_func(
          gl,
          gl_const(gl, "SRC_ALPHA"),
          gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
        )
        gl_uniform2f(
          gl,
          js_get(uniforms, "uViewport"),
          Float::from_int(width),
          Float::from_int(height),
        )
      }
    } else {
      gl_uniform2f(
        gl,
        js_get(uniforms, "uViewport"),
        Float::from_int(width),
        Float::from_int(height),
      )
      gl_uniform2f(
        gl,
        js_get(uniforms, "uVolumeConfig"),
        Float::from_int(renderer.volume_steps),
        0.0F,
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    }
  }
  if shadow_bound {
    gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  }
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, true)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}

///|
fn rebind_main_pass(renderer : GlRenderer, reflect_overlay : Bool) -> Unit {
  let gl = renderer.gl
  bind_back_depth(renderer)
  gl_use_program(gl, renderer.program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.shadow_texture),
  )
  if reflect_overlay {
    if renderer.overlay_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    if renderer.ssr_depth_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    if renderer.scene_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    if renderer.depth_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE9"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D_ARRAY"),
    to_js(renderer.lamp_shadow_texture),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE17"))
  match renderer.scene_table_texture {
    Some(texture) =>
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    None =>
      gl_bind_texture(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        to_js(renderer.blank_texture),
      )
  }
  bind_ao_texture(renderer, renderer.ao_bound)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}

///|
fn quality_flag(config : JsValue, name : String) -> Float {
  let value = js_get(config, name)
  if js_is_undefined(value) || js_is_null(value) {
    1.0
  } else {
    let enabled : Bool = from_js(value)
    if enabled {
      1.0
    } else {
      0.0
    }
  }
}

///|
// an effect that stays off until a tier asks for it: a config that does not
// mention it turns it off
fn quality_opt_in(config : JsValue, name : String) -> Float {
  let value = js_get(config, name)
  if js_is_undefined(value) || js_is_null(value) {
    0.0
  } else {
    let enabled : Bool = from_js(value)
    if enabled {
      1.0
    } else {
      0.0
    }
  }
}

///|
fn bind_ao_texture(renderer : GlRenderer, has_ao : Bool) -> Unit {
  let gl = renderer.gl
  renderer.ao_bound = has_ao
  gl_active_texture(gl, gl_const(gl, "TEXTURE10"))
  let bound = if has_ao { renderer.ao_blur_texture } else { None }
  if bound is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
}

///|
fn render_color(
  renderer : GlRenderer,
  plan : JsValue,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
) -> Unit raise {
  let gl = renderer.gl
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  js_set(renderer.canvas, "width", to_js(width))
  js_set(renderer.canvas, "height", to_js(height))
  gl_viewport(gl, 0, 0, width, height)
  profile_mark(renderer, "start")
  let groups = ordered_groups(plan, groups)
  let mut opaque_count = 0
  let mut has_transmission = false
  let mut has_alpha = false
  let mut has_shell = false
  for group in groups {
    let opacity : Float = from_js(js_get(group.first, "opacity"))
    let transmission : Float = from_js(js_get(group.first, "transmission"))
    let mode = js_string(group.first, "opacityMode")
    let shell = draw_is_shell(group.first)
    if shell {
      has_shell = true
    }
    if mode == "additive" ||
      ((opacity < 0.9999 || shell) && mode == "auto") ||
      transmission > 0.0001 {
      if transmission > 0.0001 {
        has_transmission = true
      }
      has_alpha = true
    } else {
      opaque_count = opaque_count + 1
    }
  }
  // the scene's indirect light needs a probe, and a probe needs float colour targets; its
  // table is drawn into the offscreen frame, so a frame that reads it takes that path
  let indirect = renderer.quality_indirect > 0.5 &&
    opaque_count > 0 &&
    renderer.hdr
  // the main program of the frame, chosen before anything names it
  select_main_program(
    renderer,
    has_transmission && renderer.quality_refraction > 0.5,
    indirect,
    has_shell,
  )
  let environment = js_get(plan, "environment")
  let ao_strength : Float = from_js(js_get(environment, "aoStrength")) *
    renderer.quality_ao
  let has_ao = ao_strength > 0.0001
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
  let has_lens = js_float(js_get(plan, "environment"), "aperture") > 0.0001
  let has_auto_exposure = js_float(environment, "autoExposure") > 0.0001
  let has_volume = js_array_length(js_get(plan, "scatters")) > 0
  let mut has_refractive = false
  for index in opaque_count..<groups.length() {
    if group_refractive(groups[index]) {
      has_refractive = true
    }
  }
  let sky_bg : Float = from_js(js_get(environment, "skyBackground"))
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
  let offscreen = renderer.still ||
    has_transmission ||
    has_alpha ||
    has_ao ||
    has_bloom ||
    has_grading ||
    has_ssr ||
    has_volume ||
    has_sky_bg ||
    has_structure ||
    has_lens ||
    has_auto_exposure ||
    indirect
  let linear = offscreen && renderer.hdr
  if renderer.present_only {
    if has_bloom {
      run_bloom(renderer, plan)
    }
    present_scene(
      renderer, plan, width, height, has_bloom, bloom_strength, true,
    )
    return
  }
  if !offscreen {
    gl_clear(
      gl,
      gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
    )
  }
  gl_use_program(gl, renderer.program)
  gl_uniform2f(
    gl,
    js_get(to_js(renderer.uniforms), "uJitter"),
    renderer.jitter_x,
    renderer.jitter_y,
  )
  gl_uniform4f(
    gl,
    js_get(to_js(renderer.uniforms), "uLens"),
    renderer.lens_x,
    renderer.lens_y,
    renderer.lens_focus,
    0.0,
  )
  renderer.frame_linear = linear
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uLinear"),
    if linear {
      1.0F
    } else {
      0.0F
    },
  )
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  let light_color : String = from_js(js_get(light, "color"))
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLightColor"),
    to_js(linear_color(light_color)),
  )
  let lamps = js_get(plan, "lamps")
  let lamp_count = js_array_length(lamps)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uFillCount"), lamp_count)
  gl_uniform1f(gl, js_get(to_js(renderer.uniforms), "uAoStrength"), ao_strength)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uAoTexture"), 10)
  bind_ao_texture(renderer, has_ao)
  let lamp_shadows = js_float(environment, "lampShadows")
  let lamp_shadows_on = lamp_shadows > 0.0001 && lamp_count > 0
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uLampShadows"),
    lamp_shadows,
  )
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uLampShadow"), 9)
  gl_active_texture(gl, gl_const(gl, "TEXTURE9"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D_ARRAY"),
    to_js(renderer.lamp_shadow_texture),
  )
  for index in 0..<lamp_count {
    let matrix = lamp_view_projection(plan, index)
    for item in 0..<16 {
      float_set(
        renderer.lamp_matrices,
        index * 16 + item,
        float_get(matrix, item),
      )
    }
  }
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLampVP"),
    false,
    renderer.lamp_matrices,
  )
  js_set(
    renderer.features,
    "shadowLights",
    to_js(if lamp_shadows_on { 4 } else { 1 }),
  )
  for index in 0..<lamp_count {
    let lamp = js_array_get(lamps, index)
    gl_uniform3fv(
      gl,
      js_get(to_js(renderer.uniforms), "uFillPosition[\{index}]"),
      to_js(raw_vec3(js_get(lamp, "position"))),
    )
    gl_uniform3fv(
      gl,
      js_get(to_js(renderer.uniforms), "uFillColor[\{index}]"),
      to_js(linear_color(js_string(lamp, "color"))),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.uniforms), "uFillIntensity[\{index}]"),
      js_float(lamp, "intensity"),
    )
  }
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform4f(
    gl,
    js_get(to_js(renderer.uniforms), "uHaze"),
    js_float(environment, "haze"),
    js_float(environment, "hazeDistance"),
    0.0,
    0.0,
  )
  gl_uniform2f(
    gl,
    js_get(to_js(renderer.uniforms), "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uFocal"),
    js_float(js_get(plan, "camera"), "focal"),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uExposure"),
    js_float(environment, "exposure"),
  )
  let sky_table = js_get(plan, "skyTable")
  let sky_on = !js_is_null(sky_table) && !js_is_undefined(sky_table)
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uSkyModel"),
    if sky_on {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uSkyScale"),
    js_float(plan, "skyScale"),
  )
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uSkyTable"), 8)
  // the fields' transmittance when one casts, the white texture otherwise: a
  // sampler must always have a complete texture, read or not
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uFieldShadow"), 14)
  gl_active_texture(gl, gl_const(gl, "TEXTURE14"))
  if field_shadow_count(plan) > 0 &&
    renderer.field_shadow_texture is Some(field_shadow) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(field_shadow))
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uFieldShadowOn"),
    if field_shadow_count(plan) > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uParallaxOcclusion"),
    renderer.quality_parallax,
  )
  // unit 17: the scene's indirect light by normal, read by the programs that carry it
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uSceneTable"), 17)
  // unit 16: the transmissive volumes' far surface, a sampler must always have a complete texture
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uBackDepth"), 16)
  bind_back_depth(renderer)
  if sky_on {
    let table = frame_texture_gl(renderer, sky_table)
    gl_active_texture(gl, gl_const(gl, "TEXTURE8"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(table))
  } else {
    gl_active_texture(gl, gl_const(gl, "TEXTURE8"))
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLightVP"),
    false,
    light_vp,
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.shadow_texture),
  )
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uShadowMap"), 0)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uTexture"), 1)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uNormalTexture"), 2)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uRoughnessTexture"), 3)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uEmissiveTexture"), 4)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uMetallicTexture"), 5)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uAoMap"), 11)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uHeightMap"), 12)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uSceneColor"), 6)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uSceneDepth"), 7)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  if !offscreen {
    for group in groups {
      draw_color_group(renderer, plan, group, 0.0F)
    }
    profile_mark(renderer, "opaque")
  } else {
    ensure_scene_resources(renderer, width, height)
    if linear {
      gl_clear_color(
        gl,
        renderer.linear_clear[0],
        renderer.linear_clear[1],
        renderer.linear_clear[2],
        1.0F,
      )
    }
    let msaa = renderer.msaa_framebuffer
    if !js_is_null(msaa) {
      // occlusion only reaches the diffuse albedo, so the scene's depth has to exist before the scene is shaded
      if has_ao {
        render_depth_prepass(renderer, plan, groups, width, height)
        if renderer.ssr_depth_texture is Some(depth) {
          run_ssao(renderer, plan, depth)
        }
        gl_viewport(gl, 0, 0, width, height)
        rebind_main_pass(renderer, false)
      }
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      gl_bind_texture(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        to_js(renderer.shadow_texture),
      )
      gl_clear(
        gl,
        gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
      )
      // without float colour targets the scene is drawn tone-mapped, which
      // the structure pass would tone-map once more
      let lens_probe = has_structure && opaque_count > 0 && renderer.hdr
      let probed = lens_probe || indirect
      let mut probe_drawn = false
      let mut table_drawn = false
      if probed {
        probe_drawn = render_gl_probe(
          renderer,
          plan,
          groups,
          opaque_count,
          width,
          height,
          probe_face_size(height, structure=has_structure),
          ao_strength,
          linear~,
        )
        if probe_drawn {
          profile_mark(renderer, "probe")
        }
        if indirect && renderer.scene_table_key != renderer.probe_key {
          render_gl_scene_table(renderer, plan)
          renderer.scene_table_key = renderer.probe_key
          table_drawn = true
          profile_mark(renderer, "sceneTable")
        }
        if probe_drawn || table_drawn {
          // restore the scene's target and viewport before any pass (such as the sky
          // background) draws into it
          gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
          gl_viewport(gl, 0, 0, width, height)
        }
      }
      if !lens_probe && has_sky_bg {
        render_gl_sky_bg(
          renderer, plan, width, height, sky_bg, star_field, linear,
        )
      }
      if probe_drawn || table_drawn || has_sky_bg {
        rebind_main_pass(renderer, false)
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
        gl_viewport(gl, 0, 0, width, height)
      } else if indirect {
        gl_active_texture(gl, gl_const(gl, "TEXTURE17"))
        match renderer.scene_table_texture {
          Some(texture) =>
            gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
          None =>
            gl_bind_texture(
              gl,
              gl_const(gl, "TEXTURE_2D"),
              to_js(renderer.blank_texture),
            )
        }
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      }
      for index in 0..<opaque_count {
        draw_color_group(renderer, plan, groups[index], 0.0F)
      }
      profile_mark(renderer, "opaque")
      if has_structure {
        // after the scene's own geometry, which has left its depth: the
        // structure passes only where it stands nearer than that geometry does
        render_gl_space_time(
          renderer, plan, width, height, sky_bg, star_field, linear, probed,
        )
        profile_mark(renderer, "structure")
        rebind_main_pass(renderer, false)
      }
      resolve_color(renderer, width, height)
      profile_mark(renderer, "resolve")
      if has_transmission || has_ssr || has_volume {
        resolve_depth(renderer, width, height)
      }
      let reflect_overlay = has_ssr && opaque_count < groups.length()
      if reflect_overlay {
        if !has_ao {
          render_depth_prepass(renderer, plan, groups, width, height)
        }
        render_overlay(renderer, plan, groups, opaque_count, width, height)
      }
      if has_ssr && renderer.hdr {
        // a glossy opaque surface is not drawn a second time: its parameters are
        // written once, its reflection is traced at half resolution, and the
        // difference from the analytic sky is added to the scene
        profile_mark(renderer, "resolve")
        render_ssr_params(renderer, plan, groups, opaque_count, width, height)
        profile_mark(renderer, "ssrParams")
        render_ssr_trace(renderer, plan, width, height, reflect_overlay)
        profile_mark(renderer, "ssrTrace")
        render_ssr_replace(renderer, plan, msaa, width, height, ssr_strength)
        profile_mark(renderer, "ssrReplace")
      }
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
      rebind_main_pass(renderer, reflect_overlay)
      if has_ssr && !renderer.hdr {
        // without float colour targets the surface is drawn a second time, as before
        for index in 0..<opaque_count {
          if group_glossy(groups[index]) {
            draw_color_group(renderer, plan, groups[index], ssr_strength)
          }
        }
        profile_mark(renderer, "reflect")
      }
      if has_volume {
        render_volumes(renderer, plan, msaa, width, height)
        rebind_main_pass(renderer, reflect_overlay)
        profile_mark(renderer, "volumes")
      }
      if has_transmission && renderer.quality_refraction > 0.5 {
        // the far surface of every transmissive volume, before the batch reads it
        render_back_depth(renderer, plan, groups, opaque_count, width, height)
        profile_mark(renderer, "backDepth")
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
        gl_viewport(gl, 0, 0, width, height)
        rebind_main_pass(renderer, reflect_overlay)
      }
      // a refractive surface is not traced here: its reflection comes from the
      // buffer, as an opaque surface's does, once the batch has drawn it
      for index in opaque_count..<groups.length() {
        draw_color_group(
          renderer,
          plan,
          groups[index],
          if has_ssr && !group_refractive(groups[index]) {
            ssr_strength
          } else {
            0.0F
          },
        )
      }
      profile_mark(renderer, "transparent")
      if has_ssr && has_refractive {
        render_ssr_replace(
          renderer,
          plan,
          msaa,
          width,
          height,
          ssr_strength,
          transmissive=true,
        )
        profile_mark(renderer, "ssrThrough")
      }
      resolve_color(renderer, width, height)
      profile_mark(renderer, "resolve")
      if renderer.still {
        accumulate_frame(renderer, width, height)
      } else {
        if has_lens {
          // the blur reads the frame's depth; the passes before may not have drawn it
          if !has_ao && !reflect_overlay {
            render_depth_prepass(renderer, plan, groups, width, height)
          }
          run_lens_depth(renderer, width, height)
          run_lens(renderer, plan, width, height)
        }
        present_scene(
          renderer,
          plan,
          width,
          height,
          has_bloom,
          bloom_strength,
          linear,
          lens=has_lens,
        )
      }
    }
  }
  if linear {
    gl_clear_color(gl, 0.025F, 0.035F, 0.06F, 1.0F)
  }
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_depth_mask(gl, true)
  gl_bind_vao(gl, js_null())
}

///|
fn ensure_accum_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.accum_width == width &&
    renderer.accum_height == height &&
    renderer.accum_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA16F"),
    width,
    height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 accumulation framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  renderer.accum_texture = Some(texture)
  renderer.accum_framebuffer = Some(framebuffer)
  renderer.accum_width = width
  renderer.accum_height = height
}

///|
fn accumulate_frame(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_accum_resources(renderer, width, height)
  if renderer.accum_framebuffer is Some(framebuffer) &&
    renderer.scene_texture is Some(source) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
    gl_use_program(gl, renderer.accum_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(source))
    gl_uniform1i(gl, js_get(to_js(renderer.accum_uniforms), "uScene"), 0)
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.accum_uniforms), "uWeight"),
      renderer.still_weight,
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
    gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_use_program(gl, renderer.program)
  }
}

///|
fn render_still_gl(
  renderer : GlRenderer,
  plan : JsValue,
  graph : JsObject,
  samples : Int32,
  aperture : Float,
  focus : Float,
) -> Unit raise {
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  let count = if samples < 1 { 1 } else if samples > 64 { 64 } else { samples }
  if !renderer.hdr || (count == 1 && aperture <= 0.0) {
    render_webgl2_plan(renderer, plan, graph)
    return
  }
  let light_vp = light_view_projection(plan)
  let groups = group_draws(plan)
  ensure_accum_resources(renderer, width, height)
  let gl = renderer.gl
  if renderer.accum_framebuffer is Some(framebuffer) {
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_clear_color(gl, 0.0, 0.0, 0.0, 0.0)
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
  // the shadow maps do not depend on the sample, so they are rendered once
  upload_palette(renderer, plan)
  let passes = js_get(to_js(graph), "passes")
  for index in 0..<js_array_length(passes) {
    let pass = js_array_get(passes, index)
    if js_string(pass, "kind") == "shadow" {
      render_shadow(renderer, plan, light_vp, groups)
    } else if js_string(pass, "kind") == "lampShadow" {
      render_lamp_shadow(renderer, plan, groups, js_int(pass, "lamp"))
    } else if js_string(pass, "kind") == "fieldShadow" {
      render_field_shadow(renderer, plan)
    }
  }
  renderer.still = true
  renderer.still_weight = 1.0 / Float::from_int(count)
  for sample in 1..<=count {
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
    render_color(renderer, plan, light_vp, groups)
  }
  renderer.still = false
  renderer.jitter_x = 0.0
  renderer.jitter_y = 0.0
  renderer.lens_x = 0.0
  renderer.lens_y = 0.0
  renderer.lens_focus = 1.0
  // the mean goes back into the scene texture; bloom and present run once over it
  if renderer.accum_framebuffer is Some(_) &&
    renderer.scene_framebuffer is Some(scene) &&
    renderer.accum_texture is Some(mean) {
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(scene))
    gl_viewport(gl, 0, 0, width, height)
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_use_program(gl, renderer.accum_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(mean))
    gl_uniform1i(gl, js_get(to_js(renderer.accum_uniforms), "uScene"), 15)
    gl_uniform1f(gl, js_get(to_js(renderer.accum_uniforms), "uWeight"), 1.0)
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
    gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_use_program(gl, renderer.program)
  }
  renderer.present_only = true
  render_color(renderer, plan, light_vp, groups)
  renderer.present_only = false
  // a still is complete when the call returns: one pixel read back waits for the graphics work
  gl_read_pixel(gl, renderer.still_probe)
}

///|
fn ensure_lens_target(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let half_width = if width / 2 < 1 { 1 } else { width / 2 }
  let half_height = if height / 2 < 1 { 1 } else { height / 2 }
  if renderer.lens_texture is Some(_) &&
    renderer.lens_width == half_width &&
    renderer.lens_height == half_height {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, half_width, half_height, renderer.hdr)
  for
    (name, value) in [
      ("TEXTURE_WRAP_S", "CLAMP_TO_EDGE"),
      ("TEXTURE_WRAP_T", "CLAMP_TO_EDGE"),
      ("TEXTURE_MIN_FILTER", "LINEAR"),
      ("TEXTURE_MAG_FILTER", "LINEAR"),
    ] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, value),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 lens blur framebuffer is incomplete: \{status}")
  }
  renderer.lens_texture = Some(texture)
  renderer.lens_framebuffer = Some(framebuffer)
  renderer.lens_width = half_width
  renderer.lens_height = half_height
}

///|
fn ensure_lens_depth_target(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.lens_depth_texture is Some(_) &&
    renderer.lens_depth_width == width &&
    renderer.lens_depth_height == height {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, renderer.hdr)
  for
    (name, value) in [
      ("TEXTURE_WRAP_S", "CLAMP_TO_EDGE"),
      ("TEXTURE_WRAP_T", "CLAMP_TO_EDGE"),
      ("TEXTURE_MIN_FILTER", "NEAREST"),
      ("TEXTURE_MAG_FILTER", "NEAREST"),
    ] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, value),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 lens depth framebuffer is incomplete: \{status}")
  }
  renderer.lens_depth_texture = Some(texture)
  renderer.lens_depth_framebuffer = Some(framebuffer)
  renderer.lens_depth_width = width
  renderer.lens_depth_height = height
}

///|
// the depth the lens reads: one pass over the depth pre-pass, before anything gathers
fn run_lens_depth(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let gl = renderer.gl
  ensure_lens_depth_target(renderer, width, height)
  if renderer.lens_depth_framebuffer is Some(framebuffer) {
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_disable(gl, gl_const(gl, "BLEND"))
    // the gather leaves this target on its own sampler unit: a texture that is both
    // sampled and drawn into drops the whole draw without an error
    gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    gl_use_program(gl, renderer.lens_depth_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
    if renderer.ssr_depth_texture is Some(depth) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.lens_depth_uniforms), "uDepth"), 1)
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.lens_depth_uniforms), "uFull"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    profile_mark(renderer, "lensDepth")
  }
}

///|
// the lens blur of one frame, gathered at half resolution from the resolved frame
// and the depth the lens reads
fn run_lens(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let gl = renderer.gl
  let environment = js_get(plan, "environment")
  ensure_lens_target(renderer, width, height)
  if renderer.lens_framebuffer is Some(framebuffer) {
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, renderer.lens_width, renderer.lens_height)
    gl_use_program(gl, renderer.dof_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    if renderer.scene_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.dof_uniforms), "uSource"), 0)
    gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
    if renderer.lens_depth_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.dof_uniforms), "uLensDepth"), 2)
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uFull"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uHalf"),
      Float::from_int(renderer.lens_width),
      Float::from_int(renderer.lens_height),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uLens"),
      js_float(environment, "aperture"),
      js_float(environment, "focus"),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uFocal"),
      js_float(js_get(plan, "camera"), "focal"),
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    profile_mark(renderer, "dof")
  }
}

///|
fn ensure_auto_exposure_targets(renderer : GlRenderer) -> Unit raise {
  if renderer.luma_avg_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let (down_tex, down_fb) = create_color_target(gl, 16, 16, true)
  let (avg_tex, avg_fb) = create_color_target(gl, 1, 1, true)
  renderer.luma_down_texture = Some(down_tex)
  renderer.luma_down_framebuffer = Some(down_fb)
  renderer.luma_avg_texture = Some(avg_tex)
  renderer.luma_avg_framebuffer = Some(avg_fb)
}

///|
// single-frame pure log-average luminance reduction (16x16 -> 1x1) of the linear HDR scene
fn run_auto_exposure(
  renderer : GlRenderer,
  plan : JsValue,
  auto_exposure : Float,
) -> Unit raise {
  ensure_auto_exposure_targets(renderer)
  let gl = renderer.gl
  let environment = js_get(plan, "environment")
  let exposure : Float = from_js(js_get(environment, "exposure"))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.luma_down_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, 16, 16)
  gl_use_program(gl, renderer.luma_down_program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if renderer.scene_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  }
  gl_uniform1i(gl, js_get(to_js(renderer.luma_down_uniforms), "uSceneColor"), 0)
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.luma_avg_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, 1, 1)
  gl_use_program(gl, renderer.luma_avg_program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.luma_down_texture.unwrap()),
  )
  gl_uniform1i(gl, js_get(to_js(renderer.luma_avg_uniforms), "uLumaDown"), 0)
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.luma_avg_uniforms), "uExposure"),
    exposure,
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.luma_avg_uniforms), "uAutoExposure"),
    auto_exposure,
  )
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
}

///|
fn present_scene(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  has_bloom : Bool,
  bloom_strength : Float,
  linear : Bool,
  lens~ : Bool = false,
) -> Unit raise {
  let gl = renderer.gl
  let environment = js_get(plan, "environment")
  let uniforms = if lens {
    renderer.present_lens_uniforms
  } else {
    renderer.present_uniforms
  }
  let auto_exposure : Float = from_js(js_get(environment, "autoExposure"))
  let has_auto_exposure = auto_exposure > 0.0001 && linear
  let grade_saturation : Float = from_js(js_get(environment, "gradeSaturation"))
  let grade_contrast : Float = from_js(js_get(environment, "gradeContrast"))
  let grade_vignette : Float = from_js(js_get(environment, "gradeVignette"))
  let grade_lift : Float = from_js(js_get(environment, "gradeLift"))
  let grade_gamma : Float = from_js(js_get(environment, "gradeGamma"))
  let grade_gain : Float = from_js(js_get(environment, "gradeGain"))
  let grade_tone : Float = from_js(js_get(environment, "gradeTone"))
  if has_auto_exposure {
    run_auto_exposure(renderer, plan, auto_exposure)
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if has_bloom {
    run_bloom(renderer, plan)
  }
  profile_mark(renderer, "bloom")
  gl_viewport(gl, 0, 0, width, height)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_use_program(
    gl,
    if lens {
      renderer.present_lens_program
    } else {
      renderer.present_program
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uLinear"),
    if linear {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uAutoExposure"),
    if has_auto_exposure {
      1.0F
    } else {
      0.0F
    },
  )
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if renderer.scene_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uSceneColor"), 0)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  if has_auto_exposure {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.luma_avg_texture.unwrap()),
    )
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uAoTexture"), 1)
  // the occlusion was applied to the diffuse albedo while the scene was shaded
  gl_uniform1f(gl, js_get(to_js(uniforms), "uAoStrength"), 0.0F)
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  if has_bloom {
    if renderer.bloom_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBloomTexture"), 2)
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  if has_bloom {
    if renderer.bloom_level1_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBloomTexture1"), 3)
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  if has_bloom {
    if renderer.bloom_level2_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBloomTexture2"), 4)
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uBloomStrength"),
    if has_bloom {
      bloom_strength
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uGradeSaturation"),
    grade_saturation,
  )
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeContrast"), grade_contrast)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeVignette"), grade_vignette)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeLift"), grade_lift)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeGamma"), grade_gamma)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeGain"), grade_gain)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeTone"), grade_tone)
  if lens {
    gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
    if renderer.lens_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(uniforms), "uDofTexture"), 5)
    gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
    if renderer.ssr_depth_texture is Some(depth) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
    }
    gl_uniform1i(gl, js_get(to_js(uniforms), "uDepth"), 6)
    gl_uniform2f(
      gl,
      js_get(to_js(uniforms), "uFull"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(uniforms), "uLens"),
      js_float(environment, "aperture"),
      js_float(environment, "focus"),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(uniforms), "uFocal"),
      js_float(js_get(plan, "camera"), "focal"),
    )
  }
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  profile_mark(renderer, "present")
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_use_program(gl, renderer.program)
}

///|
// a fence after each frame's last command; the fence of the frame before the
// previous one is polled without waiting, so a frame still on the GPU is seen
// before the next one is drawn rather than by blocking on it
fn gl_frame_mark(renderer : GlRenderer) -> Unit {
  renderer.frame_fences.push(gl_fence(renderer.gl))
  if renderer.frame_fences.length() > 2 {
    gl_delete_fence(renderer.gl, renderer.frame_fences[0])
    ignore(renderer.frame_fences.remove(0))
  }
}

///|
fn gl_frame_pending(renderer : GlRenderer) -> Bool {
  renderer.frame_fences.length() > 1 &&
  gl_fence_pending(renderer.gl, renderer.frame_fences[0])
}

///|
fn render_webgl2_plan(
  renderer : GlRenderer,
  plan : JsValue,
  graph : JsObject,
) -> Unit raise {
  let light_vp = light_view_projection(plan)
  let groups = group_draws(plan)
  upload_palette(renderer, plan)
  let passes = js_get(to_js(graph), "passes")
  for index in 0..<js_array_length(passes) {
    let pass = js_array_get(passes, index)
    if js_string(pass, "kind") == "shadow" {
      render_shadow(renderer, plan, light_vp, groups)
    } else if js_string(pass, "kind") == "lampShadow" {
      render_lamp_shadow(renderer, plan, groups, js_int(pass, "lamp"))
    } else if js_string(pass, "kind") == "fieldShadow" {
      render_field_shadow(renderer, plan)
    } else if js_string(pass, "kind") != "probe" {
      // the probe is drawn inside the colour pass, from what that pass set up
      render_color(renderer, plan, light_vp, groups)
    }
  }
}

///|
pub fn create_webgl2_renderer(canvas : JsValue) -> JsValue {
  js_result(Ok(create_renderer(canvas)) catch { error => Err(error) })
}
