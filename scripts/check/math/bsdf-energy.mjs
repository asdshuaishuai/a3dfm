// Analytic readings of the engine's shading math, in double precision and without the engine
// or a GPU: the formulas as the shaders write them (packages/runtime/renderer/webgl2_shaders.mbt),
// integrated or tabulated. They are the evidence behind §20.1 of docs/design/engine-design.md and the
// references its oracles are written against. Nothing here reads the shaders: when a formula
// changes, change its copy here in the same commit.
//
//   node scripts/check/math/bsdf-energy.mjs
// The engine's specular BRDF as its shader writes it (webgl2_shaders.mbt, FRAGMENT_SOURCE),
// integrated over the hemisphere in double precision: the share of the light a white surface
// sends back, single scattering. Three geometry terms: the shader's (a separated Schlick-GGX
// with the analytic light's k), the same with the IBL k, and the height-correlated Smith GGX.
// Integration is by GGX importance sampling of the half vector on a Hammersley sequence.
import { readFileSync } from "node:fs";

const PI = Math.PI;
const D = (nh, r) => { const a = r * r, a2 = a * a, d = nh * nh * (a2 - 1) + 1; return a2 / (PI * d * d); };
const gSchlick = (c, k) => c / (c * (1 - k) + k);
const G_shader = (nv, nl, r) => { const k = (r + 1) * (r + 1) / 8; return gSchlick(nv, k) * gSchlick(nl, k); };
const G_ibl = (nv, nl, r) => { const k = r * r / 2; return gSchlick(nv, k) * gSchlick(nl, k); };
const lambda = (c, a) => { const s = Math.sqrt(1 + a * a * (1 - c * c) / (c * c)); return (s - 1) / 2; };
const G_height = (nv, nl, r) => 1 / (1 + lambda(nv, r) + lambda(nl, r));
const radical = (i) => { let t = i, v = 0, f = 0.5; while (t > 0) { v += f * (t & 1); t >>= 1; f *= 0.5; } return v; };
// the light direction for a half vector sampled from GGX(h | n), seen from v
function sample(i, n, r, vx, vy, vz) {
  const u1 = radical(i + 1), u2 = (i + 0.5) / n;
  const a = r * r;
  const ct = Math.sqrt((1 - u2) / (u2 * (a * a - 1) + 1)), st = Math.sqrt(Math.max(0, 1 - ct * ct)), p = 2 * PI * u1;
  const hx = st * Math.cos(p), hy = st * Math.sin(p), hz = ct;   // n = (0,0,1)
  const hv = hx * vx + hy * vy + hz * vz;
  const lx = 2 * hv * hx - vx, ly = 2 * hv * hy - vy, lz = 2 * hv * hz - vz;   // l = reflect(-v, h)
  return { hv, nl: lz, ct };
}
function albedo(thetaDeg, r, G, n = 1 << 21) {
  const t = thetaDeg * PI / 180; const vx = Math.sin(t), vy = 0, vz = Math.cos(t);
  let sum = 0;
  for (let i = 0; i < n; i += 1) {
    const { hv, nl, ct } = sample(i, n, r, vx, vy, vz);
    if (nl <= 0 || hv <= 0) continue;
    // weight: f_r cos/l / pdf_l = G2 * (h.v) / (cos v * cos h)   with F = 1
    sum += G(vz, nl, r) * hv / (vz * ct);
  }
  return sum / n;
}
const pct = (value) => (100 * value).toFixed(1).padStart(5) + "%";
console.log("specular directional albedo of a white surface, single scattering (1.000 is a closed white surface)");
console.log("roughness | view  | the shader's G | separated, k = a/2 | height-correlated | what the shader loses against height-correlated");
for (const r of [0.25, 0.5, 0.75, 1.0]) {
  for (const theta of [0, 30, 60, 80]) {
    const a = albedo(theta, r, G_shader), b = albedo(theta, r, G_ibl), c = albedo(theta, r, G_height);
    console.log(`${r.toFixed(2).padStart(9)} | ${String(theta).padStart(3)}°  | ${pct(a)} | ${pct(b)} | ${pct(c)} | ${pct(c - a)}`);
  }
}

// ---- the energy-conserving model (environment({ brdfModel: "energy" })), read off the frozen
// split-sum table (packages/core/assets/brdf_table.mbt, written by bsdf-table.mjs): the
// references the furnace, energyDirect and coatSplit oracles are held to
const frozen = /let table : Array\[Int32\] = \[([\s\S]*?)\n\]/.exec(readFileSync(new URL("../../../packages/core/assets/brdf_table.mbt", import.meta.url), "utf8"))[1].split(",").map((text) => text.trim()).filter((text) => text.length > 0).map(Number);
const node = (row, column) => { const at = (row * 32 + column) * 4; return { A: ((frozen[at] << 8) | frozen[at + 1]) / 65535, B: ((frozen[at + 2] << 8) | frozen[at + 3]) / 65535 }; };
const compensate = (E, f0) => 1 + f0 * (1 - E) / E;
const unit = (v) => { const length = Math.hypot(...v); return v.map((value) => value / length); };
const dot3 = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
console.log("\nthe energy-conserving model, from the frozen table: the furnace and the direct answer the oracles read");
console.log("roughness | view  | white metal in the furnace | a metal of F0 = 0.5 | a white dielectric | the legacy: white metal | white dielectric");
for (const r of [8 / 31, 16 / 31, 24 / 31, 1]) {
  for (const theta of [0, 45, 75]) {
    const row = Math.round(Math.cos(theta * Math.PI / 180) * 31), column = Math.round(r * 31);
    const { A, B } = node(row, column); const E = A + B;
    const white = E * compensate(E, 1);
    const grey = (0.5 * A + B) * compensate(E, 0.5);
    const dielectric = 1;
    // the legacy model under a constant ambient light: Karis's approximation for the environment, and 0.65 of the diffuse
    const c0 = [-1.0, -0.0275, -0.572, 0.022], c1 = [1.0, 0.0425, 1.04, -0.04];
    const q = c0.map((value, index) => r * value + c1[index]);
    const nv = row / 31;
    const a004 = Math.min(q[0] * q[0], Math.pow(2, -9.28 * nv)) * q[0] + q[1];
    const karisA = -1.04 * a004 + q[2], karisB = 1.04 * a004 + q[3];
    const legacyWhite = Math.min(Math.max(karisA + karisB, 0), 1);
    const legacyDielectric = 0.65 * (1 - Math.min(Math.max(0.04 * karisA + karisB, 0), 1)) + Math.min(Math.max(0.04 * karisA + karisB, 0), 1);
    console.log(`${r.toFixed(3).padStart(9)} | ${String(theta).padStart(3)}°  | ${white.toFixed(4)} | ${grey.toFixed(4)} | ${dielectric.toFixed(4)} | ${legacyWhite.toFixed(4)} | ${legacyDielectric.toFixed(4)}`);
  }
}
console.log("a white dielectric under the key light against the same surface with no specular: kd + π·D·V·F·(1 + 0.04(1 − E)/E), the light where the oracles put it");
const heightV = (nv, nl, a) => 0.5 / (nl * Math.sqrt(nv * nv * (1 - a * a) + a * a) + nv * Math.sqrt(nl * nl * (1 - a * a) + a * a));
for (const [row, column, light] of [[8, 31, [-0.259, 0, 0.966]], [8, 31, [-0.707, 0, 0.707]], [31, 31, [-0.707, 0, 0.707]], [8, 8, [-0.259, 0, 0.966]], [22, 16, [-0.707, 0, 0.707]]]) {
  const theta = Math.acos(row / 31);
  const v = [Math.sin(theta), 0, Math.cos(theta)], l = unit(light);
  const h = unit([v[0] + l[0], v[1] + l[1], v[2] + l[2]]);
  const { A, B } = node(row, column); const E = A + B;
  const r = column / 31, a = r * r;
  const fresnel = 0.04 + 0.96 * Math.pow(1 - dot3(h, v), 5);
  const energy = 1 - (0.04 * A + B) * compensate(E, 0.04) + PI * D(dot3([0, 0, 1], h), r) * heightV(v[2], l[2], a) * fresnel * compensate(E, 0.04);
  const k = (r + 1) * (r + 1) / 8;
  const legacy = (1 - fresnel) + PI * D(dot3([0, 0, 1], h), r) * gSchlick(v[2], k) * gSchlick(l[2], k) * fresnel / (4 * v[2] * l[2]);
  console.log(`  row ${String(row).padStart(2)} column ${String(column).padStart(2)} light (${light.join(", ")}): the model ${energy.toFixed(4)}, the legacy ${legacy.toFixed(4)}`);
}
console.log("a clearcoat over a white Lambertian, the key light on the view axis: (1 − Fc) + π·Dc·Fc/4 with Fc = 0.04 and the coat's roughness 0.39");
for (const row of [31, 22, 8]) {
  const mu = row / 31, a = 0.39 * 0.39;
  const k = (0.39 + 1) * (0.39 + 1) / 8;
  console.log(`  view cosine ${mu.toFixed(3)}: the model ${((1 - 0.04) + PI * D(mu, 0.39) * 0.04 / 4).toFixed(4)}, the legacy, which adds the coat and takes nothing: ${(1 + PI * D(mu, 0.39) * gSchlick(mu, k) * gSchlick(mu, k) * 0.04 / (4 * mu * mu)).toFixed(4)}`);
}
