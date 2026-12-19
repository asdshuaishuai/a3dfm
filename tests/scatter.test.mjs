import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { ABI, bytes, near } from "./helpers.mjs";

const CHANNELS = 10;
const still = (engine) => {
  const id = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
  const emitter = engine.emitter({ target: id, count: 32, speed: 0, spread: 0, tilt: 0, gravity: 0, life: 60, period: 60, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
  assert.equal(emitter.lastError, 0);
  return id;
};
const box = { centre: [0, 0, 0], halfExtent: [4, 4, 4] };
const density = (field) => {
  const cells = [];
  for (let cell = 0; cell < field.cells; cell += 1) cells.push(field.data[cell * CHANNELS]);
  return cells;
};
const mass = (cells) => cells.reduce((sum, value) => sum + value, 0);
const moment = (cells, n) => cells.reduce((sum, value, cell) => {
  const offset = (cell % n) + 0.5 - n / 2;
  return sum + value * offset * offset;
}, 0);

test("a scatter field diffuses an emitter's particles into a density, normal and colour field", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  const id = still(engine);
  const before = engine.observe().stateHash;
  assert.equal(engine.scatter({ target: id, resolution: 16, iterations: 0, diffusivity: 1, ...box }).lastError, 0);
  assert.equal(engine.observe().scatterCount, 1);
  assert.notEqual(engine.observe().stateHash, before);
  const [sharp] = engine.sampleScatter(0);
  assert.equal(sharp.id, id);
  assert.equal(sharp.resolution, 16);
  assert.equal(sharp.iterations, 0);
  assert.equal(sharp.diffusivity, 1);
  assert.equal(sharp.extinction, 1);
  assert.equal(sharp.emission, 1);
  assert.ok(sharp.maxDensity > 0);
  assert.deepEqual([sharp.centre.x, sharp.centre.y, sharp.centre.z], [0, 0, 0]);
  assert.deepEqual([sharp.halfExtent.x, sharp.halfExtent.y, sharp.halfExtent.z], [4, 4, 4]);
  assert.equal(sharp.cells, 4096);
  assert.equal(sharp.channels, CHANNELS);
  assert.equal(sharp.data.length, 4096 * CHANNELS);
  assert.ok(sharp.data instanceof Float32Array);
  // without diffusion all the mass sits in the eight cells around the origin
  const cells = density(sharp);
  const total = mass(cells);
  assert.ok(total > 0 && total <= 32);
  assert.equal(cells.filter((value) => value > 0).length, 8);
  assert.ok(Math.abs(moment(cells, 16) - total * 0.25) < 1e-3);
  const centre = (7 * 16 + 7) * 16 + 7;
  const normal = sharp.data.subarray(centre * CHANNELS + 1, centre * CHANNELS + 4);
  assert.ok(Math.abs(Math.hypot(...normal) - 1) < 1e-5);
  assert.ok(normal.every((value) => value < -0.5));
  const colour = sharp.data.subarray(centre * CHANNELS + 4, centre * CHANNELS + 7);
  assert.ok(Math.abs(colour[0] - 1) < 1e-3 && Math.abs(colour[1] - 64 / 255) < 1e-3 && colour[2] === 0);
  assert.equal(sharp.data[0], 0);

  // a zero-flux diffusion keeps the mass and spreads it by 2 * rate * steps cells^2
  assert.equal(engine.scatter({ target: id, resolution: 16, iterations: 16, diffusivity: 1, ...box }).lastError, 0);
  const [soft] = engine.sampleScatter(0);
  const spread = density(soft);
  assert.ok(Math.abs(mass(spread) - total) < 1e-4);
  assert.ok(Math.abs(moment(spread, 16) / total - 0.25 - 16 / 3) < 0.6);
  assert.ok(spread.every((value) => value >= 0));
  assert.ok(spread[(7 * 16 + 7) * 16 + 10] > 0);
  assert.ok(soft.hashHex.length === 16);
  assert.notEqual(soft.hashHex, sharp.hashHex);
});

test("a scatter field is a pure function of the tick and of the staged revision", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  const id = still(engine);
  engine.scatter({ target: id, resolution: 8, iterations: 4, diffusivity: 0.5, ...box });
  const first = engine.sampleScatter(0);
  const again = engine.sampleScatter(0);
  assert.equal(first[0].hashHex, again[0].hashHex);
  assert.deepEqual([...first[0].data], [...again[0].data]);
  const later = engine.sampleScatter(17);
  assert.notEqual(later[0].hashHex, first[0].hashHex);
  // the same command sequence in a fresh engine gives the same field
  const twin = create_agent_field(bytes);
  twin.reset(31);
  const twinId = still(twin);
  twin.scatter({ target: twinId, resolution: 8, iterations: 4, diffusivity: 0.5, ...box });
  assert.equal(twin.sampleScatter(17)[0].hashHex, later[0].hashHex);
  // a staged revision is what the sample reads until it is rolled back
  engine.beginRevision();
  engine.scatter({ target: id, resolution: 8, iterations: 0, diffusivity: 0.5, ...box });
  assert.notEqual(engine.sampleScatter(17)[0].hashHex, later[0].hashHex);
  engine.rollbackRevision();
  assert.equal(engine.sampleScatter(17)[0].hashHex, later[0].hashHex);
  // the tick is explicit: an omitted one is refused rather than read as 0, and so is an impossible one
  assert.throws(() => engine.sampleScatter(), /needs a tick/);
  assert.throws(() => engine.sampleScatter(5_184_001), /Invalid tick/);
});

test("scatter fields need an emitter, validate their inputs and guard what they reference", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  const plain = engine.spawn({ shape: "orb" }).lastSpawned;
  const target = still(engine);
  assert.deepEqual(engine.sampleScatter(0), []);
  const orphan = engine.scatter({ target: plain, resolution: 8, iterations: 4, diffusivity: 0.5, ...box });
  assert.equal(orphan.lastError, -5);
  assert.ok(orphan.diagnostics.length > 0);
  assert.equal(engine.scatter({ target: 999, resolution: 8, iterations: 4, diffusivity: 0.5, ...box }).lastError, -4);
  for (const bad of [{ resolution: 1 }, { resolution: 17 }, { iterations: -1 }, { iterations: 65 }, { diffusivity: -0.01 }, { diffusivity: 1.5 }, { extinction: 9 }, { extinction: -1 }, { emission: 5 }, { halfExtent: [0, 1, 1] }, { centre: [15, 0, 0] }]) {
    const result = engine.scatter({ target, resolution: 8, iterations: 4, diffusivity: 0.5, ...box, ...bad });
    assert.equal(result.lastError, -5, JSON.stringify(bad));
    assert.ok(result.diagnostics.some((entry) => entry.severity === "error"), JSON.stringify(bad));
  }
  assert.equal(engine.observe().scatterCount, 0);
  const unknown = engine.scatter({ target, resolution: 8, iterations: 4, diffusivity: 0.5, ...box, resolutio: 4 });
  assert.equal(unknown.lastError, 0);
  assert.ok(unknown.diagnostics.some((entry) => entry.code === "AF201"));
  const second = still(engine);
  const third = still(engine);
  assert.equal(engine.scatter({ target: second, resolution: 4, iterations: 0, diffusivity: 0 }).lastError, 0);
  assert.equal(engine.observe().scatterCount, 2);
  assert.equal(engine.scatter({ target: third, resolution: 4, iterations: 0, diffusivity: 0 }).lastError, -3);
  // replacing an existing field does not need a free slot
  assert.equal(engine.scatter({ target: second, resolution: 16, iterations: 64, diffusivity: 1, ...box }).lastError, 0);
  assert.equal(engine.observe().scatterCount, 2);
  assert.equal(engine.sampleScatter(0).length, 2);
  assert.equal(engine.clearEmitter(target).lastError, -7);
  assert.equal(engine.delete(target).lastError, -7);
  assert.equal(engine.clearScatter(target).lastError, 0);
  assert.equal(engine.clearScatter(target).lastError, -4);
  assert.equal(engine.clearScatter(999).lastError, -4);
  assert.equal(engine.observe().scatterCount, 1);
  assert.equal(engine.clearEmitter(target).lastError, 0);
  assert.equal(engine.delete(target).lastError, 0);
  engine.reset(11);
  assert.equal(engine.observe().scatterCount, 0);
  assert.deepEqual(engine.sampleScatter(0), []);
});

test("a failed command inside a transaction rolls a scatter field back", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  const id = still(engine);
  const before = engine.observe().stateHash;
  assert.throws(() => engine.transact(() => {
    engine.scatter({ target: id, resolution: 8, iterations: 4, diffusivity: 0.5, ...box });
    engine.scatter({ target: id, resolution: 32, iterations: 4, diffusivity: 0.5, ...box });
  }));
  assert.equal(engine.observe().scatterCount, 0);
  assert.equal(engine.observe().stateHash, before);
});

test("a field's hash covers only its own cells and the frame plan carries the field", () => {
  const engine = create_agent_field(bytes);
  engine.reset(43);
  const big = still(engine);
  const small = still(engine);
  engine.scatter({ target: big, resolution: 16, iterations: 2, diffusivity: 1, ...box });
  engine.scatter({ target: small, resolution: 4, iterations: 2, diffusivity: 1, ...box, centre: [1, 0, 0] });
  const second = engine.sampleScatter(0)[1];
  assert.equal(second.cells, 64);
  // the same small field on its own hashes the same: no stale tail from the 16^3 scratch buffer
  const alone = create_agent_field(bytes);
  alone.reset(43);
  const aloneId = still(alone);
  alone.scatter({ target: aloneId, resolution: 4, iterations: 2, diffusivity: 1, ...box, centre: [1, 0, 0] });
  const solo = alone.sampleScatter(0)[0];
  assert.deepEqual([...second.data], [...solo.data]);
  assert.equal(second.hashHex, solo.hashHex);
  // the rendered plan reads the same evaluation as sampleScatter at that tick
  const plan = engine.renderAt(17);
  assert.equal(plan.scatters.length, 2);
  assert.equal(plan.scatters[0].hashHex, engine.sampleScatter(17)[0].hashHex);
  assert.equal(plan.frameTextures.length, 4);
  const [density, colour] = plan.frameTextures;
  assert.equal(density.key, `scatter-${big}-density`);
  assert.equal(colour.key, `scatter-${big}-colour`);
  assert.deepEqual([density.width, density.height, density.depth, density.format], [16, 16, 16, "r8"]);
  assert.deepEqual([colour.width, colour.height, colour.depth, colour.format], [16, 16, 16, "rgba8"]);
  assert.equal(density.pixels.length, 4096);
  assert.equal(colour.pixels.length, 4096 * 4);
  // density is normalised so the densest cell is 255; colour follows the entity's base colour
  assert.equal(Math.max(...density.pixels), 255);
  assert.ok(density.pixels.every((value) => value >= 0));
  const field = plan.scatters[0];
  let densest = 0;
  for (let cell = 1; cell < field.cells; cell += 1) if (field.data[cell * CHANNELS] > field.data[densest * CHANNELS]) densest = cell;
  assert.equal(density.pixels[densest], 255);
  assert.deepEqual([...colour.pixels.subarray(densest * 4, densest * 4 + 4)], [255, 64, 0, 255]);
  // without a field the plan carries nothing extra
  engine.clearScatter(big);
  engine.clearScatter(small);
  const bare = engine.renderPlan();
  assert.deepEqual(bare.scatters, []);
  assert.deepEqual(bare.frameTextures, []);
});

const centroid = (field, n, axis) => {
  let moment = 0;
  let total = 0;
  for (let cell = 0; cell < field.cells; cell += 1) {
    const coordinate = axis === 0 ? cell % n : axis === 1 ? Math.floor(cell / n) % n : Math.floor(cell / (n * n));
    const density = field.data[cell * CHANNELS];
    moment += density * (coordinate + 0.5 - n / 2);
    total += density;
  }
  return moment / total;
};

test("a field carries its particles' velocity and takes one of three operators", () => {
  const engine = create_agent_field(bytes);
  engine.reset(41);
  const id = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
  assert.equal(engine.emitter({ target: id, count: 32, speed: 1, spread: 0, tilt: 0, gravity: 0, life: 60, period: 60, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 }).lastError, 0);
  const field = (operator) => {
    const config = { target: id, resolution: 8, iterations: 60, diffusivity: 0.5, ...box };
    if (operator) config.operator = operator;
    assert.equal(engine.scatter(config).lastError, 0);
    // data is a view on wasm memory: the next evaluation overwrites it, so every field is read once
    const sampled = engine.sampleScatter(0)[0];
    return { ...sampled, data: Float32Array.from(sampled.data), state: engine.observe().stateHashHex };
  };
  const still = field();
  assert.equal(still.operator, "isotropic");
  assert.equal(still.channels, 10);
  assert.equal(still.data.length, 512 * 10);
  // the three channels after colour are the velocity the samples brought into each cell: with no spread they only
  // rise, and only the cells the samples landed in carry one (diffusion spreads the density, not the samples' velocity)
  let rising = 0;
  for (let cell = 0; cell < still.cells; cell += 1) {
    const base = cell * CHANNELS;
    assert.equal(still.data[base + 7], 0);
    assert.equal(still.data[base + 9], 0);
    if (still.data[base + 8] > 0) {
      assert.ok(still.data[base + 8] > 0.5 && still.data[base + 8] < 1.5, `cell ${cell} rises at ${still.data[base + 8]}`);
      assert.ok(still.data[base] > 0.000001);
      rising += 1;
    }
  }
  assert.ok(rising > 0 && rising < 64, `${rising} cells carry a velocity`);
  const moved = field("advect");
  assert.equal(moved.operator, "advect");
  // each step carries the field a further diffusivity / 60 seconds: 60 steps make half a second at about unit speed
  const rise = centroid(moved, 8, 1) - centroid(still, 8, 1);
  assert.ok(rise > 0.35 && rise < 0.65, `centre rose by ${rise}`);
  assert.ok(mass(density(moved)) > 0.8 * mass(density(still)));
  const sharp = field("anisotropic");
  assert.equal(sharp.operator, "anisotropic");
  assert.ok(Math.abs(mass(density(sharp)) - mass(density(still))) < 0.0001 * mass(density(still)));
  assert.notEqual(moved.hashHex, still.hashHex);
  assert.notEqual(sharp.hashHex, still.hashHex);
  // the operator is part of the authored state: the same commands give the same state and the same field
  assert.notEqual(moved.state, still.state);
  assert.notEqual(sharp.state, still.state);
  const plain = create_agent_field(bytes);
  plain.reset(41);
  const twin = plain.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
  plain.emitter({ target: twin, count: 32, speed: 1, spread: 0, tilt: 0, gravity: 0, life: 60, period: 60, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
  // the sequence is part of every hash, so the twin runs the same two commands
  assert.equal(plain.scatter({ target: twin, resolution: 8, iterations: 60, diffusivity: 0.5, ...box, operator: "isotropic" }).lastError, 0);
  assert.equal(plain.scatter({ target: twin, resolution: 8, iterations: 60, diffusivity: 0.5, ...box, operator: "advect" }).lastError, 0);
  assert.equal(plain.observe().stateHashHex, moved.state);
  assert.equal(plain.sampleScatter(0)[0].hashHex, moved.hashHex);
  // an unknown name changes nothing
  const before = engine.observe().stateHashHex;
  const rejected = engine.scatter({ target: id, resolution: 8, iterations: 60, diffusivity: 0.5, ...box, operator: "advectt" });
  assert.equal(rejected.lastError, -5);
  assert.ok(rejected.diagnostics.some((entry) => entry.param === "operator"), JSON.stringify(rejected.diagnostics));
  assert.equal(engine.observe().stateHashHex, before);
  assert.equal(engine.sampleScatter(0)[0].operator, "anisotropic");
});

test("tracks can drive a field's iteration count and diffusivity", () => {
  const engine = create_agent_field(bytes);
  engine.reset(43);
  const id = still(engine);
  assert.equal(engine.scatter({ target: id, resolution: 8, iterations: 0, diffusivity: 0, ...box }).lastError, 0);
  const keys = (property, values) => ({ id: property === "scatterDiffusivity" ? 1 : 2, target: id, property, kind: "keys", length: 60, keys: values });
  // every value the track reaches is validated against the field's ranges
  assert.equal(engine.track(keys("scatterDiffusivity", [[0, 0, 0, 0], [60, 1.5, 0, 0]])).lastError, -5);
  assert.equal(engine.track(keys("scatterIterations", [[0, 0, 0, 0], [60, 65, 0, 0]])).lastError, -5);
  assert.equal(engine.track(keys("scatterDiffusivity", [[0, 0, 0, 0], [60, 1, 0, 0]])).lastError, 0);
  assert.equal(engine.track(keys("scatterIterations", [[0, 0, 0, 0], [60, 64, 0, 0]])).lastError, 0);
  const samples = engine.sampleTracks(30);
  assert.deepEqual(samples.map((sample) => [sample.property, sample.value.x]).sort(), [["scatterDiffusivity", 0.5], ["scatterIterations", 32]]);
  const digests = [];
  for (const tick of [0, 15, 30, 45, 60]) {
    const field = engine.sampleScatter(tick)[0];
    assert.ok(Math.abs(field.diffusivity - tick / 60) < 0.0001, `diffusivity at ${tick}: ${field.diffusivity}`);
    assert.equal(field.iterations, tick * 64 / 60);
    digests.push(field.hashHex);
  }
  assert.equal(new Set(digests).size, 5);
  assert.equal(engine.sampleScatter(30)[0].hashHex, digests[2]);
  // the evaluated parameters are in the plan, so the same tick gives the same plan
  const plan = engine.renderPlan();
  const again = create_agent_field(bytes);
  again.reset(43);
  const other = still(again);
  again.scatter({ target: other, resolution: 8, iterations: 0, diffusivity: 0, ...box });
  again.track(keys("scatterDiffusivity", [[0, 0, 0, 0], [60, 1, 0, 0]]));
  again.track({ ...keys("scatterIterations", [[0, 0, 0, 0], [60, 64, 0, 0]]), target: other });
  assert.equal(again.renderPlan().hashHex, plan.hashHex);
  // a track on an entity without a field is rejected and changes nothing
  const bare = still(engine);
  const before = engine.observe().stateHashHex;
  assert.equal(engine.track({ ...keys("scatterDiffusivity", [[0, 0, 0, 0], [60, 1, 0, 0]]), id: 3, target: bare }).lastError, -5);
  assert.equal(engine.observe().stateHashHex, before);
});

test("particle trails stay inside their own region next to a field", () => {
  // 512 particles with three ghosts each fill 2048 matrices. The particle region used to sit right before the
  // scatter region and hold 1024, so everything past the 1024th ran into it and a field's cells rewrote the
  // last droplets into whatever the floats looked like as matrices
  const engine = create_agent_field(bytes);
  engine.reset(47);
  const first = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
  const second = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0x00ff40 }).lastSpawned;
  const emitter = { count: 256, speed: 1, spread: 0.3, gravity: 1, life: 60, period: 60, seed: 5, floor: -16, trail: 3, burst: 0, stretch: 0, phase: 0 };
  assert.equal(engine.emitter({ target: first, ...emitter }).lastError, 0);
  assert.equal(engine.emitter({ target: second, ...emitter, seed: 9 }).lastError, 0);
  assert.equal(engine.scatter({ target: first, resolution: 16, iterations: 4, diffusivity: 0.5, ...box }).lastError, 0);
  const plan = engine.renderPlan();
  const draws = plan.draws.filter((draw) => draw.particleCount > 0);
  assert.deepEqual(draws.map((draw) => draw.particleCount), [1024, 1024]);
  assert.equal(plan.scatters.length, 1);
  assert.equal(plan.scatters[0].cells, 4096);
  for (const draw of draws) {
    const matrices = draw.particleMatrices;
    assert.equal(matrices.length, 1024 * 25);
    for (let item = 0; item < 1024; item += 1) {
      for (const index of [0, 5, 10]) {
        assert.ok(matrices[item * 25 + index] >= 0 && matrices[item * 25 + index] <= 0.0625, `draw ${draw.id} item ${item} scale ${matrices[item * 25 + index]}`);
      }
    }
  }
  // the region ends before the ML input region (laid out for the most entities a world holds, since Protocol 53)
  // and never reaches the scatter region
  const end = engine.exports.particles_address() + engine.exports.particles_length();
  assert.ok(end <= 2752512, `particles end at ${end}`);
  assert.ok(engine.exports.scatter_address() >= end);
});

test("a field carries its volume shading: scattering anisotropy and the key light's march, off by default", () => {
  const engine = create_agent_field(bytes);
  engine.reset(44);
  const id = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
  assert.equal(engine.emitter({ target: id, count: 32, speed: 1, spread: 0, tilt: 0, gravity: 0, life: 60, period: 60, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 }).lastError, 0);
  const field = (extra) => {
    const config = { target: id, resolution: 8, iterations: 4, diffusivity: 0.5, ...box, ...extra };
    const result = engine.scatter(config);
    assert.equal(result.lastError, 0, JSON.stringify(result.diagnostics));
    const sampled = engine.sampleScatter(0)[0];
    const plan = engine.renderAt(0);
    return { ...sampled, plan: plan.scatters[0], state: engine.observe().stateHashHex };
  };
  const plain = field({});
  assert.equal(plain.anisotropy, 0);
  assert.equal(plain.lightSteps, 0);
  assert.deepEqual([plain.plan.anisotropy, plain.plan.lightSteps], [0, 0]);
  // the parameters only shape the volume: the field's cells are the same, so its hash is
  const shaped = field({ anisotropy: 0.6, lightSteps: 8 });
  // Q16.16, so 0.6 comes back as 0.600006
  assert.ok(Math.abs(shaped.anisotropy - 0.6) < 0.0001 && Math.abs(shaped.plan.anisotropy - 0.6) < 0.0001);
  assert.deepEqual([shaped.lightSteps, shaped.plan.lightSteps], [8, 8]);
  assert.equal(shaped.hashHex, plain.hashHex);
  assert.notEqual(shaped.state, plain.state);
  // both ends of both ranges, and the schema's diagnostic naming the key
  assert.equal(engine.scatter({ target: id, resolution: 8, iterations: 4, diffusivity: 0.5, ...box, anisotropy: 1, lightSteps: 16 }).lastError, 0);
  assert.deepEqual([engine.sampleScatter(0)[0].anisotropy, engine.sampleScatter(0)[0].lightSteps], [1, 16]);
  for (const [extra, param] of [[{ anisotropy: 1.5 }, "anisotropy"], [{ anisotropy: -0.1 }, "anisotropy"], [{ lightSteps: 17 }, "lightSteps"], [{ lightSteps: -1 }, "lightSteps"]]) {
    const failed = engine.scatter({ target: id, resolution: 8, iterations: 4, diffusivity: 0.5, ...box, ...extra });
    assert.equal(failed.lastError, -5, JSON.stringify(extra));
    assert.ok(failed.diagnostics.some((entry) => entry.code === "AF202" && entry.param === param), JSON.stringify(failed.diagnostics));
  }
  assert.deepEqual([engine.sampleScatter(0)[0].anisotropy, engine.sampleScatter(0)[0].lightSteps], [1, 16]);
  // the same command sequence on another engine is the same state (the state hash counts commands)
  const build = () => {
    const fresh = create_agent_field(bytes);
    fresh.reset(44);
    const target = fresh.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
    fresh.emitter({ target, count: 32, speed: 1, spread: 0, tilt: 0, gravity: 0, life: 60, period: 60, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
    fresh.scatter({ target, resolution: 8, iterations: 4, diffusivity: 0.5, ...box, anisotropy: 0.6, lightSteps: 8 });
    return fresh.observe().stateHashHex;
  };
  assert.equal(build(), build());
});

// an independent re-statement of the noise-source density recipe over the same
// texture bytes, so the wasm evaluation in sampleScatter is checked against it
const NOISE_SIDE = 48;
const noiseLerp = (a, b, t) => a * (1 - t) + b * t;
function noiseTrilinear(pixels, u, v, w, channel) {
  const px = u * NOISE_SIDE - 0.5;
  const py = v * NOISE_SIDE - 0.5;
  const pz = w * NOISE_SIDE - 0.5;
  const fx = Math.floor(px);
  const fy = Math.floor(py);
  const fz = Math.floor(pz);
  const tx = px - fx;
  const ty = py - fy;
  const tz = pz - fz;
  const wrap = (index) => ((index % NOISE_SIDE) + NOISE_SIDE) % NOISE_SIDE;
  const texel = (x, y, z) => pixels[((z * NOISE_SIDE + y) * NOISE_SIDE + x) * 4 + channel] / 255;
  const ix = wrap(fx);
  const iy = wrap(fy);
  const iz = wrap(fz);
  const jx = wrap(fx + 1);
  const jy = wrap(fy + 1);
  const jz = wrap(fz + 1);
  const x00 = noiseLerp(texel(ix, iy, iz), texel(jx, iy, iz), tx);
  const x10 = noiseLerp(texel(ix, jy, iz), texel(jx, jy, iz), tx);
  const x01 = noiseLerp(texel(ix, iy, jz), texel(jx, iy, jz), tx);
  const x11 = noiseLerp(texel(ix, jy, jz), texel(jx, jy, jz), tx);
  return noiseLerp(noiseLerp(x00, x10, ty), noiseLerp(x01, x11, ty), tz);
}
const noiseSmooth = (low, high, value) => {
  const t = Math.min(1, Math.max(0, (value - low) / (high - low)));
  return t * t * (3 - 2 * t);
};
function noiseDensity(field, x, y, z) {
  const pixels = field.noise.pixels;
  let qx = x * field.frequency + field.offset[0];
  let qy = y * field.frequency + field.offset[1];
  let qz = z * field.frequency;
  if (field.warp > 0) {
    const sx = qx * 0.5 + 13.1;
    const sy = qy * 0.5 + 7.7;
    const sz = qz * 0.5 + 3.3;
    const wx = noiseTrilinear(pixels, sx, sy, sz, 2) * 2 - 1;
    const wy = noiseTrilinear(pixels, sx, sy, sz, 3) * 2 - 1;
    const wz = (wx + wy) * 0.5;
    qx += wx * field.warp * 1.5;
    qy += wy * field.warp * 1.5;
    qz += wz * field.warp * 1.5;
  }
  let sum = 0;
  let weightSum = 0;
  let weight = 1;
  let scale = 1;
  for (let octave = 0; octave < field.octaves; octave += 1) {
    const even = octave % 2 === 0;
    const sx = qx * scale + octave * 0.37;
    const sy = qy * scale + octave * 0.61;
    const sz = qz * scale + octave * 0.23;
    const value = noiseTrilinear(pixels, sx, sy, sz, even ? 0 : 2) * 2 - 1;
    const cell = noiseTrilinear(pixels, sx, sy, sz, even ? 1 : 3);
    sum += ((1 - Math.abs(value)) * 0.35 + cell * 0.65) * weight;
    weightSum += weight;
    weight *= 0.5;
    if (!even) scale *= 2;
  }
  const shape = sum / weightSum;
  const bottom = field.centre.y - field.halfExtent.y;
  const height = 2 * field.halfExtent.y;
  const h = Math.min(1, Math.max(0, (y - bottom) / height));
  const rise = h > 0.3 ? (h - 0.3) * 1.2 : 0;
  let density = Math.min(1, Math.max(0, (shape - (1 - field.coverage) - rise) / 0.2));
  density *= noiseSmooth(0.15, 0.15 + field.baseFeather, h);
  if (field.detail > 0) {
    const erosion = noiseTrilinear(pixels, qx * scale + 5.2, qy * scale + 1.3, qz * scale + 9.7, field.octaves % 2 === 0 ? 1 : 3);
    density = Math.min(1, Math.max(0, density - erosion * field.detail * (0.3 + 0.7 * h)));
  }
  return density * field.densityScale;
}

test("a noise-source field needs no emitter, validates its parameters and matches an independent reference recipe", () => {
  const engine = create_agent_field(bytes);
  engine.reset(77);
  const holder = engine.spawn({ shape: "cube" }).lastSpawned;
  const plain = engine.observe().stateHash;
  const plainPlan = engine.renderPlan().hashHex;
  const base = { target: holder, source: "noise", halfExtent: [4, 1.5, 4] };
  const rejected = [
    { source: "zzz" }, { octaves: 7 }, { octaves: 0 }, { frequency: 17 }, { frequency: 0.01 }, { coverage: 1.5 }, { coverage: -0.1 },
    { detail: 1.5 }, { warp: -1 }, { baseFeather: 0.005 }, { density: 9 }, { scatterOctaves: 5 }, { scatterOctaves: 0 },
    { powder: -0.1 }, { ambientGradient: 1.2 }, { normalShading: 1.2 }, { normalShading: -0.1 }, { rim: 2 }, { receiveShadow: 1.5 }, { receiveShadow: -0.1 }, { castShadow: 1.5 }, { castShadow: -0.1 }, { centre: [15, 0, 0] }, { halfExtent: [0, 1, 1] },
  ];
  for (const bad of rejected) {
    assert.equal(engine.scatter({ ...base, ...bad }).lastError, -5, JSON.stringify(bad));
    assert.equal(engine.observe().stateHash, plain);
  }
  assert.equal(engine.scatter({ ...base, target: 99 }).lastError, -4);
  const spec = { ...base, centre: [0, 0.5, 0], octaves: 4, frequency: 1.5, seed: 5, coverage: 0.55, detail: 0.3, warp: 0.4, baseFeather: 0.12, density: 2, resolution: 12, extinction: 3, emission: 1, anisotropy: 0.5, lightSteps: 6, scatterOctaves: 2, powder: 0.3, ambientGradient: 0.5, normalShading: 0.6, rim: 0.25, receiveShadow: 0.75, castShadow: 0.5 };
  const applied = engine.scatter(spec);
  assert.equal(applied.lastError, 0);
  assert.notEqual(engine.observe().stateHash, plain);
  assert.notEqual(engine.renderPlan().hashHex, plainPlan);
  const fields = engine.sampleScatter(0);
  assert.equal(fields.length, 1);
  const field = fields[0];
  assert.equal(field.source, "noise");
  const near = (actual, expected, tolerance = 1e-4) => Math.abs(actual - expected) <= tolerance;
  assert.deepEqual([field.octaves, field.seed], [4, 5]);
  assert.ok([field.frequency, field.coverage, field.detail, field.warp, field.baseFeather, field.densityScale].every((value, index) => near(value, [1.5, 0.55, 0.3, 0.4, 0.12, 2][index])), JSON.stringify([field.frequency, field.coverage, field.detail, field.warp, field.baseFeather, field.densityScale]));
  assert.deepEqual([field.scatterOctaves, field.lightSteps], [2, 6]);
  assert.ok(near(field.powder, 0.3) && near(field.ambientGradient, 0.5) && near(field.anisotropy, 0.5));
  // the normal shading rides in the record and in the plan's field, in the same units
  assert.ok(near(field.normalShading, 0.6) && near(field.rim, 0.25), `${field.normalShading} ${field.rim}`);
  // and so does the geometry shadow it receives
  assert.ok(near(field.receiveShadow, 0.75), `${field.receiveShadow}`);
  assert.ok(near(field.castShadow, 0.5), `${field.castShadow}`);
  const planned = engine.renderPlan().scatters[0];
  assert.ok(near(planned.normalShading, 0.6) && near(planned.rim, 0.25), `${planned.normalShading} ${planned.rim}`);
  assert.ok(near(planned.receiveShadow, 0.75), `${planned.receiveShadow}`);
  assert.ok(near(planned.castShadow, 0.5), `${planned.castShadow}`);
  assert.deepEqual([field.offset[0], field.offset[1]], [0, 0]);
  assert.match(field.noiseKey, /^[0-9a-f]{16}$/);
  assert.deepEqual([field.noise.width, field.noise.height, field.noise.depth, field.noise.format, field.noise.wrap, field.noise.static], [48, 48, 48, "rgba8", "repeat", true]);
  assert.equal(field.noise.pixels.length, 48 * 48 * 48 * 4);
  assert.equal(field.cells, 12 * 12 * 12);
  const n = 12;
  let worst = 0;
  let mean = 0;
  let filled = 0;
  for (let z = 0; z < n; z += 1) {
    for (let y = 0; y < n; y += 1) {
      for (let x = 0; x < n; x += 1) {
        const cell = (z * n + y) * n + x;
        const px = -4 + (x + 0.5) * (8 / n);
        const py = 0.5 - 1.5 + (y + 0.5) * (3 / n);
        const pz = -4 + (z + 0.5) * (8 / n);
        const expected = noiseDensity(field, px, py, pz);
        const actual = field.data[cell * 10];
        worst = Math.max(worst, Math.abs(actual - expected));
        if (expected > 0) {
          filled += 1;
          mean += expected;
        }
      }
    }
  }
  assert.ok(worst <= 2e-3, `worst density error ${worst}`);
  assert.ok(filled > 100, `only ${filled} filled cells`);
  // the noise texture reaches the plan once per key as a static repeating frame texture
  const plan = engine.renderPlan();
  const noises = plan.frameTextures.filter((texture) => texture.key.startsWith("noise-"));
  assert.equal(noises.length, 1);
  assert.equal(noises[0].key, `noise-${field.noiseKey}`);
  assert.equal(plan.scatters[0].cells, 0);
  assert.deepEqual([plan.scatters[0].source, plan.scatters[0].scatterOctaves], ["noise", 2]);
  // the same seed shares the texture; another seed gets another key
  const twin = create_agent_field(bytes);
  twin.reset(77);
  const other = twin.spawn({ shape: "cube" }).lastSpawned;
  twin.scatter({ ...spec, seed: 6 });
  const otherField = twin.sampleScatter(0)[0];
  assert.notEqual(otherField.noiseKey, field.noiseKey);
  assert.notEqual(otherField.hashHex, field.hashHex);
  // drift through the entity's uv offset moves the sampled field
  const before = Array.from(field.data);
  engine.uvTransform(holder, { scale: { x: 1, y: 1 }, offset: { x: 0.3, y: 0 } });
  const drifted = engine.sampleScatter(0)[0];
  assert.ok(near(drifted.offset[0], 0.3) && near(drifted.offset[1], 0));
  assert.notDeepEqual(Array.from(drifted.data), before);
  assert.equal(drifted.hashHex === field.hashHex, false);
  // the iteration tracks do not apply to a noise field
  assert.equal(engine.track({ id: 1, target: holder, property: "scatterIterations", kind: "keys", length: 60, keys: [[0, 2, 0, 0], [60, 4, 0, 0]] }).lastError, -5);
  // an explicit emitter source is the default and keeps every hash of an emitter scene
  const emitter = create_agent_field(bytes);
  emitter.reset(5);
  const nozzle = emitter.spawn({ shape: "orb" }).lastSpawned;
  emitter.emitter({ target: nozzle, count: 16, speed: 1, gravity: 0, life: 60, period: 60 });
  const implicit = emitter.scatter({ target: nozzle, resolution: 8, iterations: 2, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [1, 1, 1] });
  const implicitHash = emitter.observe().stateHashHex;
  const twinEmitter = create_agent_field(bytes);
  twinEmitter.reset(5);
  const twinNozzle = twinEmitter.spawn({ shape: "orb" }).lastSpawned;
  twinEmitter.emitter({ target: nozzle, count: 16, speed: 1, gravity: 0, life: 60, period: 60 });
  twinEmitter.scatter({ target: twinNozzle, source: "emitter", resolution: 8, iterations: 2, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [1, 1, 1] });
  assert.equal(twinEmitter.observe().stateHashHex, implicitHash);
  assert.equal(implicit.lastError, 0);
  // clearing the field restores the plain hashes
  engine.clearScatter(holder);
  assert.equal(engine.sampleScatter(0).length, 0);
});

// A field that carries a share of itself from one tick to the next is state
// time: its state lives in the simulation, so the engine reaches a tick by
// stepping to it, and a jump one call's budget does not afford is warmed first.
const carried = (engine, carry, extra = {}) => {
  const id = still(engine);
  const result = engine.scatter({ target: id, resolution: 8, iterations: 0, diffusivity: 0.5, operator: "isotropic", ...(carry === undefined ? {} : { carry }), ...box, ...extra });
  assert.equal(result.lastError, 0, JSON.stringify(result.diagnostics));
  return id;
};
const weightOf = (cells, iterations, perStep) => 1 + ABI.simCarryFloor + Math.max(1, Math.floor((ABI.simCarryCells + iterations * perStep) * cells / 4096));
// to a tick in as many slices as the budget takes
const reach = (engine, tick) => {
  let slices = 0;
  let warmed;
  do {
    warmed = engine.warmSimulation(tick);
    assert.equal(warmed.code, 0);
    slices += 1;
    assert.ok(slices < 100000, `warming to ${tick} does not finish`);
  } while (!warmed.done);
  return slices;
};

test("a field that carries is the tick's samples and the part of the tick before it that it keeps, against the closed form", () => {
  const plain = create_agent_field(bytes);
  const half = create_agent_field(bytes);
  const most = create_agent_field(bytes);
  for (const engine of [plain, half, most]) engine.reset(31);
  carried(plain, undefined);
  carried(half, 0.5);
  carried(most, 0.75, { iterations: 4 });
  const expected = [new Float64Array(512), new Float64Array(512)];
  let expectedMass = [0, 0];
  // the samples of one period, and over the period after that what each field
  // holds against what the samples hold
  const period = [];
  const settled = [0, 0];
  let settledSamples = 0;
  for (let tick = 0; tick < 120; tick += 1) {
    const [bare] = plain.sampleScatter(tick);
    const [kept] = half.sampleScatter(tick);
    const [spread] = most.sampleScatter(tick);
    assert.equal(bare.carry, 0);
    assert.equal(kept.carry, 0.5);
    assert.equal(spread.carry, 0.75);
    const samples = density(bare);
    const sampleMass = mass(samples);
    if (tick < 60) {
      period.push(sampleMass);
    } else {
      // the closed form is periodic
      assert.ok(near(sampleMass, period[tick - 60], 1e-9));
      settledSamples += sampleMass;
    }
    // a tick's field is what the last one kept plus the samples it did not keep;
    // cell by cell where the operator does not run, in its mass where it does
    const fields = [kept, spread];
    for (const [index, field] of fields.entries()) {
      const cells = density(field);
      const total = mass(cells);
      if (index === 0) {
        for (let cell = 0; cell < 512; cell += 1) {
          expected[0][cell] = 0.5 * samples[cell] + 0.5 * expected[0][cell];
          assert.ok(near(cells[cell], expected[0][cell], 1e-5 * (1 + Math.abs(expected[0][cell]))), `tick ${tick} cell ${cell}: ${cells[cell]} against ${expected[0][cell]}`);
        }
      }
      expectedMass[index] = (1 - field.carry) * sampleMass + field.carry * expectedMass[index];
      assert.ok(near(total, expectedMass[index], 1e-3 * (1 + expectedMass[index])), `tick ${tick}: ${total} against ${expectedMass[index]}`);
      if (tick >= 60) settled[index] += total;
    }
  }
  // the share decides how long a field remembers and nothing else: over a
  // period of the steady state both hold what the samples hold
  for (const [index, total] of settled.entries()) {
    assert.ok(near(total / 60, settledSamples / 60, 2e-3 * settledSamples / 60), `share ${[0.5, 0.75][index]}: ${total / 60} against ${settledSamples / 60}`);
  }
  assert.ok(settledSamples > 0);
  // and once the samples stop, a tick holds exactly the share of the tick
  // before: a burst whose particles are all gone leaves a field that falls by
  // the share each tick, where the closed form is empty from the first tick
  // without a sample
  const burst = (carry) => {
    const engine = create_agent_field(bytes);
    engine.reset(31);
    const id = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }).lastSpawned;
    assert.equal(engine.emitter({ target: id, count: 32, speed: 0, spread: 0, tilt: 0, gravity: 0, life: 20, period: 600, seed: 5, floor: -16, trail: 0, burst: 1, stretch: 0, phase: 0 }).lastError, 0);
    assert.equal(engine.scatter({ target: id, resolution: 8, iterations: 0, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [4, 4, 4], ...(carry === undefined ? {} : { carry }) }).lastError, 0);
    return engine;
  };
  const gone = burst(undefined);
  const lingering = burst(0.75);
  let last = 0;
  let shape = null;
  for (let tick = 18; tick <= 40; tick += 1) {
    const [bare] = gone.sampleScatter(tick);
    const cells = density(lingering.sampleScatter(tick)[0]);
    const total = mass(cells);
    if (bare.maxDensity === 0) {
      assert.ok(Math.abs(total - 0.75 * last) <= 1e-6 * (1 + last), `tick ${tick}: ${total} against ${0.75 * last}`);
      // every cell falls by the same share: what is left keeps its shape
      for (let cell = 0; cell < 512; cell += 1) {
        assert.ok(near(cells[cell], 0.75 * shape[cell], 1e-5 * (1 + shape[cell])), `tick ${tick} cell ${cell}: ${cells[cell]} against ${0.75 * shape[cell]}`);
      }
    } else {
      assert.ok(total > 0);
    }
    last = total;
    shape = cells;
  }
});

test("a field that carries is state time: the plan says so, a jump beyond one call's budget is warmed in slices, and a seek lands on the same bits", () => {
  const a = create_agent_field(bytes);
  const b = create_agent_field(bytes);
  const far = create_agent_field(bytes);
  for (const engine of [a, b, far]) engine.reset(31);
  carried(a, 0.75, { iterations: 2 });
  carried(b, 0.75, { iterations: 2 });
  carried(far, 0.75, { iterations: 2 });
  // played tick by tick
  let last;
  for (let tick = 0; tick <= 137; tick += 1) last = a.sampleScatter(tick)[0];
  const plan = a.renderAt(137);
  assert.equal(plan.timeMode, "stateful");
  assert.equal(plan.scatters.length, 1);
  assert.equal(plan.scatters[0].carry, 0.75);
  assert.equal(plan.tick, 137);
  const observation = a.observe();
  assert.equal(observation.timeMode, "stateful");
  assert.equal(observation.simActive, true);
  assert.equal(observation.simTick, 137);
  assert.ok(observation.simCheckpoints > 0);
  assert.notEqual(observation.simDigestHex, "0000000000000000");
  assert.equal(observation.simDigestHex, plan.simDigestHex);
  // the weight of a tick, in particle steps, is the field's own: 8^3 cells and two isotropic steps
  const weight = weightOf(512, 2, ABI.simStepIsotropic);
  assert.equal(weight, 34);
  const afforded = Math.floor(ABI.maxSimStepsPerCall / weight);
  assert.equal(afforded, 105);
  // one call does not reach 200 ticks, and it leaves the clock where it was
  assert.throws(() => b.renderAt(200), /AF206/);
  // a sample of a tick that far says the same, and is warmed for the same way
  assert.throws(() => b.sampleScatter(200), /AF206.*warmSimulation first/);
  assert.equal(b.observe().simTick, 0);
  assert.equal(b.observe().simTick, 0);
  const first = b.warmSimulation(200);
  assert.deepEqual([first.code, first.reachedTick, first.targetTick, first.steps, first.done], [0, afforded, 200, afforded, false]);
  const second = b.warmSimulation(200);
  assert.deepEqual([second.reachedTick, second.steps, second.done], [200, 200 - afforded, true]);
  assert.equal(b.renderAt(200).simDigestHex, second.digestHex);
  // back from the checkpoint nearest below: the same bits the played run holds
  // (the steps the seek took, read before a sample of the same tick reports its own)
  const sought = b.renderAt(137);
  assert.equal(b.observe().simStepsLast, 7);
  assert.equal(sought.simDigestHex, plan.simDigestHex);
  assert.equal(b.sampleScatter(137)[0].hashHex, last.hashHex);
  // a fresh engine that seeks straight there through slices holds them too
  assert.equal(reach(far, 137), 2);
  assert.equal(far.sampleScatter(137)[0].hashHex, last.hashHex);
  assert.equal(far.renderAt(137).snapshotHashHex, plan.snapshotHashHex);
  // a heavy field costs a tick more than one call affords several of: 16^3,
  // sixteen advect steps, and warming takes one tick a call
  const heavy = create_agent_field(bytes);
  heavy.reset(31);
  carried(heavy, 0.9, { resolution: 16, iterations: 16, operator: "advect", halfExtent: [2, 2, 2] });
  const heavyWeight = weightOf(4096, 16, ABI.simStepAdvect);
  assert.equal(heavyWeight, 1 + ABI.simCarryFloor + ABI.simCarryCells + 16 * ABI.simStepAdvect);
  const slice = heavy.warmSimulation(3);
  assert.deepEqual([slice.code, slice.reachedTick, slice.steps, slice.done], [0, 1, 1, false]);
  // a smaller budget buys less, never nothing
  const small = heavy.warmSimulation(3, 1);
  assert.deepEqual([small.reachedTick, small.steps, small.done], [2, 1, false]);
  // a still of a tick one call does not reach is refused the same way, and
  // answers once warmed
  const stills = [];
  b.setRenderer({
    ensureInstallation: (manifest) => ({ id: `carry-${manifest.revision}`, revision: manifest.revision, hash: manifest.hashHex, capacity: 0 }),
    renderStill: (plan) => stills.push(plan.tick),
  });
  assert.throws(() => b.still({ tick: 300 }), /AF206/);
  assert.deepEqual(stills, []);
  reach(b, 300);
  assert.equal(b.still({ tick: 300 }).lastError, 0);
  assert.deepEqual(stills, [300]);
});

test("carry is validated where it is read: its range, its source, the hashes it joins and a rollback", () => {
  const engine = create_agent_field(bytes);
  const implicit = create_agent_field(bytes);
  const explicit = create_agent_field(bytes);
  for (const field of [engine, implicit, explicit]) field.reset(31);
  const id = carried(engine, 0.5);
  const set = (target, carry) => engine.scatter({ target, resolution: 8, iterations: 0, diffusivity: 0.5, carry, ...box });
  for (const carry of [1, 1.5, -0.25]) {
    const result = set(id, carry);
    assert.equal(result.lastError, -5);
    assert.ok(result.diagnostics.some((entry) => entry.code === "AF202" && entry.param === "carry"), JSON.stringify(result.diagnostics));
  }
  // a refused share leaves the field as it was
  assert.equal(engine.sampleScatter(0)[0].carry, 0.5);
  // a recipe has nothing to carry
  const recipe = engine.scatter({ target: id, source: "noise", resolution: 8, carry: 0.5, ...box });
  assert.equal(recipe.lastError, -5);
  assert.equal(engine.sampleScatter(0)[0].carry, 0.5);
  carried(implicit, undefined);
  carried(explicit, 0);
  // an explicit zero is the default: the same hashes, and time is still analytic
  assert.equal(implicit.observe().stateHashHex, explicit.observe().stateHashHex);
  assert.equal(explicit.observe().timeMode, "analytic");
  assert.equal(explicit.sampleScatter(0)[0].carry, 0);
  // the share joins the state hash only where there is one
  assert.notEqual(engine.observe().stateHashHex, implicit.observe().stateHashHex);
  const carriedHash = engine.observe().stateHashHex;
  // a failed transaction rolls it back with everything else
  assert.throws(() => engine.transact(() => {
    set(id, 0.9);
    engine.delete(999);
  }));
  assert.equal(engine.observe().stateHashHex, carriedHash);
  assert.equal(engine.sampleScatter(0)[0].carry, 0.5);
  // a staged revision carries its own share, and a rollback takes it back
  assert.equal(engine.beginRevision(), 0);
  assert.equal(set(id, 0.25).lastError, 0);
  assert.equal(engine.sampleScatter(0)[0].carry, 0.25);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.sampleScatter(0)[0].carry, 0.5);
  assert.equal(engine.observe().stateHashHex, carriedHash);
});

test("a field that carries follows colliding particles onto a floor, and what a frame draws moves with them", () => {
  const build = () => {
    const engine = create_agent_field(bytes);
    engine.reset(1);
    const floor = engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [4, 0.5, 4], color: 0x808080 }).lastSpawned;
    assert.equal(engine.collider({ target: floor, kind: "box", isStatic: true }).lastError, 0);
    const drop = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.0625, 0.0625, 0.0625], color: 0xffffff }).lastSpawned;
    const emitter = engine.emitter({ target: drop, count: 8, speed: 0, spread: 0, tilt: 0, gravity: 10, life: 600, period: 600, seed: 7, floor: -16, trail: 0, burst: 1, stretch: 0, phase: 0, collide: true });
    assert.equal(emitter.lastError, 0);
    const field = engine.scatter({ target: drop, resolution: 8, iterations: 0, diffusivity: 0.5, centre: [0, 1, 0], halfExtent: [3, 3, 3], carry: 0.75 });
    assert.equal(field.lastError, 0);
    return engine;
  };
  // the field's centre of mass in y: the box runs from -2 to 4, eight cells tall
  const centroid = (field) => {
    let weight = 0;
    let moment = 0;
    for (let cell = 0; cell < field.cells; cell += 1) {
      const value = field.data[cell * CHANNELS];
      moment += value * (-2 + (Math.floor(cell / 8) % 8 + 0.5) * 0.75);
      weight += value;
    }
    return moment / weight;
  };
  const engine = build();
  const twin = build();
  const high = centroid(engine.sampleScatter(10)[0]);
  reach(engine, 300);
  const late = engine.sampleScatter(300)[0];
  const low = centroid(late);
  // the particles fell about two units and came to rest, and the field went with them
  assert.ok(low < high - 1.5, `${low} against ${high}`);
  assert.ok(low > -0.2 && low < 0.6, String(low));
  // the same place by another road: a seek back and forward again
  reach(twin, 300);
  assert.equal(twin.sampleScatter(300)[0].hashHex, late.hashHex);
  engine.sampleScatter(60);
  reach(engine, 300);
  assert.equal(engine.sampleScatter(300)[0].hashHex, late.hashHex);
  // the plan at two ticks is two plans: particles and field are in the snapshot hash
  const early = twin.renderAt(60);
  reach(twin, 300);
  const settled = twin.renderAt(300);
  assert.equal(early.timeMode, "stateful");
  assert.notEqual(early.snapshotHashHex, settled.snapshotHashHex);
  assert.notEqual(early.simDigestHex, settled.simDigestHex);
  assert.equal(twin.renderAt(300).snapshotHashHex, settled.snapshotHashHex);
  // and a pushed mesh on top of it is mixed time
  const plane = twin.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 1, segmentsZ: 1 });
  twin.spawnMesh({ meshId: plane.id, position: [0, 0.25, 0] });
  const vertices = twin.installManifest().meshes.find((mesh) => mesh.id === plane.id).vertices.slice();
  vertices[1] += 0.25;
  assert.equal(twin.updateMesh(plane.id, vertices), 0);
  assert.equal(twin.renderPlan().timeMode, "mixed");
});

test("a field says whether it repeats: a still closed-form emitter's does, and one that moves, collides, carries or runs a period too long to remember does not", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  const id = still(engine);
  const field = { target: id, resolution: 8, iterations: 4, diffusivity: 0.5, ...box };
  assert.equal(engine.scatter(field).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, true, "still, closed-form, a period that fits");
  // a track on the emitter: even one that holds it where it is
  assert.equal(engine.track({ id: 1, target: id, property: "position", kind: "keys", keys: [[0, 0, 0, 0], [60, 0, 0, 0]], interp: "linear", length: 60 }).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, false, "under a track");
  assert.equal(engine.clearTrack(1).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, true, "the track cleared");
  // carried: the field is state time
  assert.equal(engine.scatter({ ...field, carry: 0.5 }).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, false, "carried");
  assert.equal(engine.scatter(field).lastError, 0);
  // a colliding emitter: where its particles stand is the simulation's to say
  const flight = { target: id, count: 16, speed: 1, spread: 0, tilt: 0, gravity: 1, life: 60, period: 60, seed: 5, floor: -16 };
  assert.equal(engine.emitter({ ...flight, collide: true }).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, false, "colliding");
  assert.equal(engine.emitter(flight).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, true, "closed-form again");
  // a period too long for every phase to be remembered (eight cells to a side: 5 120 words a phase)
  assert.equal(engine.emitter({ ...flight, period: 2000 }).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, false, "a period of 2 000 ticks");
  assert.equal(engine.emitter({ ...flight, period: 819 }).lastError, 0);
  assert.equal(engine.sampleScatter(3)[0].repeats, true, "819 phases fit");
  // a noise field is a function of position
  const noise = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xffffff }).lastSpawned;
  assert.equal(engine.scatter({ target: noise, source: "noise", seed: 3, resolution: 8, ...box }).lastError, 0);
  assert.equal(engine.sampleScatter(3).find((held) => held.id === noise).repeats, false, "noise");
});

test("the density of a noise field at a point is what its grid reads at that point, bit for bit", () => {
  const engine = create_agent_field(bytes);
  engine.reset(97);
  const holder = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.02, 0.02, 0.02], color: 0xffffff }).lastSpawned;
  engine.opacity(holder, 0);
  const made = engine.scatter({
    target: holder,
    source: "noise",
    resolution: 16,
    octaves: 4,
    frequency: 0.22,
    seed: 17,
    coverage: 0.8,
    detail: 0.2,
    warp: 0.15,
    baseFeather: 0.15,
    density: 0.45,
    centre: [0, 0, 0],
    halfExtent: [1, 1, 1],
    extinction: 1.0,
    emission: 1,
    edgeFade: 0.1,
  });
  assert.equal(made.lastError, 0, JSON.stringify(made.diagnostics));
  // a box two units wide in sixteen cells: every centre is exact in single
  // precision, so the place asked for is the place the grid was read at
  const step = 2 / 16;
  const centres = (field) => {
    let read = 0;
    let lit = 0;
    for (let z = 0; z < 16; z += 1) {
      for (let y = 0; y < 16; y += 1) {
        for (let x = 0; x < 16; x += 1) {
          const cell = (z * 16 + y) * 16 + x;
          const at = engine.exports.scatter_density(0, 0, -1 + (x + 0.5) * step, -1 + (y + 0.5) * step, -1 + (z + 0.5) * step);
          const expected = field.data[cell * 10];
          assert.ok(Object.is(at, expected), `cell ${cell}: ${at} against ${expected}`);
          read += 1;
          if (expected > 0) lit += 1;
        }
      }
    }
    return { read, lit };
  };
  const grid = centres(engine.sampleScatter(0)[0]);
  // the comparison read every cell, and a third of the box has some density in it
  assert.equal(grid.read, 4096);
  assert.ok(grid.lit > 1000, `cells with density: ${grid.lit}`);

  // the recipe reads the entity's offset as the grid does
  engine.uvTransform(holder, { scale: [1, 1], offset: [0.25, -0.15] });
  const drifted = centres(engine.sampleScatter(0)[0]);
  assert.ok(drifted.lit > 500, `cells with density: ${drifted.lit}`);

  // zero is what there is no noise field's to answer
  assert.equal(engine.exports.scatter_density(0, 1, 0, 0, 0), 0);
  assert.equal(engine.exports.scatter_density(0, -1, 0, 0, 0), 0);
  // one past the tick limit
  assert.equal(engine.exports.scatter_density(5_184_001, 0, 0, 0, 0), 0);
  // a tick of -1 is the current one
  assert.equal(engine.exports.scatter_density(-1, 0, -1 + 0.5 * step, -1 + 0.5 * step, -1 + 0.5 * step), engine.exports.scatter_density(0, 0, -1 + 0.5 * step, -1 + 0.5 * step, -1 + 0.5 * step));
  // a field read from an emitter is not one
  const plume = engine.spawn({ shape: "orb", position: [3, 0, 0], scale: [0.0625, 0.0625, 0.0625], color: 0xffffff }).lastSpawned;
  assert.equal(engine.emitter({ target: plume, count: 8, speed: 1, spread: 0.2, life: 60, period: 120, seed: 5 }).lastError, 0);
  assert.equal(engine.scatter({ target: plume, resolution: 8, centre: [3, 0, 0], halfExtent: [0.5, 0.5, 0.5] }).lastError, 0);
  assert.equal(engine.sampleScatter(0).length, 2);
  assert.equal(engine.exports.scatter_density(0, 1, 3, 0, 0), 0);
  engine.clearScatter(holder);
  assert.equal(engine.exports.scatter_density(0, 0, 0, 0, 0), 0);
});
