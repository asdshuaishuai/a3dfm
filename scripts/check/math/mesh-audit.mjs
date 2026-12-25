// Analytic readings of the engine's shading math, in double precision and without the engine
// or a GPU: the formulas as the shaders write them (packages/runtime/renderer/webgl2_shaders.mbt),
// integrated or tabulated. They are the evidence behind §20.1 of docs/design/engine-design.md and the
// references its oracles are written against. Nothing here reads the shaders: when a formula
// changes, change its copy here in the same commit.
//
//   node scripts/check/math/mesh-audit.mjs
//
// The topology audit of the meshes the engine builds: every built-in kind with the inputs a scene
// gives it, read back from the engine and counted without mercy. Positions are welded twice, by
// their bits and by the engine's own rule (MeshStore::topology, core/assets/mesh_subdiv.mbt), and
// on the welded surface it counts boundary edges, non-manifold edges, edges whose two faces
// disagree on the winding, the Euler characteristic and the signed volume. Beside that: how far
// the copies a builder writes for a seam are apart, zero-area triangles and triangles that
// collapse on welding, the quality of the worst triangle, and the stored normals against the faces
// they belong to. Needs a release build (`npm run build`); no browser and no GPU.
import { create_agent_field } from "../../../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "../../../tests/helpers.mjs";

const engine = create_agent_field(bytes);
const exports = engine.exports;
const ULP = 1.1920928955078125e-7;
const ring = (count, radius, y) => Array.from({ length: count }, (_, index) => [radius * Math.cos(2 * Math.PI * index / count), y, radius * Math.sin(2 * Math.PI * index / count)]);
const kinds = [
  ["plane", {}],
  ["box", {}],
  ["box", { segmentsX: 3, segmentsY: 3, segmentsZ: 3 }],
  ["sphere", { radius: 1, segments: 48, rings: 24 }],
  ["cylinder", { radiusBottom: 1, radiusTop: 1, height: 2, segments: 48 }],
  ["cylinder", { radiusBottom: 1, radiusTop: 0.2, height: 2, segments: 48 }],
  ["capsule", { radius: 0.5, length: 1, segments: 48, capSegments: 12 }],
  ["torus", { majorRadius: 1, minorRadius: 0.3, majorSegments: 48, minorSegments: 16 }],
  ["lathe", { segments: 48, profile: [[0.5, -1], [0.9, -0.3], [0.4, 0.6], [0.7, 1]] }],
  ["lathe", { segments: 48, profile: [[0, -1], [0.6, -0.9], [0.9, -0.3], [0.7, 0.3], [0.75, 0.8], [0.4, 1], [0, 1]] }],
  ["lathe", { segments: 24, sweep: Math.PI, caps: 1, profile: [[0, -1], [0.3, -1], [0.3, 1], [0, 1]] }],
  ["tube", { path: [[-1, 0, 0], [0, 0, 0], [1, 0.2, 0], [1.6, 0.8, 0.4]], radius: 0.25, segments: 24, caps: 1 }],
  ["tube", { path: ring(16, 1, 0), radius: 0.15, segments: 16, closed: 1 }],
  ["extrude", { polygon: [[-1, -0.5], [1, -0.5], [1, 0.5], [-1, 0.5]], height: 0.4 }],
  ["grid", (() => { const columns = 9, rows = 9, heights = []; for (let r = 0; r < rows; r += 1) for (let c = 0; c < columns; c += 1) { const x = c - 4, z = r - 4; heights.push(0.5 * Math.exp(-(x * x + z * z) / 8)); } return { columns, rows, width: 2, depth: 2, heights }; })()],
  ["sdf", { resolution: 40, bounds: [[-1.2, -0.9, -0.9], [1.2, 0.9, 0.9]], program: [{ op: "sphere", radius: 0.7, position: [-0.3, 0, 0] }, { op: "sphere", radius: 0.5, position: [0.5, 0.2, 0] }, { op: "smoothUnion", k: 0.3 }] }],
  ["petal", { height: 1, baseRadius: 0.2, curl: 0.4, columns: 24, rows: 10 }],
  ["ripple", { radius: 1.5, rings: 16, segments: 48 }],
];

function read(id) {
  const length = exports.mesh_read(id);
  const view = new DataView(exports.memory.buffer, exports.mesh_address(), length);
  const vertexCount = view.getUint32(0, true), indexCount = view.getUint32(4, true);
  const position = new Float64Array(vertexCount * 3), normal = new Float64Array(vertexCount * 3);
  for (let vertex = 0; vertex < vertexCount; vertex += 1) {
    for (let axis = 0; axis < 3; axis += 1) {
      position[vertex * 3 + axis] = view.getFloat32(32 + (vertex * 8 + axis) * 4, true);
      normal[vertex * 3 + axis] = view.getFloat32(32 + (vertex * 8 + 3 + axis) * 4, true);
    }
  }
  const indices = new Uint32Array(indexCount);
  for (let index = 0; index < indexCount; index += 1) indices[index] = view.getUint32(32 + vertexCount * 32 + index * 4, true);
  return { vertexCount, position, normal, indices };
}

// two vertices at one place: the class of the first vertex that made it
function weld_by_bits(mesh) {
  const ids = new Map(), weld = new Int32Array(mesh.vertexCount);
  let classes = 0;
  for (let vertex = 0; vertex < mesh.vertexCount; vertex += 1) {
    const key = mesh.position.subarray(vertex * 3, vertex * 3 + 3).join(",");
    if (!ids.has(key)) ids.set(key, classes++);
    weld[vertex] = ids.get(key);
  }
  return { weld, classes };
}

// the engine's rule: a vertex joins the class whose representative lies within
// max(extent x 1e-5, reach x 5e-7) of it, classes made in the order the vertices come
function weld_like_engine(mesh) {
  const { vertexCount, position } = mesh;
  let extent = 0, reach = 0;
  for (let axis = 0; axis < 3; axis += 1) {
    let low = Infinity, high = -Infinity;
    for (let vertex = 0; vertex < vertexCount; vertex += 1) { const value = position[vertex * 3 + axis]; low = Math.min(low, value); high = Math.max(high, value); reach = Math.max(reach, Math.abs(value)); }
    extent = Math.max(extent, high - low);
  }
  const tolerance = Math.max(extent * 1e-5, reach * 5e-7);
  const weld = new Int32Array(vertexCount), at = [];
  for (let vertex = 0; vertex < vertexCount; vertex += 1) {
    let found = -1;
    for (let cls = 0; cls < at.length; cls += 1) {
      const d2 = (position[vertex * 3] - at[cls][0]) ** 2 + (position[vertex * 3 + 1] - at[cls][1]) ** 2 + (position[vertex * 3 + 2] - at[cls][2]) ** 2;
      if (d2 <= tolerance * tolerance) { found = cls; break; }
    }
    if (found < 0) { found = at.length; at.push([position[vertex * 3], position[vertex * 3 + 1], position[vertex * 3 + 2]]); }
    weld[vertex] = found;
  }
  return { weld, classes: at.length, tolerance };
}

function surface(mesh, weld) {
  const { position, indices } = mesh;
  const edges = new Map();
  let collapsed = 0, volume = 0;
  for (let triangle = 0; triangle < indices.length; triangle += 3) {
    const a = indices[triangle], b = indices[triangle + 1], c = indices[triangle + 2];
    volume += (position[a * 3] * (position[b * 3 + 1] * position[c * 3 + 2] - position[b * 3 + 2] * position[c * 3 + 1]) - position[a * 3 + 1] * (position[b * 3] * position[c * 3 + 2] - position[b * 3 + 2] * position[c * 3]) + position[a * 3 + 2] * (position[b * 3] * position[c * 3 + 1] - position[b * 3 + 1] * position[c * 3])) / 6;
    const wa = weld[a], wb = weld[b], wc = weld[c];
    if (wa === wb || wb === wc || wa === wc) { collapsed += 1; continue; }
    for (const [from, to] of [[wa, wb], [wb, wc], [wc, wa]]) {
      const key = from < to ? from + "<" + to : to + "<" + from;
      const entry = edges.get(key) ?? { count: 0, forward: 0 };
      entry.count += 1;
      if (from < to) entry.forward += 1;
      edges.set(key, entry);
    }
  }
  let boundary = 0, nonManifold = 0, flipped = 0;
  for (const entry of edges.values()) {
    if (entry.count === 1) boundary += 1;
    else if (entry.count > 2) nonManifold += 1;
    else if (entry.forward !== 1) flipped += 1;
  }
  return { boundary, nonManifold, flipped, collapsed, volume, edges: edges.size, euler: undefined };
}

function audit(mesh) {
  const { vertexCount, position, normal, indices } = mesh;
  const bits = weld_by_bits(mesh), own = weld_like_engine(mesh);
  const byBits = surface(mesh, bits.weld), byRule = surface(mesh, own.weld);
  byBits.euler = bits.classes - byBits.edges - byBits.collapsed + (indices.length / 3 - byBits.collapsed);
  byRule.euler = own.classes - byRule.edges - byRule.collapsed + (indices.length / 3 - byRule.collapsed);
  let zeroArea = 0, worst = 1, slivers = 0;
  const faceNormal = new Float64Array(vertexCount * 3);
  for (let triangle = 0; triangle < indices.length; triangle += 3) {
    const a = indices[triangle], b = indices[triangle + 1], c = indices[triangle + 2];
    const ux = position[b * 3] - position[a * 3], uy = position[b * 3 + 1] - position[a * 3 + 1], uz = position[b * 3 + 2] - position[a * 3 + 2];
    const vx = position[c * 3] - position[a * 3], vy = position[c * 3 + 1] - position[a * 3 + 1], vz = position[c * 3 + 2] - position[a * 3 + 2];
    const cx = uy * vz - uz * vy, cy = uz * vx - ux * vz, cz = ux * vy - uy * vx;
    const twice = Math.hypot(cx, cy, cz);
    if (twice === 0) { zeroArea += 1; continue; }
    // 4 sqrt(3) area over the sum of the squared sides: 1 for an equilateral triangle, 0 for a sliver
    const sides = ux * ux + uy * uy + uz * uz + vx * vx + vy * vy + vz * vz + (ux - vx) ** 2 + (uy - vy) ** 2 + (uz - vz) ** 2;
    const quality = 2 * Math.sqrt(3) * twice / sides;
    worst = Math.min(worst, quality);
    if (quality < 0.1) slivers += 1;
    for (const corner of [a, b, c]) { faceNormal[corner * 3] += cx; faceNormal[corner * 3 + 1] += cy; faceNormal[corner * 3 + 2] += cz; }
  }
  // the copies of a seam: bit apart, within the rule's reach
  let seamGap = 0, seamPairs = 0;
  const reach = Math.max(own.tolerance, 1e-4);
  for (let i = 0; i < vertexCount; i += 1) {
    for (let j = i + 1; j < vertexCount; j += 1) {
      const d = Math.hypot(position[i * 3] - position[j * 3], position[i * 3 + 1] - position[j * 3 + 1], position[i * 3 + 2] - position[j * 3 + 2]);
      if (d > 0 && d <= reach) { seamPairs += 1; seamGap = Math.max(seamGap, d); }
    }
  }
  let worstNormal = 0, unitError = 0, back = 0;
  for (let vertex = 0; vertex < vertexCount; vertex += 1) {
    const nx = normal[vertex * 3], ny = normal[vertex * 3 + 1], nz = normal[vertex * 3 + 2];
    unitError = Math.max(unitError, Math.abs(Math.hypot(nx, ny, nz) - 1));
    const fx = faceNormal[vertex * 3], fy = faceNormal[vertex * 3 + 1], fz = faceNormal[vertex * 3 + 2];
    const length = Math.hypot(fx, fy, fz);
    if (length === 0) continue;
    const cosine = (nx * fx + ny * fy + nz * fz) / length;
    const degrees = Math.acos(Math.min(1, Math.max(-1, cosine))) * 180 / Math.PI;
    if (cosine < 0) { back += 1; continue; }
    worstNormal = Math.max(worstNormal, degrees);
  }
  return { bits, own, byBits, byRule, zeroArea, worst, slivers, seamGap, seamPairs, worstNormal, back, unitError };
}

const pct = (part, whole) => whole ? (100 * part / whole).toFixed(1) + "%" : "-";
const pad = (value, width) => String(value).padStart(width);
const row = (name, values) => `${name.padEnd(26)} ${values.join(" ")}`;
console.log("the meshes the engine builds, audited; the surface is welded twice: by the bits of a position, then by the engine's own rule");
console.log(row("kind", ["| stored".padStart(7), "| welded (bits / rule)".padStart(22), "| edges (bits / rule)".padStart(18), "| boundary (bits / rule)".padStart(21), "| non-manifold".padStart(13), "| flips".padStart(7), "| chi".padStart(5), "| volume".padStart(9), "| engine's own".padStart(15)]));
for (const [kind, params] of kinds) {
  const built = engine.buildMesh({ kind, ...params });
  const name = kind + (Object.keys(params).length ? " " + JSON.stringify(params).slice(0, 16) : "");
  if (built.code !== 0) { console.log(`${name.padEnd(26)} refused: ${JSON.stringify(built).slice(0, 120)}`); continue; }
  const warnings = (built.diagnostics ?? []).filter((item) => item.severity === "warning" || item.code === "AF201").map((item) => `${item.code} ${item.param}`);
  if (warnings.length) console.log(`${name.padEnd(26)} diagnostics: ${warnings.join(", ")}`);
  const mesh = read(built.id), a = audit(mesh), own = engine.meshTopology(built.id);
  console.log(row(name, [
    "| " + pad(built.vertexCount + "v", 6), "| " + pad(a.bits.classes, 10) + " / " + pad(a.own.classes, 9), "| " + pad(a.byBits.edges, 8) + " / " + pad(a.byRule.edges, 8),
    "| " + pad(a.byBits.boundary, 9) + " / " + pad(a.byRule.boundary, 9), "| " + pad(a.byBits.nonManifold + " / " + a.byRule.nonManifold, 12), "| " + pad(a.byBits.flipped + " / " + a.byRule.flipped, 6),
    "| " + pad(a.byBits.euler + " / " + a.byRule.euler, 4), "| " + pad(a.byBits.volume.toFixed(4), 8),
    "| " + pad(`${own.boundaryEdges} / ${own.nonManifoldEdges} / ${own.watertight}`, 14),
  ]));
  console.log(row("", [
    "  ", `zero-area ${pct(a.zeroArea, mesh.indices.length / 3).padStart(5)}`, `collapsed ${pct(a.byBits.collapsed, mesh.indices.length / 3).padStart(5)}`, `worst quality ${a.worst.toFixed(4)}`, `under 0.1 ${pct(a.slivers, mesh.indices.length / 3).padStart(5)}`,
    `seam copies ${String(a.seamPairs).padStart(4)} apart <= ${a.seamGap.toExponential(1)} (${(a.seamGap / ULP).toFixed(1)} ulp of 1)`,
    `normals: off own faces <= ${a.worstNormal.toFixed(1)}°`, `against ${a.back}`, `unit err ${a.unitError.toExponential(1)}`,
  ]));
}
