// Analytic readings of the engine's shading math, in double precision and without the engine
// or a GPU: the formulas as the shaders write them (packages/runtime/renderer/webgl2_shaders.mbt),
// integrated or tabulated. They are the evidence behind docs/graphics-math-research.md and the
// references its oracles are written against. Nothing here reads the shaders: when a formula
// changes, change its copy here in the same commit.
//
//   node scripts/check/math/bsdf-energy.mjs
// The engine's specular BRDF as its shader writes it (webgl2_shaders.mbt, FRAGMENT_SOURCE),
// integrated over the hemisphere in double precision: the share of the light a white surface
// sends back, single scattering. Three geometry terms: the shader's (a separated Schlick-GGX
// with the analytic light's k), the same with the IBL k, and the height-correlated Smith GGX.
// Integration is by GGX importance sampling of the half vector on a Hammersley sequence.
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
