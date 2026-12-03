import test from "node:test";
import assert from "node:assert/strict";
import { build_instance_groups,
  create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, near } from "./helpers.mjs";

test("tracks sample deterministically on integer ticks and reach the frame plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5] });
  assert.equal(engine.observe().tick, 0);
  assert.equal(engine.observe().trackCount, 0);
  assert.equal(engine.tickRate(), 60);
  const keys = [[0, 0, 0.5, 0], [60, 2, 0.5, 0], [120, 2, 0.5, 2]];
  assert.equal(engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "keys", mode: "clamp", interp: "linear", length: 120, keys }).lastError, 0);
  const observation = engine.observe();
  assert.equal(observation.trackCount, 1);
  assert.equal(observation.lastError, 0);
  const at = (tick) => engine.renderAt(tick).draws[0].position;
  assert.deepEqual([at(0).x, at(0).z], [0, 0]);
  assert.deepEqual([at(30).x, at(30).z], [1, 0]);
  assert.deepEqual([at(90).x, at(90).z], [2, 1]);
  assert.deepEqual([at(120).x, at(120).z], [2, 2]);
  assert.deepEqual([at(9_000).x, at(9_000).z], [2, 2]);
  const zero = engine.renderAt(0);
  const sixty = engine.renderAt(60);
  assert.equal(zero.tick, 0);
  assert.equal(zero.tickRate, 60);
  assert.notEqual(zero.snapshotHashHex, sixty.snapshotHashHex);
  assert.notEqual(zero.hashHex, sixty.hashHex);
  assert.equal(zero.installHashHex, sixty.installHashHex);
  assert.equal(engine.observe().entities[0].position.x, 0);
  const replay = create_agent_field(bytes);
  replay.reset(1);
  const twin = replay.spawn({ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5] });
  replay.track({ id: 1, target: twin.lastSpawned, property: "position", kind: "keys", mode: "clamp", interp: "linear", length: 120, keys });
  assert.equal(replay.renderAt(37).hashHex, engine.renderAt(37).hashHex);
  assert.equal(replay.renderAt(37).snapshotHashHex, engine.renderAt(37).snapshotHashHex);
  assert.equal(engine.renderAt(37).snapshotHashHex, replay.renderAt(37).snapshotHashHex);
  assert.notEqual(replay.renderAt(38).snapshotHashHex, replay.renderAt(37).snapshotHashHex);
});

test("orbit tracks follow ellipses and loop modes wrap time", () => {
  const engine = create_agent_field(bytes);
  engine.reset(2);
  const orb = engine.spawn({ shape: "orb" });
  assert.equal(engine.track({ id: 3, target: orb.lastSpawned, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 0.5, 0], radii: [2, 1], period: 240, yaw: 0 }).lastError, 0);
  const near = (actual, expected, tolerance = 0.002) => assert.ok(Math.abs(actual - expected) <= tolerance, `${actual} != ${expected}`);
  near(engine.renderAt(0).draws[0].position.x, 2);
  near(engine.renderAt(60).draws[0].position.z, 1);
  near(engine.renderAt(120).draws[0].position.x, -2);
  near(engine.renderAt(240).draws[0].position.x, 2);
  near(engine.renderAt(90).draws[0].position.x, -Math.SQRT2);
  near(engine.renderAt(90).draws[0].position.z, Math.SQRT1_2);
  const samples = engine.sampleTracks(60);
  assert.equal(samples.length, 1);
  assert.equal(samples[0].id, 3);
  assert.equal(samples[0].target, orb.lastSpawned);
  assert.equal(samples[0].property, "position");
  assert.equal(samples[0].kind, "orbit");
  assert.equal(samples[0].local, 60);
  assert.equal(samples[0].loop, 0);
  near(samples[0].velocity.x, -2 * Math.PI * 2 / 4, 0.02);
  near(samples[0].velocity.z, 0, 0.02);
  assert.equal(engine.sampleTracks(240)[0].loop, 1);
  assert.deepEqual(engine.sampleTracks(5).map((sample) => sample.id), [3]);
});

test("world tracks move the camera and light and tracks are validated atomically", () => {
  const engine = create_agent_field(bytes);
  engine.reset(3);
  const orb = engine.spawn({ shape: "orb", position: [3, 0.5, 0] });
  const before = engine.observe().stateHashHex;
  assert.equal(engine.track({ id: 1, target: 99, property: "position", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 0, 0]] }).lastError, -4);
  assert.equal(engine.track({ id: 1, target: orb.lastSpawned, property: "colour", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 0, 0]] }).lastError, -2);
  assert.equal(engine.track({ id: 1, target: orb.lastSpawned, property: "opacity", kind: "orbit", mode: "loop", length: 60, centre: [0, 0, 0], radii: [1, 1], period: 60 }).lastError, -5);
  assert.equal(engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "keys", mode: "clamp", length: 60, keys: [[30, 0, 0, 0], [10, 1, 0, 0]] }).lastError, -5);
  assert.equal(engine.track({ id: 1, target: orb.lastSpawned, property: "scale", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 1, 1]] }).lastError, -5);
  assert.equal(engine.track({ id: 0, target: orb.lastSpawned, property: "position", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 0, 0]] }).lastError, -5);
  assert.equal(engine.track({ id: 1, target: orb.lastSpawned, property: "cameraPosition", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 0, 0]] }).lastError, -5);
  assert.equal(engine.observe().stateHashHex, before);
  assert.equal(engine.observe().trackCount, 0);
  assert.equal(engine.track({ id: 2, target: 0, property: "cameraPosition", kind: "keys", mode: "clamp", interp: "smooth", length: 60, keys: [[0, 6, 4, 8], [60, 0, 9, 0]] }).lastError, 0);
  assert.equal(engine.track({ id: 5, target: 0, property: "lightPosition", kind: "orbit", mode: "loop", length: 120, centre: [0, 6, 0], radii: [4, 0], period: 120 }).lastError, 0);
  assert.equal(engine.track({ id: 7, target: orb.lastSpawned, property: "opacity", kind: "keys", mode: "pingpong", length: 60, offset: 15, keys: [[0, 1, 0, 0], [60, 0.25, 0, 0]] }).lastError, 0);
  assert.equal(engine.observe().trackCount, 3);
  const plan = engine.renderAt(30);
  assert.ok(Math.abs(plan.camera.position.x - 3) < 0.001 && Math.abs(plan.camera.position.y - 6.5) < 0.001 && Math.abs(plan.camera.position.z - 4) < 0.001, "camera eased to its midpoint");
  // A flat orbit swings along x only: a quarter period in, the light sits over the centre.
  assert.ok(Math.abs(plan.light.position.x) < 0.002 && Math.abs(plan.light.position.z) < 0.002 && Math.abs(plan.light.position.y - 6) < 0.002, "light reached the quarter of its orbit");
  assert.ok(Math.abs(engine.renderAt(0).light.position.x - 4) < 0.002);
  // The 15 tick offset moves the start of the opacity track to tick 15.
  assert.ok(Math.abs(plan.draws[0].opacity - 0.8125) < 0.001, "offset shifts the pingpong track");
  assert.ok(Math.abs(engine.renderAt(15).draws[0].opacity - 1) < 0.001);
  assert.ok(Math.abs(engine.renderAt(45).draws[0].opacity - 0.625) < 0.001);
  assert.notEqual(engine.installManifest().hashHex, create_agent_field(bytes).installManifest().hashHex);
  assert.equal(engine.delete(orb.lastSpawned).lastError, -7);
  assert.equal(engine.clearTrack(7).lastError, 0);
  assert.equal(engine.clearTrack(7).lastError, -4);
  assert.equal(engine.delete(orb.lastSpawned).lastError, 0);
  assert.equal(engine.observe().trackCount, 2);
  engine.beginRevision();
  engine.track({ id: 9, target: 0, property: "cameraTarget", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 0, 0]] });
  assert.equal(engine.observeActive().trackCount, 3);
  assert.equal(engine.observeActive().staged, true);
  engine.rollbackRevision();
  assert.equal(engine.observe().trackCount, 2);
});

test("picking follows the evaluated tick, invalid ticks are rejected and reset rewinds time", () => {
  const engine = create_agent_field(bytes);
  engine.reset(4);
  const orb = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.5, 0.5, 0.5] });
  engine.camera([0, 0, 6], [0, 0, 0]);
  engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 0, 0], [60, 4, 0, 0]] });
  assert.equal(engine.query(384, 240).id, orb.lastSpawned);
  engine.renderAt(60);
  assert.equal(engine.query(384, 240).id, 0);
  // x = 4 seen from z = 6 with focal 1.35 and aspect 1.6 lands on pixel 600.
  assert.equal(engine.query(600, 240).id, orb.lastSpawned);
  assert.equal(engine.query(384, 240).id, 0);
  assert.equal(engine.tick(), 60);
  assert.throws(() => engine.renderAt(-1), /Invalid tick/);
  assert.throws(() => engine.renderAt(5_184_001), /Invalid tick/);
  assert.equal(engine.tick(), 60);
  assert.equal(engine.reset(4).tick, 0);
  assert.equal(engine.observe().trackCount, 0);
  assert.deepEqual(engine.sampleTracks(0), []);
});

test("emitters turn one entity into a batch of deterministic particle instances", () => {
  const build = (engine) => {
    engine.reset(1);
    const drop = engine.buildMesh({ kind: "sphere", radius: 1, segments: 8, rings: 4 });
    const mist = engine.spawnMesh({ meshId: drop.id, position: [0, 2, 0], scale: [0.05, 0.05, 0.05], color: 0xe4eef2 });
    assert.equal(engine.emitter({ target: mist.lastSpawned, count: 48, speed: 2, spread: 0.4, tilt: 0.2, gravity: 6, life: 60, period: 120, seed: 4 }).lastError, 0);
    return mist.lastSpawned;
  };
  const engine = create_agent_field(bytes);
  const id = build(engine);
  const plan = engine.renderAt(30);
  const draw = plan.draws.find((entry) => entry.id === id);
  assert.equal(draw.particleCount, 48);
  assert.equal(draw.particleMatrices.length, 48 * 25);
  assert.equal(build_instance_groups(plan).length, 1);
  // the emitter entity itself is not drawn: only its 48 particles are
  assert.equal(plan.triangles, 48 * 48);
  assert.equal(engine.renderAt(30).snapshotHashHex, plan.snapshotHashHex);
  assert.notEqual(engine.renderAt(31).snapshotHashHex, plan.snapshotHashHex);
  const replay = create_agent_field(bytes);
  build(replay);
  const twin = replay.renderAt(30);
  assert.equal(twin.snapshotHashHex, plan.snapshotHashHex);
  assert.equal(twin.hashHex, plan.hashHex);
  assert.deepEqual(Array.from(twin.draws[0].particleMatrices.slice(0, 25)), Array.from(draw.particleMatrices.slice(0, 25)));
  const translation = (matrix, particle) => Array.from(matrix.slice(particle * 25 + 12, particle * 25 + 15));
  const first = translation(draw.particleMatrices, 0);
  const last = translation(draw.particleMatrices, 47);
  assert.ok(Math.abs(first[1] - 2) < 2.2 && Math.abs(last[1] - 2) < 2.2, "particles stay near their origin");
  const scale = (matrix, particle) => matrix[particle * 25];
  assert.ok(scale(draw.particleMatrices, 0) >= 0 && scale(draw.particleMatrices, 0) <= 0.05);
  assert.equal(engine.emitter({ target: 99, count: 8 }).lastError, -4);
  assert.equal(engine.emitter({ target: id, count: 0 }).lastError, -5);
  assert.equal(engine.emitter({ target: id, count: 8, life: 90, period: 60 }).lastError, -5);
  assert.equal(engine.emitter({ target: id, count: 257 }).lastError, -5);
  assert.equal(engine.emitter({ target: id, count: 257, floor: 17 }).lastError, -5);
  assert.equal(engine.emitter({ target: id, count: 48, speed: 2, spread: 0.4, tilt: 0.2, gravity: 6, life: 60, period: 120, seed: 4, floor: 2.5 }).lastError, 0);
  assert.equal(engine.emitter({ target: id, count: 8, trail: 4 }).lastError, -5);
  // trails add one ghost instance per earlier tick after each particle
  assert.equal(engine.emitter({ target: id, count: 8, speed: 2, spread: 0.4, tilt: 0.2, gravity: 6, life: 60, period: 120, seed: 4, trail: 2 }).lastError, 0);
  const trailed = engine.renderAt(30).draws.find((entry) => entry.id === id);
  assert.equal(trailed.particleCount, 24);
  assert.equal(trailed.particleMatrices.length, 24 * 25);
  assert.ok(trailed.particleMatrices[0] >= trailed.particleMatrices[25]);
  assert.equal(engine.renderPlan().triangles, 24 * 48);
  // a floor above the origin kills every droplet
  assert.equal(engine.renderAt(30).draws.find((entry) => entry.id === id).particleMatrices[0], 0);
  assert.equal(engine.delete(id).lastError, -7);
  assert.equal(engine.clearEmitter(id).lastError, 0);
  assert.equal(engine.clearEmitter(id).lastError, -4);
  assert.equal(engine.renderPlan().draws[0].particleCount, 0);
  assert.equal(engine.delete(id).lastError, 0);
});

test("uv offset tracks scroll textures without touching geometry", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const quad = engine.spawn({ shape: "cube" });
  engine.track({ id: 1, target: quad.lastSpawned, property: "uvOffset", kind: "keys", mode: "loop", length: 60, keys: [[0, 0, 0, 0], [60, 1, 0.5, 0]] });
  assert.deepEqual([engine.renderAt(0).draws[0].uvOffset.x, engine.renderAt(0).draws[0].uvOffset.y], [0, 0]);
  assert.ok(Math.abs(engine.renderAt(30).draws[0].uvOffset.x - 0.5) < 0.001 && Math.abs(engine.renderAt(30).draws[0].uvOffset.y - 0.25) < 0.001);
  assert.deepEqual(engine.renderAt(60).draws[0].model.slice(0, 4), engine.renderAt(0).draws[0].model.slice(0, 4));
  assert.notEqual(engine.renderAt(30).snapshotHashHex, engine.renderAt(0).snapshotHashHex);
  assert.equal(engine.track({ id: 2, target: quad.lastSpawned, property: "uvOffset", kind: "keys", mode: "loop", length: 60, keys: [[0, 40, 0, 0]] }).lastError, -5);
});

test("emitter bursts cluster births after a delay and stretch tilts the droplet matrices", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const drop = engine.spawn({ shape: "orb", scale: [0.01, 0.01, 0.01] });
  const target = drop.lastSpawned;
  assert.equal(engine.emitter({ target, count: 16, speed: 1, life: 30, period: 120, seed: 2, burst: 200 }).lastError, -5);
  assert.equal(engine.emitter({ target, count: 16, speed: 1, life: 30, period: 120, seed: 2, burst: 20, phase: 200 }).lastError, -5);
  assert.equal(engine.emitter({ target, count: 16, speed: 1, life: 30, period: 120, seed: 2, stretch: 1.5 }).lastError, -5);
  assert.equal(engine.observe().trackCount, 0);
  assert.equal(engine.emitter({ target, count: 16, speed: 1, spread: 0.3, life: 30, period: 120, seed: 2, burst: 20, stretch: 0.6, phase: 8 }).lastError, 0);
  const alive = (tick) => {
    engine.renderAt(tick);
    const draw = engine.renderPlan().draws.find((entry) => entry.id === target);
    let count = 0;
    let tilted = 0;
    for (let item = 0; item < draw.particleCount; item += 1) {
      const base = item * 25;
      if (draw.particleMatrices[base] > 0) {
        count += 1;
        if (Math.abs(draw.particleMatrices[base + 1]) > 0.000001) tilted += 1;
      }
    }
    return { count, tilted };
  };
  assert.deepEqual(alive(3), { count: 0, tilted: 0 });
  const burst = alive(30);
  assert.equal(burst.count, 16, `alive ${burst.count}`);
  assert.ok(burst.tilted > 6, `tilted ${burst.tilted}`);
  assert.equal(alive(70).count, 0);
});

test("spring and noise tracks are procedural time and material properties can be tracked", () => {
  const engine = create_agent_field(bytes);
  engine.reset(24);
  const flap = engine.spawn({ shape: "cube", scale: [0.25, 0.25, 0.25] }).lastSpawned;
  const plain = engine.observe().stateHashHex;
  assert.equal(engine.track({ id: 1, target: flap, property: "rotation", kind: "spring", length: 120, from: [0, 0, 0], to: [0, 1, 0], omega: 16, damping: 0.5 }).lastError, 0);
  assert.equal(engine.track({ id: 2, target: flap, property: "rotation", kind: "spring", length: 120, from: [0, 0, 0], to: [0, 1, 0], omega: 0, damping: 0.5 }).lastError, -5);
  assert.equal(engine.track({ id: 2, target: flap, property: "rotation", kind: "lissajous", length: 120 }).lastError, -2);
  assert.notEqual(engine.observe().stateHashHex, plain);
  const yaw = (tick) => { engine.renderAt(tick); return engine.renderPlan().draws.find((draw) => draw.id === flap).rotation.y; };
  let peak = 0;
  for (let tick = 1; tick <= 60; tick += 1) peak = Math.max(peak, yaw(tick));
  assert.ok(peak > 1.1 && peak < 1.25, `peak ${peak}`);
  assert.ok(Math.abs(yaw(120) - 1) < 0.02, `settled ${yaw(120)}`);
  assert.equal(engine.sampleTracks(9)[0].kind, "spring");
  const mote = engine.spawn({ shape: "orb", scale: [0.1, 0.1, 0.1] }).lastSpawned;
  assert.equal(engine.track({ id: 3, target: mote, property: "position", kind: "noise", length: 240, base: [0, 0, 0], amplitude: [1, 0.5, 0.25], frequency: 1, octaves: 2, seed: 7 }).lastError, 0);
  assert.equal(engine.track({ id: 4, target: mote, property: "position", kind: "noise", length: 240, base: [0, 0, 0], amplitude: [1, 0.5, 0.25], frequency: 1, octaves: 5, seed: 7 }).lastError, -5);
  let travelled = 0;
  let previous = null;
  for (let tick = 0; tick <= 60; tick += 1) {
    engine.renderAt(tick);
    const draw = engine.renderPlan().draws.find((entry) => entry.id === mote);
    if (previous !== null && (draw.position.x !== previous.x || draw.position.z !== previous.z)) travelled += 1;
    previous = draw.position;
  }
  assert.ok(travelled > 50, `travelled ${travelled}`);
  // material properties ride the same track structure
  const pane = engine.spawn({ shape: "cube", scale: [0.5, 0.5, 0.125] }).lastSpawned;
  assert.equal(engine.track({ id: 5, target: pane, property: "roughness", kind: "keys", length: 60, keys: [[0, 0.1, 0, 0], [60, 1, 0, 0]] }).lastError, 0);
  assert.equal(engine.track({ id: 6, target: pane, property: "roughness", kind: "keys", length: 60, keys: [[0, 1.5, 0, 0], [60, 1, 0, 0]] }).lastError, -5);
  assert.equal(engine.track({ id: 6, target: pane, property: "color", kind: "keys", length: 60, keys: [[0, 1, 0, 0], [60, 0, 0, 1]] }).lastError, 0);
  const material = (tick) => { engine.renderAt(tick); return engine.renderPlan().draws.find((draw) => draw.id === pane); };
  assert.ok(Math.abs(material(0).roughness - 0.1) < 0.0001);
  assert.ok(Math.abs(material(30).roughness - 0.55) < 0.0001);
  assert.equal(material(30).color, "#800080");
  assert.equal(material(60).color.toUpperCase(), "#0000FF");
});

test("relative tracks add to the absolute result and jets remember their launch pose", () => {
  const engine = create_agent_field(bytes);
  engine.reset(25);
  const orb = engine.spawn({ shape: "orb", position: [1, 0.5, 0], scale: [0.2, 0.2, 0.2] }).lastSpawned;
  engine.track({ id: 1, target: orb, property: "position", kind: "keys", length: 60, keys: [[0, 1, 0.5, 0], [60, 3, 0.5, 0]] });
  engine.track({ id: 2, target: orb, property: "position", kind: "noise", relative: true, length: 60, base: [0, 0, 0], amplitude: [0.05, 0.05, 0], frequency: 2, octaves: 1, seed: 5 });
  const samples = engine.sampleTracks(30);
  assert.equal(samples.find((track) => track.id === 2).relative, true);
  assert.equal(samples.find((track) => track.id === 1).relative, false);
  const offset = samples.find((track) => track.id === 2).value;
  engine.renderAt(30);
  const midway = engine.renderPlan().draws.find((draw) => draw.id === orb).position;
  assert.ok(Math.abs(midway.x - (2 + offset.x)) < 0.0001 && Math.abs(midway.y - (0.5 + offset.y)) < 0.0001, JSON.stringify(midway));
  // a relative offset may be negative where an absolute value may not
  engine.track({ id: 3, target: orb, property: "scale", kind: "keys", relative: true, length: 60, keys: [[0, -0.5, -0.15, -0.5], [60, -0.5, -0.15, -0.5]] });
  assert.equal(engine.track({ id: 4, target: orb, property: "scale", kind: "keys", length: 60, keys: [[0, -0.5, -0.5, -0.5], [60, -0.5, -0.5, -0.5]] }).lastError, -5);
  const draw = engine.renderAt(30).draws.find((entry) => entry.id === orb);
  assert.ok(draw.scale.x > 0 && draw.scale.x < 0.001, `scale ${draw.scale.x} is clamped to the smallest scale`);
  assert.ok(Math.abs(draw.scale.y - 0.05) < 0.0001, `scale ${draw.scale.y}`);
  const twin = create_agent_field(bytes);
  twin.reset(25);
  const twinOrb = twin.spawn({ shape: "orb", position: [1, 0.5, 0], scale: [0.2, 0.2, 0.2] }).lastSpawned;
  twin.track({ id: 1, target: twinOrb, property: "position", kind: "keys", length: 60, keys: [[0, 1, 0.5, 0], [60, 3, 0.5, 0]] });
  twin.track({ id: 2, target: twinOrb, property: "position", kind: "noise", relative: true, length: 60, base: [0, 0, 0], amplitude: [0.05, 0.05, 0], frequency: 2, octaves: 1, seed: 5 });
  twin.track({ id: 3, target: twinOrb, property: "scale", kind: "keys", relative: true, length: 60, keys: [[0, -0.5, -0.15, -0.5], [60, -0.5, -0.15, -0.5]] });
  twin.renderAt(30);
  assert.equal(twin.renderPlan().hashHex, engine.renderPlan().hashHex);
  // a jet from a turning nozzle is not one rigid ray
  const jet = create_agent_field(bytes);
  jet.reset(26);
  const nozzle = jet.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
  jet.emitter({ target: nozzle, count: 16, speed: 1, spread: 0, tilt: Math.PI / 2, gravity: 0, life: 60, period: 60, seed: 3, floor: -4 });
  jet.track({ id: 1, target: nozzle, property: "rotation", kind: "keys", length: 60, keys: [[0, 0, 0, 0], [60, 0, Math.PI / 2, 0]] });
  const spray = jet.renderAt(30).draws.find((entry) => entry.id === nozzle);
  const bearings = new Set();
  for (let particle = 0; particle < spray.particleCount; particle += 1) {
    if (spray.particleMatrices[particle * 25] === 0) continue;
    bearings.add(Math.round(Math.atan2(-spray.particleMatrices[particle * 25 + 14], spray.particleMatrices[particle * 25 + 12]) * 180 / Math.PI));
  }
  assert.ok(bearings.size >= 3, Array.from(bearings).join(","));
});

test("stateful colliding particles are deterministic, seek via checkpoints, respect budgets, and isolate rendering edits", () => {
  const build = () => {
    const engine = create_agent_field(bytes);
    engine.reset(71);
    const floor = engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [4, 0.5, 4] }).lastSpawned;
    engine.collider({ target: floor, kind: "box", isStatic: true });
    const drop = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.08, 0.08, 0.08] }).lastSpawned;
    const result = engine.emitter({
      target: drop,
      count: 4,
      speed: 0.5,
      spread: 0.2,
      tilt: 0,
      gravity: 10,
      life: 300,
      period: 300,
      seed: 9,
      floor: -16,
      burst: 1,
      phase: 0,
      collide: true,
      restitution: 0.5,
      friction: 0.25,
      drag: 0,
      settleSpeed: 0.0625,
    });
    assert.equal(result.lastError, 0);
    return { engine, drop };
  };
  const a = build();
  const b = build();
  const planA = a.engine.renderAt(120);
  assert.equal(planA.timeMode, "stateful");
  assert.equal(planA.simVersion, 1);
  assert.equal(planA.externalFeedDigest, null);
  assert.notEqual(planA.simDigestHex, "0000000000000000");
  // particles stay on or above the floor y = 0
  const drawA = planA.draws.find((entry) => entry.id === a.drop);
  let aliveCount = 0;
  for (let i = 0; i < drawA.particleCount; i += 1) {
    if (drawA.particleMatrices[i * 25] > 0) {
      aliveCount += 1;
      assert.ok(drawA.particleMatrices[i * 25 + 13] >= -0.001, `particle fell through floor: ${drawA.particleMatrices[i * 25 + 13]}`);
    }
  }
  assert.equal(aliveCount, 4);
  // cross-engine replay + backward seek from checkpoint matches direct replay bit-for-bit
  b.engine.renderAt(300);
  assert.ok(b.engine.observe().simCheckpoints > 0);
  const rewoundB = b.engine.renderAt(120);
  assert.equal(rewoundB.simDigestHex, planA.simDigestHex);
  assert.equal(rewoundB.snapshotHashHex, planA.snapshotHashHex);
  assert.ok(b.engine.observe().simStepsLast < 120);
  // rendering-only edits do not invalidate physics cache
  a.engine.camera([1, 3, 6], [0, 0, 0]);
  a.engine.light([2, 6, 3], 0xffe0c0);
  a.engine.color(a.drop, 0x33aa66);
  const afterRenderEdit = a.engine.renderAt(120);
  assert.equal(afterRenderEdit.simDigestHex, planA.simDigestHex);
  assert.equal(a.engine.observe().simStepsLast, 0);
  // transact rollback leaves published simulation cache & digest intact
  assert.throws(() => a.engine.transact(() => {
    a.engine.emitter({ target: a.drop, count: 4, speed: 0, gravity: 20, life: 300, period: 300, collide: true });
    a.engine.renderAt(60);
    a.engine.delete(999);
  }));
  assert.equal(a.engine.renderAt(120).simDigestHex, planA.simDigestHex);
  assert.equal(a.engine.observe().simStepsLast, 0);
  // budget protection on huge jumps + chunked warmSimulation
  assert.throws(() => a.engine.renderAt(5000), /AF206/);
  const chunk1 = a.engine.warmSimulation(4000, 2000);
  assert.equal(chunk1.code, 0);
  assert.equal(chunk1.done, false);
  const chunk2 = a.engine.warmSimulation(4000, 2000);
  assert.equal(chunk2.code, 0);
  assert.equal(chunk2.done, true);
  assert.equal(chunk2.reachedTick, 4000);
  const at4000 = a.engine.renderAt(4000);
  assert.equal(at4000.tick, 4000);
  assert.equal(at4000.simDigestHex, chunk2.digestHex);
  // colliding particles feed scatter fields without changing the field interface
  a.engine.scatter({ target: a.drop, resolution: 8, iterations: 4, diffusivity: 0.5, centre: [0, 0.5, 0], halfExtent: [2, 1, 2] });
  const fields = a.engine.sampleScatter(120);
  assert.equal(fields.length, 1);
  assert.ok(fields[0].maxDensity > 0);
  // external updateMesh pushes record into replay envelope (timeMode + externalFeedDigest)
  const ext = create_agent_field(bytes);
  ext.reset(72);
  const plane = ext.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 1, segmentsZ: 1 });
  ext.spawnMesh({ meshId: plane.id, position: [0, 0, 0] });
  assert.equal(ext.renderPlan().timeMode, "analytic");
  assert.equal(ext.renderPlan().externalFeedDigest, null);
  const vertices = ext.installManifest().meshes[0].vertices.slice();
  vertices[1] += 0.25;
  assert.equal(ext.updateMesh(plane.id, vertices), 0);
  const extPlan = ext.renderPlan();
  assert.equal(extPlan.timeMode, "external-driven");
  assert.ok(typeof extPlan.externalFeedDigest === "string" && extPlan.externalFeedDigest.length === 16);
  const firstDigest = extPlan.externalFeedDigest;
  vertices[1] += 0.25;
  assert.equal(ext.updateMesh(plane.id, vertices), 0);
  assert.notEqual(ext.renderPlan().externalFeedDigest, firstDigest);
});
