// Planning throughput of the frame path, without a browser or GPU. It measures
// the wasm render, the wasm-to-JS bridge and the instance grouping separately so
// a regression can be attributed. Numbers depend on the machine; compare runs.
//
//   node scripts/check/plan-bench.mjs        needs a release build first (npm run build)
import { readFile } from "node:fs/promises";
import { create_agent_field, build_instance_groups } from "../../_build/js/release/build/packages/runtime/runtime.js";

const bytes = await readFile(new URL("../../_build/wasm/release/build/packages/wasm/wasm.wasm", import.meta.url));
const engine = create_agent_field(new Uint8Array(bytes));
const exports = engine.exports;

function scene(count, moving) {
  engine.reset(1);
  for (let index = 0; index < count; index += 1) {
    const spawned = engine.spawn({
      shape: index % 2 ? "orb" : "cube",
      position: [(index % 8) - 4, Math.floor(index / 8) * 0.5 + 0.5, (index % 3) - 1],
      scale: [0.4, 0.4, 0.4],
      rotation: index % 3 ? [0.3, index * 0.1, 0] : [0, 0, 0],
      color: index % 4 === 0 ? 0xff8866 : 0x88aaff,
    });
    if (moving && index < 64) {
      engine.track({ id: index + 1, target: spawned.lastSpawned, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 0.5 + (index % 16) * 0.1, 0], radii: [2 + (index % 16) * 0.05, 1.5], period: 240, phase: index * 7, yaw: 0.3 });
    }
  }
  engine.camera([8, 6, 10], [0, 0.5, 0]);
}

function medianMicros(action, iterations, rounds = 9) {
  const samples = [];
  for (let round = 0; round < rounds; round += 1) {
    const started = process.hrtime.bigint();
    for (let iteration = 0; iteration < iterations; iteration += 1) action(iteration);
    samples.push(Number(process.hrtime.bigint() - started) / 1000 / iterations);
  }
  samples.sort((a, b) => a - b);
  return samples[Math.floor(rounds / 2)];
}

const microseconds = (value) => `${value.toFixed(0).padStart(5)} us`;
console.log("entities  motion   wasm render   plan + bridge   grouping   per frame   budget");
for (const [count, moving] of [[16, false], [64, false], [64, true]]) {
  scene(count, moving);
  for (let warm = 0; warm < 200; warm += 1) engine.renderAt(warm);
  const plan = moving ? engine.renderAt(3) : engine.renderPlan();
  const wasm = medianMicros(() => exports.render(), 300);
  const bridge = medianMicros((iteration) => (moving ? engine.renderAt(iteration % 240) : engine.renderPlan()), 300);
  const grouping = medianMicros(() => build_instance_groups(plan), 300);
  const frame = bridge + grouping;
  console.log(`${String(count).padStart(8)}  ${moving ? "yes     " : "no      "} ${microseconds(wasm)}       ${microseconds(bridge)}          ${microseconds(grouping)}     ${microseconds(frame)}     ${(1_000_000 / frame).toFixed(0).padStart(5)} fps`);
}
