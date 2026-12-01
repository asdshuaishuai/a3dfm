import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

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
  // the region ends before the ML input region and never reaches the scatter region
  const end = engine.exports.particles_address() + engine.exports.particles_length();
  assert.ok(end <= 1572864, `particles end at ${end}`);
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
