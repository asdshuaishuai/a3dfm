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
  #|uniform vec3 uLightPosition;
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
  #|out vec3 vLocalLight;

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
  #|  vLocalLight = normalize(normalMatrix * normalize(uLightPosition - world));
  #|}

///|
// the outline shell: the same vertex position the main shader makes, moved
// outwards along the projected normal by a constant number of screen pixels.
// The move is multiplied by the view depth, so the perspective divide leaves
// the same pixel width at any distance; the back faces are the ones drawn.
const OUTLINE_VERTEX_MAIN : String =
  #|uniform vec4 uOutline;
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
  #|  vec3 normalWorld = normalize(normalMatrix * normal);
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
  #|  vec4 clip = vec4(cameraX * uFocal / aspect, cameraY * uFocal, depth, cameraZ);
  #|  vec2 screenNormal = vec2(dot(normalWorld, right), dot(normalWorld, up));
  #|  float lengthNormal = length(screenNormal);
  #|  if (lengthNormal > 1e-5 && cameraZ > 0.0) {
  #|    vec2 direction = screenNormal / lengthNormal;
  #|    clip.xy += direction * vec2(2.0 * uOutline.x / uViewport.x, 2.0 * uOutline.x / uViewport.y) * cameraZ;
  #|  }
  #|  gl_Position = clip;
  #|}

///|
const OUTLINE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform vec4 uOutline;
  #|uniform float uExposure;
  #|uniform float uLinear;
  #|uniform sampler2D uOutlineMask;
  #|uniform float uOutlineMaskOn;
  #|uniform vec2 uOutlineViewport;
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
  #|  if (uOutlineMaskOn > 0.5) {
  #|    float mask = texture(uOutlineMask, gl_FragCoord.xy / uOutlineViewport).r;
  #|    if (mask < gl_FragCoord.z - 0.00001) discard;
  #|  }
  #|  vec3 lit = uOutline.yzw * uExposure;
  #|  vec3 surface = uLinear > 0.5 ? lit : toSrgb(acesFilm(lit));
  #|  outColor = vec4(surface, 1.0);
  #|}

///|

///|
// an author's colour on its way to light, for every module that reads one: the
// sRGB transfer function's decode, and a vertex colour under the scene's space
const SRGB_DECODE_GLSL : String =
  #|vec3 srgbToLinear(vec3 c) {
  #|  return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
  #|}
  #|vec3 vertexLight(vec3 c) {
  #|  return uSrgb > 0.5 ? srgbToLinear(min(c, vec3(1.0))) : c;
  #|}
  #|

///|
const FRAGMENT_HEAD : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform float uSrgb;
  #|uniform float uBrdf;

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
  #|  vec3 inside = refract(-v, n, 1.0 / uIor);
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
  #|    vec3 outDir = refract(inside, -outward, uIor);
  #|    if (dot(outDir, outDir) < 0.5) outDir = inside;
  #|    return vec4(sceneHit(exitPoint, outDir), ahead, 1.0);
  #|  }
  #|  return vec4(sceneHit(world, inside), 0.0, 0.0);
  #|}

///|
const FRAGMENT_HELPERS : String =
  #|in vec3 vWorldPosition;
  #|in vec3 vNormal;
  #|in vec3 vLocalLight;
  #|uniform mat4 uLightVP;
  #|in vec2 vUv;
  #|uniform sampler2D uTexture;
  #|uniform sampler2D uNormalTexture;
  #|uniform sampler2D uRoughnessTexture;
  #|uniform sampler2D uEmissiveTexture;
  #|uniform sampler2D uMetallicTexture;
  #|#ifdef AO_MAP
  #|uniform sampler2D uAoMap;
  #|#endif
  #|uniform float uAoMapFlag;
  #|uniform vec4 uHaze;
  #|uniform float uScatter;
  #|uniform float uShading;
  #|uniform float uToonSoftness;
  #|uniform vec2 uShell;
  #|uniform float uMetallicFlag;
  #|uniform float uOpacity;
  #|uniform float uTransmission;
  #|uniform float uIor;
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
  #|#ifdef SCREEN_SCENE
  #|uniform sampler2D uSceneColor;
  #|uniform sampler2D uSceneDepth;
  #|#endif
  #|uniform vec4 uTextureFlags;
  #|in vec4 vShadowCoord;
  #|in vec4 vColour;
  #|uniform sampler2D uShadowMap;
  #|#ifdef FIELD_SHADOW
  #|uniform sampler2D uFieldShadow;
  #|#endif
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
  #|#ifdef SKY_TABLE
  #|uniform sampler2D uSkyTable;
  #|#endif
  #|uniform sampler2D uSceneTable;
  #|uniform float uSkyModel;
  #|uniform float uSkyScale;
  #|#ifdef LAMP_SHADOWS
  #|uniform highp sampler2DArray uLampShadow;
  #|#endif
  #|uniform mat4 uLampVP[3];
  #|uniform float uLampShadows;
  #|#ifdef SCREEN_OCCLUSION
  #|uniform sampler2D uAoTexture;
  #|#endif
  #|uniform float uAoStrength;
  #|uniform float uSpecular;
  #|uniform vec2 uAnisotropy;
  #|#ifdef LIGHT_RAMP
  #|uniform sampler2D uLightRamp;
  #|#endif
  #|uniform float uLightRampFlag;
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
  #|#ifdef SCREEN_SCENE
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
  #|#endif
  #|vec3 fresnelSchlick(float cosTheta, vec3 f0) {
  #|  return f0 + (1.0 - f0) * pow(clamp(1.0 - cosTheta, 0.0, 1.0), 5.0);
  #|}
  #|float distributionGGX(vec3 n, vec3 h, float roughness) {
  #|  float a = roughness * roughness;
  #|  float a2 = a * a;
  #|  float nDotH = max(dot(n, h), 0.0);
  #|  float denom = nDotH * nDotH * (a2 - 1.0) + 1.0;
  #|  return a2 / max(PI * denom * denom, 1e-12);
  #|}
  #|float geometrySchlickGGX(float nDotV, float roughness) {
  #|  float r = roughness + 1.0;
  #|  float k = (r * r) / 8.0;
  #|  return nDotV / max(nDotV * (1.0 - k) + k, 0.0001);
  #|}
  #|float geometrySmith(vec3 n, vec3 v, vec3 l, float roughness) {
  #|  return geometrySchlickGGX(max(dot(n, v), 0.0), roughness) * geometrySchlickGGX(max(dot(n, l), 0.0), roughness);
  #|}
  #|
  #|// A direct light takes the highlight as specular * share * radiance. A point or a
  #|// directional light on a near-mirror makes that up to a hundred and twenty-four
  #|// thousand times the light's own radiance, at single pixels, and bloom spreads each one
  #|// into a disc. No mirror shows a light brighter than the light: the share is bounded by
  #|// what a roughness of a quarter gives at grazing incidence, so every rougher surface
  #|// keeps every pixel, and a smoother one keeps its lobe up to the bound
  #|vec3 boundedHighlight(vec3 specular, float share, vec3 f) {
  #|  vec3 limit = f * 104.0;
  #|  return any(greaterThan(specular * share, limit)) ? limit / max(share, 0.001) : specular;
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
  #|#ifdef SCREEN_SCENE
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
  #|#endif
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
  #|#ifdef FIELD_SHADOW
  #|  // what the fields that cast keep of the key light on their way to this
  #|  // point, read where the map above was read
  #|  if (uFieldShadowOn > 0.5) {
  #|    visibility *= textureLod(uFieldShadow, projected.xy, 0.0).r;
  #|  }
  #|#endif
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
  #|  // each cross product runs along its map axis times the determinant, whose sign is the
  #|  // screen's: with the window's y upward against a map laid out top-down the pair would
  #|  // mirror the map on both axes, so both take the determinant's sign off
  #|  float side = determinant > 0.0 ? 1.0 : -1.0;
  #|  vec3 tangent = normalize((dp1 * duv2.y - dp2 * duv1.y) * side);
  #|  vec3 bitangent = normalize((-dp1 * duv2.x + dp2 * duv1.x) * side);
  #|  vec3 mapped = texture(uNormalTexture, uv).xyz * 2.0 - 1.0;
  #|  return normalize(mat3(tangent, bitangent, normal) * mapped);
  #|}
  #|

///|
// the energy-conserving model's terms, for the modules that shade with it
const ENERGY_GLSL : String =
  #|float visibilityHeight(float nDotV, float nDotL, float alpha) {
  #|  float alpha2 = alpha * alpha;
  #|  return 0.5 / (nDotL * sqrt(nDotV * nDotV * (1.0 - alpha2) + alpha2) + nDotV * sqrt(nDotL * nDotL * (1.0 - alpha2) + alpha2) + 1e-6);
  #|}
  #|vec2 splitSum(float alpha, float nDotV) {
  #|#ifdef SKY_TABLE
  #|  vec4 node = textureLod(uSkyTable, vec2((32.0 + clamp(sqrt(alpha), 0.0, 1.0) * 31.0 + 0.5) / 64.0, clamp(nDotV, 0.0, 1.0) * 31.0 / 32.0 + 0.015625), 0.0);
  #|  return vec2(node.r + node.g / 255.0, node.b + node.a / 255.0);
  #|#else
  #|  return envBRDFApprox(sqrt(alpha), nDotV);
  #|#endif
  #|}
  #|vec3 specularEnvironment(vec2 split, vec3 f0) {
  #|  return clamp(f0 * split.x + vec3(split.y), vec3(0.0), vec3(1.0));
  #|}
  #|vec3 multipleScattering(vec2 split, vec3 f0) {
  #|  float albedo = max(split.x + split.y, 0.001);
  #|  return vec3(1.0) + f0 * (1.0 - albedo) / albedo;
  #|}
  #|vec3 specularEnergy(vec2 split, vec3 f0) {
  #|  return specularEnvironment(split, f0) * multipleScattering(split, f0);
  #|}
  #|vec3 clearcoatLobe(float d, vec3 coatF, float hDotV) {
  #|  return d * coatF / max(4.0 * hDotV * hDotV, 0.001);
  #|}
  #|

///|
// the helpers, and then the decode every module that reads an author's colour shares,
// and then the energy-conserving model's terms
const FRAGMENT_SOURCE : String = FRAGMENT_HELPERS +
  SRGB_DECODE_GLSL +
  ENERGY_GLSL

///|
const FRAGMENT_TAIL : String =
  #|void main() {
  #|  vec2 uv = vUv;
  #|  vec3 n = normalize(mix(vNormal, perturbNormal(normalize(vNormal), vWorldPosition, uv), uTextureFlags.y));
  #|  float heightVisibility = 1.0;
  #|#ifdef HEIGHT_MAP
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
  #|#endif
  #|  vec3 v = normalize(uCameraPosition - vWorldPosition);
  #|  vec3 patternBase = uBaseColor * patternFactor(vWorldPosition, n, uPattern);
  #|  vec4 texel = texture(uTexture, uv);
  #|  vec3 texelColour = pow(max(texel.rgb, vec3(0.0)), vec3(2.2));
  #|  if (uSrgb > 0.5) {
  #|    texelColour = srgbToLinear(min(texel.rgb, vec3(1.0)));
  #|  }
  #|  vec3 base = patternBase * mix(vec3(1.0), texelColour, uTextureFlags.x) * mix(vec3(1.0), vertexLight(vColour.rgb), uPattern.w);
  #|  float metallic = clamp(uMaterial.x * mix(1.0, texture(uMetallicTexture, uv).b, uMetallicFlag), 0.0, 1.0);
  #|  float roughness = clamp(uMaterial.y * mix(1.0, texture(uRoughnessTexture, uv).g, uTextureFlags.z), 0.04, 1.0);
  #|#ifdef CUTOUT
  #|if (uOpacityMode == 2 && uOpacity * texel.a < 0.5) discard;
  #|#endif
  #|#ifdef SPECULAR_AA
  #|  vec3 dndu = dFdx(n);
  #|  vec3 dndv = dFdy(n);
  #|  float specVar = clamp(0.25 * (dot(dndu, dndu) + dot(dndv, dndv)), 0.0, 0.18);
  #|  roughness = sqrt(clamp(roughness * roughness + specVar, 0.0016, 1.0));
  #|#endif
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
  #|  vec2 split = vec2(0.0);
  #|  if (uBrdf > 0.5) {
  #|    split = splitSum(roughness * roughness, nDotV);
  #|  }
  #|  float distanceToLight = length(uLightPosition - vWorldPosition);
  #|  float attenuation = 1.0 / max(1.0 + 0.12 * distanceToLight * distanceToLight, 0.001);
  #|  vec3 radiance = uLightColor * 180.0 * attenuation;
  #|  float d;
  #|  if (uAnisotropy.x > 0.0001) {
  #|    vec3 dp1 = dFdx(vWorldPosition);
  #|    vec3 dp2 = dFdy(vWorldPosition);
  #|    vec2 duv1 = dFdx(vUv);
  #|    vec2 duv2 = dFdy(vUv);
  #|    float jacobian = duv1.x * duv2.y - duv1.y * duv2.x;
  #|    vec3 upright = abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
  #|    vec3 tangent = normalize(cross(n, upright));
  #|    if (abs(jacobian) > 1e-8) {
  #|      tangent = normalize((dp1 * duv2.y - dp2 * duv1.y) / jacobian);
  #|    }
  #|    if (!(dot(tangent, tangent) > 1e-8)) {
  #|      tangent = vec3(1.0, 0.0, 0.0);
  #|    }
  #|    tangent = normalize(tangent - n * dot(tangent, n));
  #|    vec3 bitangent = cross(n, tangent);
  #|    float turn = uAnisotropy.y;
  #|    vec3 at = tangent * cos(turn) + bitangent * sin(turn);
  #|    vec3 bt = cross(n, at);
  #|    float an = clamp(uAnisotropy.x, 0.0, 1.0);
  #|    float aa = max(roughness * roughness * (1.0 + an), 0.001);
  #|    float ab = max(roughness * roughness * (1.0 - an), 0.001);
  #|    float hT = dot(h, at);
  #|    float hB = dot(h, bt);
  #|    float hN = dot(n, h);
  #|    float denom = (hT * hT) / (aa * aa) + (hB * hB) / (ab * ab) + hN * hN;
  #|    d = 1.0 / max(PI * aa * ab * denom * denom, 1e-12);
  #|  } else {
  #|    d = distributionGGX(n, h, roughness);
  #|  }
  #|  float g = geometrySmith(n, v, l, roughness);
  #|  vec3 f = fresnelSchlick(max(dot(h, v), 0.0), f0);
  #|  vec3 specular = (d * g * f) / max(4.0 * nDotV * nDotL, 0.001);
  #|  vec3 kd = (vec3(1.0) - f) * (1.0 - metallic);
  #|  if (uBrdf > 0.5) {
  #|    specular = d * visibilityHeight(nDotV, nDotL, roughness * roughness) * f * multipleScattering(split, f0);
  #|    kd = (vec3(1.0) - specularEnergy(split, f0)) * (1.0 - metallic);
  #|  }
  #|  float shadeDiffuse = nDotL;
  #|  float shadeSpecular = nDotL;
  #|  if (uShading > 0.5) {
  #|    float soft = max(uToonSoftness, 0.001);
  #|    float threshold = 0.5;
  #|#ifdef LIGHT_RAMP
  #|    if (uLightRampFlag > 0.5) {
  #|      vec3 localLight = normalize(vLocalLight);
  #|      vec2 rampUv = vec2(atan(localLight.x, localLight.z) / (2.0 * PI) + 0.5, clamp(localLight.y * 0.5 + 0.5, 0.0, 1.0));
  #|      threshold = texture(uLightRamp, rampUv).r;
  #|    }
  #|#endif
  #|    float edge0 = threshold - 0.5 * soft;
  #|    float edge1 = threshold + 0.5 * soft;
  #|    float spec0 = 0.9 - 0.5 * soft;
  #|    float spec1 = 0.9 + 0.5 * soft;
  #|    shadeDiffuse = smoothstep(edge0, edge1, nDotL);
  #|    shadeSpecular = smoothstep(spec0, spec1, max(dot(n, h), 0.0));
  #|  }
  #|  vec3 direct;
  #|  if (uShading > 0.5) {
  #|    direct = (kd * base / PI * shadeDiffuse + specular * shadeSpecular) * radiance;
  #|  } else {
  #|    direct = (kd * base / PI + boundedHighlight(specular, nDotL, f)) * radiance * nDotL;
  #|  }
  #|  if (uScatter > 0.0001 && uShading < 0.5) {
  #|    float wrap = clamp((dot(n, l) + 0.5 * uScatter) / (1.0 + 0.5 * uScatter), 0.0, 1.0);
  #|    if (uBrdf > 0.5) {
  #|      wrap = clamp((dot(n, l) + 0.5 * uScatter) / (1.0 + uScatter), 0.0, 1.0);
  #|    }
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
  #|  if (uBrdf > 0.5) {
  #|    // the coat is a layer: it takes its Fresnel share from what is under it and gives its own lobe back
  #|    vec3 coatF = clearcoatF * clearcoat;
  #|    direct = direct * (vec3(1.0) - coatF) + clearcoatLobe(clearcoatD, coatF, max(dot(h, v), 0.0)) * radiance * nDotL;
  #|  } else {
  #|    direct += boundedHighlight(clearcoatSpecular, shadeSpecular * clearcoat, clearcoatF) * radiance * shadeSpecular * clearcoat;
  #|  }
  #|  // a surface the light does not reach has no direct light left to shade, and
  #|  // so no shadow to look up; the scatter terms are shaded with it and keep it
  #|  if (shadeDiffuse > 0.0 || shadeSpecular > 0.0 || (uScatter > 0.0001 && uShading < 0.5)) {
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
  #|#ifdef LAMP_SHADOWS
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
  #|#endif
  #|    vec3 fhv = v + fl;
  #|    vec3 fh = dot(fhv, fhv) < 1e-8 ? n : normalize(fhv);
  #|    float fillD = distributionGGX(n, fh, roughness);
  #|    float fillG = geometrySmith(n, v, fl, roughness);
  #|    vec3 fillF = fresnelSchlick(max(dot(fh, v), 0.0), f0);
  #|    vec3 fillSpecular = boundedHighlight((fillD * fillG * fillF) / max(4.0 * nDotV * fillNDotL, 0.001), fillNDotL, fillF);
  #|    vec3 fillKd = (vec3(1.0) - fillF) * (1.0 - metallic);
  #|    if (uBrdf > 0.5) {
  #|      fillSpecular = fillD * visibilityHeight(nDotV, fillNDotL, roughness * roughness) * fillF * multipleScattering(split, f0);
  #|      fillKd = (vec3(1.0) - specularEnergy(split, f0)) * (1.0 - metallic);
  #|    }
  #|    float fillCoatD = distributionGGX(n, fh, clearcoatRoughness);
  #|    float fillCoatG = geometrySmith(n, v, fl, clearcoatRoughness);
  #|    vec3 fillCoatF = fresnelSchlick(max(dot(fh, v), 0.0), vec3(0.04));
  #|    vec3 fillCoat = boundedHighlight((fillCoatD * fillCoatG * fillCoatF) / max(4.0 * nDotV * fillNDotL, 0.001), fillNDotL * clearcoat, fillCoatF);
  #|    if (uBrdf > 0.5) {
  #|      vec3 fillCoatLayer = fillCoatF * clearcoat;
  #|      direct += ((fillKd * base / PI + fillSpecular) * (vec3(1.0) - fillCoatLayer) + clearcoatLobe(fillCoatD, fillCoatLayer, max(dot(fh, v), 0.0))) * fillRadiance * fillNDotL;
  #|    } else {
  #|      direct += (fillKd * base / PI + fillSpecular + fillCoat * clearcoat) * fillRadiance * fillNDotL;
  #|    }
  #|  }
  #|  vec3 r = reflect(-v, n);
  #|  vec3 sky = mix(uAmbientColor * 0.6, uAmbientColor * 1.4, smoothstep(-0.15, 0.65, r.y));
  #|  vec3 ground = uAmbientColor * 0.32;
  #|  vec3 environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * uAmbientIntensity;
  #|  // a constant ambient light is one radiance from every direction
  #|  if (uSkyModel > 1.5) {
  #|    environment = uAmbientColor * uAmbientIntensity;
  #|  }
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
  #|  if (uBrdf > 0.5) {
  #|    envAB = split;
  #|  }
  #|  vec3 fenv = clamp(f0 * envAB.x + envAB.y, 0.0, 1.0);
  #|  if (uBrdf > 0.5) {
  #|    fenv = specularEnergy(split, f0);
  #|  }
  #|  vec3 diffuseLight = environment;
  #|  vec3 specularLight = environment;
  #|#ifdef SKY_TABLE
  #|  // the sky's table is read under the sky's model alone: a constant ambient light is one radiance
  #|  if (uSkyModel > 0.5 && uSkyModel < 1.5) {
  #|    vec2 level = n.xz;
  #|    vec2 toward = normalize((uLightPosition - uCameraPosition).xz + vec2(1e-5, 0.0));
  #|    float phi = length(level) > 1e-4 ? atan(level.y * toward.x - level.x * toward.y, level.x * toward.x + level.y * toward.y) : 0.0;
  #|    // the sky's seventeen columns are the atlas's first, the BRDF's the last thirty-two
  #|    vec2 tableUv = vec2((16.0 * (phi + PI) / (2.0 * PI) + 0.5) / 64.0, n.y * 0.5 + 0.5);
  #|    diffuseLight = textureLod(uSkyTable, tableUv, 0.0).rgb * uSkyScale;
  #|  }
  #|#endif
  #|#ifdef SCENE_INDIRECT
  #|  // the scene's own light by normal, from the table the probe was integrated into,
  #|  // indexed by world azimuth and height: it takes the sky term's place by the share
  #|  // of the directions round this normal that found geometry
  #|  vec2 indirectLevel = n.xz;
  #|  float indirectPhi = length(indirectLevel) > 1e-4 ? atan(indirectLevel.y, indirectLevel.x) : 0.0;
  #|  vec4 indirect = textureLod(uSceneTable, vec2((16.0 * (indirectPhi + PI) / (2.0 * PI) + 0.5) / 17.0, n.y * 0.5 + 0.5), 0.0);
  #|  diffuseLight = mix(diffuseLight, indirect.rgb, indirect.a);
  #|#endif
  #|#ifdef SCREEN_SCENE
  #|  if (uSsr > 0.0001 && roughness <= 0.6) {
  #|    vec4 cone = ssrCone(vWorldPosition, normalize(vNormal), v, roughness, gl_FragCoord.xy);
  #|    // the scene the ray read already carries the exposure, and this colour is
  #|    // scaled by it below: the hit goes back to the exposure's own units
  #|    float carried = uLinear > 0.5 ? max(uExposure, 0.0001) : 1.0;
  #|    specularLight = mix(environment, cone.rgb / carried, clamp(uSsr * cone.a, 0.0, 1.0));
  #|  }
  #|#endif
  #|#ifdef SCREEN_OCCLUSION
  #|  float screenOcclusion = mix(1.0, textureLod(uAoTexture, gl_FragCoord.xy / uViewport, 0.0).r, uAoStrength);
  #|#else
  #|float screenOcclusion = 1.0;
  #|#endif
  #|  float occlusion = screenOcclusion;
  #|#ifdef AO_MAP
  #|  if (uAoMapFlag > 0.5) {
  #|    occlusion = min(screenOcclusion, texture(uAoMap, uv).r);
  #|  }
  #|#endif
  #|  vec3 diffuseAlbedo = base * (1.0 - metallic) * 0.65 * (vec3(1.0) - fenv) * occlusion;
  #|  if (uBrdf > 0.5) {
  #|    // the diffuse yields what the specular takes, and no empirical share on top
  #|    diffuseAlbedo = base * (1.0 - metallic) * (vec3(1.0) - specularEnergy(split, f0)) * occlusion;
  #|  }
  #|#ifdef SCENE_INDIRECT
  #|  // the diffuse part reads the table, the specular one keeps the analytic sky
  #|  vec3 ambient = diffuseLight * diffuseAlbedo + specularLight * fenv;
  #|#else
  #|  vec3 ambient = uSkyModel > 0.5 || uSsr > 0.0001 ? diffuseLight * diffuseAlbedo + specularLight * fenv : environment * (diffuseAlbedo + fenv);
  #|#endif
  #|  if (uBrdf > 0.5) {
  #|    if (clearcoat > 0.0001) {
  #|      // the coat over the ambient light: it dims what is under it twice for the specular and once for the diffuse
  #|      vec3 coatEnv = specularEnergy(splitSum(clearcoatRoughness * clearcoatRoughness, nDotV), vec3(0.04)) * clearcoat;
  #|      vec3 under = ambient - diffuseLight * diffuseAlbedo;
  #|      ambient = diffuseLight * diffuseAlbedo * (vec3(1.0) - coatEnv) + under * (vec3(1.0) - coatEnv) * (vec3(1.0) - coatEnv) + environment * coatEnv;
  #|    }
  #|  } else {
  #|    vec2 clearcoatAB = envBRDFApprox(clearcoatRoughness, nDotV);
  #|    ambient += environment * clamp(vec3(0.04) * clearcoatAB.x + clearcoatAB.y, 0.0, 1.0) * clearcoat;
  #|  }
  #|  vec3 emissiveTexel = texture(uEmissiveTexture, uv).rgb;
  #|  if (uSrgb > 0.5) {
  #|    emissiveTexel = srgbToLinear(min(emissiveTexel, vec3(1.0)));
  #|  }
  #|  vec3 emission = mix(base, emissiveTexel, uTextureFlags.w);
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
  #|    vec3 hazeColour = mix(horizon, zenith, pow(clamp(dir.y, 0.0, 1.0), 0.48)) + uLightColor * (0.30 * pow(sunAlign, 12.0) + 1.60 * pow(sunAlign, 96.0));
  #|    color = mix(color, hazeColour, amount);
  #|  } else {
  #|    float fog = smoothstep(24.0, 90.0, length(uCameraPosition - vWorldPosition));
  #|    color = mix(color, uAmbientColor * 0.06, fog);
  #|  }
  #|  vec3 exposed = min(color * uExposure, vec3(60000.0));
  #|  vec3 surface = uLinear > 0.5 ? exposed : toSrgb(acesFilm(exposed));
  #|#ifdef SCREEN_SCENE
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
  #|#endif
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
  #|    outColor = vec4(accumulated / max(alphaTotal, 1e-4), alphaTotal);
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
// The half resolution noise volume, filtered where the volume continues: each
// texel takes the premultiplied colour of its 3x3 neighbourhood, weighted by the
// same kernel the reflection's filter uses and by how far the tap's light is
// from the texel's own, in proportion to the larger of the two, so the pattern
// the stepping's jitter leaves is smoothed while a thin wisp or a surface's
// silhouette stays. A texel outside the volume, or hidden behind geometry, is
// zero and takes no part. Two passes, both among the nearest texels: the first
// alone leaves half the pattern, and a second pass reaching twice as far takes
// more of the volume's own detail than of the pattern
const VOLUME_DENOISE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uSource;
  #|uniform vec2 uHalf;
  #|out vec4 outColor;
  #|float kernel(int index) {
  #|  return index == 0 ? 1.0 : 0.5;
  #|}
  #|float light(vec4 value) {
  #|  return dot(value.rgb, vec3(0.2126, 0.7152, 0.0722));
  #|}
  #|void main() {
  #|  ivec2 texel = ivec2(gl_FragCoord.xy);
  #|  vec4 centre = texelFetch(uSource, texel, 0);
  #|  if (centre.a < 1e-4) {
  #|    outColor = centre;
  #|    return;
  #|  }
  #|  float centre_light = light(centre);
  #|  vec4 sum = vec4(0.0);
  #|  float weights = 0.0;
  #|  for (int j = -1; j <= 1; j++) {
  #|    for (int i = -1; i <= 1; i++) {
  #|      ivec2 at = clamp(texel + ivec2(i, j), ivec2(0), ivec2(uHalf) - ivec2(1));
  #|      vec4 tap = texelFetch(uSource, at, 0);
  #|      // nothing stands in the tap: outside the volume, or behind geometry
  #|      if (tap.a < 1e-4) {
  #|        continue;
  #|      }
  #|      float weight = kernel(i) * kernel(j);
  #|      // the light of the tap against the texel's own, the larger of the two taken for the whole
  #|      weight *= exp(-abs(light(tap) - centre_light) / (0.35 * max(light(tap), centre_light) + 0.01));
  #|      sum += tap * weight;
  #|      weights += weight;
  #|    }
  #|  }
  #|  outColor = weights > 1e-5 ? sum / weights : centre;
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
  #|uniform float uIor;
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
  #|  // each cross product runs along its map axis times the determinant, whose sign is the
  #|  // screen's: with the window's y upward against a map laid out top-down the pair would
  #|  // mirror the map on both axes, so both take the determinant's sign off
  #|  float side = determinant > 0.0 ? 1.0 : -1.0;
  #|  vec3 tangent = normalize((dp1 * duv2.y - dp2 * duv1.y) * side);
  #|  vec3 bitangent = normalize((-dp1 * duv2.x + dp2 * duv1.x) * side);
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
  #|  vec3 texelColour = pow(max(texel.rgb, vec3(0.0)), vec3(2.2));
  #|  if (uSrgb > 0.5) {
  #|    texelColour = srgbToLinear(min(texel.rgb, vec3(1.0)));
  #|  }
  #|  vec3 base = patternBase * mix(vec3(1.0), texelColour, uTextureFlags.x) * mix(vec3(1.0), vertexLight(vColour.rgb), uPattern.w);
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
  #|  if (roughness > 0.6) return;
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
// The roughness of every trace texel's surface, at half resolution and read
// once: the material of the nearest of the four texels it covers, chosen as
// the trace chose it, so that the filter reads one texel per tap for it
const SSR_ROUGHNESS_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uMaterial;
  #|uniform sampler2D uFrame;
  #|layout(location = 0) out float outRoughness;
  #|void main() {
  #|  ivec2 texel = ivec2(gl_FragCoord.xy);
  #|  ivec2 corner = texel * 2;
  #|  bool found = false;
  #|  float nearest = 0.0;
  #|  ivec2 chosen = corner;
  #|  for (int j = 0; j < 2; j++) {
  #|    for (int i = 0; i < 2; i++) {
  #|      ivec2 at = corner + ivec2(i, j);
  #|      vec4 candidate = texelFetch(uFrame, at, 0);
  #|      if (dot(candidate.xyz, candidate.xyz) > 0.5 && (!found || candidate.w < nearest)) {
  #|        found = true;
  #|        nearest = candidate.w;
  #|        chosen = at;
  #|      }
  #|    }
  #|  }
  #|  outRoughness = found ? texelFetch(uMaterial, chosen, 0).w : 0.0;
  #|}

///|
// One iteration of the reflection's spatial filter, over the half resolution
// trace: a 3x3 b-spline kernel, [1, 2, 1] squared, whose taps are stopped by
// the surface that traced them (its plane, its normal, its roughness), and
// whose reach is uStep texels. The colour goes in weighted by its coverage
// and comes out divided by it. A surface whose reflection lobe is narrower
// than several times the reach is left as it is: the lobe leaves its
// reflection sharp
const SSR_DENOISE_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uTrace;
  #|uniform sampler2D uMeta;
  #|uniform sampler2D uRoughness;
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform vec2 uViewport;
  #|uniform float uFocal;
  #|uniform float uStep;
  #|uniform float uLobe;
  #|uniform vec2 uRange;
  #|out vec4 outColor;
  #|// the world position a trace texel's surface stands at: the centre of the
  #|// four texels it covers gives the direction, the traced distance the length
  #|vec3 denoiseWorld(ivec2 texel, float distance) {
  #|  vec3 forward = normalize(uCameraTarget - uCameraPosition);
  #|  vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
  #|  vec3 up = cross(right, forward);
  #|  vec2 ndc = (vec2(texel) + 0.5) / (uViewport * 0.5) * 2.0 - 1.0;
  #|  float aspect = uViewport.x / uViewport.y;
  #|  return uCameraPosition + normalize(forward + right * (ndc.x * aspect / uFocal) + up * (ndc.y / uFocal)) * distance;
  #|}
  #|float denoiseKernel(int index) {
  #|  return index == 0 ? 4.0 : (abs(index) == 1 ? 2.0 : 1.0);
  #|}
  #|vec4 denoiseWeighted(vec4 tap) {
  #|  return vec4(tap.rgb * tap.a, tap.a);
  #|}
  #|void main() {
  #|  ivec2 texel = ivec2(gl_FragCoord.xy);
  #|  vec4 centre = texelFetch(uTrace, texel, 0);
  #|  vec4 meta = texelFetch(uMeta, texel, 0);
  #|  // nothing glossy was traced here: it stays nothing
  #|  if (meta.x < 0.0) {
  #|    outColor = centre;
  #|    return;
  #|  }
  #|  float depth = meta.x;
  #|  vec3 normal = normalize(meta.yzw);
  #|  float roughness = texelFetch(uRoughness, texel, 0).r;
  #|  // the lobe is roughness^2 wide, uLobe turns an angle into half resolution
  #|  // texels, and it has to be a few times this iteration's reach
  #|  float strength = smoothstep(uRange.x * uStep, uRange.y * uStep, roughness * roughness * uLobe);
  #|  if (strength <= 0.0) {
  #|    outColor = centre;
  #|    return;
  #|  }
  #|  vec3 world = denoiseWorld(texel, depth);
  #|  // a half resolution texel's size on the surface
  #|  float footprint = depth * 2.0 / (uFocal * uViewport.y * 0.5);
  #|  ivec2 size = textureSize(uTrace, 0);
  #|  vec4 sum = vec4(0.0);
  #|  float weights = 0.0;
  #|  for (int j = -1; j <= 1; j++) {
  #|    for (int i = -1; i <= 1; i++) {
  #|      float weight = denoiseKernel(i) * denoiseKernel(j);
  #|      if (i == 0 && j == 0) {
  #|        sum += denoiseWeighted(centre) * weight;
  #|        weights += weight;
  #|        continue;
  #|      }
  #|      ivec2 at = clamp(texel + ivec2(i, j) * int(uStep), ivec2(0), size - 1);
  #|      vec4 tapMeta = texelFetch(uMeta, at, 0);
  #|      weight *= strength;
  #|      if (tapMeta.x >= 0.0) {
  #|        // the tap's surface against the centre's plane, its normal and its roughness
  #|        vec3 tapWorld = denoiseWorld(at, tapMeta.x);
  #|        float plane = dot(normal, tapWorld - world);
  #|        float sigma = 1.5 * footprint;
  #|        float tapRoughness = texelFetch(uRoughness, at, 0).r;
  #|        weight *= exp(-(plane * plane) / (sigma * sigma));
  #|        weight *= pow(max(dot(normal, normalize(tapMeta.yzw)), 0.0), 64.0);
  #|        weight *= exp(-abs(roughness - tapRoughness) / 0.08);
  #|      } else {
  #|        weight = 0.0;
  #|      }
  #|      sum += denoiseWeighted(texelFetch(uTrace, at, 0)) * weight;
  #|      weights += weight;
  #|    }
  #|  }
  #|  vec4 mean = sum / weights;
  #|  outColor = vec4(mean.rgb / max(mean.a, 0.0001), mean.a);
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
  #|  float standDepth = 0.5 + 0.5 * (1.0005002501 - 0.1000250063 / standZ);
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
const LINE_FRAGMENT_HEAD : String =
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
  #|uniform float uSrgb;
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
  #|

///|
const LINE_FRAGMENT_MAIN : String =
  #|void main() {
  #|  if (uOpacityMode == 2 && uOpacity < 0.5) {
  #|    discard;
  #|  }
  #|  vec3 base = uBaseColor * mix(vec3(1.0), vertexLight(vColour.rgb), uColoured);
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
const LINE_FRAGMENT_SOURCE : String = LINE_FRAGMENT_HEAD +
  SRGB_DECODE_GLSL +
  LINE_FRAGMENT_MAIN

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

///|
// The declared history: the shaded frame at the plan's size is lifted to the
// output size (a Catmull-Rom read of the four by four shaded pixels around each
// one), the frame before is found again through the depth and the camera of that
// frame, and the two are mixed by the weight the rules give. The history may
// not leave the range of the nine shaded pixels around the one it is read for,
// so something that moved is not dragged after itself
const TEMPORAL_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uScene;
  #|uniform sampler2D uDepth;
  #|uniform sampler2D uHistory;
  #|uniform mat4 uInverseViewProjection;
  #|uniform mat4 uPreviousViewProjection;
  #|uniform vec2 uSceneTexel;
  #|uniform vec2 uJitter;
  #|uniform float uWeight;
  #|out vec4 outColor;
  #|float temporalWeight(float distance) {
  #|  float d = abs(distance);
  #|  if (d < 1.0) return 1.5 * d * d * d - 2.5 * d * d + 1.0;
  #|  if (d < 2.0) return -0.5 * d * d * d + 2.5 * d * d - 4.0 * d + 2.0;
  #|  return 0.0;
  #|}
  #|void main() {
  #|  // where the output pixel truly sits on the shaded grid, the frame's own shift taken off
  #|  vec2 place = vUv / uSceneTexel - 0.5 + uJitter;
  #|  vec2 cell = floor(place);
  #|  vec2 within = fract(place);
  #|  vec3 current = vec3(0.0);
  #|  float total = 0.0;
  #|  for (int y = -1; y <= 2; y++) {
  #|    for (int x = -1; x <= 2; x++) {
  #|      float weight = temporalWeight(float(x) - within.x) * temporalWeight(float(y) - within.y);
  #|      vec2 uv = (cell + vec2(float(x), float(y)) + 0.5) * uSceneTexel;
  #|      current += textureLod(uScene, uv, 0.0).rgb * weight;
  #|      total += weight;
  #|    }
  #|  }
  #|  current /= total;
  #|  vec3 low = current;
  #|  vec3 high = current;
  #|  for (int y = -1; y <= 1; y++) {
  #|    for (int x = -1; x <= 1; x++) {
  #|      vec2 uv = (cell + vec2(float(x), float(y)) + 0.5) * uSceneTexel;
  #|      vec3 held = textureLod(uScene, uv, 0.0).rgb;
  #|      low = min(low, held);
  #|      high = max(high, held);
  #|    }
  #|  }
  #|  // the depth here is the main pass's own, shifted with the frame: the shaded
  #|  // sample nearest this pixel is the texel the colour was centred on
  #|  vec2 depthUv = (cell + 0.5) * uSceneTexel;
  #|  float depth = textureLod(uDepth, depthUv, 0.0).r;
  #|  // the pixel is put back into the world where it is shown, with the depth of the shaded sample nearest it
  #|  vec4 world = uInverseViewProjection * vec4(vUv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
  #|  vec4 before = uPreviousViewProjection * vec4(world.xyz / world.w, 1.0);
  #|  vec2 beforeUv = before.xy / before.w * 0.5 + 0.5;
  #|  if (depth >= 0.99999 || before.w <= 0.0 || beforeUv.x < 0.0 || beforeUv.x > 1.0 || beforeUv.y < 0.0 || beforeUv.y > 1.0) {
  #|    beforeUv = vUv;
  #|  }
  #|  // the first frame after a reset keeps nothing, and does not read what it would keep
  #|  vec3 colour = current;
  #|  if (uWeight > 0.0) {
  #|    vec3 history = textureLod(uHistory, beforeUv, 0.0).rgb;
  #|    colour = mix(current, clamp(history, low, high), uWeight);
  #|  }
  #|  outColor = vec4(colour, 1.0);
  #|}

///|
const POST_AA_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uSource;
  #|uniform vec2 uTexel;
  #|out vec4 outColor;
  #|float aaLuma(vec3 c) {
  #|  return dot(c, vec3(0.299, 0.587, 0.114));
  #|}
  #|float aaStep(int index) {
  #|  if (index <= 3) return 1.0;
  #|  if (index == 4) return 1.5;
  #|  if (index <= 7) return 2.0;
  #|  if (index == 8) return 4.0;
  #|  return 8.0;
  #|}
  #|void main() {
  #|  vec2 uv = vUv;
  #|  vec3 rgbM = textureLod(uSource, uv, 0.0).rgb;
  #|  float lumaM = aaLuma(rgbM);
  #|  float lumaN = aaLuma(textureLod(uSource, uv + vec2(0.0, uTexel.y), 0.0).rgb);
  #|  float lumaS = aaLuma(textureLod(uSource, uv - vec2(0.0, uTexel.y), 0.0).rgb);
  #|  float lumaE = aaLuma(textureLod(uSource, uv + vec2(uTexel.x, 0.0), 0.0).rgb);
  #|  float lumaW = aaLuma(textureLod(uSource, uv - vec2(uTexel.x, 0.0), 0.0).rgb);
  #|  float lumaMin = min(lumaM, min(min(lumaN, lumaS), min(lumaW, lumaE)));
  #|  float lumaMax = max(lumaM, max(max(lumaN, lumaS), max(lumaW, lumaE)));
  #|  float lumaRange = lumaMax - lumaMin;
  #|  if (lumaRange < max(0.0312, lumaMax * 0.125)) {
  #|    outColor = vec4(rgbM, 1.0);
  #|    return;
  #|  }
  #|  float lumaNW = aaLuma(textureLod(uSource, uv + vec2(-uTexel.x, uTexel.y), 0.0).rgb);
  #|  float lumaNE = aaLuma(textureLod(uSource, uv + vec2(uTexel.x, uTexel.y), 0.0).rgb);
  #|  float lumaSW = aaLuma(textureLod(uSource, uv + vec2(-uTexel.x, -uTexel.y), 0.0).rgb);
  #|  float lumaSE = aaLuma(textureLod(uSource, uv + vec2(uTexel.x, -uTexel.y), 0.0).rgb);
  #|  float edgeHorz = abs(0.25 * lumaNW - 0.5 * lumaW + 0.25 * lumaSW) + abs(0.5 * lumaN - lumaM + 0.5 * lumaS) + abs(0.25 * lumaNE - 0.5 * lumaE + 0.25 * lumaSE);
  #|  float edgeVert = abs(0.25 * lumaNW - 0.5 * lumaN + 0.25 * lumaNE) + abs(0.5 * lumaW - lumaM + 0.5 * lumaE) + abs(0.25 * lumaSW - 0.5 * lumaS + 0.25 * lumaSE);
  #|  bool isHorizontal = edgeHorz >= edgeVert;
  #|  float luma1 = isHorizontal ? lumaS : lumaW;
  #|  float luma2 = isHorizontal ? lumaN : lumaE;
  #|  float grad1 = abs(luma1 - lumaM);
  #|  float grad2 = abs(luma2 - lumaM);
  #|  float stepLen = isHorizontal ? uTexel.y : uTexel.x;
  #|  float lumaLocalAvg = 0.0;
  #|  if (grad1 >= grad2) {
  #|    stepLen = -stepLen;
  #|    lumaLocalAvg = 0.5 * (luma1 + lumaM);
  #|  } else {
  #|    lumaLocalAvg = 0.5 * (luma2 + lumaM);
  #|  }
  #|  float gradScaled = 0.25 * max(grad1, grad2);
  #|  vec2 currentUv = uv + (isHorizontal ? vec2(0.0, stepLen * 0.5) : vec2(stepLen * 0.5, 0.0));
  #|  vec2 offset = isHorizontal ? vec2(uTexel.x, 0.0) : vec2(0.0, uTexel.y);
  #|  vec2 uvNeg = currentUv - offset;
  #|  vec2 uvPos = currentUv + offset;
  #|  float lumaEndNeg = aaLuma(textureLod(uSource, uvNeg, 0.0).rgb) - lumaLocalAvg;
  #|  float lumaEndPos = aaLuma(textureLod(uSource, uvPos, 0.0).rgb) - lumaLocalAvg;
  #|  bool reachedNeg = abs(lumaEndNeg) >= gradScaled;
  #|  bool reachedPos = abs(lumaEndPos) >= gradScaled;
  #|  for (int i = 1; i < 10; i++) {
  #|    if (reachedNeg && reachedPos) break;
  #|    float s = aaStep(i);
  #|    if (!reachedNeg) {
  #|      uvNeg -= offset * s;
  #|      lumaEndNeg = aaLuma(textureLod(uSource, uvNeg, 0.0).rgb) - lumaLocalAvg;
  #|      reachedNeg = abs(lumaEndNeg) >= gradScaled;
  #|    }
  #|    if (!reachedPos) {
  #|      uvPos += offset * s;
  #|      lumaEndPos = aaLuma(textureLod(uSource, uvPos, 0.0).rgb) - lumaLocalAvg;
  #|      reachedPos = abs(lumaEndPos) >= gradScaled;
  #|    }
  #|  }
  #|  float distNeg = isHorizontal ? (uv.x - uvNeg.x) : (uv.y - uvNeg.y);
  #|  float distPos = isHorizontal ? (uvPos.x - uv.x) : (uvPos.y - uv.y);
  #|  bool isNegCloser = distNeg < distPos;
  #|  float distMin = min(distNeg, distPos);
  #|  float span = max(distNeg + distPos, 1e-6);
  #|  bool lumaCenterSmaller = lumaM < lumaLocalAvg;
  #|  bool goodSpan = ((isNegCloser ? lumaEndNeg : lumaEndPos) < 0.0) != lumaCenterSmaller;
  #|  float edgeOffset = goodSpan ? (0.5 - distMin / span) : 0.0;
  #|  float lumaAvg = (2.0 * (lumaN + lumaS + lumaE + lumaW) + lumaNW + lumaNE + lumaSW + lumaSE) / 12.0;
  #|  float subpix = clamp(abs(lumaAvg - lumaM) / lumaRange, 0.0, 1.0);
  #|  float subpixBlend = (-2.0 * subpix + 3.0) * subpix * subpix;
  #|  float subpixOffset = subpixBlend * subpixBlend * 0.75;
  #|  // the sub-pixel trim. A sample of an edge lies between its two neighbours along the
  #|  // edge's normal and on an edge that runs on. A peak, or a pixel on an edge only a few
  #|  // pixels long, belongs to something a pixel or three wide (a star point's blob), and
  #|  // blending it with its neighbours would only dim it
  #|  float lumaA = isHorizontal ? lumaN : lumaW;
  #|  float lumaB = isHorizontal ? lumaS : lumaE;
  #|  float peak = max(max(lumaM - max(lumaA, lumaB), min(lumaA, lumaB) - lumaM), 0.0);
  #|  float band = max(0.25 * lumaRange, 1e-4);
  #|  float spanPx = span / max(isHorizontal ? uTexel.x : uTexel.y, 1e-6);
  #|  float edgeLength = clamp((spanPx - 5.0) / 4.0, 0.0, 1.0);
  #|  float trim = (1.0 - clamp(peak / band, 0.0, 1.0)) * edgeLength;
  #|  subpixOffset *= trim;
  #|  edgeOffset *= edgeLength;
  #|  float finalOffset = max(edgeOffset, subpixOffset);
  #|  vec2 finalUv = uv + (isHorizontal ? vec2(0.0, finalOffset * stepLen) : vec2(finalOffset * stepLen, 0.0));
  #|  outColor = vec4(textureLod(uSource, finalUv, 0.0).rgb, 1.0);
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
// The occlusion without its halo: one fragment source in three stages, each
// made by its define. The occlusion pass reads the depth of the full
// resolution pixel (2i + 1, 2j + 1) for its half resolution texel (i, j), rows
// counted from the bottom as the framebuffer counts them, and so do all three.
// The default pass rebuilds a texel's normal from the four pixels on its
// diagonals. Next to a silhouette two of them lie on the other surface, and
// the normal turns sideways, away from the nearer surface: a texel of the
// surface behind takes its own surface for an occluder and comes out dark, and
// a texel of the surface in front misses what really occludes it and comes
// out bright. The blur and the linear upsampling then spread both onto the
// other surface. Here a pixel's normal comes from two of its four neighbours,
// on each axis the one whose depth is closer to its own.
// AO_STAGE_OCCLUSION is the default pass with that normal. AO_STAGE_JOINT:
// each texel takes the raw occlusion of its 3x3 neighbourhood, weighted by the
// kernel the plain blur uses and by the distance of every tap's surface from
// the texel's own tangent plane. AO_STAGE_UPSAMPLE writes the frame's pixels:
// a pixel weighs the four texels round it by their bilinear place and by the
// depth of their surfaces against its own, and takes the nearest of them when
// it shares a surface with none
const AO_BILATERAL_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|uniform sampler2D uAo;
  #|uniform sampler2D uDepth;
  #|uniform vec2 uSize;
  #|uniform vec2 uHalf;
  #|uniform float uAspect;
  #|uniform float uFocal;
  #|uniform float uRadius;
  #|out vec4 outColor;
  #|float linear_depth(float d) {
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * 0.05 * 200.0) / ((200.0 + 0.05) - z * (200.0 - 0.05));
  #|}
  #|ivec2 clamp_pixel(ivec2 p) {
  #|  return clamp(p, ivec2(0), ivec2(uSize) - ivec2(1));
  #|}
  #|float fetch_depth(ivec2 p) {
  #|  return texelFetch(uDepth, clamp_pixel(p), 0).r;
  #|}
  #|// the sky counts as the far plane
  #|float surface_depth(float d) {
  #|  return d >= 0.9999 ? 200.0 : linear_depth(d);
  #|}
  #|vec3 view_point(ivec2 pixel, float depth) {
  #|  vec2 ndc = (vec2(pixel) + 0.5) / uSize * 2.0 - 1.0;
  #|  return vec3(ndc.x * uAspect * depth / uFocal, ndc.y * depth / uFocal, depth);
  #|}
  #|// a neighbour's point: the sky lies in the pixel's own plane and turns nothing
  #|vec3 neighbour_point(ivec2 pixel, float depth) {
  #|  ivec2 clamped = clamp_pixel(pixel);
  #|  float d = fetch_depth(clamped);
  #|  return view_point(clamped, d >= 0.9999 ? depth : linear_depth(d));
  #|}
  #|vec3 plane_normal(ivec2 pixel, float depth) {
  #|  float left = surface_depth(fetch_depth(pixel - ivec2(1, 0)));
  #|  float right = surface_depth(fetch_depth(pixel + ivec2(1, 0)));
  #|  float down = surface_depth(fetch_depth(pixel - ivec2(0, 1)));
  #|  float up = surface_depth(fetch_depth(pixel + ivec2(0, 1)));
  #|  int across_x = abs(right - depth) <= abs(left - depth) ? 1 : -1;
  #|  int along_y = abs(up - depth) <= abs(down - depth) ? 1 : -1;
  #|  vec3 across = neighbour_point(pixel + ivec2(across_x, 0), depth) - view_point(pixel, depth);
  #|  vec3 along = neighbour_point(pixel + ivec2(0, along_y), depth) - view_point(pixel, depth);
  #|  vec3 normal = cross(across, along);
  #|  float size = length(normal);
  #|  if (size < 1e-9) {
  #|    return vec3(0.0, 0.0, -1.0);
  #|  }
  #|  normal = normal / size;
  #|  if (normal.z > 0.0) {
  #|    normal = -normal;
  #|  }
  #|  return normal;
  #|}
  #|float hash_rotation(vec2 p) {
  #|  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
  #|}
  #|float ao_kernel(int index) {
  #|  return index == 0 ? 1.0 : 0.5;
  #|}
  #|void main() {
  #|  ivec2 texel = ivec2(gl_FragCoord.xy);
  #|  // the upsample covers the frame itself, the other two its half resolution copy
  #|  ivec2 pixel = texel * 2 + ivec2(1);
  #|#ifdef AO_STAGE_UPSAMPLE
  #|  pixel = texel;
  #|#endif
  #|  float d = fetch_depth(pixel);
  #|  if (d >= 0.9999) {
  #|    outColor = vec4(1.0);
  #|    return;
  #|  }
  #|  float depth = linear_depth(d);
  #|#ifdef AO_STAGE_UPSAMPLE
  #|  // texel (i, j) stands for the depth of pixel (2i + 1, 2j + 1): its sample sits a quarter texel in from the corner
  #|  vec2 centre = (vec2(pixel) - 1.0) * 0.5;
  #|  ivec2 base = ivec2(floor(centre));
  #|  vec2 fraction = centre - vec2(base);
  #|  float sigma = max(0.08 * depth, 0.25);
  #|  float sum = 0.0;
  #|  float weights = 0.0;
  #|  float nearest = 1.0;
  #|  float gap = 1.0e9;
  #|  for (int j = 0; j < 2; j++) {
  #|    for (int i = 0; i < 2; i++) {
  #|      ivec2 at = clamp(base + ivec2(i, j), ivec2(0), ivec2(uHalf) - ivec2(1));
  #|      float value = texelFetch(uAo, at, 0).r;
  #|      float tap_depth = surface_depth(fetch_depth(at * 2 + ivec2(1)));
  #|      float wx = i == 1 ? fraction.x : 1.0 - fraction.x;
  #|      float wy = j == 1 ? fraction.y : 1.0 - fraction.y;
  #|      float weight = wx * wy * exp(-abs(depth - tap_depth) / sigma);
  #|      sum += value * weight;
  #|      weights += weight;
  #|      if (abs(depth - tap_depth) < gap) {
  #|        gap = abs(depth - tap_depth);
  #|        nearest = value;
  #|      }
  #|    }
  #|  }
  #|  outColor = vec4(vec3(weights > 1e-4 ? sum / weights : nearest), 1.0);
  #|#else
  #|  vec3 center = view_point(pixel, depth);
  #|  vec3 normal = plane_normal(pixel, depth);
  #|  float occlusion = 0.0;
  #|  #ifdef AO_STAGE_OCCLUSION
  #|  float angle = hash_rotation(gl_FragCoord.xy) * 6.2831853;
  #|  for (int i = 0; i < 24; i++) {
  #|    float fi = float(i);
  #|    float a = angle + fi * 2.3999632;
  #|    float r = sqrt((fi + 0.5) / 24.0) * uRadius;
  #|    vec2 offset = vec2(
  #|      cos(a) * r * uFocal / (uAspect * depth) * 0.5,
  #|      sin(a) * r * uFocal / depth * 0.5
  #|    );
  #|    ivec2 sample_px = pixel + ivec2(round(offset * uSize));
  #|    float sd = fetch_depth(sample_px);
  #|    if (sd < 0.9999) {
  #|      vec3 sample_point = view_point(clamp_pixel(sample_px), linear_depth(sd));
  #|      vec3 delta = sample_point - center;
  #|      float sample_distance = length(delta);
  #|      float bias = 0.03 + depth * 0.003;
  #|      if (sample_distance < uRadius && dot(delta, normal) > bias) {
  #|        occlusion += 1.0 - sample_distance / uRadius;
  #|      }
  #|    }
  #|  }
  #|  outColor = vec4(vec3(clamp(1.0 - occlusion / 8.0, 0.0, 1.0)), 1.0);
  #|  #else
  #|  float weights = 0.0;
  #|  // a half resolution texel's size on the surface
  #|  float sigma = max(depth * 2.0 / (uFocal * uSize.y * 0.5), 0.01);
  #|  for (int j = -1; j <= 1; j++) {
  #|    for (int i = -1; i <= 1; i++) {
  #|      ivec2 at = clamp(texel + ivec2(i, j), ivec2(0), ivec2(uHalf) - ivec2(1));
  #|      ivec2 tap_pixel = at * 2 + ivec2(1);
  #|      float weight = ao_kernel(i) * ao_kernel(j);
  #|      float value = texelFetch(uAo, at, 0).r;
  #|      // the sky occludes nothing and takes nothing from what does
  #|      if (fetch_depth(tap_pixel) < 0.9999) {
  #|        vec3 tap_point = view_point(tap_pixel, linear_depth(fetch_depth(tap_pixel)));
  #|        float plane = dot(normal, tap_point - center);
  #|        weight *= exp(-(plane * plane) / (sigma * sigma));
  #|      } else {
  #|        weight = 0.0;
  #|      }
  #|      occlusion += value * weight;
  #|      weights += weight;
  #|    }
  #|  }
  #|  outColor = vec4(vec3(weights > 1e-5 ? occlusion / weights : texelFetch(uAo, texel, 0).r), 1.0);
  #|  #endif
  #|#endif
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
