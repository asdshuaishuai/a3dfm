// Planning throughput of the frame path, without a browser or GPU. It measures
// the wasm render, the wasm-to-JS bridge and the instance grouping separately so
// a regression can be attributed. Numbers depend on the machine; compare runs.
//
// Scenes of 16, 64, 256, 1024 and 4096 entities, each on the smallest entity
// budget that holds it, standing still and with every entity up to the track
// limit on an orbit; the same with the orbits on the entities spawned last,
// which is where a lookup that walks the table of entities pays most; and
// sixteen entities on the largest budget, which is what a big budget costs a
// small scene. The plan + bridge column asks for a new tick
// every sample, because a scene that repeated its tick would be served from the
// plan's cache; that is the cost of a frame in playback, with the frame cache
// keeping the records of what stands still. The wasm column asks for the same
// tick again, which since the frame cache (Plan 58) is the path where every
// still record is kept from the frame before: the whole-world work that no
// cache takes away, and what a still entity costs on it. A spawn the engine
// refuses stops the run instead of shrinking the row. The grouping is measured
// on a fresh plan every sample, because a plan is grouped only once.
//
// Picking, last: a mesh is what a pick can cost most on. Two spheres stand close
// under the camera, a small one and one at the mesh budget (240 x 240: 58 081
// vertices and 114 720 triangles), and each is picked over a grid of 160 pixels,
// about two thirds of which land on it. Three readings: the first pick of the
// mesh, where whatever a pick keeps for a mesh is made; the first pick after
// updateMesh moved every place of it, where that is brought up to date or made
// again, the median of seven; and a pick over the grid after that. Each carries
// the world's evaluation, which is every pick's fixed cost.
//
//   node scripts/check/plan-bench.mjs        needs a release build first (npm run build)
import { create_agent_field, build_instance_groups } from "../../_build/js/release/build/packages/runtime/runtime.js";
import { engineBytes } from "../../plugin/lib/engine.mjs";

const engine = create_agent_field(await engineBytes());
const exports = engine.exports;

// up to the track limit of entities on an orbit, the rest standing where they
// were put; `moving` is true for the entities spawned first and "late" for the
// ones spawned last
function scene(count, moving, budget) {
  engine.reset(1);
  if (budget !== 64) engine.worldBudget({ entities: budget });
  for (let index = 0; index < count; index += 1) {
    // the first sixty-four stand exactly where they always did; the rest stack above and behind them, inside the ±16 box
    const spawned = engine.spawn({
      shape: index % 2 ? "orb" : "cube",
      position: [(index % 8) - 4, (Math.floor(index / 8) % 30) * 0.5 + 0.5, (index % 3) - 1 + (Math.floor(index / 256) % 8) * 2],
      scale: [0.4, 0.4, 0.4],
      rotation: index % 3 ? [0.3, (index % 60) * 0.1, 0] : [0, 0, 0],
      color: index % 4 === 0 ? 0xff8866 : 0x88aaff,
    });
    // a spawn that was refused would make the row measure fewer entities than it names
    if (spawned.lastError < 0) throw new Error(`entity ${index} was refused: ${JSON.stringify(spawned.diagnostics)}`);
    const orbit = moving === true ? index < 128 : moving === "late" && index >= count - 128;
    if (orbit) {
      engine.track({ id: (moving === "late" ? index - (count - 128) : index) + 1, target: spawned.lastSpawned, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 0.5 + (index % 16) * 0.1, 0], radii: [2 + (index % 16) * 0.05, 1.5], period: 240, phase: index * 7, yaw: 0.3 });
    }
  }
  engine.camera([8, 6, 10], [0, 0.5, 0]);
  if (engine.observe().entityCount !== count) throw new Error(`the scene holds ${engine.observe().entityCount} entities, not ${count}`);
}

function medianMicros(action, iterations, rounds) {
  const samples = [];
  for (let round = 0; round < rounds; round += 1) {
    const started = process.hrtime.bigint();
    for (let iteration = 0; iteration < iterations; iteration += 1) action(iteration);
    samples.push(Number(process.hrtime.bigint() - started) / 1000 / iterations);
  }
  samples.sort((a, b) => a - b);
  return samples[Math.floor(rounds / 2)];
}

const microseconds = (value) => `${value.toFixed(0).padStart(6)} us`;
console.log("entities  budget  motion  wasm render   plan + bridge   grouping   per frame    per entity   budget");
for (const [count, moving, budget] of [[16, false, 64], [64, false, 64], [64, true, 64], [256, false, 256], [256, true, 256], [256, "late", 256], [1024, false, 1024], [1024, true, 1024], [1024, "late", 1024], [4096, false, 4096], [16, false, 4096]]) {
  scene(count, moving, budget);
  // the same work is spent warming and measuring every scene: about two hundred small frames, a handful of large ones
  const passes = Math.max(4, Math.min(300, Math.ceil(20_000 / count)));
  const rounds = count > 1024 ? 5 : 9;
  for (let warm = 0; warm < Math.min(200, passes); warm += 1) engine.renderAt(warm);
  const wasm = medianMicros(() => exports.render(), passes, rounds);
  // every row asks for a new tick, so the plan is evaluated and read again each time: a repeated tick would be served from the plan's cache
  const bridge = medianMicros((iteration) => engine.renderAt(iteration % 240), passes, rounds);
  // a plan is grouped once and remembers its groups, so the grouping is measured on a plan the renderer has not seen
  const grouped = medianMicros((iteration) => build_instance_groups(engine.renderAt(iteration % 240)), passes, rounds);
  const grouping = grouped - bridge;
  const frame = grouped;
  console.log(`${String(count).padStart(8)}  ${String(engine.observe().capacity).padStart(6)}  ${moving === "late" ? "late  " : moving ? "yes   " : "no    "} ${microseconds(wasm)}      ${microseconds(bridge)}          ${microseconds(grouping)}    ${microseconds(frame)}    ${microseconds(frame / count)}    ${(1_000_000 / frame).toFixed(0).padStart(5)} fps`);
}

const median = (values) => {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.floor(sorted.length / 2)];
};

// the places of a mesh's vertices as the engine holds them: eight floats per vertex
function meshVertices(id) {
  const view = new DataView(exports.memory.buffer, exports.mesh_address(), exports.mesh_read(id));
  return Float32Array.from({ length: view.getUint32(0, true) * 8 }, (_, index) => view.getFloat32(32 + index * 4, true));
}

console.log("\nmesh                triangles    first pick   after update         pick");
for (const segments of [24, 240]) {
  engine.reset(1);
  const built = engine.buildMesh({ kind: "sphere", radius: 1, segments, rings: segments });
  if (built.code < 0) throw new Error(`the sphere was refused: ${JSON.stringify(built.diagnostics)}`);
  const spawned = engine.spawnMesh({ meshId: built.id });
  if (spawned.lastError < 0) throw new Error(`the sphere was not spawned: ${JSON.stringify(spawned.diagnostics)}`);
  // close and a little off axis, so that most of the grid lands on the sphere and the rest passes it
  engine.camera([0, 0.6, 2.6], [0, 0, 0]);
  const vertices = meshVertices(built.id);
  let started = process.hrtime.bigint();
  exports.query(384, 240);
  const made = Number(process.hrtime.bigint() - started) / 1000;
  const pixels = [];
  for (let row = 0; row < 10; row += 1) {
    for (let column = 0; column < 16; column += 1) pixels.push([Math.round(768 * (0.3 + 0.4 * column / 15)), Math.round(480 * (0.3 + 0.4 * row / 9))]);
  }
  const first = [], steady = [];
  let met = 0;
  for (let round = 0; round < 7; round += 1) {
    // a geometry no pick has seen: every place moved by a hundred-thousandth along x
    const moved = Float32Array.from(vertices, (value, index) => (index % 8 === 0 ? value + (round + 1) * 1e-5 : value));
    if (engine.updateMesh(built.id, moved).lastError < 0) throw new Error("the sphere was not updated");
    started = process.hrtime.bigint();
    exports.query(384, 240);
    first.push(Number(process.hrtime.bigint() - started) / 1000);
    steady.push(medianMicros(() => {
      for (const [x, y] of pixels) exports.query(x, y);
    }, 1, 5) / pixels.length);
  }
  for (const [x, y] of pixels) if (exports.query(x, y) > 0) met += 1;
  console.log(`sphere ${String(segments).padStart(3)} x ${String(segments).padEnd(3)}   ${String(built.indexCount / 3).padStart(10)}    ${microseconds(made)}      ${microseconds(median(first))}          ${microseconds(median(steady))}   (${met} of ${pixels.length} pixels meet it)`);
}
