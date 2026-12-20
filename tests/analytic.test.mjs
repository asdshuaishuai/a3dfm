import test from "node:test";
import assert from "node:assert/strict";
import { analytic_radiance } from "../_build/js/release/build/packages/runtime/runtime.js";

// The default path of the main shaders by hand, in double precision, as the GLSL reads
// (packages/runtime/renderer/webgl2_shaders.mbt: the statements of main with none of the
// effects on, and the functions of the lighting core). Nothing here reads the engine: when
// a statement changes, change its copy here in the same commit.
//
// The engine evaluates its own tree of that path in double precision, without a frame
// (packages/runtime/renderer/shader_analytic.mbt and shader_eval.mbt), and the radiance
// metric of rsi reads a surface by it. tests/shader-twins.test.mjs holds the tree's
// statements to the shaders' text; this file holds the evaluation to the formulas written a
// second time here, and both to closed forms, so that a reading is not right merely because
// two copies of one mistake agree.

const PI = 3.14159265359;
const WHITE = [1, 1, 1];
// an operation on two vectors, a vector and a scalar, or two scalars
const lift = (a, b, op) => (typeof a === "number" ? (typeof b === "number" ? op(a, b) : b.map((x) => op(a, x))) : typeof b === "number" ? a.map((x) => op(x, b)) : a.map((x, lane) => op(x, b[lane])));
const add = (a, b) => lift(a, b, (x, y) => x + y);
const sub = (a, b) => lift(a, b, (x, y) => x - y);
const mul = (a, b) => lift(a, b, (x, y) => x * y);
const div = (a, b) => lift(a, b, (x, y) => x / y);
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const length = (a) => Math.sqrt(dot(a, a));
const normalize = (a) => mul(a, 1 / length(a));
const reflect = (incident, normal) => sub(incident, mul(normal, 2 * dot(normal, incident)));
const clamp = (x, low, high) => (typeof x === "number" ? Math.min(Math.max(x, low), high) : x.map((value) => Math.min(Math.max(value, low), high)));
const most = (a, b) => (typeof a === "number" ? Math.max(a, b) : a.map((x, lane) => Math.max(x, b[lane])));
const least = (a, b) => (typeof a === "number" ? Math.min(a, b) : a.map((x, lane) => Math.min(x, b[lane])));
const mix = (a, b, share) => a.map((x, lane) => x * (1 - share) + b[lane] * share);
const smoothstep = (low, high, x) => {
  const t = clamp((x - low) / (high - low), 0, 1);
  return t * t * (3 - 2 * t);
};

// the lighting core
const fresnelSchlick = (cosTheta, f0) => add(f0, mul(sub(WHITE, f0), Math.pow(clamp(1 - cosTheta, 0, 1), 5)));
const distributionGGX = (n, h, roughness) => {
  const a = roughness * roughness;
  const a2 = a * a;
  const nDotH = Math.max(dot(n, h), 0);
  const denom = nDotH * nDotH * (a2 - 1) + 1;
  return a2 / Math.max(PI * denom * denom, 1e-12);
};
const geometrySchlickGGX = (nDotV, roughness) => {
  const r = roughness + 1;
  const k = (r * r) / 8;
  return nDotV / Math.max(nDotV * (1 - k) + k, 0.0001);
};
const geometrySmith = (n, v, l, roughness) => geometrySchlickGGX(Math.max(dot(n, v), 0), roughness) * geometrySchlickGGX(Math.max(dot(n, l), 0), roughness);
const boundedHighlight = (specular, share, f) => {
  const limit = mul(f, 104);
  // over the bound on any lane, the highlight is the bound on every lane
  return specular.some((value, lane) => value * share > limit[lane]) ? div(limit, Math.max(share, 0.001)) : specular;
};
const envBRDFApprox = (roughness, nDotV) => {
  const r = [roughness * -1 + 1, roughness * -0.0275 + 0.0425, roughness * -0.572 + 1.04, roughness * 0.022 - 0.04];
  const a004 = Math.min(r[0] * r[0], 2 ** (-9.28 * nDotV)) * r[0] + r[1];
  return [-1.04 * a004 + r[2], 1.04 * a004 + r[3]];
};
const acesFilm = (x) => {
  const lobe = mul(x, add(mul(x, 2.51), [0.03, 0.03, 0.03]));
  const rest = x.map((value) => 2.43 * (0.14 * value + 0.59) + 0.0001);
  return clamp(div(lobe, add(lobe, rest)), 0, 1);
};
const toSrgb = (value) => value.map((x) => (x <= 0.0031308 ? 12.92 * x : 1.055 * Math.pow(Math.max(x, 0), 1 / 2.4) - 0.055));

// one light's direct light, as the loop of the main shaders adds it for a lamp; the key
// light is the same with its own strength and its shadow afterwards
function lit(surface, at, colour, strength) {
  const { n, v, base, metallic, roughness, clearcoat, specular: level, position } = surface;
  const f0 = mix(mul([0.04, 0.04, 0.04], level), base, metallic);
  const nDotV = Math.max(dot(n, v), 0);
  const clearcoatRoughness = clamp(roughness * 0.35 + 0.04, 0.04, 1);
  const l = normalize(sub(at, position));
  const hv = add(v, l);
  const h = dot(hv, hv) < 1e-8 ? n : normalize(hv);
  const nDotL = Math.max(dot(n, l), 0);
  const shadeSpecular = nDotL;
  const distanceToLight = length(sub(at, position));
  const attenuation = 1 / Math.max(1 + 0.12 * distanceToLight * distanceToLight, 0.001);
  const radiance = mul(colour, strength * attenuation);
  const d = distributionGGX(n, h, roughness);
  const g = geometrySmith(n, v, l, roughness);
  const f = fresnelSchlick(Math.max(dot(h, v), 0), f0);
  const specular = div(mul(mul(d, g), f), Math.max(4 * nDotV * nDotL, 0.001));
  const kd = mul(sub(WHITE, f), 1 - metallic);
  let direct = mul(mul(add(div(mul(kd, base), PI), boundedHighlight(specular, nDotL, f)), radiance), nDotL);
  const clearcoatD = distributionGGX(n, h, clearcoatRoughness);
  const clearcoatG = geometrySmith(n, v, l, clearcoatRoughness);
  const clearcoatF = fresnelSchlick(Math.max(dot(h, v), 0), [0.04, 0.04, 0.04]);
  const clearcoatSpecular = div(mul(mul(clearcoatD, clearcoatG), clearcoatF), Math.max(4 * nDotV * nDotL, 0.001));
  return add(direct, mul(mul(boundedHighlight(clearcoatSpecular, shadeSpecular * clearcoat, clearcoatF), radiance), shadeSpecular * clearcoat));
}

// what a frame shows of the surface: the same object the engine's analytic_radiance reads
function reference(surface) {
  const { n, v, base, metallic, roughness, clearcoat, specular: level, occlusion, emissive, position, camera, ambientColor, ambientIntensity, exposure, linear } = surface;
  const f0 = mix(mul([0.04, 0.04, 0.04], level), base, metallic);
  const nDotV = Math.max(dot(n, v), 0);
  const clearcoatRoughness = clamp(roughness * 0.35 + 0.04, 0.04, 1);
  // the key light, under its shadow: `shadow` is what the shadow map holds, 1 in the light
  let direct = lit(surface, surface.light, surface.lightColor, 180);
  direct = mul(direct, 0.25 + 0.75 * surface.shadow);
  for (const lamp of surface.lamps ?? []) direct = add(direct, lit(surface, lamp.position, lamp.color, 30 * lamp.intensity));
  const r = reflect(mul(v, -1), n);
  const sky = mix(mul(ambientColor, 0.6), mul(ambientColor, 1.4), smoothstep(-0.15, 0.65, r[1]));
  const ground = mul(ambientColor, 0.32);
  const environment = mul(mix(ground, sky, smoothstep(-0.35, 0.05, r[1])), ambientIntensity);
  const envAB = envBRDFApprox(roughness, nDotV);
  const fenv = clamp(add(mul(f0, envAB[0]), [envAB[1], envAB[1], envAB[1]]), 0, 1);
  const diffuseAlbedo = mul(mul(mul(mul(base, 1 - metallic), 0.65), sub(WHITE, fenv)), occlusion);
  let ambient = mul(environment, add(diffuseAlbedo, fenv));
  const clearcoatAB = envBRDFApprox(clearcoatRoughness, nDotV);
  ambient = add(ambient, mul(environment, mul(clamp(add(mul([0.04, 0.04, 0.04], clearcoatAB[0]), [clearcoatAB[1], clearcoatAB[1], clearcoatAB[1]]), 0, 1), clearcoat)));
  // the colour that emits is the base colour, without an emissive texture
  let color = add(add(direct, ambient), mul(mul(base, emissive), 2));
  const fog = smoothstep(24, 90, length(sub(camera, position)));
  color = mix(color, mul(ambientColor, 0.06), fog);
  const exposed = least(mul(color, exposure), [60000, 60000, 60000]);
  return linear > 0.5 ? exposed : toSrgb(acesFilm(exposed));
}

// the object the engine's export and this reference both read
function surface(overrides = {}) {
  return {
    position: [0.25, -0.5, 1],
    normal: [0, 0, 1],
    camera: [0.5, 0.25, 6],
    base: [0.5, 0.3, 0.2],
    metallic: 0,
    roughness: 0.6,
    emissive: 0,
    clearcoat: 0,
    specular: 1,
    occlusion: 1,
    shadow: 1,
    light: [-3, 6, 4],
    lightColor: [1, 0.95, 0.85],
    ambientColor: [0.8, 0.85, 1],
    ambientIntensity: 0.6,
    exposure: 1,
    linear: 0,
    lamps: [],
    ...overrides,
  };
}

// the surface as the reference spells it: the facing and the view, made once
const forReference = (fields) => {
  const normal = normalize(fields.normal);
  const view = normalize(sub(fields.camera, fields.position));
  return { ...fields, n: normal, v: view };
};

function reading(fields, overrides = {}) {
  return analytic_radiance({ ...fields, ...overrides });
}

const relative = (measured, expected) => Math.abs(measured - expected) / Math.max(Math.abs(expected), 1e-9);

// a deterministic run of numbers in [0, 1)
function source(seed) {
  let state = seed >>> 0;
  return () => {
    state = (Math.imul(state, 0x41c64e6d) + 0x3039) >>> 0;
    return state / 4294967296;
  };
}

test("the analytic reading is the default path of the main shaders, as a second copy of its formulas states it", () => {
  const next = source(0x5eed);
  const between = (low, high) => low + (high - low) * next();
  const vector = (scale) => [0, 0, 0].map(() => between(-scale, scale));
  for (let round = 0; round < 400; round += 1) {
    const facing = vector(1);
    const fields = {
      position: vector(4),
      normal: length(facing) > 0.1 ? facing : [0, 0, 1],
      camera: add(vector(4), [0, 0, 8]),
      base: [0, 0, 0].map(() => between(0, 1)),
      metallic: between(0, 1),
      roughness: between(0.04, 1),
      emissive: between(0, 4),
      clearcoat: between(0, 1),
      specular: between(0, 1),
      occlusion: between(0.3, 1),
      shadow: [0, 0.3, 1][round % 3],
      light: vector(12),
      lightColor: [0, 0, 0].map(() => between(0, 2)),
      ambientColor: [0, 0, 0].map(() => between(0, 1.5)),
      ambientIntensity: between(0, 3),
      exposure: between(0.05, 4),
      linear: round % 2,
      lamps: Array.from({ length: round % 4 }, () => ({ position: vector(6), color: [0, 0, 0].map(() => between(0, 1)), intensity: between(0, 8) })),
    };
    const measured = reading(fields);
    const expected = reference(forReference(fields));
    assert.equal(measured.length, 3, `round ${round}: three lanes`);
    measured.forEach((lane, index) => {
      const error = relative(lane, expected[index]);
      assert.ok(error < 2e-9, `round ${round}, lane ${index}: the engine reads ${lane}, the second copy ${expected[index]} (relative error ${error})`);
    });
  }
});

test("a dielectric without a specular term is Lambert's law with the light's falloff, the shadow's quarter and the tone curve, by closed form", () => {
  const base = [0.5, 0.25, 0.125];
  const light = [0, 0, 4];
  const exposure = 0.75;
  // F0 is zero, so nothing specular and no energy kept from the diffuse; the ambient is off
  const fields = surface({ position: [0, 0, 0], normal: [0, 0, 1], camera: [0, 0, 6], base, specular: 0, roughness: 1, light, lightColor: WHITE, ambientIntensity: 0, exposure, linear: 1 });
  const attenuation = 1 / (1 + 0.12 * 16);
  const lambert = mul(base, (180 * attenuation * exposure) / PI);
  assert.deepEqual(reading(fields).map((x) => Number(x.toPrecision(12))), lambert.map((x) => Number(x.toPrecision(12))));
  // under a caster: a quarter of the direct light and nothing else
  assert.deepEqual(reading(fields, { shadow: 0 }).map((x) => Number(x.toPrecision(12))), mul(lambert, 0.25).map((x) => Number(x.toPrecision(12))));
  // the light 60 degrees off the normal, at the same distance: the cosine. Schlick's curve is
  // white at grazing whatever F0 is, so a share f = (1 - cos 30°)^5 of the light goes to the
  // specular: the diffuse loses it, and the highlight (D = 1 / pi at roughness 1, Smith's
  // 2/3) gives f / (3 pi) back, times the cosine
  const share = (1 - Math.cos(Math.PI / 6)) ** 5;
  const tilted = reading(fields, { light: [4 * Math.sin(Math.PI / 3), 0, 4 * Math.cos(Math.PI / 3)] });
  const expected = add(mul(lambert, 0.5 * (1 - share)), mul(WHITE, (share / (3 * PI)) * 180 * attenuation * 0.5 * exposure));
  assert.deepEqual(tilted.map((x) => Number(x.toPrecision(10))), expected.map((x) => Number(x.toPrecision(10))));
  assert.ok(relative(tilted[0], lambert[0] * 0.5) < 5e-5, `the cosine law to within Schlick's residual: ${tilted[0]} against ${lambert[0] * 0.5}`);
  // what the frame shows: the tone curve of the exposed colour
  assert.deepEqual(reading(fields, { linear: 0 }).map((x) => Number(x.toPrecision(12))), toSrgb(acesFilm(lambert)).map((x) => Number(x.toPrecision(12))));
});

test("a lamp, the emission and the fog each add their own closed form to the linear reading", () => {
  const base = [0.4, 0.5, 0.6];
  const exposure = 1.25;
  // no key light, no ambient and no specular: only what the case adds
  const fields = surface({ position: [0, 0, 0], normal: [0, 0, 1], camera: [0, 0, 6], base, specular: 0, roughness: 1, lightColor: [0, 0, 0], ambientIntensity: 0, exposure, linear: 1, emissive: 0 });
  assert.deepEqual(reading(fields).map((x) => Number(x.toPrecision(12))), [0, 0, 0]);
  // a lamp on the view axis, four units out: its radiance is 30 over its falloff, times the
  // cosine and the intensity, and nothing of it goes to the specular head-on
  const lamp = { position: [0, 0, 4], color: [1, 0.5, 0.25], intensity: 2 };
  const expected = mul(mul(base, lamp.color), (30 * 2 * (1 / (1 + 0.12 * 16)) * exposure) / PI);
  assert.deepEqual(reading(fields, { lamps: [lamp] }).map((x) => Number(x.toPrecision(12))), expected.map((x) => Number(x.toPrecision(12))));
  // two lamps add, and neither is under the key light's shadow
  const both = reading(fields, { lamps: [lamp, lamp], shadow: 0 });
  assert.ok(both.every((x, lane) => relative(x, 2 * expected[lane]) < 1e-12));
  // emission: the base colour times the emissive level, twice, scaled by the exposure
  assert.deepEqual(reading(fields, { emissive: 1.5 }).map((x) => Number(x.toPrecision(12))), mul(base, 3 * exposure).map((x) => Number(x.toPrecision(12))));
  // far away: the default path's fog takes the whole colour to a twentieth of the ambient
  const far = reading(fields, { camera: [0, 0, 120], ambientColor: [0.8, 0.9, 1], ambientIntensity: 0, emissive: 2 });
  assert.deepEqual(far.map((x) => Number(x.toPrecision(12))), mul([0.8, 0.9, 1], 0.06 * exposure).map((x) => Number(x.toPrecision(12))));
});

test("the ambient is the hemisphere round the reflected view, by its own closed form", () => {
  const fields = surface({ lightColor: [0, 0, 0], linear: 1, exposure: 1, clearcoat: 0, roughness: 0.5, ambientColor: WHITE, ambientIntensity: 1 });
  const facing = reading(fields);
  // facing the camera straight on, the reflected view is the normal: r.y = 0, and the
  // environment is the hemisphere at that height
  const straight = surface({ position: [0, 0, 0], normal: [0, 0, 1], camera: [0, 0, 6], light: [0, 0, 6], lightColor: [0, 0, 0], linear: 1, exposure: 1, clearcoat: 0, roughness: 0.5, ambientColor: WHITE, ambientIntensity: 1 });
  const height = smoothstep(-0.35, 0.05, 0);
  const sky = 0.6 + (1.4 - 0.6) * smoothstep(-0.15, 0.65, 0);
  const environment = 0.32 + (sky - 0.32) * height;
  const f0 = [0.04, 0.04, 0.04];
  const [a, b] = envBRDFApprox(0.5, 1);
  const fenv = clamp(add(mul(f0, a), [b, b, b]), 0, 1);
  const albedo = mul(mul(straight.base, 0.65), sub(WHITE, fenv));
  const expected = mul(environment, add(albedo, fenv));
  assert.deepEqual(reading(straight).map((x) => Number(x.toPrecision(12))), expected.map((x) => Number(x.toPrecision(12))));
  // with no key light there is nothing to shadow: the reading is the ambient's
  assert.ok(reading(surface({ ...fields, shadow: 0 })).every((x, lane) => relative(x, facing[lane]) < 1e-12));
});
