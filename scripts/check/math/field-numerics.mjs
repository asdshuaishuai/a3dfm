// Analytic readings of the engine's shading math, in double precision and without the engine
// or a GPU: the formulas as the shaders write them (packages/runtime/renderer/webgl2_shaders.mbt),
// integrated or tabulated. They are the evidence behind §20.1 of docs/design/engine-design.md and the
// references its oracles are written against. Nothing here reads the shaders: when a formula
// changes, change its copy here in the same commit.
//
//   node scripts/check/math/field-numerics.mjs
//
// The scatter field's operators read back through the public API and held against what a
// diffusion step owes: the mass before and after, the lowest and the highest density, how much
// of the total variation each operator keeps, how far an advected cloud travels against its
// velocity, and what one evaluation costs in Node; then what a noise texture costs the first
// frame that uses its seed, since the engine rebuilds it rather than loading it. Needs a release
// build (`npm run build`); no browser and no GPU.
import { create_agent_field } from "../../../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "../../../tests/helpers.mjs";

const engine = create_agent_field(bytes);
const CHANNELS = 10;
const box = { centre: [0, 0, 0], halfExtent: [4, 4, 4] };

// a still cloud at the origin, or a jet rising at `speed` units a second
function source(speed, halfExtent) {
  engine.reset(31);
  const id = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
  const emitter = engine.emitter({ target: id, count: 64, speed, spread: 0, tilt: 0, gravity: 0, life: 60, period: 60, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
  if (emitter.lastError !== 0) throw new Error(`emitter refused ${emitter.lastError}`);
  return { id, box: { ...box, halfExtent: [halfExtent, halfExtent, halfExtent] } };
}

function evaluate({ id, box }, operator, iterations, diffusivity, resolution = 16) {
  const set = engine.scatter({ target: id, resolution, iterations, diffusivity, operator, ...box });
  if (set.lastError !== 0) throw new Error(`scatter refused ${set.lastError}`);
  const started = performance.now();
  const [field] = engine.sampleScatter(0);
  const ms = performance.now() - started;
  const n = field.resolution, cells = field.cells;
  const density = new Float64Array(cells);
  for (let cell = 0; cell < cells; cell += 1) density[cell] = field.data[cell * CHANNELS];
  let mass = 0, low = Infinity, high = 0, variation = 0, centroid = [0, 0, 0], finite = true, speedSum = 0;
  for (let k = 0; k < n; k += 1) for (let j = 0; j < n; j += 1) for (let i = 0; i < n; i += 1) {
    const cell = (k * n + j) * n + i, value = density[cell];
    if (!Number.isFinite(value)) finite = false;
    mass += value;
    low = Math.min(low, value);
    high = Math.max(high, value);
    if (i + 1 < n) variation += Math.abs(value - density[cell + 1]);
    if (j + 1 < n) variation += Math.abs(value - density[cell + n]);
    if (k + 1 < n) variation += Math.abs(value - density[cell + n * n]);
    centroid[0] += value * i; centroid[1] += value * j; centroid[2] += value * k;
    speedSum += value * Math.hypot(field.data[cell * CHANNELS + 7], field.data[cell * CHANNELS + 8], field.data[cell * CHANNELS + 9]);
  }
  if (mass > 0) { centroid = centroid.map((sum) => sum / mass + 0.5); speedSum /= mass; }
  return { mass, low, high, variation, centroid, finite, speed: speedSum, ms };
}

const fixed = (value, digits = 4) => value.toFixed(digits);

console.log("1. a still cloud (64 particles at the origin), 16^3 cells over eight units: what each operator does to its mass, floor, peak and variation");
const still = source(0, 4);
const splat = evaluate(still, "isotropic", 0, 1);
console.log(`   the splat: mass ${fixed(splat.mass)}, floor ${splat.low.toExponential(1)}, peak ${fixed(splat.high)}, variation ${fixed(splat.variation)}`);
console.log("   operator      diffusivity iterations | mass / splat   floor        peak / splat  variation / splat | ms");
for (const operator of ["isotropic", "anisotropic", "advect"]) {
  for (const diffusivity of [0.5, 1]) {
    for (const iterations of [1, 16, 64]) {
      const field = evaluate(still, operator, iterations, diffusivity);
      console.log(`   ${operator.padEnd(12)} ${fixed(diffusivity, 1).padStart(10)} ${String(iterations).padStart(10)} | ${fixed(field.mass / splat.mass, 6).padStart(11)} ${field.low.toExponential(1).padStart(12)} ${fixed(field.high / splat.high, 4).padStart(11)} ${fixed(field.variation / splat.variation, 4).padStart(17)} | ${fixed(field.ms, 1)}${field.finite ? "" : "  NOT FINITE"}`);
    }
  }
}

console.log("2. a jet rising at two units a second (velocity into the cells): how far the advected cloud travels");
const jet = source(2, 4);
const carried = evaluate(jet, "isotropic", 0, 1);
console.log(`   the splat: mass ${fixed(carried.mass)}, mean speed in the cloud ${fixed(carried.speed)} units a second, centroid (x,y,z) = ${carried.centroid.map((value) => fixed(value)).join(", ")}; a cell is ${fixed(8 / 16)} units`);
for (const diffusivity of [0.25, 0.5, 1]) {
  for (const iterations of [1, 16, 64]) {
    const field = evaluate(jet, "advect", iterations, diffusivity);
    const expected = carried.speed * (iterations * diffusivity / 60) / (8 / 16);
    console.log(`   diffusivity ${fixed(diffusivity, 2)} after ${String(iterations).padStart(2)} steps: centroid ${field.centroid.map((value) => fixed(value)).join(", ")}; travelled ${(field.centroid.reduce((sum, value, axis) => sum + value - carried.centroid[axis], 0)).toFixed(3)} cells by the three axes together, against velocity x steps / 60 = ${expected.toFixed(3)}; mass / splat ${fixed(field.mass / carried.mass, 6)}, peak / splat ${fixed(field.high / carried.high, 4)}`);
  }
}

console.log("3. the same jet at sixteen steps: isotropic against anisotropic (edge preserving)");
for (const operator of ["isotropic", "anisotropic"]) {
  const field = evaluate(jet, operator, 16, 1);
  console.log(`   ${operator.padEnd(11)}: mass / splat ${fixed(field.mass / carried.mass, 6)}, peak / splat ${fixed(field.high / carried.high, 4)}, variation / splat ${fixed(field.variation / carried.variation, 4)}, ms ${fixed(field.ms, 1)}`);
}

console.log("4. a fast jet in a small box (half extent one, a cell is an eighth of a unit): more than a cell a step");
for (const speed of [4, 8]) {
  const fast = source(speed, 1);
  const start = evaluate(fast, "isotropic", 0, 1);
  for (const iterations of [1, 16, 64]) {
    const field = evaluate(fast, "advect", iterations, 1);
    console.log(`   speed ${speed}: after ${String(iterations).padStart(2)} steps mean speed ${fixed(field.speed)} units a second, ${(field.speed / 60 / 0.125).toFixed(2)} cells a step; mass / splat ${fixed(field.mass / start.mass, 6)}, floor ${field.low.toExponential(1)}, peak / splat ${fixed(field.high / start.high, 4)}${field.finite ? "" : "  NOT FINITE"}`);
  }
}

console.log("5. a noise-source field on a new seed: the first frame builds the 48^3 tiling noise texture (442 368 bytes); the ones after it reuse it");
{
  const target = engine.spawn({ shape: "cube", scale: [4, 4, 4], opacity: 0 }).lastSpawned;
  for (let tick = 0; tick < 8; tick += 1) {
    engine.renderAt(tick);
  }
  for (const seed of [5, 6, 7]) {
    const set = engine.scatter({ target, source: "noise", resolution: 16, centre: [0, 0, 0], halfExtent: [4, 4, 4], frequency: 2, octaves: 3, seed });
    if (set.lastError !== 0) throw new Error(`scatter refused ${set.lastError}`);
    const times = [];
    for (let tick = 0; tick < 8; tick += 1) {
      const started = performance.now();
      engine.renderAt(tick);
      times.push(performance.now() - started);
    }
    // the first seed also pays for the field path warming up; the others pay for the texture alone
    const rest = times.slice(1).reduce((sum, ms) => sum + ms, 0) / (times.length - 1);
    console.log(`   seed ${seed}: ${times.map((ms) => fixed(ms, 2)).join(", ")} ms over eight new ticks; the first against the mean of the others: ${fixed(times[0] - rest, 2)} ms${seed === 5 ? " (the first field ever: it includes warming the field path)" : ""}`);
  }
}

