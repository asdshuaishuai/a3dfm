// Analytic readings of the engine's shading math, in double precision and without the engine
// or a GPU: the formulas as the shaders write them (packages/runtime/renderer/webgl2_shaders.mbt),
// integrated or tabulated. They are the evidence behind §20.1 of docs/design/engine-design.md and the
// references its oracles are written against. Nothing here reads the shaders: when a formula
// changes, change its copy here in the same commit.
//
//   node scripts/check/math/shading-math.mjs
// Three more readings of the engine's shading math, in double precision.
const PI = Math.PI;
const D = (nh, r) => { const a = r * r, a2 = a * a, d = nh * nh * (a2 - 1) + 1; return a2 / (PI * d * d); };
const lambda = (c, a) => { const s = Math.sqrt(1 + a * a * (1 - c * c) / (c * c)); return (s - 1) / 2; };
const G_h = (nv, nl, r) => 1 / (1 + lambda(nv, r) + lambda(nl, r));
const F = (c, f0) => f0 + (1 - f0) * Math.pow(1 - c, 5);
const radical = (i) => { let t = i, v = 0, f = 0.5; while (t > 0) { v += f * (t & 1); t >>= 1; f *= 0.5; } return v; };

// 1. a white dielectric (F0 = 0.04, albedo 1): what a closed surface sends back in all, with the
//    engine's kd = 1 - F(h.v) against two references, the height-correlated G in all three
function total(thetaDeg, r, kdOf, n = 1 << 21) {
  const t = thetaDeg * PI / 180; const vx = Math.sin(t), vz = Math.cos(t);
  let spec = 0, diff = 0;
  for (let i = 0; i < n; i += 1) {
    const u1 = radical(i + 1), u2 = (i + 0.5) / n, a = r * r;
    const ct = Math.sqrt((1 - u2) / (u2 * (a * a - 1) + 1)), st = Math.sqrt(Math.max(0, 1 - ct * ct)), p = 2 * PI * u1;
    const hx = st * Math.cos(p), hy = Math.sin(p) * st, hz = ct;
    const hv = hx * vx + hz * vz, lx = 2 * hv * hx - vx, lz = 2 * hv * hz - vz;
    if (lz <= 0 || hv <= 0) continue;
    const f = F(hv, 0.04);
    // f_r cos/l / pdf_l = G2 (h.v) F / (cos v cos h);  diffuse: kd / PI cos l with pdf_l = D(h) cos h / (4 h.v)
    spec += G_h(vz, lz, r) * hv * f / (vz * ct);
    diff += kdOf(hv, vz, lz) * lz / PI * 4 * hv / (D(ct, r) * ct);
  }
  return { spec: spec / n, diff: diff / n };
}
console.log("1. a white dielectric: specular + diffuse reflectance (must stay under 1.000)");
console.log("roughness | view  | engine's kd = 1 - F(h.v)      | kd = 1 - F(n.v)            | kd = (1 - F(n.v))(1 - F(n.l))");
for (const r of [0.25, 0.5, 1.0]) for (const theta of [0, 60, 80]) {
  const line = (kd) => { const { spec, diff } = total(theta, r, kd); return `${spec.toFixed(3)} + ${diff.toFixed(3)} = ${(spec + diff).toFixed(3)}`; };
  console.log(`${r.toFixed(2).padStart(9)} | ${String(theta).padStart(3)}°  | ${line((hv) => 1 - F(hv, 0.04)).padEnd(28)} | ${line((_hv, nv) => 1 - F(nv, 0.04)).padEnd(26)} | ${line((_hv, nv, nl) => (1 - F(nv, 0.04)) * (1 - F(nl, 0.04)))}`);
}

// 2. the engine decodes a texture with pow(x, 2.2); the sRGB transfer function is piecewise
console.log("\n2. decoding a colour map: pow(x, 2.2) against the sRGB transfer function");
let worst = { rel: 0 }, sum = 0, count = 0;
for (let v = 1; v <= 255; v += 1) {
  const c = v / 255, srgb = c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4, gamma = c ** 2.2;
  const rel = Math.abs(gamma - srgb) / srgb; sum += rel; count += 1;
  if (rel > worst.rel) worst = { rel, v, srgb, gamma };
}
console.log(`  the mean relative error over the 255 levels is ${(100 * sum / count).toFixed(1)}%; the worst is level ${worst.v}: ${worst.srgb.toFixed(5)} decoded as ${worst.gamma.toFixed(5)} (${(100 * worst.rel).toFixed(0)}% too dark)`);
for (const v of [8, 16, 32, 64, 128]) { const c = v / 255; console.log(`  level ${String(v).padStart(3)}: srgb ${(c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4).toFixed(4)}, the engine ${(c ** 2.2).toFixed(4)}`); }

// 3. the shadow filters turn their kernel by fract(sin(dot(p, (12.9898, 78.233))) * 43758.5453),
//    in single precision on a pixel grid: how far from uniform, and how alike neighbours are
const hash = (x, y) => { const s = Math.fround(Math.fround(x * Math.fround(12.9898)) + Math.fround(y * Math.fround(78.233))); return Math.fround(Math.fround(Math.fround(Math.sin(s)) * Math.fround(43758.5453)) % 1); };
const f32 = (value) => Math.fround(value);
const hashF = (x, y) => { const s = f32(f32(x * f32(12.9898)) + f32(y * f32(78.233))); const big = f32(f32(Math.sin(s)) * f32(43758.5453)); return big - Math.floor(big); };
let mean = 0, mean2 = 0, same = 0, n = 0, pairs = 0;
const grid = [];
for (let y = 0; y < 480; y += 1) { grid.push([]); for (let x = 0; x < 768; x += 1) { const h = hashF(x, y); grid[y].push(h); mean += h; mean2 += h * h; n += 1; } }
for (let y = 0; y < 480; y += 1) for (let x = 0; x < 767; x += 1) { pairs += 1; if (grid[y][x] === grid[y][x + 1]) same += 1; }
const variance = mean2 / n - (mean / n) ** 2;
console.log("\n3. the shadow rotation hash on the 768 x 480 frame, single precision");
console.log(`  mean ${(mean / n).toFixed(3)} (uniform: 0.500), variance ${variance.toFixed(4)} (uniform: 0.0833)`);
console.log(`  horizontally neighbouring pixels with the same rotation: ${(100 * same / pairs).toFixed(1)}%`);
const bins = new Array(10).fill(0); for (const row of grid) for (const h of row) bins[Math.min(9, Math.floor(h * 10))] += 1;
console.log(`  a tenth of the range each: ${bins.map((b) => (100 * b / n).toFixed(1)).join(" ")}`);
