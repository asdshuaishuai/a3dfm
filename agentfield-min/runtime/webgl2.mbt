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
const VERTEX_SOURCE : String =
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
  #|uniform vec3 uCameraPosition;
  #|uniform vec3 uCameraTarget;
  #|uniform mat4 uLightVP;
  #|uniform vec2 uViewport;
  #|uniform vec4 uUvTransform;
  #|out vec3 vWorldPosition;
  #|out vec3 vNormal;
  #|out vec2 vUv;
  #|out vec4 vShadowCoord;
  #|vec3 rotateVector(vec3 value, vec3 rotation) {
  #|  vec3 c = cos(rotation);
  #|  vec3 s = sin(rotation);
  #|  return vec3(
  #|    value.x * c.y * c.z - value.y * c.y * s.z + value.z * s.y,
  #|    value.x * (s.x * s.y * c.z + c.x * s.z) - value.y * (s.x * s.y * s.z - c.x * c.z) - value.z * s.x * c.y,
  #|    value.x * (c.x * s.y * c.z - s.x * s.z) + value.y * (c.x * s.y * s.z + s.x * c.z) + value.z * c.x * c.y
  #|  );
  #|}
  #|void main() {
  #|  mat4 model = mat4(aModel0, aModel1, aModel2, aModel3);
  #|  mat3 normalMatrix = mat3(aNormal0, aNormal1, aNormal2);
  #|  vec3 world = (model * vec4(aPosition, 1.0)).xyz;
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
  #|  gl_Position = vec4(cameraX * 1.35 / aspect, cameraY * 1.35, depth, cameraZ);
  #|  vWorldPosition = world;
  #|  vNormal = normalize(normalMatrix * aNormal);
  #|  vUv = aUv * uUvTransform.xy + uUvTransform.zw;
  #|  vShadowCoord = uLightVP * vec4(world, 1.0);
  #|}

///|
const FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec3 vWorldPosition;
  #|in vec3 vNormal;
  #|in vec2 vUv;
  #|uniform sampler2D uTexture;
  #|uniform sampler2D uNormalTexture;
  #|uniform sampler2D uRoughnessTexture;
  #|uniform sampler2D uEmissiveTexture;
  #|uniform sampler2D uMetallicTexture;
  #|uniform float uMetallicFlag;
  #|uniform float uOpacity;
  #|uniform float uTransmission;
  #|uniform float uAbsorption;
  #|uniform sampler2D uSceneColor;
  #|uniform sampler2D uSceneDepth;
  #|uniform vec4 uTextureFlags;
  #|in vec4 vShadowCoord;
  #|uniform sampler2D uShadowMap;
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
  #|out vec4 outColor;
  #|const float PI = 3.14159265359;
  #|float transmission_depth(float d) {
  #|  float z = d * 2.0 - 1.0;
  #|  return (2.0 * 0.05 * 200.0) / ((200.0 + 0.05) - z * (200.0 - 0.05));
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
  #|float shadowFactor(vec3 normal, vec3 lightDirection) {
  #|  vec3 projected = vShadowCoord.xyz / vShadowCoord.w * 0.5 + 0.5;
  #|  if (projected.z > 1.0 || projected.x < 0.0 || projected.x > 1.0 || projected.y < 0.0 || projected.y > 1.0) {
  #|    return 1.0;
  #|  }
  #|  float bias = max(0.003 * (1.0 - dot(normal, lightDirection)), 0.001);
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
  #|void main() {
  #|  vec3 n = normalize(mix(vNormal, perturbNormal(normalize(vNormal), vWorldPosition, vUv), uTextureFlags.y));
  #|  vec3 v = normalize(uCameraPosition - vWorldPosition);
  #|  vec3 patternBase = uBaseColor * patternFactor(vWorldPosition, n, uPattern);
  #|  vec4 texel = texture(uTexture, vUv);
  #|  vec3 base = patternBase * mix(vec3(1.0), pow(max(texel.rgb, vec3(0.0)), vec3(2.2)), uTextureFlags.x);
  #|  float metallic = clamp(uMaterial.x * mix(1.0, texture(uMetallicTexture, vUv).b, uMetallicFlag), 0.0, 1.0);
  #|  float roughness = clamp(uMaterial.y * mix(1.0, texture(uRoughnessTexture, vUv).g, uTextureFlags.z), 0.04, 1.0);
  #|  float emissive = uMaterial.z;
  #|  float clearcoat = uMaterial.w;
  #|  vec3 f0 = mix(vec3(0.04), base, metallic);
  #|  vec3 l = normalize(uLightPosition - vWorldPosition);
  #|  vec3 h = normalize(v + l);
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
  #|  float clearcoatRoughness = clamp(roughness * 0.35 + 0.04, 0.04, 1.0);
  #|  float clearcoatD = distributionGGX(n, h, clearcoatRoughness);
  #|  float clearcoatG = geometrySmith(n, v, l, clearcoatRoughness);
  #|  vec3 clearcoatF = fresnelSchlick(max(dot(h, v), 0.0), vec3(0.04));
  #|  vec3 clearcoatSpecular = (clearcoatD * clearcoatG * clearcoatF) / max(4.0 * nDotV * nDotL, 0.001);
  #|  direct += clearcoatSpecular * radiance * nDotL * clearcoat;
  #|  direct *= mix(0.25, 1.0, shadowFactor(n, l));
  #|  vec3 r = reflect(-v, n);
  #|  vec3 sky = mix(uAmbientColor * 0.6, uAmbientColor * 1.4, smoothstep(-0.15, 0.65, r.y));
  #|  vec3 ground = uAmbientColor * 0.32;
  #|  vec3 environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * uAmbientIntensity;
  #|  vec2 envAB = envBRDFApprox(roughness, nDotV);
  #|  vec3 fenv = clamp(f0 * envAB.x + envAB.y, 0.0, 1.0);
  #|  vec3 ambient = environment * (base * (1.0 - metallic) * 0.65 * (vec3(1.0) - fenv) + fenv);
  #|  vec2 clearcoatAB = envBRDFApprox(clearcoatRoughness, nDotV);
  #|  ambient += environment * clamp(vec3(0.04) * clearcoatAB.x + clearcoatAB.y, 0.0, 1.0) * clearcoat;
  #|  vec3 emission = mix(base, texture(uEmissiveTexture, vUv).rgb, uTextureFlags.w);
  #|  vec3 color = direct + ambient + emission * emissive * 2.0;
  #|  float fog = smoothstep(24.0, 90.0, length(uCameraPosition - vWorldPosition));
  #|  color = mix(color, uAmbientColor * 0.06, fog);
  #|  vec3 surface = toSrgb(acesFilm(color * uExposure));
  #|  if (uTransmission > 0.0001) {
  #|    vec2 offset = n.xy * uTransmission * 24.0 / uViewport;
  #|    vec2 sceneUv = clamp(gl_FragCoord.xy / uViewport + offset, 0.001, 0.999);
  #|    float fragmentDepth = transmission_depth(gl_FragCoord.z);
  #|    float behindDepth = transmission_depth(texture(uSceneDepth, sceneUv).r);
  #|    float thickness = clamp(behindDepth - fragmentDepth, 0.0, 16.0);
  #|    vec3 transmittance = exp(-uAbsorption * thickness * (vec3(1.0) - base));
  #|    vec3 tinted = texture(uSceneColor, sceneUv).rgb * mix(vec3(1.0), base, 0.35) * transmittance;
  #|    surface = mix(surface, tinted, uTransmission * 0.85);
  #|  }
  #|  outColor = vec4(surface, uOpacity);
  #|}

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
  #|out vec4 outColor;
  #|void main() {
  #|  vec2 uv = clamp(vUv, 0.001, 0.999);
  #|  vec3 color = texture(uSceneColor, uv).rgb;
  #|  float ao = texture(uAoTexture, uv).r;
  #|  vec3 bloom = texture(uBloomTexture, uv).rgb * 0.5
  #|    + texture(uBloomTexture1, uv).rgb * 0.3
  #|    + texture(uBloomTexture2, uv).rgb * 0.2;
  #|  vec3 graded = color * mix(1.0, ao, uAoStrength) + bloom * uBloomStrength;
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
const AO_FRAGMENT_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec2 vUv;
  #|uniform sampler2D uDepth;
  #|uniform vec2 uSize;
  #|uniform float uAspect;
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
  #|  return vec3(ndc.x * uAspect * z / 1.35, ndc.y * z / 1.35, z);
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
  #|      cos(a) * r * 1.35 / (uAspect * center.z) * 0.5,
  #|      sin(a) * r * 1.35 / center.z * 0.5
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
const SHADOW_VERTEX_SOURCE : String =
  #|#version 300 es
  #|precision highp float;
  #|layout(location = 0) in vec3 aPosition;
  #|layout(location = 3) in vec4 aModel0;
  #|layout(location = 4) in vec4 aModel1;
  #|layout(location = 5) in vec4 aModel2;
  #|layout(location = 6) in vec4 aModel3;
  #|uniform mat4 uLightVP;
  #|vec3 rotateVector(vec3 value, vec3 rotation) {
  #|  vec3 c = cos(rotation);
  #|  vec3 s = sin(rotation);
  #|  return vec3(
  #|    value.x * c.y * c.z - value.y * c.y * s.z + value.z * s.y,
  #|    value.x * (s.x * s.y * c.z + c.x * s.z) - value.y * (s.x * s.y * s.z - c.x * c.z) - value.z * s.x * c.y,
  #|    value.x * (c.x * s.y * c.z - s.x * s.z) + value.y * (c.x * s.y * s.z + s.x * c.z) + value.z * c.x * c.y
  #|  );
  #|}
  #|void main() {
  #|  mat4 model = mat4(aModel0, aModel1, aModel2, aModel3);
  #|  vec3 world = (model * vec4(aPosition, 1.0)).xyz;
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
extern "js" fn gl_get_error(gl : Gl) -> Int32 =
  #| (gl) => gl.getError()

///|
priv struct GpuMesh {
  vao : GlVao
  vertex_buffer : GlBuffer
  index_buffer : GlBuffer
  index_count : Int32
}

///|
priv struct GlInstance {
  vao : GlVao
  buffer : GlBuffer
  count : Int32
}

///|
priv struct GlRenderer {
  canvas : JsObject
  gl : Gl
  program : GlProgram
  shadow_program : GlProgram
  uniforms : JsObject
  shadow_uniforms : JsObject
  gpu_meshes : Array[GpuMesh]
  custom_meshes : FixedArray[GpuMesh?]
  custom_textures : FixedArray[GlTexture?]
  white_texture : GlTexture
  flat_normal_texture : GlTexture
  shadow_texture : GlTexture
  shadow_framebuffer : GlFramebuffer
  shadow_size : Int32
  mut scene_texture : GlTexture?
  mut scene_framebuffer : GlFramebuffer?
  mut scene_width : Int32
  mut scene_height : Int32
  present_program : GlProgram
  present_uniforms : JsObject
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
  present_vao : GlVao
  mut msaa_framebuffer : JsValue
  mut msaa_color_renderbuffer : JsValue
  mut msaa_depth_renderbuffer : JsValue
  mut depth_texture : GlTexture?
  mut depth_framebuffer : GlFramebuffer?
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
  installation_cache : InstallationCache
  instance_entries : JsObject
  instance_order : Array[String]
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
    raise BridgeError("WebGL2 shader compilation failed: \{message}")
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
    raise BridgeError("WebGL2 program link failed: \{message}")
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
fn create_gpu_mesh(gl : Gl, mesh : JsValue, source_stride : Int32) -> GpuMesh {
  let vao = gl_create_vao(gl)
  gl_bind_vao(gl, to_js(vao))
  let vertices = mesh_vertices(mesh, source_stride)
  let indices = mesh_indices(mesh)
  let vertex_buffer = gl_create_buffer(gl)
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(vertex_buffer))
  gl_buffer_data_float(
    gl,
    gl_const(gl, "ARRAY_BUFFER"),
    vertices,
    gl_const(gl, "STATIC_DRAW"),
  )
  gl_enable_vertex_attrib_array(gl, 0)
  gl_vertex_attrib_pointer(gl, 0, 3, gl_const(gl, "FLOAT"), false, 32, 0)
  gl_enable_vertex_attrib_array(gl, 1)
  gl_vertex_attrib_pointer(gl, 1, 3, gl_const(gl, "FLOAT"), false, 32, 12)
  gl_enable_vertex_attrib_array(gl, 2)
  gl_vertex_attrib_pointer(gl, 2, 2, gl_const(gl, "FLOAT"), false, 32, 24)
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
    index_count: js_array_length(to_js(indices)),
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
  let wrap = if js_int(resource, "wrap") == @core.TEXTURE_WRAP_CLAMP {
    gl_const(gl, "CLAMP_TO_EDGE")
  } else {
    gl_const(gl, "REPEAT")
  }
  let filter = if js_int(resource, "filter") == @core.TEXTURE_FILTER_NEAREST {
    gl_const(gl, "NEAREST")
  } else {
    gl_const(gl, "LINEAR")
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
    filter,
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
fn sync_custom_textures(
  renderer : GlRenderer,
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
            create_gl_texture(renderer.gl, resource),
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
fn renderer_texture(renderer : GlRenderer, draw : JsValue) -> GlTexture raise {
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
fn renderer_normal_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
    raise BridgeError("WebGL2 shadow framebuffer is incomplete")
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  (texture, framebuffer, size)
}

///|
fn sync_custom_meshes(renderer : GlRenderer, manifest : JsValue) -> Unit raise {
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
          create_gpu_mesh(renderer.gl, resource, 8),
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
fn renderer_mesh(renderer : GlRenderer, draw : JsValue) -> GpuMesh raise {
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
fn renderer_roughness_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn renderer_emissive_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn renderer_metallic_texture(
  renderer : GlRenderer,
  draw : JsValue,
) -> GlTexture raise {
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
fn create_gl_instance(
  renderer : GlRenderer,
  mesh : GpuMesh,
  group : DrawGroup,
) -> GlInstance {
  let gl = renderer.gl
  let values = js_f32_array(instance_matrices(group))
  let buffer = gl_create_buffer(gl)
  let vao = gl_create_vao(gl)
  gl_bind_vao(gl, to_js(vao))
  gl_bind_buffer(gl, gl_const(gl, "ARRAY_BUFFER"), to_js(mesh.vertex_buffer))
  gl_enable_vertex_attrib_array(gl, 0)
  gl_vertex_attrib_pointer(gl, 0, 3, gl_const(gl, "FLOAT"), false, 32, 0)
  gl_enable_vertex_attrib_array(gl, 1)
  gl_vertex_attrib_pointer(gl, 1, 3, gl_const(gl, "FLOAT"), false, 32, 12)
  gl_enable_vertex_attrib_array(gl, 2)
  gl_vertex_attrib_pointer(gl, 2, 2, gl_const(gl, "FLOAT"), false, 32, 24)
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
  GlInstance::{ vao, buffer, count: group.draws.length(), }
}

///|
fn ensure_gl_instance(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
) -> GlInstance raise {
  let key = "\{js_string(plan, "installHashHex")}|\{group.key}"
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
    return instance
  }
  let instance = create_gl_instance(
    renderer,
    renderer_mesh(renderer, group.first),
    group,
  )
  js_set(renderer.instance_entries, key, to_js(instance))
  renderer.instance_order.push(key)
  if renderer.instance_order.length() > INSTANCE_CACHE_LIMIT {
    let oldest = renderer.instance_order.remove(0)
    let value = js_get(to_js(renderer.instance_entries), oldest)
    if !js_is_undefined(value) && !js_is_null(value) {
      let retired : GlInstance = from_js(value)
      gl_delete_vertex_array(renderer.gl, retired.vao)
      gl_delete_buffer(renderer.gl, retired.buffer)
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
    Ok(_) => cache_prepare(renderer.installation_cache, manifest, "webgl2", 64)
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
  let program = create_program(gl, VERTEX_SOURCE, FRAGMENT_SOURCE)
  let shadow_program = create_program(
    gl,
    SHADOW_VERTEX_SOURCE,
    SHADOW_FRAGMENT_SOURCE,
  )
  let present_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    PRESENT_FRAGMENT_SOURCE,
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
  let uniforms = uniform_map(gl, program, [
    "uBaseColor", "uMaterial", "uCameraPosition", "uCameraTarget", "uLightPosition",
    "uLightColor", "uAmbientColor", "uAmbientIntensity", "uViewport", "uUvTransform",
    "uExposure", "uLightVP", "uShadowMap", "uPattern", "uTexture", "uNormalTexture",
    "uRoughnessTexture", "uEmissiveTexture", "uMetallicTexture", "uMetallicFlag",
    "uOpacity", "uTransmission", "uAbsorption", "uSceneColor", "uSceneDepth", "uTextureFlags",
  ])
  let shadow_uniforms = uniform_map(gl, shadow_program, ["uLightVP"])
  let present_uniforms = uniform_map(gl, present_program, [
    "uSceneColor", "uAoTexture", "uBloomTexture", "uBloomTexture1", "uBloomTexture2",
    "uAoStrength", "uBloomStrength", "uGradeSaturation", "uGradeContrast", "uGradeVignette",
    "uGradeLift", "uGradeGamma", "uGradeGain", "uGradeTone",
  ])
  let ao_uniforms = uniform_map(gl, ao_program, [
    "uDepth", "uSize", "uAspect", "uRadius",
  ])
  let ao_blur_uniforms = uniform_map(gl, ao_blur_program, ["uAo", "uTexel"])
  let bloom_uniforms = uniform_map(gl, bloom_program, ["uScene", "uThreshold"])
  let bloom_blur_uniforms = uniform_map(gl, bloom_blur_program, [
    "uBloom", "uDirection",
  ])
  let bloom_downsample_uniforms = uniform_map(gl, bloom_downsample_program, [
    "uSource", "uTexel",
  ])
  let gpu_meshes : Array[GpuMesh] = []
  let meshes = create_meshes()
  for index in 0..<js_array_length(to_js(meshes)) {
    gpu_meshes.push(create_gpu_mesh(gl, js_array_get(to_js(meshes), index), 6))
  }
  let (shadow_texture, shadow_framebuffer, shadow_size) = create_shadow_resources(
    gl,
  )
  let info = adapter_info(gl)
  let white_texture = create_white_texture(gl)
  let flat_normal_texture = create_flat_normal_texture(gl)
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_func(gl, gl_const(gl, "LEQUAL"))
  gl_clear_color(gl, 0.025F, 0.035F, 0.06F, 1.0F)
  let renderer = GlRenderer::{
    canvas: from_js(canvas),
    gl,
    program,
    shadow_program,
    uniforms,
    shadow_uniforms,
    gpu_meshes,
    custom_meshes: FixedArray::make(65, None),
    custom_textures: FixedArray::make(@core.MAX_TEXTURES + 1, None),
    white_texture,
    flat_normal_texture,
    shadow_texture,
    shadow_framebuffer,
    shadow_size,
    scene_texture: None,
    scene_framebuffer: None,
    scene_width: 0,
    scene_height: 0,
    present_program,
    present_uniforms,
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
    present_vao: gl_create_vao(gl),
    msaa_framebuffer: js_null(),
    msaa_color_renderbuffer: js_null(),
    msaa_depth_renderbuffer: js_null(),
    depth_texture: None,
    depth_framebuffer: None,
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
  js_set(features, "ssao", to_js("depth-half-res"))
  js_set(features, "bloom", to_js("bright-mip-chain"))
  js_set(features, "absorption", to_js("depth-beer-lambert"))
  js_set(features, "grading", to_js("present-pass"))
  js_set(features, "toneMapping", to_js("ACES"))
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
            cache_ensure(renderer.installation_cache, manifest, "webgl2", 64)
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
            cache_publish(renderer.installation_cache, manifest, "webgl2", 64)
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
    }),
  )
  js_set(
    api,
    "finish",
    to_js(fn() -> JsPromise[JsValue] { webgl2_finish_async(renderer.canvas) }),
  )
  js_set(api, "getError", to_js(fn() -> Int32 { gl_get_error(renderer.gl) }))
  to_js(api)
}

///|
fn raw_vec3(value : JsValue) -> JsArray {
  let vector = js_vec3(value)
  js_array_from([vector.x, vector.y, vector.z])
}

///|
fn render_shadow(
  renderer : GlRenderer,
  plan : JsValue,
  light_vp : JsFloat32Array,
) -> Unit raise {
  let gl = renderer.gl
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
  gl_enable(gl, gl_const(gl, "POLYGON_OFFSET_FILL"))
  gl_polygon_offset(gl, 2.0F, 4.0F)
  for group in group_draws(plan) {
    let instance = ensure_gl_instance(renderer, plan, group)
    let mesh = renderer_mesh(renderer, group.first)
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
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
}

///|
fn create_color_target(
  gl : Gl,
  width : Int32,
  height : Int32,
) -> (GlTexture, GlFramebuffer) raise {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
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
    raise BridgeError("WebGL2 bloom level framebuffer is incomplete: \{status}")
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
    raise BridgeError(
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
    gl_const(gl, "RGBA8"),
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
    raise BridgeError(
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
    raise BridgeError(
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
    raise BridgeError("WebGL2 scene AO framebuffer is incomplete: \{ao_status}")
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
    raise BridgeError(
      "WebGL2 scene AO blur framebuffer is incomplete: \{ao_blur_status}",
    )
  }
  let bloom_width = if width / 4 < 1 { 1 } else { width / 4 }
  let bloom_height = if height / 4 < 1 { 1 } else { height / 4 }
  let bloom_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(bloom_texture))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    bloom_width,
    bloom_height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    js_u8_array_new(bloom_width * bloom_height * 4),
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
    raise BridgeError(
      "WebGL2 scene bloom framebuffer is incomplete: \{bloom_status}",
    )
  }
  let bloom_blur_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(bloom_blur_texture))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    bloom_width,
    bloom_height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    js_u8_array_new(bloom_width * bloom_height * 4),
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
    raise BridgeError(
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
    gl, bloom_level1_width, bloom_level1_height,
  )
  let (bloom_level1_blur_texture, bloom_level1_blur_framebuffer) = create_color_target(
    gl, bloom_level1_width, bloom_level1_height,
  )
  let bloom_level2_width = if width / 16 < 1 { 1 } else { width / 16 }
  let bloom_level2_height = if height / 16 < 1 { 1 } else { height / 16 }
  let (bloom_level2_texture, bloom_level2_framebuffer) = create_color_target(
    gl, bloom_level2_width, bloom_level2_height,
  )
  let (bloom_level2_blur_texture, bloom_level2_blur_framebuffer) = create_color_target(
    gl, bloom_level2_width, bloom_level2_height,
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
fn draw_color_group(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
) -> Unit raise {
  let gl = renderer.gl
  let draw = group.first
  let opacity : Float = from_js(js_get(draw, "opacity"))
  if opacity < 0.9999 {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(
      gl,
      gl_const(gl, "SRC_ALPHA"),
      gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
    )
    gl_depth_mask(gl, false)
  } else {
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_depth_mask(gl, true)
  }
  gl_uniform1f(gl, js_get(to_js(renderer.uniforms), "uOpacity"), opacity)
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uTransmission"),
    from_js(js_get(draw, "transmission")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uAbsorption"),
    from_js(js_get(draw, "absorption")),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uBaseColor"),
    to_js(draw_base_color(draw, plan)),
  )
  let metallic : Float = from_js(js_get(draw, "metallic"))
  let roughness : Float = from_js(js_get(draw, "roughness"))
  let emissive : Float = from_js(js_get(draw, "emissive"))
  let clearcoat : Float = from_js(js_get(draw, "clearcoat"))
  gl_uniform4f(
    gl,
    js_get(to_js(renderer.uniforms), "uMaterial"),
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
    js_get(to_js(renderer.uniforms), "uPattern"),
    Float::from_int(js_int(draw, "pattern")),
    js_float(draw, "patternScale"),
    0.0F,
    0.0F,
  )
  gl_uniform4f(
    gl,
    js_get(to_js(renderer.uniforms), "uTextureFlags"),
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
    js_get(to_js(renderer.uniforms), "uUvTransform"),
    uv_scale.x,
    uv_scale.y,
    uv_offset.x,
    uv_offset.y,
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uMetallicFlag"),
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
fn resolve_color(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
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
fn resolve_depth(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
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
fn run_ssao(renderer : GlRenderer, plan : JsValue) -> Unit raise {
  let gl = renderer.gl
  let radius : Float = from_js(js_get(js_get(plan, "environment"), "aoRadius"))
  if renderer.ao_framebuffer is Some(framebuffer) {
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, renderer.ao_width, renderer.ao_height)
    gl_use_program(gl, renderer.ao_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    if renderer.depth_texture is Some(depth) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
    }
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
fn run_bloom(renderer : GlRenderer, plan : JsValue) -> Unit raise {
  let gl = renderer.gl
  let threshold : Float = from_js(
    js_get(js_get(plan, "environment"), "bloomThreshold"),
  )
  if renderer.bloom_framebuffer is Some(framebuffer) {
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
fn render_color(
  renderer : GlRenderer,
  plan : JsValue,
  light_vp : JsFloat32Array,
) -> Unit raise {
  let gl = renderer.gl
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  js_set(renderer.canvas, "width", to_js(width))
  js_set(renderer.canvas, "height", to_js(height))
  gl_viewport(gl, 0, 0, width, height)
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
  let environment = js_get(plan, "environment")
  let ao_strength : Float = from_js(js_get(environment, "aoStrength"))
  let has_ao = ao_strength > 0.0001
  let bloom_strength : Float = from_js(js_get(environment, "bloomStrength"))
  let has_bloom = bloom_strength > 0.0001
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
  if !has_transmission && !has_ao && !has_bloom && !has_grading {
    gl_clear(
      gl,
      gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
    )
  }
  gl_use_program(gl, renderer.program)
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
  gl_uniform2f(
    gl,
    js_get(to_js(renderer.uniforms), "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uExposure"),
    js_float(environment, "exposure"),
  )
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
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uSceneColor"), 6)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uSceneDepth"), 7)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  if !has_transmission && !has_ao && !has_bloom && !has_grading {
    for group in groups {
      draw_color_group(renderer, plan, group)
    }
  } else {
    ensure_scene_resources(renderer, width, height)
    let msaa = renderer.msaa_framebuffer
    if !js_is_null(msaa) {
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
      for index in 0..<opaque_count {
        draw_color_group(renderer, plan, groups[index])
      }
      resolve_color(renderer, width, height)
      if has_transmission || has_ao {
        resolve_depth(renderer, width, height)
        if has_ao {
          run_ssao(renderer, plan)
          gl_viewport(gl, 0, 0, width, height)
        }
      }
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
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
        draw_color_group(renderer, plan, groups[index])
      }
      resolve_color(renderer, width, height)
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
      if has_bloom {
        run_bloom(renderer, plan)
      }
      gl_viewport(gl, 0, 0, width, height)
      gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
      gl_use_program(gl, renderer.present_program)
      gl_bind_vao(gl, to_js(renderer.present_vao))
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.scene_texture is Some(texture) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      }
      gl_uniform1i(
        gl,
        js_get(to_js(renderer.present_uniforms), "uSceneColor"),
        0,
      )
      gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
      if has_ao {
        if renderer.ao_blur_texture is Some(texture) {
          gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
        }
      } else {
        gl_bind_texture(
          gl,
          gl_const(gl, "TEXTURE_2D"),
          to_js(renderer.white_texture),
        )
      }
      gl_uniform1i(
        gl,
        js_get(to_js(renderer.present_uniforms), "uAoTexture"),
        1,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uAoStrength"),
        if has_ao {
          ao_strength
        } else {
          0.0F
        },
      )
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
      gl_uniform1i(
        gl,
        js_get(to_js(renderer.present_uniforms), "uBloomTexture"),
        2,
      )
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
      gl_uniform1i(
        gl,
        js_get(to_js(renderer.present_uniforms), "uBloomTexture1"),
        3,
      )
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
      gl_uniform1i(
        gl,
        js_get(to_js(renderer.present_uniforms), "uBloomTexture2"),
        4,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uBloomStrength"),
        if has_bloom {
          bloom_strength
        } else {
          0.0F
        },
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uGradeSaturation"),
        grade_saturation,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uGradeContrast"),
        grade_contrast,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uGradeVignette"),
        grade_vignette,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uGradeLift"),
        grade_lift,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uGradeGamma"),
        grade_gamma,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uGradeGain"),
        grade_gain,
      )
      gl_uniform1f(
        gl,
        js_get(to_js(renderer.present_uniforms), "uGradeTone"),
        grade_tone,
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
      gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
      gl_use_program(gl, renderer.program)
    }
  }
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_depth_mask(gl, true)
  gl_bind_vao(gl, js_null())
}

///|
fn render_webgl2_plan(
  renderer : GlRenderer,
  plan : JsValue,
  graph : JsObject,
) -> Unit raise {
  let light_vp = light_view_projection(plan)
  let passes = js_get(to_js(graph), "passes")
  for index in 0..<js_array_length(passes) {
    let pass = js_array_get(passes, index)
    if js_string(pass, "kind") == "shadow" {
      render_shadow(renderer, plan, light_vp)
    } else {
      render_color(renderer, plan, light_vp)
    }
  }
}

///|
#export_name("create_webgl2_renderer")
pub fn create_webgl2_renderer(canvas : JsValue) -> JsValue {
  js_result(Ok(create_renderer(canvas)) catch { error => Err(error) })
}
