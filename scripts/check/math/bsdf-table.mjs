// The split-sum table the energy-conserving BRDF reads (environment({ brdfModel: "energy" })),
// integrated in double precision and frozen into a MoonBit source. For a GGX microsurface
// under the height-correlated Smith visibility, with Schlick's Fresnel split into its two
// halves, A is the share that scales F0 and B the one that scales F90: the specular answer to
// an environment is F0 * A + B, and A + B is the directional albedo of a white surface, the
// number the multiple-scattering compensation divides by.
//
// 32 by 32 nodes: a row per view cosine from 0 to 1, a column per sqrt(alpha) from 0 to 1, so
// that both ends are nodes and the mirror end, where the table rises steeply, is dense. The
// view at the horizon (row 0) is the limit, everything reflected; the perfect mirror (column 0)
// is Schlick's Fresnel at the macro normal. Every other node is 2^19 samples of GGX
// importance sampling on a Hammersley sequence.
//
// Nothing here reads a shader. The test that holds the frozen file to this integration runs
// this file in its probe mode.
//
//   node scripts/check/math/bsdf-table.mjs             the readings, and whether the frozen file is this table
//   node scripts/check/math/bsdf-table.mjs --write     write packages/core/assets/brdf_table.mbt
//   node scripts/check/math/bsdf-table.mjs --probe     twenty-four scattered nodes against the frozen file, at fewer samples
import { readFileSync, writeFileSync } from "node:fs";

const SIDE = 32;
const TARGET = new URL("../../../packages/core/assets/brdf_table.mbt", import.meta.url);
const PI = Math.PI;
const G2 = (nv, nl, a) => { const lambda = (c) => { const s = Math.sqrt(1 + a * a * (1 - c * c) / (c * c)); return (s - 1) / 2; }; return 1 / (1 + lambda(nv) + lambda(nl)); };
const radical = (i) => { let t = i, v = 0, f = 0.5; while (t > 0) { v += f * (t & 1); t >>= 1; f *= 0.5; } return v; };

// A and B at a view cosine and an alpha: the estimator's weight is G2 * (h.v) / (n.v * n.h), the
// BRDF times n.l over the half vector's density
function node(mu, alpha, samples) {
  if (mu <= 0) return [1, 0];
  const edge = (1 - mu) ** 5;
  if (alpha <= 0) return [1 - edge, edge];
  const vx = Math.sqrt(1 - mu * mu), vz = mu;
  let A = 0, B = 0;
  for (let i = 0; i < samples; i++) {
    const u1 = radical(i + 1), u2 = (i + 0.5) / samples;
    const ct = Math.sqrt((1 - u2) / (u2 * (alpha * alpha - 1) + 1)), st = Math.sqrt(Math.max(0, 1 - ct * ct)), p = 2 * PI * u1;
    const hx = st * Math.cos(p), hy = st * Math.sin(p), hz = ct;
    const hv = hx * vx + hz * vz;
    if (hv <= 0) continue;
    const lz = 2 * hv * hz - vz;
    if (lz <= 0) continue;
    const weight = G2(vz, lz, alpha) * hv / (vz * ct);
    const c5 = (1 - hv) ** 5;
    A += (1 - c5) * weight;
    B += c5 * weight;
  }
  return [A / samples, B / samples];
}

const muAt = (row) => row / (SIDE - 1);
const alphaAt = (column) => (column / (SIDE - 1)) ** 2;
const quantise = (value) => Math.max(0, Math.min(65535, Math.round(value * 65535)));
// the table as the texture holds it: a row per view cosine, in a node A then B, each as its high byte then its low
function tableBytes(samples) {
  const bytes = [];
  for (let row = 0; row < SIDE; row++) {
    for (let column = 0; column < SIDE; column++) {
      const [A, B] = node(muAt(row), alphaAt(column), samples);
      for (const value of [A, B]) { const q = quantise(value); bytes.push(q >> 8, q & 255); }
    }
  }
  return bytes;
}

// the frozen file's numbers
function frozenBytes() {
  const source = readFileSync(TARGET, "utf8");
  const body = /let table : Array\[Int32\] = \[([\s\S]*?)\n\]/.exec(source)?.[1];
  if (!body) return null;
  // the list ends with a comma, which is an empty text and not a number
  const numbers = body.split(",").map((text) => text.trim()).filter((text) => text.length > 0).map(Number);
  if (numbers.some((value) => !Number.isInteger(value))) return null;

  return numbers.length === SIDE * SIDE * 4 ? numbers : null;
}

const sixteen = (bytes, perLine) => {
  const lines = [];
  for (let at = 0; at < bytes.length; at += perLine) lines.push("  " + bytes.slice(at, at + perLine).join(", ") + ",");
  return lines.join("\n");
};

if (process.argv.includes("--write")) {
  const source = `///|
// The split-sum table of a GGX microsurface under Schlick's Fresnel, frozen:
// scripts/check/math/bsdf-table.mjs integrates it in double precision and writes
// this file. ${SIDE} by ${SIDE} nodes, a row per view cosine from 0 to 1 and a column per
// sqrt(alpha) from 0 to 1, so that both ends are nodes and the mirror end is dense;
// each node is A then B, the two halves of Schlick's Fresnel, each as sixteen
// bits: the high byte, then the low. It rides in the frame texture the sky's
// table does, in the columns after it
pub const BRDF_TABLE_SIDE : Int32 = ${SIDE}

///|
// the table as the texture holds it: a row per view cosine, a node's A then its B
pub fn brdf_split_table() -> FixedArray[Int] {
  FixedArray::makei(BRDF_TABLE_SIDE * BRDF_TABLE_SIDE * 4, fn(
    index : Int32,
  ) -> Int {
    table[index]
  })
}

///|
// written by scripts/check/math/bsdf-table.mjs with --write: not edited by hand
let table : Array[Int32] = [
${sixteen(tableBytes(1 << 19), 16)}
]
`;
  writeFileSync(TARGET, source);
  console.log(`wrote ${TARGET.pathname}`);
  process.exit(0);
}

const frozen = frozenBytes();
if (frozen === null) {
  console.log(`the frozen table is not readable at ${TARGET.pathname}: run with --write`);
  process.exit(frozen === null && process.argv.includes("--probe") ? 1 : 0);
}
const mode = process.argv.includes("--probe") ? "probe" : "full";
const samples = mode === "probe" ? 1 << 16 : 1 << 19;
// the probe reads scattered nodes, the mirror end and the horizon included
const probeNodes = [[0, 0], [0, 31], [31, 0], [31, 31], [1, 1], [1, 30], [30, 1], [16, 16], [8, 4], [24, 27], [3, 12], [27, 3], [12, 8], [20, 20], [5, 25], [25, 5], [10, 2], [2, 10], [29, 15], [15, 29], [7, 7], [22, 11], [11, 22], [18, 6]];
let worst = 0, worstAt = null;
const read = (row, column, half) => { const at = (row * SIDE + column) * 4 + half * 2; return ((frozen[at] << 8) | frozen[at + 1]) / 65535; };
const nodes = mode === "probe" ? probeNodes : [];
for (let row = 0; row < SIDE; row++) for (let column = 0; column < SIDE; column++) if (mode !== "probe") nodes.push([row, column]);
for (const [row, column] of nodes) {
  const [A, B] = node(muAt(row), alphaAt(column), samples);
  // the frozen table is quantised to a sixteenth bit, and the probe's integration has its own noise
  for (const [half, value] of [[0, A], [1, B]]) {
    const kept = read(row, column, half);
    const error = Math.abs(kept - value);
    const slack = mode === "probe" ? 0.012 : 1.5 / 65535;
    if (error > slack && error > worst) { worst = error; worstAt = [row, column, half === 0 ? "A" : "B", value, kept]; }
  }
}
const pct = (value) => (100 * value).toFixed(1).padStart(5) + "%";
console.log("the split-sum table of a white GGX surface, height-correlated Smith, Schlick's Fresnel split (E = A + B is the directional albedo, single scattering)");
console.log("roughness | view  |  E from the frozen table | A | B");
for (const r of [0.25, 0.5, 0.75, 1.0]) {
  for (const theta of [0, 45, 75]) {
    // the readings at a node's neighbourhood: the nearest node to each
    const row = Math.round(Math.cos(theta * PI / 180) * (SIDE - 1)), column = Math.round(r * (SIDE - 1));
    const A = read(row, column, 0), B = read(row, column, 1);
    console.log(`${r.toFixed(2).padStart(9)} | ${String(theta).padStart(3)}°  | ${pct(A + B)} (${(A + B).toFixed(4)}) | ${A.toFixed(4)} | ${B.toFixed(4)}`);
  }
}
if (worst > 0) {
  console.log(`${mode}: the frozen table is NOT this integration: worst difference ${worst.toFixed(5)} at [row, column, half, integrated, frozen] ${JSON.stringify(worstAt)}`);
  process.exit(1);
}
console.log(`${mode}: the frozen table is the one this integration writes (${nodes.length} nodes, ${samples} samples each, worst difference within ${(mode === "probe" ? 0.012 : 1.5 / 65535).toFixed(5)})`);
