import test from "node:test";
import assert from "node:assert/strict";
import { build_instance_groups,
  create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { readFileSync } from "node:fs";
import { city_height_at, eag_skin_debug, hrt_keys_debug, hrt_places_debug, hrt_pose_debug, hrt_skin_debug, serp_keys_debug, serp_paths_debug, serp_places_debug, serp_pose_debug, serp_skin_debug, sle_skin_debug, squ_pose_debug, squ_route_debug, squ_skin_debug, rain_brick_atlas_debug, rain_brick_glow_debug, rain_brick_joints_debug, rain_brick_root_debug, headless_build_scene, headless_open_scene, headless_scene_list, headless_scene_step, nid_head_debug, nid_skin_debug, pel_bird_debug, pel_skin_debug, rig_debug_carry, rig_debug_frame, rig_debug_two_bone, rig_debug_unit } from "../_build/js/release/build/demo/src/src.js";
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

test("hold and ease interpolation stay on their keys and repeat at the seam", () => {
  const setup = (interp) => {
    const engine = create_agent_field(bytes);
    engine.reset(4);
    const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0] });
    assert.equal(engine.track({
      id: 1,
      target: orb.lastSpawned,
      property: "position",
      kind: "keys",
      mode: interp === "hold" ? "loop" : "clamp",
      interp,
      length: 60,
      keys: [[0, 0, 0.5, 0], [60, 2, 0.5, 0]],
    }).lastError, 0);
    return engine;
  };
  const at = (engine, tick) => engine.renderAt(tick).draws[0].position;
  const hold = setup("hold");
  near(at(hold, 0).x, 0);
  near(at(hold, 30).x, 0);
  near(at(hold, 59).x, 0);
  near(at(hold, 60).x, 0, 1e-5);
  near(at(hold, 90).x, 0, 1e-5);
  const ease = setup("ease");
  near(at(ease, 0).x, 0);
  near(at(ease, 30).x, 1, 1e-4);
  near(at(ease, 60).x, 2, 1e-4);
  // smootherstep at a quarter of the segment: 0.1035 of the distance, below
  // smoothstep's 0.15625
  const quarter = at(ease, 15).x;
  near(quarter, 2 * 0.103515625, 1e-3);
  assert.ok(quarter < 2 * 0.15625);
  const twin = setup("ease");
  assert.deepEqual(at(twin, 15), at(ease, 15));
  assert.equal(hold.track({ id: 2, target: 1, property: "position", kind: "keys", interp: "bogus", length: 10, keys: [[0, 0, 0, 0]] }).lastError, -5);
});

test("motionReport finds a planted slide and a ground penetration", () => {
  const engine = create_agent_field(bytes);
  engine.reset(8);
  const slide = engine.spawn({ shape: "cube", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5] }).lastSpawned;
  const sink = engine.spawn({ shape: "orb", position: [2, -0.1, 0], scale: [0.3, 0.3, 0.3] }).lastSpawned;
  assert.equal(engine.track({
    id: 1,
    target: slide,
    property: "position",
    kind: "keys",
    mode: "clamp",
    interp: "linear",
    length: 1,
    keys: [[0, 0, 0.5, 0], [1, 2, 0.5, 0]],
  }).lastError, 0);
  const report = engine.motionReport({ tick: 0 });
  assert.equal(report.code, 0);
  const slideFinding = report.slides.find((item) => item.id === slide);
  assert.ok(slideFinding && slideFinding.slide > 1.9, JSON.stringify(report));
  const sinkFinding = report.penetrations.find((item) => item.id === sink);
  assert.ok(sinkFinding && sinkFinding.depth > 0.39, JSON.stringify(report));
  assert.equal(engine.observe().tick, 0);
  const still = create_agent_field(bytes);
  still.reset(2);
  still.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.5, 0.5, 0.5] });
  const calm = still.motionReport();
  assert.equal(calm.code, 0);
  assert.deepEqual(calm.slides, []);
  assert.deepEqual(calm.penetrations, []);
});

test("motionReport reads hidden bones and real mesh bounds", () => {
  const engine = create_agent_field(bytes);
  engine.reset(9);
  const root = engine.spawn({ shape: "cube", position: [0, 2, 0], scale: [0.1, 0.1, 0.1] }).lastSpawned;
  const sinkBone = engine.spawn({ shape: "orb", position: [0, 0.2, 0], scale: [0.5, 0.5, 0.5] }).lastSpawned;
  const slideBone = engine.spawn({ shape: "orb", position: [-2, 0.5, 0], scale: [0.5, 0.5, 0.5] }).lastSpawned;
  for (const bone of [sinkBone, slideBone]) assert.equal(engine.opacityMode(bone, "hidden").lastError, 0);
  assert.equal(engine.skeleton({
    target: root,
    bones: [
      { id: root, parent: 0, name: "root", part: "torso" },
      { id: sinkBone, parent: root, name: "sink", part: "other" },
      { id: slideBone, parent: root, name: "slide", part: "other" },
    ],
  }).lastError, 0);
  assert.equal(engine.track({
    id: 1,
    target: slideBone,
    property: "position",
    kind: "keys",
    mode: "clamp",
    interp: "linear",
    length: 1,
    keys: [[0, -2, 0.5, 0], [1, 0, 0.5, 0]],
  }).lastError, 0);
  const report = engine.motionReport({ tick: 0 });
  assert.equal(report.code, 0);
  const sink = report.penetrations.find((item) => item.id === sinkBone);
  assert.ok(sink && sink.depth > 0.29, JSON.stringify(report));
  const slide = report.slides.find((item) => item.id === slideBone);
  assert.ok(slide && slide.slide > 1.9, JSON.stringify(report));
  assert.ok(!engine.renderAt(0).draws.some((draw) => draw.id === sinkBone || draw.id === slideBone));

  const meshEngine = create_agent_field(bytes);
  meshEngine.reset(10);
  const flat = meshEngine.uploadMesh([
    -1, 0, -1, 0, 1, 0, 0, 0,
    1, 0, -1, 0, 1, 0, 1, 0,
    -1, 0, 1, 0, 1, 0, 0, 1,
    1, 0, 1, 0, 1, 0, 1, 1,
  ], [0, 1, 2, 2, 1, 3]);
  assert.equal(flat.code, 0);
  const sheet = meshEngine.spawnMesh({ meshId: flat.id, position: [0, 0.05, 0], scale: [1, 0.1, 1] }).lastSpawned;
  const flatReport = meshEngine.motionReport({ tick: 0 });
  assert.ok(!flatReport.contact.some((item) => item.id === sheet), JSON.stringify(flatReport));
  assert.ok(!flatReport.penetrations.some((item) => item.id === sheet), JSON.stringify(flatReport));
  assert.equal(meshEngine.rotate(sheet, [0, 0, Math.PI / 2]).lastError, 0);
  const turned = meshEngine.motionReport({ tick: 0 });
  const turnedFinding = turned.penetrations.find((item) => item.id === sheet);
  assert.ok(turnedFinding && Math.abs(turnedFinding.depth - 0.95) < 0.01, JSON.stringify(turned));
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

test("angle tracks turn past one revolution and wrapped position tracks come back round", () => {
  const engine = create_agent_field(bytes);
  engine.reset(14);
  const wheel = engine.spawn({ shape: "orb", scale: [0.3, 0.3, 0.3] }).lastSpawned;
  // twenty-four turns over the 720-tick loop: 150.8 radians on one component, where an ordinary
  // rotation track stops at 16
  const spin = [[0, 0, 0, 0], [720, 0, 0, 24 * Math.PI * 2]];
  const turning = { id: 1, target: wheel, property: "rotation", kind: "keys", mode: "loop", length: 720, keys: spin };
  assert.ok(engine.track(turning).lastError < 0, "a plain rotation track took 150 radians");
  assert.equal(engine.track({ ...turning, angles: true }).lastError, 0);
  assert.ok(engine.track({ ...turning, property: "position", angles: true }).lastError < 0, "angles on a position track");
  const draw = (tick, id = wheel) => engine.renderAt(tick).draws.find((entry) => entry.id === id);
  // the entity receives its orientation modulo a turn, so the rotation never leaves [-pi, pi) ...
  for (let tick = 0; tick <= 720; tick += 7) {
    const z = draw(tick).rotation.z;
    assert.ok(z >= -Math.PI - 1e-6 && z < Math.PI + 1e-6, `tick ${tick}: rotation ${z}`);
  }
  // ... and one turn later, thirty ticks on, it is the same orientation. The interpolation fraction
  // is Q16.16, so 150 radians resolve to about 0.002.
  for (let tick = 0; tick < 690; tick += 15) {
    const ahead = draw(tick + 30).model;
    const behind = draw(tick).model;
    for (let i = 0; i < 16; i += 1) {
      assert.ok(Math.abs(ahead[i] - behind[i]) < 5e-3, `tick ${tick}: matrix ${i} ${ahead[i]} against ${behind[i]}`);
    }
  }
  // the loop seam is the first key again, so the snapshot is the one the loop started from
  assert.equal(engine.renderAt(720).snapshotHashHex, engine.renderAt(0).snapshotHashHex);
  assert.notEqual(engine.renderAt(15).snapshotHashHex, engine.renderAt(0).snapshotHashHex);
  // the sample reports the track's own value, turns and all, and the speed it turns at
  const sample = engine.sampleTracks(360)[0];
  assert.ok(near(sample.value.z, 24 * Math.PI, 2e-3), `value ${sample.value.z}`);
  assert.ok(near(sample.velocity.z, 24 * Math.PI * 2 / 12, 0.05), `velocity ${sample.velocity.z}`);
  // a track with the switch hashes as a different track from the same keys without it
  const one = { ...turning, keys: [[0, 0, 0, 0], [720, 0, 0, 2 * Math.PI]] };
  assert.equal(engine.track(one).lastError, 0);
  const plain = engine.installManifest().hashHex;
  assert.equal(engine.track({ ...one, angles: true }).lastError, 0);
  assert.notEqual(engine.installManifest().hashHex, plain);

  // the road: five periods of travel in one loop, brought back each time it leaves half a period behind
  const tile = engine.spawn({ shape: "cube", scale: [1, 0.1, 8] }).lastSpawned;
  const road = { id: 2, target: tile, property: "position", kind: "keys", mode: "loop", length: 720, keys: [[0, 0, 0, 0], [720, -20, 0, 0]] };
  // twenty units is nowhere in particular in the world: only the period brings it back
  assert.equal(engine.track(road).lastError, 0, "a plain position track runs twenty units");
  assert.equal(engine.track({ ...road, wrap: [8, 0, 0] }).lastError, 0);
  assert.ok(engine.track({ ...road, property: "rotation", angles: true, wrap: [8, 0, 0] }).lastError < 0, "wrap on a rotation track");
  const x = (tick) => draw(tick, tile).position.x;
  assert.ok(near(x(144), -4, 1e-3), `half a period back: ${x(144)}`);
  assert.ok(x(145) > 3.9, `past it, back round: ${x(145)}`);
  assert.ok(Math.abs(x(288)) < 1e-3 && Math.abs(Math.abs(x(432)) - 4) < 1e-3 && Math.abs(x(576)) < 1e-3, "each period returns");
  assert.equal(engine.renderAt(720).snapshotHashHex, engine.renderAt(0).snapshotHashHex);
  // a period is at most the two 16-unit boxes a wrapped axis may span, and half of it has to fit
  // between the authored position and the edge of the world
  const wide = engine.track({ ...road, wrap: [33, 0, 0] });
  assert.ok(wide.lastError < 0, "a period of 33");
  assert.ok(wide.diagnostics.some((entry) => entry.param === "wrap"), JSON.stringify(wide.diagnostics));
  // three units short of the edge of the world, with half a period of four to go
  const far = engine.spawn({ shape: "orb", position: [2 ** 30 - 3, 0, 0] }).lastSpawned;
  assert.ok(engine.track({ ...road, target: far, wrap: [8, 0, 0] }).lastError < 0, "half a period would leave the world");
  assert.equal(engine.track({ ...road, target: far, wrap: [4, 0, 0] }).lastError, 0);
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

const unit = (v) => { const l = Math.hypot(...v); return v.map((x) => x / l); };
const dot3 = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross3 = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const degrees = 180 / Math.PI;
const acos = (x) => Math.acos(Math.max(-1, Math.min(1, x))) * degrees;
const solar = () => {
  const engine = create_agent_field(bytes);
  const built = headless_build_scene(engine, "solar");
  assert.equal(built.lastError, 0);
  assert.deepEqual(built.diagnostics, []);
  // a planet the frame leaves out is not a draw, but the plan still carries it
  const draw = (tick, label) => {
    const plan = engine.renderAt(tick);
    return plan.draws.find((x) => x.label === label) ?? plan.culled.find((x) => x.label === label);
  };
  return { engine, built, draw };
};

test("the solar scene turns each planet about its IAU pole: Venus, Uranus and Pluto retrograde, the rest prograde", () => {
  const { engine, built, draw } = solar();
  assert.equal(built.trackCount, 39);
  // IAU WGCCRE 2009 poles: the spin-axis pole is the IAU north pole for a prograde planet and its opposite when
  // W decreases, given as tilt from the ecliptic normal and ecliptic longitude; a tilt past 90 degrees is retrograde
  const poles = {
    mercury: [7.04, 318.24, false], venus: [178.76, 210.19, true], earth: [23.44, 90, false],
    mars: [26.72, 352.91, false], jupiter: [2.22, 247.82, false], saturn: [28.05, 79.53, false],
    uranus: [97.72, 77.65, true], neptune: [28.03, 319.24, false], "dwarf-pluto": [112.82, 137.35, true],
  };
  for (const [label, [tilt, lon, retrograde]] of Object.entries(poles)) {
    const axis = (tick) => unit(draw(tick, label).model.slice(4, 7));
    const pole = axis(10);
    assert.ok(Math.abs(acos(pole[1]) - tilt) < 0.01, `${label}: tilt ${acos(pole[1])}`);
    const bearing = ((Math.atan2(-pole[2], pole[0]) * degrees - lon + 540) % 360) - 180;
    assert.ok(Math.abs(bearing) < 0.01, `${label}: pole longitude ${bearing}`);
    assert.equal(acos(pole[1]) > 90, retrograde, `${label}: ${retrograde ? "retrograde" : "prograde"}`);
    for (const tick of [11, 37, 121, 400, 777]) {
      assert.ok(acos(dot3(pole, axis(tick))) < 0.001, `${label}: axis drifts by tick ${tick}`);
    }
    const turn = dot3(cross3(unit(draw(10, label).model.slice(0, 3)), unit(draw(13, label).model.slice(0, 3))), pole);
    assert.ok(turn > 0, `${label}: turns against its own pole`);
  }
  const position = (tick, label) => { const m = draw(tick, label).model; return [m[12], m[13], m[14]]; };
  const camera = (tick) => engine.renderAt(tick).camera.position;
  const distance = (a, b) => Math.hypot(a.x - b[0], a.y - b[1], a.z - b[2]);
  // Every 972 ticks (six Venus years) the camera dives to Venus and hangs 0.75 units above it, tipped 35
  // degrees towards the Sun, long enough to watch the planet turn the wrong way (tick 253 to 378)
  for (let tick = 253; tick <= 378; tick += 5) {
    const venus = position(tick, "venus");
    assert.ok(near(distance(camera(tick), venus), 0.75, 0.002), `tick ${tick}: ${distance(camera(tick), venus)} from Venus`);
    assert.ok(near(camera(tick).y - venus[1], 0.75 * Math.cos(35 * Math.PI / 180), 0.003), `tick ${tick}: height above Venus`);
  }
  // ... while the rest of the loop is a wide arc over the system: 11.6 units out, swaying with the loop phase
  for (const tick of [45, 120, 428, 972, 1017]) {
    const c = camera(tick);
    const arc = 11.6 + 0.4 * Math.cos(2 * Math.PI * (tick % 972) / 972);
    assert.ok(near(Math.hypot(c.x, c.z), arc, 0.02), `tick ${tick}: arc ${Math.hypot(c.x, c.z)} vs ${arc}`);
    assert.ok(near(c.y, 13.8, 0.01), `tick ${tick}: height ${c.y}`);
    assert.ok(distance(camera(tick), position(tick, "venus")) > 10, `tick ${tick}: still at Venus`);
  }
});

test("the solar scene keeps every moon tidally locked: one turn per orbit about its orbit axis", () => {
  const { draw } = solar();
  // libration of a locked moon is bounded by its eccentricity; an unlocked one sweeps a full turn per orbit
  const moons = [
    ["earth-moon", "earth", 56, 0.0549], ["jupiter-io", "jupiter", 48, 0.0041],
    ["saturn-titan", "saturn", 84, 0.0288], ["neptune-triton", "neptune", 76, 0.0001],
    ["pluto-charon", "dwarf-pluto", 52, 0.002],
  ];
  for (const [moon, primary, period, e] of moons) {
    const angles = [];
    for (let i = 0; i <= 24; i++) {
      const tick = Math.round(period * i / 24);
      const m = draw(tick, moon).model;
      const p = draw(tick, primary).model;
      const toPrimary = unit([p[12] - m[12], p[13] - m[13], p[14] - m[14]]);
      angles.push(acos(dot3(toPrimary, unit([-m[0], -m[1], -m[2]]))));
    }
    const spread = Math.max(...angles) - Math.min(...angles);
    assert.ok(spread < 4 * e * degrees + 1.5, `${moon}: facing angle spread ${spread}`);
  }
});

const assembly = () => {
  const engine = create_agent_field(bytes);
  const built = headless_build_scene(engine, "assembly");
  assert.equal(built.lastError, 0);
  assert.deepEqual(built.diagnostics, []);
  const entity = (label) => built.entities.find((x) => x.label === label);
  const at = (tick, label) => {
    const m = engine.renderAt(tick).draws.find((x) => x.label === label).model;
    return [m[12], m[13], m[14]];
  };
  const track = (tick, target, property) =>
    engine.sampleTracks(tick).find((x) => x.target === target && x.property === property);
  return { engine, built, entity, at, track };
};

test("the assembly hall fits the scene budgets, reflects on the floor alone and keeps its line in step", () => {
  const { engine, built, entity, at, track } = assembly();
  assert.ok(built.entityCount <= 64, `${built.entityCount} entities`);
  assert.ok(built.trackCount <= 64, `${built.trackCount} tracks`);
  assert.ok(built.lampCount <= 3, `${built.lampCount} lamps`);
  assert.deepEqual(engine.checkPhysics(), []);
  // The reflect pass re-draws every group with roughness <= 0.7, so a hall that is glossy all over traces the
  // whole frame: the epoxy floor is the one surface that reflects what is on screen
  const glossy = built.entities.filter((x) => x.roughness <= 0.7).map((x) => x.label);
  assert.deepEqual(glossy, ["factory-epoxy-floor"]);
  // The camera tours the front of the cell: inside the hall, above its fence, clear of the sensor gantry
  for (let tick = 0; tick <= 360; tick += 10) {
    const c = engine.renderAt(tick).camera.position;
    assert.ok(Math.abs(c.x) < 5 && c.y > 3.1 && c.y < 4.4 && c.z > 4.4 && c.z < 7.2,
      `tick ${tick}: camera ${c.x} ${c.y} ${c.z}`);
  }
  // The belt texture travels with what it carries, one repeat being 12.7 units of belt across 16 tiles
  const repeat = 12.7 / 16;
  const speed = (label, property, from, to) =>
    -repeat * (track(to, entity(label).id, property).value.x - track(from, entity(label).id, property).value.x) / (to - from);
  assert.ok(near(speed("infeed-conveyor-belt", "uvOffset", 0, 20), 6.1 / 40, 0.00005), `speed("infeed-conveyor-belt", "uvOffset", 0, 20), 6.1 / 40, 0.00005`);
  assert.ok(near(speed("outfeed-conveyor-belt", "uvOffset", 0, 170), 6.2 / 120, 0.00005), `speed("outfeed-conveyor-belt", "uvOffset", 0, 170), 6.2 / 120, 0.00005`);
  // The gripper closes on the product where the infeed stops it, carries it between its jaws and lets go
  // where the open crate waits on the outfeed
  const grip = (tick) => {
    const l = at(tick, "robot-gripper-jaw-left");
    const r = at(tick, "robot-gripper-jaw-right");
    return { mid: [(l[0] + r[0]) / 2, (l[1] + r[1]) / 2, (l[2] + r[2]) / 2], span: Math.hypot(l[0] - r[0], l[1] - r[1], l[2] - r[2]) };
  };
  for (let tick = 62; tick <= 120; tick++) {
    const g = grip(tick);
    const p = at(tick, "product-module-a");
    const off = Math.hypot(p[0] - g.mid[0], p[1] - g.mid[1], p[2] - g.mid[2]);
    assert.ok(g.span > 0.55 && g.span < 0.6, `tick ${tick}: jaws ${g.span}`);
    assert.ok(off < 0.012, `tick ${tick}: product ${off} off the gripper`);
  }
  // ... and both ends of the carry sit where the lines stop their items
  assert.ok(Math.hypot(...at(62, "product-module-a").map((v, i) => v - [0, 1.225, 1.85][i])) < 0.005, "pick point");
  assert.ok(Math.hypot(...at(120, "product-module-a").map((v, i) => v - [0, 1.255, -1.85][i])) < 0.005, "place point");
});

// the engine's own copy of a skinned mesh at a tick: the bind vertices and the skin words of
// the manifest carried through the palettes of the plan, the way a renderer does it
const skinned = (mesh, plan, base, slots) => {
  const out = new Float32Array(mesh.vertexCount * 3);
  for (let v = 0; v < mesh.vertexCount; v += 1) {
    const px = mesh.vertices[v * 8];
    const py = mesh.vertices[v * 8 + 1];
    const pz = mesh.vertices[v * 8 + 2];
    let x = 0;
    let y = 0;
    let z = 0;
    for (let s = 0; s < 4; s += 1) {
      const share = (mesh.skin[2 * v + 1] >>> (8 * s)) & 255;
      if (share === 0) continue;
      const slot = (mesh.skin[2 * v] >>> (8 * s)) & 255;
      assert.ok(slot < slots, `vertex ${v} names slot ${slot} of ${slots}`);
      const m = plan.bones.subarray(16 * (base + slot), 16 * (base + slot + 1));
      x += share * (m[0] * px + m[4] * py + m[8] * pz + m[12]);
      y += share * (m[1] * px + m[5] * py + m[9] * pz + m[13]);
      z += share * (m[2] * px + m[6] * py + m[10] * pz + m[14]);
    }
    // four shares of a byte sum to 255 at most, and the palette divides by their sum
    const total = [0, 1, 2, 3].reduce((sum, s) => sum + ((mesh.skin[2 * v + 1] >>> (8 * s)) & 255), 0);
    out[3 * v] = x / total;
    out[3 * v + 1] = y / total;
    out[3 * v + 2] = z / total;
  }
  return out;
};

const pelican = () => {
  const engine = create_agent_field(bytes);
  // the page builds every scene inside a transaction, so a rejected command is a failure here too
  assert.doesNotThrow(() => engine.transact(() => headless_build_scene(engine, "pelican")));
  const built = engine.observe();
  const draw = (tick, label) => engine.renderAt(tick).draws.find((x) => x.label === label);
  const at = (tick, label) => {
    const m = draw(tick, label).model;
    return [m[12], m[13], m[14]];
  };
  const bird = draw(0, "pelican");
  const mesh = engine.installManifest().meshes.find((entry) => entry.id === bird.meshId);
  const skin = (tick) => skinned(mesh, engine.renderAt(tick), draw(tick, "pelican").boneBase, mesh.bones.length);
  return { engine, built, draw, at, mesh, skin };
};

test("the pelican rides a closed loop: wheels matched to the road, cranks matched to the pedals, feet on the pedals, and every chapter fits the store on the page's way from one to the next", () => {
  const { engine, built, draw, at, mesh, skin } = pelican();
  const bird0 = draw(0, "pelican");
  // The bird rides twenty-one bones, and a bone is an entity: 42 of the chapter's own and these
  // leave one of the 64. Their thirty-five tracks with the chapter's thirty-five leave 58 of 128.
  assert.equal(built.entityCount, 63);
  assert.equal(built.trackCount, 70);
  assert.equal(built.scatterCount, 1);
  assert.deepEqual(engine.checkPhysics(), []);
  // The wheels and the cranks are angle tracks over the whole loop: twelve turns and eight, past the
  // +-16 an ordinary rotation track holds, and the part receives its orientation modulo a turn, so a
  // difference of two readings is itself reduced. A wheel's outer radius is the axle height, 0.36, and
  // the road travels exactly the arc its turns roll per tick.
  const turn = (ahead, behind) => {
    let difference = ahead - behind;
    while (difference > Math.PI) difference -= 2 * Math.PI;
    while (difference < -Math.PI) difference += 2 * Math.PI;
    return difference;
  };
  const wheel = turn(draw(1, "front-wheel").rotation.z, draw(0, "front-wheel").rotation.z);
  const road = at(1, "coast-tile-a")[0] - at(0, "coast-tile-a")[0];
  assert.ok(wheel < 0, "the wheel turns clockwise seen from its right side, the way a bike rides to +x");
  // (inside one fixed-point step: the place inside the track is Q16.16 too, so a tick is 546/65536 of these 120)
  assert.ok(near(wheel, -4 * Math.PI / 120, 1e-4), `wheel ${(wheel * 180 / Math.PI).toFixed(3)} degrees a tick`);
  assert.ok(near((wheel * 0.36) / road, 1, 0.0005), `wheel arc ${-wheel * 0.36} against road ${-road}`);
  for (const label of ["rear-wheel", "front-rim", "rear-rim"]) {
    assert.ok(near(turn(draw(1, label).rotation.z, draw(0, label).rotation.z), wheel, 1e-6), `${label} keeps up with the front wheel`);
  }
  // The cranks turn eight times per 720 ticks and the wheels twelve, so the gear ratio is 1.5 and every
  // chainring turn is a turn and a half of the sprocket. Until 2026-12-04 the pedals and the legs turned
  // once in the time the cranks turned twice.
  const crank = turn(draw(1, "crank-arm-r").rotation.z, draw(0, "crank-arm-r").rotation.z);
  assert.ok(near(wheel / crank, 1.5, 0.001), `gear ratio ${wheel / crank}`);
  // the right crank starts half a turn round, which the interval names as -pi: one fixed-point step
  // of difference in how the two readings were brought back
  assert.ok(near(turn(draw(1, "crank-arm-l").rotation.z, draw(0, "crank-arm-l").rotation.z), crank, 1e-4), "the left crank keeps up");
  // the arm points down -x unrotated, so its own -x axis has to run through the pedal it carries
  for (let tick = 0; tick < 180; tick += 5) {
    for (const side of ["r", "l"]) {
      const pedal = at(tick, `pedal-${side}`);
      const arm = draw(tick, `crank-arm-${side}`);
      assert.ok(near(Math.hypot(pedal[0], pedal[1] - 0.30), 0.17, 0.004), `tick ${tick}: pedal ${side} off the crank circle`);
      const m = arm.model;
      const reach = [pedal[0] - arm.position.x, pedal[1] - arm.position.y];
      const off = -m[0] * reach[1] + m[1] * reach[0];
      assert.ok(Math.abs(off) < 0.004, `tick ${tick}: pedal ${side} ${off} off the arm`);
    }
  }
  // The bird is written once, in its tick-0 pose, and bound to hidden bones; the page never
  // refills it. `pel_bird_debug` is the closed form the skeleton was fitted to, the same function
  // of the tick without an engine. Every vertex is finite on every tick, and a loop later the mesh
  // is the same bit for bit.
  const first = pel_bird_debug(0);
  assert.ok(first.vertices > 4000, `${first.vertices} vertices`);
  assert.equal(first.bad.length, 0);
  for (let tick = 0; tick <= 720; tick += 1) {
    const mesh = pel_bird_debug(tick);
    assert.equal(mesh.bad.length, 0, `tick ${tick}: ${mesh.bad.length} vertices off`);
    assert.equal(mesh.vertices, first.vertices, `tick ${tick}: the vertex count is fixed`);
    if (tick === 720) {
      assert.deepEqual(mesh.data, first.data, "the mesh is where it started a loop later");
    }
  }
  // A ring collapsed to a point (an egg's pole, a ball's, a tip) is one place on the surface and
  // carries one normal. The first loft gave each of its vertices the direction toward its own corner
  // of the neighbouring ring instead, so the normal lay in the surface and a dark slit sat on the
  // chest where the neck leaves the body.
  const places = new Map();
  for (let v = 0; v < first.vertices; v += 1) {
    const key = [0, 1, 2].map((c) => first.data[v * 8 + c].toFixed(5)).join(",");
    places.set(key, [...(places.get(key) ?? []), v]);
  }
  let poles = 0;
  for (const [key, members] of places) {
    if (members.length < 6) continue;
    poles += 1;
    const head = members[0] * 8;
    for (const v of members) {
      const at = v * 8;
      const length = Math.hypot(first.data[at + 3], first.data[at + 4], first.data[at + 5]);
      assert.ok(Math.abs(length - 1) < 0.001, `vertex ${v} of the pole at ${key}: normal ${length} long`);
      const dot = first.data[at + 3] * first.data[head + 3] + first.data[at + 4] * first.data[head + 4] + first.data[at + 5] * first.data[head + 5];
      assert.ok(dot > 0.99, `vertex ${v} of the pole at ${key}: normal ${dot.toFixed(3)} off the pole's`);
    }
  }
  // (until 2026-12-05 there were fourteen: the upper lid's flap, a sliver of a hair's width at the
  // pole of each eye, counted as two more; the rigid shell has no such sliver)
  assert.equal(poles, 12, `${poles} rings collapsed to a point`);
  // The skeleton is the bird's own: the mesh names the bird and twenty-one hidden bones, none of
  // which is drawn, and at tick 0, where it was bound, every palette is the identity.
  assert.equal(mesh.bones.length, 22, "the bird and its bones");
  assert.equal(mesh.vertexCount, first.vertices);
  const plan = engine.renderAt(0);
  for (let slot = 0; slot < mesh.bones.length; slot += 1) {
    const m = plan.bones.subarray(16 * (bird0.boneBase + slot), 16 * (bird0.boneBase + slot + 1));
    [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1].forEach((value, index) => assert.ok(near(m[index], value, 1e-4), `slot ${slot} word ${index} at tick 0: ${m[index]}`));
    const bone = plan.draws.find((x) => x.id === mesh.bones[slot]);
    if (slot === 0) {
      assert.equal(bone.label, "pelican");
    } else {
      assert.equal(bone, undefined, `${mesh.bones[slot]} is a bone and is not drawn`);
    }
  }
  assert.deepEqual(engine.observe().entities.filter((entity) => entity.opacityMode === "hidden").map((entity) => entity.label).sort(),
    ["pelican-body", "pelican-foot-l", "pelican-foot-r", "pelican-head", "pelican-jaw", "pelican-lid-l", "pelican-lid-r", "pelican-neck-a", "pelican-neck-b", "pelican-neck-c",
      "pelican-scarf-a-0", "pelican-scarf-a-1", "pelican-scarf-a-2", "pelican-scarf-b-0", "pelican-scarf-b-1", "pelican-scarf-b-2", "pelican-shin-l", "pelican-shin-r",
      "pelican-tail", "pelican-thigh-l", "pelican-thigh-r"].sort(), "the hidden bones");
  // ... and read back through the engine, the feet, found by where they are, stay on their pedals
  // through the stroke
  for (let tick = 0; tick < 180; tick += 15) {
    const positions = skin(tick);
    for (const [side, legStart] of [["r", first.starts[11]], ["l", first.starts[13]]]) {
      const pedal = at(tick, `pedal-${side}`);
      let closest = Infinity;
      let around = 0;
      for (let v = legStart; v < legStart + 250; v += 1) {
        const off = Math.hypot(positions[3 * v] - pedal[0], positions[3 * v + 1] - pedal[1], positions[3 * v + 2] - pedal[2]);
        closest = Math.min(closest, off);
        if (off < 0.12) around += 1;
      }
      assert.ok(closest < 0.025, `tick ${tick}: foot ${side} ${closest} from its pedal`);
      assert.ok(around >= 20, `tick ${tick}: ${around} vertices of the webbed foot ${side} by its pedal`);
    }
  }
  // the eyelids close and the head turns: the mesh is not the same at the ticks of the blink and the glance
  assert.notDeepEqual(pel_bird_debug(95).data, first.data);
  assert.notDeepEqual(pel_bird_debug(180).data, first.data);
  // The mouth glows from its own texels: the floor of the open beak faces away from the key light
  // and read as a hole before the emission map.
  const squawk = draw(520, "pelican");
  assert.ok(squawk.emissiveTextureId > 0, "the bird carries an emission map");
  assert.equal(squawk.emissive, 0.5);
  // Every track's period divides 720, so the whole scene is where it started a loop later
  const start = engine.renderAt(0);
  const again = engine.renderAt(720);
  assert.equal(again.snapshotHashHex, start.snapshotHashHex);
  for (let index = 0; index < start.draws.length; index += 1) {
    assert.ok(start.draws[index].model.every((value, slot) => Math.abs(value - again.draws[index].model[slot]) < 1e-6),
      `${start.draws[index].label} moves across the seam`);
  }
  assert.ok(start.bones.every((value, index) => Math.abs(value - again.bones[index]) < 1e-6), "a bone moves across the seam");
  // A visitor's session holds one chapter's list: the page releases what the chapter before it
  // held and the new one does not list (`headless_open_scene` is that way, without a page). The
  // page released nothing until V2.1 1.1, step 2c, and this test built all fifteen in one
  // engine; the harbour's figures, each skinned to its own mesh, took that past 128.
  const all = create_agent_field(bytes);
  // An upload the store refuses is not a failed command: the chapter builds without that map.
  // The harbour's stone and tower lost their glow that way for an afternoon, when their colour
  // maps went to twice the texels and the glow maps, written by the same functions, followed.
  const refused = [];
  const upload = all.uploadTexture;
  all.uploadTexture = (config) => {
    const out = upload(config);
    if (out.code !== 0) refused.push(`${config.width}x${config.height}: ${out.code}`);
    return out;
  };
  const ids = ["studio", "lens", "forge", "gallery", "orrery", "physics", "atmosphere", "atrium", "solar", "assembly", "pelican", "blackhole", "city", "yggdrasil", "rain", "flange"];
  const held = [];
  for (const [index, id] of ids.entries()) {
    assert.doesNotThrow(() => all.transact(() => (index === 0 ? headless_build_scene(all, id) : headless_open_scene(all, id))), id);
    const manifest = all.installManifest();
    assert.equal(manifest.entities.length, all.observe().entityCount, `${id} manifest`);
    // what is left in the store is this chapter's list and whatever no chapter lists
    const listed = new Set(manifest.meshes.map((mesh) => mesh.id));
    const textures = new Set((manifest.textures ?? []).map((texture) => texture.id));
    assert.ok(listed.size <= 128, `${id}: ${listed.size} meshes`);
    assert.ok(textures.size <= 64, `${id}: ${textures.size} textures`);
    const bytes = (manifest.textures ?? []).reduce((sum, texture) => sum + texture.width * texture.height * 4, 0);
    assert.ok(all.textureTotalBytes() >= bytes, `${id}: the store counts what the chapter lists`);
    held.push({ id, meshes: listed.size, textures: textures.size, bytes });
  }
  // the last chapter after the rest before it is what it is alone
  const alone = create_agent_field(bytes);
  headless_build_scene(alone, "flange");
  assert.equal(held.at(-1).meshes, alone.installManifest().meshes.length, "the flange lists the same meshes after the others as alone");
  assert.equal(held.at(-1).textures, (alone.installManifest().textures ?? []).length, "and the same textures");
  assert.deepEqual(refused, [], "every texture the chapters upload is taken");
  // A visitor who comes back to a chapter finds it as they left it. The harbour's ground is
  // coloured per vertex, and the page remembered that with a bare yes that outlived the mesh: until
  // 2026-12-14 the ground came back white, on both backends, once any chapter had released it
  all.transact(() => headless_open_scene(all, "city"));
  const returned = create_agent_field(bytes);
  headless_build_scene(returned, "city");
  const coloured = (engine) => engine.installManifest().meshes
    .filter((mesh) => (mesh.colours ?? []).length > 0)
    .map((mesh) => `${mesh.vertexCount}:${mesh.hashHex}`)
    .sort();
  assert.deepEqual(coloured(all), coloured(returned), "the harbour's coloured meshes are coloured again on the way back");
  // the per-chapter numbers, for the docs
  if (process.env.STORE_REPORT) console.log(held.map((item) => `${item.id}:${item.meshes}/${item.textures}/${item.bytes}`).join(" "));
});

test("no two of the harbour's tracks share an id, and the city is alive: windows, walkers, boats under way, the beam and the crane", () => {
  // engine.track replaces the track that holds an id. A gull takes five ids and a boat two: laid out
  // from the same first id, the boats took the gulls' wing beats and the gulls took the boats' lean.
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "city"));
  const samples = engine.sampleTracks(133);
  const ids = samples.map((sample) => sample.id);
  assert.equal(new Set(ids).size, ids.length, "track ids are distinct");
  assert.equal(ids.length, engine.observe().trackCount, "every track reports a sample");
  // the world carries the camera and the dusk itself: sixty-three of the default budget's sixty-four
  assert.deepEqual(samples.filter((sample) => sample.target === 0).map((sample) => sample.property).sort(), ["ambientColor", "cameraPosition", "cameraTarget", "lightColor"]);
  // a hundred and fifty-one: the sixty-three the default budget would hold, and the eight
  // walkers' eleven bones each, on the hero tier the chapter declares
  assert.equal(ids.length, 151);
  for (let gull = 0; gull < 3; gull += 1) {
    // a gull's place, heading, rise and fall and two wings: five tracks, none another gull's
    const own = samples.filter((sample) => sample.id >= 10 + gull * 5 && sample.id < 10 + (gull + 1) * 5);
    assert.equal(own.length, 5, `gull ${gull} keeps its five tracks`);
  }
  // Every period divides the city's loop, so the harbour is where it started a loop later: the
  // snapshot, every draw and the particles the emitters launch
  const start = engine.renderAt(0);
  const again = engine.renderAt(1440);
  assert.equal(again.snapshotHashHex, start.snapshotHashHex);
  assert.equal(start.draws.length, again.draws.length);
  for (let index = 0; index < start.draws.length; index += 1) {
    assert.ok(start.draws[index].model.every((value, slot) => Math.abs(value - again.draws[index].model[slot]) < 1e-6),
      `${start.draws[index].label} moves across the seam`);
  }
  // and the things on tracks do move inside the loop: a gull crosses the harbour, an island rises
  // with its tree on it, the waterfall scrolls
  const draw = (plan, label) => plan.draws.find((item) => item.label === label);
  const at = (tick) => engine.renderAt(tick);
  const gull = (plan) => [draw(plan, "gull-0").position.x, draw(plan, "gull-0").position.z];
  assert.ok(Math.hypot(...gull(at(0)).map((value, axis) => value - gull(at(240))[axis])) > 1, "the gull flies");
  // a child's own position is the one it was given in its parent's frame: where it stands in the
  // world is the translation of its model matrix
  const height = (plan, label) => draw(plan, label).model[13];
  assert.ok(Math.abs(height(at(0), "floating-island") - height(at(300), "floating-island")) > 0.05, "the island rides its track");
  assert.ok(Math.abs(height(at(0), "island-tree") - height(at(300), "island-tree")) > 0.05, "the tree goes with it");
  assert.ok(Math.abs(height(at(0), "island-grass") - height(at(300), "island-grass")) > 0.05, "and the grass");
  assert.ok(Math.abs(height(at(0), "waterfall") - height(at(300), "waterfall")) > 0.05, "and the waterfall");
  const falls = at(0).draws.filter((item) => item.label === "waterfall");
  assert.equal(falls.length, 3, "the waterfall is three sheets");
  const scrolled = at(60).draws.filter((item) => item.label === "waterfall");
  assert.ok(scrolled.every((sheet, index) => Math.abs(sheet.uvOffset.y - falls[index].uvOffset.y) > 0.3), "the water falls");
  // The windows wake and sleep by quarters: a wall colour is a quarter, and the
  // quarters are not in step.
  const houses = (plan) => plan.draws.filter((item) => item.label === "house");
  assert.equal(houses(at(0)).length, 4, "four quarters of houses");
  const levels = (plan) => houses(plan).map((item) => item.emissive);
  assert.equal(new Set(levels(at(0)).map((value) => value.toFixed(2))).size, 4, "the quarters are lit differently");
  assert.ok(levels(at(700)).some((value, index) => Math.abs(value - levels(at(0))[index]) > 0.2), "and the levels change over the loop");
  assert.ok(levels(at(1440)).every((value, index) => Math.abs(value - levels(at(0))[index]) < 1e-6), "a quarter ends where it began");
  // Walkers: out for a quarter of their period, a wait, back, a wait; a lantern goes with each
  const walkers = (plan) => plan.draws.filter((item) => item.label === "walker");
  const lanterns = (plan) => plan.draws.filter((item) => item.label === "walker-lantern");
  assert.equal(walkers(at(0)).length, 8, "eight walkers");
  const place = (plan, index) => { const d = walkers(plan)[index]; return [d.position.x, d.position.y, d.position.z]; };
  const distance = (a, b) => Math.hypot(...a.map((value, axis) => value - b[axis]));
  // the sixth walker crosses the east pier in a quarter of 480 ticks, so 60 ticks in it is half way
  assert.ok(distance(place(at(0), 5), place(at(60), 5)) > 0.5, "a walker walks");
  assert.ok(distance(place(at(150), 5), place(at(210), 5)) < 1e-6, "and waits at the end");
  // and it walks on legs. Its bones are eleven hidden entities under it on tracks from two
  // hundred: a thigh swings, the other against it, a knee only bends back, and while it waits
  // at the end its heading comes round by a half turn for the way back
  const bone = (tick, track) => engine.sampleTracks(tick).find((sample) => sample.id === 200 + 5 * 12 + track).value;
  assert.ok(Math.abs(bone(20, 7).z) > 0.3, `a thigh swings: ${bone(20, 7).z}`);
  assert.ok(bone(20, 7).z * bone(20, 9).z < 0, "and the other thigh against it");
  // against the closed form: a stride of 27 ticks, its size 0.6 of a radian, and a dozen ticks of
  // coming up to the walk at each end of the leg
  for (const tick of [2, 10, 16, 24, 40, 60, 100]) {
    const energy = Math.min(tick, 120 - tick, 12) / 12;
    const expected = 0.6 * energy * Math.sin(2 * Math.PI * ((tick % 27) / 27));
    assert.ok(Math.abs(bone(tick, 7).z - expected) < 1e-3, `the swing follows the stride: ${tick} reads ${bone(tick, 7).z}, closed form ${expected}`);
  }
  for (const tick of [2, 9, 15, 23, 40]) {
    assert.ok(bone(tick, 8).z <= -0.049 && bone(tick, 10).z <= -0.049, `a knee only bends back: ${bone(tick, 8).z}`);
  }
  assert.ok(Math.abs(bone(300, 0).y - bone(60, 0).y - Math.PI) < 1e-3, "the heading comes round for the way back");
  assert.ok(Math.abs(bone(0, 0).y - bone(480, 0).y) < 1e-6, "and back to where it began at the loop's end");
  // every figure is one skinned mesh: the walkers' draws carry a bone palette, and nothing else does
  const skinned = walkers(at(0)).every((item) => item.boneBase >= 0);
  assert.ok(skinned, "a walker is drawn through its bones");
  assert.ok(at(0).draws.filter((item) => item.boneBase >= 0).length === 8, "and only the eight walkers are");
  // The lantern hangs from a bone of the torso, so it stays a hand's reach of the walker at every
  // tick and goes where the walker goes; its distance moves a little with the torso's sway
  const world = (draw) => { const m = draw.model; return [m[12], m[13], m[14]]; };
  for (const tick of [0, 30, 60, 90, 150, 210, 300]) {
    const reach = distance(world(lanterns(at(tick))[5]), world(walkers(at(tick))[5]));
    assert.ok(reach > 0.12 && reach < 0.17, `the lantern is carried: ${tick} reads ${reach}`);
  }
  const went = distance(world(walkers(at(60))[5]), world(walkers(at(0))[5]));
  const carried = distance(world(lanterns(at(60))[5]), world(lanterns(at(0))[5]));
  assert.ok(went > 0.5 && Math.abs(went - carried) < 0.02, `and goes where the walker goes: ${went} against ${carried}`);
  // a boat under way goes round the harbour with its bow along the way, its sail and lantern on it
  const sailors = (plan) => plan.draws.filter((item) => item.label === "sailing-boat");
  assert.equal(sailors(at(0)).length, 2, "two boats under way");
  const bow = (plan) => sailors(plan)[0];
  assert.ok(distance([bow(at(0)).position.x, 0, bow(at(0)).position.z], [bow(at(180)).position.x, 0, bow(at(180)).position.z]) > 3, "the boat crosses the harbour");
  assert.ok(Math.abs(bow(at(180)).rotation.y - bow(at(0)).rotation.y) > 1, "and turns as it goes");
  const sails = (plan) => plan.draws.filter((item) => item.label === "sail");
  assert.equal(sails(at(0)).length, 6, "a sail on every boat");
  // the lighthouse's beam goes round three times a loop, the crane swings out and back
  const beam = (plan) => draw(plan, "lighthouse-beam").rotation.y;
  assert.ok(Math.abs(beam(at(120)) - beam(at(0)) + Math.PI / 2) < 1e-3, "a quarter turn in 120 ticks");
  // half a turn in, the other way round; a draw reports its angle within ±π
  assert.ok(Math.abs(Math.abs(beam(at(240))) - Math.PI) < 1e-3, "half a turn in 240 ticks");
  const crane = (plan) => draw(plan, "crane").rotation.y;
  assert.ok(Math.abs(crane(at(240)) - crane(at(0)) + 0.8) < 0.05, "the crane swings back");
  assert.ok(Math.abs(draw(at(240), "crate").model[12] - draw(at(0), "crate").model[12]) > 0.3, "and its crate goes with it");
  // the shooting star is a line of drops in the sky at tick 300, and nothing the rest of the time
  const stars = (plan) => { const d = draw(plan, "shooting-star"); return Array.from(d.particleMatrices.slice(0, 25)).slice(12, 15); };
  assert.ok(stars(at(300)).some((value, axis) => Math.abs(value - draw(at(300), "shooting-star").position[["x", "y", "z"][axis]]) > 0.5), "the star is in flight at 300");
  for (const label of ["chimney-smoke", "fountain", "walker-lantern", "lighthouse-beam", "crane", "crate"]) {
    assert.ok(draw(at(0), label), `${label} is in the plan`);
  }
});

test("the castle stands on a plateau of its own: flat under its walls, and the harbour floor, the beach and the terraces are what they were away from it", () => {
  // the walls rise from 4.3: the ground is a hand's breadth under them everywhere they stand
  for (const [x, z] of [[0, 10.4], [2, 9], [-2, 9], [2, 11.8], [-2, 11.8], [0, 9], [0, 11.8], [1.2, 9.6], [-1.4, 11.2]]) {
    const ground = city_height_at(x, z);
    assert.ok(ground > 4.1 && ground <= 4.3, `under the castle at ${x}, ${z}: ${ground}`);
  }
  // the ledge under the top wall, then the first terrace at the mound's foot; the second
  // and the top terrace beside it; the beach and the sea floor in front of it
  assert.ok(Math.abs(city_height_at(0, 5.45) - 2.3) < 0.02, `the ledge: ${city_height_at(0, 5.45)}`);
  assert.ok(Math.abs(city_height_at(0, 3.6) - 0.8) < 0.02, `the first terrace: ${city_height_at(0, 3.6)}`);
  assert.ok(Math.abs(city_height_at(-6, 8.6) - 2.0) < 0.02, `the second terrace: ${city_height_at(-6, 8.6)}`);
  assert.ok(Math.abs(city_height_at(5.2, 11) - 3.2) < 0.02, `the top terrace beside the plateau: ${city_height_at(5.2, 11)}`);
  assert.ok(city_height_at(0, 0.4) < -0.3, `the sea floor: ${city_height_at(0, 0.4)}`);
  assert.ok(city_height_at(0, 3) > 0.6 && city_height_at(0, 3) < 0.85, `the promenade: ${city_height_at(0, 3)}`);
  // the skirt falls from the plateau to the terraces around it, and only there
  assert.ok(city_height_at(0, 14.6) > 3.4 && city_height_at(0, 14.6) < 5.0, `behind the castle: ${city_height_at(0, 14.6)}`);
  // and the mound is faced and climbed. Its two rings share one mesh of the castle's stone:
  // from the first terrace to the plateau, and open at the front — nothing of them stands
  // within arm's reach of the middle line below the gate. The stair is fifteen blocks from the
  // promenade's deck to the top wall's foot, a step lower for every block
  const harbour = create_agent_field(bytes);
  headless_build_scene(harbour, "city");
  const plan = harbour.renderAt(0);
  const manifest = harbour.installManifest();
  const box = (label) => {
    const draw = plan.draws.find((item) => item.label === label);
    const vertices = manifest.meshes.find((mesh) => mesh.id === draw.meshId).vertices;
    const span = (axis) => [Math.min(...vertices.filter((_, index) => index % 8 === axis)), Math.max(...vertices.filter((_, index) => index % 8 === axis))];
    return { draw, vertices, x: span(0), y: span(1), z: span(2) };
  };
  const wall = box("castle-wall");
  const stair = box("castle-stair");
  // (the mesh holds six pieces of the castle's own stone besides the mound's)
  const heights = wall.vertices.filter((_, index) => index % 8 === 1);
  assert.ok(Math.abs(wall.y[0] - 0.3) < 0.01 && heights.some((y) => Math.abs(y - 2.4) < 0.01) && heights.some((y) => Math.abs(y - 4.3) < 0.01), `the facing runs from the first terrace to the plateau: ${wall.y}`);
  assert.ok(Math.abs(wall.z[0] - 4.1) < 0.05, `and reaches the first terrace in front of the gate: ${wall.z[0]}`);
  let inFront = 0;
  for (let index = 0; index < wall.vertices.length; index += 8) {
    if (wall.vertices[index + 2] < 6.9) {
      inFront += 1;
      assert.ok(Math.abs(wall.vertices[index]) > 0.5, `the facing opens at the front for the stair: ${wall.vertices[index]}`);
    }
  }
  assert.ok(inFront >= 8 * 8, "eight lengths of it stand in front of the ward");
  assert.ok(stair.vertices.length === 45 * 24 * 8, "fifteen blocks and two cheeks each");
  assert.ok(Math.abs(stair.z[0] - 2.05) < 0.01 && Math.abs(stair.z[1] - 5.8) < 0.01, `the stair runs from the promenade to the top wall: ${stair.z}`);
  assert.ok(Math.abs(stair.y[1] - 4.38) < 0.01 && stair.y[0] < 0.8, `and from the ground to the top of the first cheek, a hand and a half over the top step: ${stair.y}`);
  assert.ok(Math.abs(stair.x[0] + 0.64) < 0.01 && Math.abs(stair.x[1] - 0.64) < 0.01, "a unit wide, and a cheek to either side");
  const tops = [];
  for (let block = 0; block < 15; block += 1) {
    const slice = stair.vertices.slice(block * 72 * 8, (block + 1) * 72 * 8);
    tops.push(Math.max(...slice.filter((_, index) => index % 8 === 1)));
  }
  assert.ok(tops.every((top, index) => index === 0 || Math.abs(tops[index - 1] - top - 0.22) < 0.005), "each a hand's breadth lower than the one behind it");
});

test("the page lists sixteen chapters, the flange last", () => {
  const scenes = headless_scene_list();
  assert.equal(scenes.length, 16);
  // nothing is hidden: every chapter the page can build is on its list
  assert.deepEqual(scenes.filter((item) => item.hidden).map((item) => item.id), []);
  assert.equal(scenes[12].id, "city");
  assert.equal(scenes[12].playLength, 1440);
  assert.equal(scenes[13].id, "yggdrasil");
  assert.equal(scenes[13].playLength, 1440);
  assert.equal(scenes[14].id, "rain");
  assert.equal(scenes[14].code, "15");
  assert.equal(scenes[14].playLength, 2880);
  assert.equal(scenes[14].defaultTick, 0);
  assert.equal(scenes[14].compareTick, 1500);
  assert.equal(scenes[14].stillSamples, 32);
  assert.equal(scenes[14].frameScale, 1.25);
  assert.equal(scenes[14].autoQuality, false);
  assert.equal(scenes[14].stillAperture, 0);
  assert.equal(scenes[15].id, "flange");
  assert.equal(scenes[15].code, "16");
  assert.equal(scenes[15].playLength, 720);
  assert.equal(scenes[15].defaultTick, 0);
  assert.equal(scenes[15].compareTick, 240);
  assert.equal(scenes[15].stillSamples, 24);
  assert.ok(Math.abs(scenes[15].stillAperture - 0.02) < 1e-4);
  assert.equal(scenes[15].stillFocus, 5.5);
  assert.equal(scenes[15].frameScale, 1);
  assert.equal(scenes[15].autoQuality, true);
  assert.equal(scenes[15].indirectStride, 6);
  // the page's cards are the chapters, in order
  const page = readFileSync(new URL("../demo/web/index.html", import.meta.url), "utf8");
  const cards = [...page.matchAll(/class="scene-card" data-scene="([^"]+)"/g)].map((match) => match[1]);
  assert.deepEqual(cards, scenes.map((item) => item.id));
  // the page takes the engine from where the plugin follows it on a CDN: the engine version's tag
  // — the tag is the version — changed together with plugin/engine.json by an engine version (the
  // dev server swaps in the checkout's build)
  const engine = /<meta name="a3dfm-engine" content="([^"]*)">/.exec(page)?.[1];
  assert.equal(engine, JSON.parse(readFileSync(new URL("../plugin/engine.json", import.meta.url), "utf8")).cdn);
  assert.doesNotMatch(page, /id="orbit-view"/, "the chapter uses cinematic camera movement, not an inspection button");
  // a step of the page wraps round the list
  for (const scene of scenes) {
    for (const delta of [-1, 1]) {
      const next = scenes[headless_scene_step(scene.index, delta)];
      assert.equal(next.hidden, false, `${scene.id}: a step of ${delta} lands on ${next.id}`);
    }
  }
  assert.equal(scenes[headless_scene_step(12, 1)].id, "yggdrasil");
  assert.equal(scenes[headless_scene_step(13, 1)].id, "rain");
  assert.equal(scenes[headless_scene_step(14, 1)].id, "flange");
  assert.equal(scenes[headless_scene_step(14, -1)].id, "yggdrasil");
  assert.equal(scenes[headless_scene_step(15, -1)].id, "rain");
  assert.equal(scenes[headless_scene_step(15, 1)].id, "studio");
});

test("the rain chapter is a 48-second, nine-shot CG short with a rigged father, Sleipnir, a shadow swarm and volumetric weather", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "rain"));
  const observation = engine.observe();
  assert.ok(observation.entityCount > 150 && observation.entityCount <= 512, "chapter entity budget");
  assert.equal(observation.scatterCount, 2);
  assert.equal(observation.lampCount, 3);
  assert.ok(observation.trackCount >= 250 && observation.trackCount <= 500, "chapter track budget");
  assert.equal(engine.tickRate(), 60);
  const labels = observation.entities.map((entity) => entity.label);
  for (const prefix of ["Car_MaiBach", "Char_Father", "Char_ChuZihang", "God_Odin", "Horse_Sleipnir", "Prop_Case", "Prop_LongBlade", "Prop_Gungnir", "FX_Rain", "FX_ShadowAssassin", "FX_ShadowSmoke", "FX_AuraDomain", "FX_GungnirRain", "FX_GungnirImpact", "FX_BloodMist", "FX_WaterWall", "FX_CityTraffic", "FX_CarWheelSpray", "Car_SteeringWheel", "rain-static-viaduct-deck", "rain-static-concrete-barriers", "rain-static-city-towers"]) {
    assert.ok(labels.some((label) => label.startsWith(prefix)), prefix);
  }
  assert.equal(labels.filter((label) => /^FX_ShadowAssassin_\d{2}$/.test(label)).length, 20);
  assert.equal(labels.filter((label) => label.startsWith("FX_ShadowAssassin_")).length, 260);
  assert.equal(labels.filter((label) => /^FX_ShadowAssassin_\d{2}_(UpperArm|Forearm|Thigh|Shin)_[LR]$/.test(label)).length, 160);
  // no two tracks share an id: every figure's channels and every effect keep their own
  const trackIds = engine.sampleTracks(1500).map((sample) => sample.id);
  assert.equal(new Set(trackIds).size, trackIds.length, "track ids are distinct");
  assert.equal(trackIds.length, observation.trackCount, "every track reports a sample");
  assert.equal(labels.filter((label) => label === "Horse_Sleipnir_Leg").length, 8);
  assert.equal(labels.filter((label) => label === "Horse_Sleipnir_Knee").length, 8);
  for (const label of ["Horse_Sleipnir_Body", "Horse_Sleipnir_Neck", "Horse_Sleipnir_Head", "Horse_Sleipnir_Tail", "Horse_Sleipnir_Ear_L", "Horse_Sleipnir_Ear_R", "Horse_Sleipnir_Tack", "Horse_Sleipnir_Armor", "Horse_Sleipnir_Gold"]) {
    assert.equal(labels.filter((item) => item === label).length, 1, label);
  }
  assert.equal(labels.filter((label) => label.startsWith("FX_GungnirRain_Spear_")).length, 4);
  assert.equal(labels.filter((label) => label.startsWith("FX_GungnirRain_Trail_")).length, 4);
  assert.equal(labels.filter((label) => label.startsWith("FX_WaterWall_Fragment_")).length, 8);
  const father = observation.entities.find((entity) => entity.label === "Char_Father");
  const fatherBody = observation.entities.find((entity) => entity.label === "Char_Father_Body");
  const rig = engine.skeletonReport({ target: father.id });
  assert.equal(rig.code, 0);
  assert.equal(rig.bones, 17, "the father has a full body rig");
  assert.equal(rig.roots, 1);
  const fatherMesh = engine.installManifest().meshes.find((mesh) => mesh.id === fatherBody.meshId);
  assert.ok(fatherMesh.vertexCount >= 8000 && fatherMesh.indices.length >= 40000, "the father is a figure of bricks with his hair, his coat, its collar and lapels");
  assert.equal(fatherMesh.bones.length, 17, "the father is one skinned mesh");
  assert.equal(fatherMesh.skin.length, fatherMesh.vertexCount * 2, "every father vertex carries skin words");
  const son = observation.entities.find((entity) => entity.label === "Char_ChuZihang");
  const sonBody = observation.entities.find((entity) => entity.label === "Char_ChuZihang_Body");
  assert.equal(engine.skeletonReport({ target: son.id }).bones, 17, "the son stands on his father's skeleton");
  const sonMesh = engine.installManifest().meshes.find((mesh) => mesh.id === sonBody.meshId);
  assert.ok(sonMesh.vertexCount >= 7000 && sonMesh.vertexCount < fatherMesh.vertexCount, "the son wears his own figure: the body under a short jacket, spiked hair and a hood rolled at his collar");
  assert.notEqual(sonMesh.id, fatherMesh.id, "bound to the copy his own bones pose");
  assert.equal(sonMesh.skin.length, sonMesh.vertexCount * 2, "every son vertex carries skin words");
  // the son's own figure is written at nine tenths in a frame whose road is 0.55 under his root, so his
  // soles stand on that road (until 2026-12-22 the copy went up as it was written, full size with its feet
  // at the root, and the son stood in the air beside the car); the father's stands on his road at height 0
  const heightRange = (mesh) => { let lo = Infinity, hi = -Infinity; for (let v = 0; v < mesh.vertexCount; v += 1) { lo = Math.min(lo, mesh.vertices[v * 8 + 1]); hi = Math.max(hi, mesh.vertices[v * 8 + 1]); } return [lo, hi]; };
  const [fatherLo, fatherHi] = heightRange(fatherMesh);
  const [sonLo, sonHi] = heightRange(sonMesh);
  assert.ok(Math.abs(fatherLo) < 0.004 && fatherHi > 1.85 && fatherHi < 1.95, `the father stands on his road, ${fatherLo} to ${fatherHi}`);
  assert.ok(Math.abs(sonLo + 0.55) < 0.004, `the son's lowest vertex ${sonLo} stands on the road 0.55 under his root`);
  assert.ok(sonHi - sonLo > 0.9 * (fatherHi - fatherLo) && sonHi - sonLo < 0.9 * (fatherHi - fatherLo) + 0.06, `the son is nine tenths of his father's height and a little more for his spikes (${(sonHi - sonLo).toFixed(3)} against ${(0.9 * (fatherHi - fatherLo)).toFixed(3)})`);
  assert.ok(Math.abs(sonHi - 1.218) < 0.01, `the son's crown stands at ${sonHi.toFixed(3)}: nine tenths of a figure in spikes, 0.55 under his root`);
  const manifest = engine.installManifest();
  const meshByLabel = (label) => {
    const entity = observation.entities.find((item) => item.label === label);
    return manifest.meshes.find((mesh) => mesh.id === entity.meshId);
  };
  assert.ok(meshByLabel("Maybach_Paint").vertexCount >= 6000, "the Maybach keeps its continuous hero body");
  const odinMesh = meshByLabel("God_Odin_Body");
  assert.equal(odinMesh.bones.length, 17, "Odin is one skinned mesh on the father's skeleton");
  assert.equal(odinMesh.skin.length, odinMesh.vertexCount * 2, "every Odin vertex carries skin words");
  assert.ok(odinMesh.vertexCount > fatherMesh.vertexCount + 2000, "Odin's figure carries a winged helmet, a beard, two shoulder pieces and a cloak over the body");
  const steedMesh = meshByLabel("Horse_Sleipnir_Body");
  assert.ok(steedMesh.vertexCount >= 15000, "Sleipnir carries one sculpted hide: barrel, neck and head, eight legs, hooves, feather, mane and tail");
  assert.equal(steedMesh.bones.length, 22, "Sleipnir is one skinned mesh on root, neck, head, tail, two ears, eight upper and eight lower legs");
  assert.equal(steedMesh.skin.length, steedMesh.vertexCount * 2, "every steed vertex carries skin words");
  assert.ok(meshByLabel("Horse_Sleipnir_Tack").vertexCount >= 1500 && meshByLabel("Horse_Sleipnir_Gold").vertexCount >= 2500, "the tack and its gold stand on the body");
  const assassinMesh = meshByLabel("FX_ShadowAssassin_00_Body");
  assert.ok(assassinMesh.vertexCount >= 3000 && assassinMesh.vertexCount < fatherMesh.vertexCount / 2 && assassinMesh.indices.length >= 15000, "each assassin is a figure of bricks under a pointed hood, its blade through its clip, cut with two fifths of the sides a hero's round parts take");
  assert.equal(assassinMesh.bones.length, 12, "each assassin keeps its own rig: eleven bones under its root (the hips, the chest, the head, an upper arm, a forearm, a thigh and a shin each side)");
  assert.equal(assassinMesh.skin.length, assassinMesh.vertexCount * 2, "every assassin vertex carries skin words");
  const assassinMeshes = labels.filter((label) => /^FX_ShadowAssassin_\d{2}_Body$/.test(label)).map((label) => meshByLabel(label));
  assert.equal(new Set(assassinMeshes.map((mesh) => mesh.id)).size, 20, "the twenty are twenty meshes, each bound to its own bones");
  for (const mesh of assassinMeshes) assert.deepEqual(Array.from(mesh.vertices), Array.from(assassinMeshes[0].vertices), "and one geometry");
  assert.equal(labels.some((label) => /^FX_ShadowAssassin_\d{2}_Blade$/.test(label)), false, "an assassin's blade is part of its figure, on its forearm's bone");
  const assassinBody = observation.entities.find((entity) => entity.label === "FX_ShadowAssassin_00_Body");
  assert.ok(assassinBody.emissive > 1 && assassinBody.emissiveTextureId > 0, `an assassin's material lets its eyes' glow through (${assassinBody.emissive}, map ${assassinBody.emissiveTextureId})`);
  for (const label of ["Char_Father_Body", "Char_ChuZihang_Body", "God_Odin_Body"]) assert.equal(observation.entities.find((entity) => entity.label === label).emissiveTextureId, 0, `${label} has no glow map`);
  const fatherPose = (tick) => {
    const plan = engine.renderAt(tick);
    const draw = plan.draws.find((entry) => entry.label === "Char_Father_Body");
    assert.ok(draw, `father body at ${tick}`);
    return Array.from(plan.bones.slice(draw.boneBase * 16, (draw.boneBase + 17) * 16));
  };
  const firstPose = fatherPose(0);
  assert.notDeepEqual(fatherPose(720), firstPose, "the sampled rig turns for the last stand");
  // the legs hang off the pelvis on every figure, so a seat, a crouch or a landing carries them with it
  for (const [figure, thigh] of [["Char_Father", "Thigh_L"], ["Char_ChuZihang", "Thigh_R"], ["God_Odin", "Thigh_L"], ["FX_ShadowAssassin_00", "Thigh_R"], ["FX_ShadowAssassin_19", "Thigh_L"]]) {
    const bone = observation.entities.find((entity) => entity.label === `${figure}_${thigh}`);
    assert.equal(observation.entities.find((entity) => entity.id === bone.parentId).label, `${figure}_Pelvis`, `${figure}_${thigh} hangs off the pelvis`);
  }
  // a foot planted stays where it landed while the root walks on under it (the closed form, read back):
  // the father's left from 345 to 509 and his right from 435 to 509, then his left again through the turn
  const joints = (figure, tick) => Array.from(rain_brick_joints_debug(figure, tick), Number);
  const rootAt = (tick) => Array.from(rain_brick_root_debug(tick), Number);
  const footWorld = (tick, slot) => {
    const root = rootAt(tick), at = joints(0, tick).slice(slot * 3, slot * 3 + 3), c = Math.cos(root[3]), s = Math.sin(root[3]);
    return [root[0] + at[0] * c + at[2] * s, root[1] + at[1], root[2] - at[0] * s + at[2] * c];
  };
  const drift = (slot, ticks) => { const first = footWorld(ticks[0], slot); return Math.max(...ticks.map((tick) => Math.hypot(...footWorld(tick, slot).map((value, axis) => value - first[axis])))); };
  assert.ok(Math.abs(footWorld(400, 13)[1] - 0.13) < 0.002, `the father's ankle stands an ankle's height over the road (${footWorld(400, 13)[1].toFixed(4)})`);
  assert.ok(drift(13, [350, 400, 450, 500]) < 0.002, `the father's left foot stays planted from 345 to 509 (it drifts ${drift(13, [350, 400, 450, 500]).toFixed(4)})`);
  assert.ok(drift(16, [440, 470, 500]) < 0.002, `his right foot stays planted from 435 to 509 (it drifts ${drift(16, [440, 470, 500]).toFixed(4)})`);
  assert.ok(drift(13, [700, 720, 740]) < 0.002, `his left foot stays planted through the turn from 690 to 748, turned root and all (it drifts ${drift(13, [700, 720, 740]).toFixed(4)})`);
  assert.ok(Math.hypot(rootAt(350)[0] - rootAt(500)[0], rootAt(350)[2] - rootAt(500)[2]) > 0.4 && rootAt(720)[3] > 0.3, "while his root walks on and turns under him");
  // a leg of bricks is straight at rest: the hip comes down as far as a stride needs, and no further
  const bone = (array, slot) => array.slice(slot * 3, slot * 3 + 3);
  const hip = (tick) => bone(joints(0, tick), 1)[1];
  assert.ok(Math.abs(hip(0) - 0.8) < 0.001 && hip(1262) < 0.62 && hip(1262) > 0.5, `the father's hip stands at 0.8 and drops into his lunge (${hip(1262).toFixed(3)})`);
  assert.ok(hip(1330) > hip(1262) + 0.1, "and comes back up as he recovers");
  // an assassin crouched over the case: low, a knee forward, its boot an ankle's height over the road;
  // and the domain holds it still
  const crouch = joints(3, 760);
  assert.ok(bone(crouch, 1)[1] < 0.45 && bone(crouch, 12)[2] < bone(crouch, 11)[2] - 0.2 && Math.abs(bone(crouch, 13)[1] - 0.13) < 0.002, `the first assassin crouches low (${bone(crouch, 1)[1].toFixed(3)}) with its left knee forward (${bone(crouch, 12)[2].toFixed(3)} against its hip's ${bone(crouch, 11)[2].toFixed(3)}) on its boot (${bone(crouch, 13)[1].toFixed(3)})`);
  assert.deepEqual(joints(3, 1300), joints(3, 1799), "the domain holds an assassin still");
  assert.notDeepEqual(joints(3, 760), joints(3, 1300), "but only from 1260: before that it sways");
  assert.notDeepEqual(fatherPose(2340), firstPose, "the sampled rig leaps into the finishing strike");
  for (const tick of [0, 300, 510, 600, 720, 900, 1080, 1200, 1500, 1800, 1940, 2160, 2340, 2460, 2520, 2600, 2700, 2760, 2840, 2880]) {
    const plan = engine.renderAt(tick);
    assert.equal(plan.tick, tick);
    assert.equal(plan.tickRate, 60);
    assert.equal(plan.scatters.length, 2, `fields at ${tick}`);
    assert.ok(plan.draws.reduce((sum, draw) => sum + (draw.particleCount || 0), 0) <= 1024, `particle budget at ${tick}`);
    assert.deepEqual(engine.lint().findings.filter((finding) => finding.severity === "error"), [], `lint at ${tick}`);
  }
  const cameraAt = (tick) => {
    const samples = engine.sampleTracks(tick);
    return {
      position: samples.find((sample) => sample.property === "cameraPosition").value,
      target: samples.find((sample) => sample.property === "cameraTarget").value,
    };
  };
  const distance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y, a.z - b.z);
  const opening = cameraAt(0);
  assert.ok(opening.position.x > 6.5 && opening.position.y > 2.0, "the opening looks across the elevated bridge from outside its edge");
  assert.ok(opening.target.y < 0, "the opening aims below deck height so the piers and lower city read");
  const spearView = cameraAt(1800);
  assert.ok(spearView.position.y > 7.0 && spearView.target.y < 0, "the spear shot keeps the viaduct section in view");
  for (const cut of [300, 600, 900, 1080, 1800, 2160, 2520, 2760]) {
    assert.ok(distance(cameraAt(cut - 1).position, cameraAt(cut).position) > 1.5, `hard cut into shot at ${cut}`);
  }
  const orbit = [1080, 1260, 1440, 1620, 1799].map((tick) => ({ tick, ...cameraAt(tick) }));
  for (const sample of orbit) {
    const radius = Math.hypot(sample.position.x - sample.target.x, sample.position.z - sample.target.z);
    assert.ok(Math.abs(radius - 6.2) < 0.02, `orbit radius at ${sample.tick}`);
    assert.ok(Math.abs(sample.target.x + 0.4) < 1e-3 && Math.abs(sample.target.y - 1.2) < 1e-3 && Math.abs(sample.target.z + 3.2) < 1e-3, `orbit target at ${sample.tick}`);
    assert.ok(sample.position.y >= 2.39 && sample.position.y <= 3.01, `orbit height at ${sample.tick}`);
  }
  let swept = 0;
  for (let index = 1; index < orbit.length; index += 1) {
    const previous = orbit[index - 1];
    const current = orbit[index];
    const a = Math.atan2(previous.position.z - previous.target.z, previous.position.x - previous.target.x);
    const b = Math.atan2(current.position.z - current.target.z, current.position.x - current.target.x);
    let delta = b - a;
    while (delta < -Math.PI) delta += Math.PI * 2;
    while (delta > Math.PI) delta -= Math.PI * 2;
    swept += delta;
  }
  assert.ok(near(swept, Math.PI * 1.5, 0.02), `the cinematic orbit sweeps 270 degrees, swept ${swept}`);
  const trackAt = (tick, label, property) => {
    const target = observation.entities.find((entity) => entity.label === label).id;
    return engine.sampleTracks(tick).find((sample) => sample.target === target && sample.property === property).value;
  };
  const carAt = (tick) => trackAt(tick, "Car_MaiBach", "position");
  assert.ok(trackAt(30, "Char_Father_Chest", "position").y > trackAt(0, "Char_Father_Chest", "position").y + 0.005, "the father keeps a subtle breathing cycle");
  assert.ok(near(carAt(1500).z, carAt(1320).z, 1e-4), "the Maybach holds through the battle");
  assert.ok(carAt(2700).z > carAt(2640).z + 1.5, "the Maybach reverses before the escape");
  assert.ok(carAt(2840).z < -12, "the Maybach clears the water wall");
  assert.ok(trackAt(420, "Prop_Case", "position").y > 2.9, "the suitcase rises from the throw");
  assert.ok(trackAt(510, "Prop_Case", "position").z < -3.7, "the suitcase lands beyond the father");
  assert.ok(trackAt(2340, "Char_Father", "position").y > 1.3, "the father leaps for the finishing strike");
  assert.ok(trackAt(1200, "FX_AuraDomain", "scale").x > 7.9, "the aura domain opens");
  assert.ok(trackAt(1980, "FX_AuraDomain", "scale").x < 0.02, "the aura domain closes");
  assert.ok(trackAt(1890, "FX_GungnirRain_0", "position").y < 4, "the first Gungnir spear falls");
  assert.ok(trackAt(1950, "FX_GungnirRain_0", "position").y < 0.2, "the first Gungnir spear reaches the road");
  assert.ok(trackAt(1950, "FX_GungnirImpact_0", "opacity").x > 0.8, "the first Gungnir impact flashes");
  assert.ok(trackAt(2740, "FX_WaterWall", "opacity").x > 0.29, "the water wall rises across the escape");
  assert.ok(trackAt(2806, "FX_WaterWall_Fragment_0", "opacity").x > 0.3, "the water wall breaks as the car passes");
  assert.ok(near(trackAt(2792, "FX_GungnirRain_3", "position").z, -6.0, 0.05) && carAt(2792).z > -6.0 && carAt(2804).z < -6.0, "the wall stands at z = -6 and the car goes through it after the spear");
  assert.ok(trackAt(0, "Char_ChuZihang", "position").x < -1.5, "the son starts outside the car");
  assert.ok(trackAt(660, "Char_ChuZihang", "position").x > -0.4, "the son gets into the driver seat");
  assert.ok(near(trackAt(0, "Char_ChuZihang_Pelvis", "position").y, 0.17, 0.005), "the son stands on the road by the open door, his hips an ankle and a leg up at nine tenths");
  assert.ok(trackAt(700, "Char_ChuZihang_Pelvis", "position").y < 0.05, "the son sits in the driver's seat once in");
  assert.ok(trackAt(900, "Char_ChuZihang_Head", "rotation").y > trackAt(700, "Char_ChuZihang_Head", "rotation").y + 0.3, "the son turns to his father through the window");
  assert.ok(trackAt(630, "Maybach_Driver_Door_Hinge", "rotation").y < -0.5, "the driver door opens outward");
  const odinHand = (tick) => joints(2, tick).slice(10 * 3, 10 * 3 + 3);
  assert.ok(odinHand(1980)[2] < odinHand(1800)[2] - 0.12 && odinHand(2360)[2] < odinHand(2100)[2] - 0.12 && odinHand(2100)[2] > odinHand(1980)[2] + 0.1, "Odin drives Gungnir forward with his arm at 1980, draws it back, and drives it again at 2360");
  assert.ok(trackAt(2760, "Prop_LongBlade_Thrown", "position").z < -5.0, "the father throws his blade");
  assert.ok(carAt(2879).z < -12.9, "the escape holds on the final storybeat instead of rewinding");
  assert.ok(cameraAt(2340).target.y > cameraAt(2160).target.y + 1.0, "the camera follows the father's leap");
  assert.ok(distance(cameraAt(2460).position, trackAt(2460, "Char_Father", "position")) < 5.0, "the camera stays with the father's fall");
  assert.ok(Math.abs(distance(cameraAt(2790).position, carAt(2790)) - distance(cameraAt(2760).position, carAt(2760))) < 0.8, "the escape camera keeps pace as the car pulls away");
  assert.ok(near(cameraAt(2879).position.z, -4.2, 1e-3) && near(cameraAt(2830).position.z, cameraAt(2879).position.z, 1e-6), "the escape camera slows to a stop by the middle pier");
  assert.ok(distance(cameraAt(2879).position, carAt(2879)) > distance(cameraAt(2760).position, carAt(2760)) + 3.0, "the car goes on through the pylon gate and leaves the camera behind");
  assert.ok(trackAt(540, "Prop_Case_Glow", "opacity").x > 0.8, "the suitcase glows to lure the swarm");
  assert.ok(trackAt(1500, "FX_ShadowAssassin_00_Body", "opacity").x > 0.9, "the assassins freeze inside the domain");
  assert.ok(trackAt(1920, "FX_ShadowAssassin_00_Body", "opacity").x < 0.4, "the frozen assassins break apart");
  assert.ok(distance(trackAt(480, "FX_ShadowAssassin_00", "position"), trackAt(1980, "FX_ShadowAssassin_00", "position")) > 2.0, "each assassin scatters individually");
  assert.notDeepEqual(trackAt(480, "FX_ShadowAssassin_00_UpperArm_L", "rotation"), trackAt(1920, "FX_ShadowAssassin_00_UpperArm_L", "rotation"), "the assassins have articulated limbs");
  assert.ok(trackAt(1500, "FX_ShadowAssassin_00_Body", "opacity").x >= 0.999, "on its plateau an assassin is whole: below 1 it would blend and show the backs of its blocks");
  assert.ok(trackAt(2792, "FX_GungnirRain_3", "scale").x > 0.9, "the second Gungnir strike reaches the water wall");
  assert.ok(trackAt(2792, "FX_WaterWall_Impact", "opacity").x > 0.8, "the water wall impact flashes");
});

test("the ash is alive and Norse: Níðhöggr gnaws at the root in bouts and its coil lies still while the tail wags, Ratatoskr carries the eagle's words to the dragon and climbs the bark for the eagle's answer, the Norns scoop their well over the root of the ash where their shot stands nearest, the eagle turns its head right round to the squirrel on its limb, the four of the tale are drawn, and the loop closes", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "yggdrasil"));
  const samples = engine.sampleTracks(133);
  const ids = samples.map((sample) => sample.id);
  assert.equal(new Set(ids).size, ids.length, "track ids are distinct");
  assert.equal(ids.length, engine.observe().trackCount, "every track reports a sample");
  const track = (id, tick) => engine.sampleTracks(tick).find((sample) => sample.id === id).value;
  const vector = (value) => [value.x, value.y, value.z];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const sub = (a, b) => a.map((value, axis) => value - b[axis]);
  const length = (a) => Math.hypot(...a);
  const close = (actual, expected, what, tolerance = 1e-4) => assert.ok(actual.every((value, slot) => Math.abs(value - expected[slot]) < tolerance), `${what} (${actual.map((value) => value.toFixed(4)).join(", ")} against ${expected.map((value) => value.toFixed(4)).join(", ")})`);
  const sstep = (from, to, value) => { const c = Math.min(1, Math.max(0, (value - from) / (to - from))); return c * c * (3 - 2 * c); };
  const bump = (t, centre, half) => { const u = (t - centre) / half; if (u <= -1 || u >= 1) return 0; const c = Math.cos(Math.PI / 2 * u); return c * c; };
  const world = (plan, label) => {
    const draw = plan.draws.find((item) => item.label === label);
    assert.ok(draw, `${label} is drawn`);
    return draw;
  };
  const at = (tick) => engine.renderAt(tick);
  // how many of an emitter's particles are alive at a tick: a dead one is drawn at no size
  const alive = (plan, label) => {
    const draw = plan.draws.find((item) => item.label === label);
    let count = 0;
    for (let k = 0; draw && k < draw.particleCount; k += 1) {
      if (Math.hypot(draw.particleMatrices[25 * k], draw.particleMatrices[25 * k + 1], draw.particleMatrices[25 * k + 2]) > 1e-6) count += 1;
    }
    return count;
  };
  // Níðhöggr gnaws as a reptile does: a bout of 240 ticks, five bites and a tear. A bite opens
  // the mouth slowly to 0.16 of a radian and shuts it in a snap; the tear opens it to 0.34,
  // pulls the head off the root and wrenches it toward its own side, and the bite creeps along
  // the root from bout to bout. The jaw turns about the side axis of the head (track 126); the
  // skull takes 0.45 of the nod and the turn (125) and the eight bones of the neck the rest,
  // each a few ticks behind the one above
  const aims = [0, 1, 2, 3, 1, 0];
  const gnaw = (tick) => {
    const order = Math.floor(tick / 240) % 6, within = tick - 240 * Math.floor(tick / 240);
    const aim = 0.022 * (aims[order] + (aims[(order + 1) % 6] - aims[order]) * sstep(208, 238, within));
    if (within < 150) {
      const bite = Math.floor(within / 30), share = (within - 30 * bite) / 30, side = bite % 2 === 0 ? 1 : -1;
      return { order, within, gape: 0.16 * sstep(0, 0.4, share) * (1 - sstep(0.5, 0.63, share)), nod: -(0.01 + 0.024 * bump(share, 0.735, 0.22)), turn: aim + 0.03 * side * bump(share, 0.775, 0.225) };
    }
    const wrenched = sstep(166, 191, within) * (1 - sstep(205, 234, within));
    const wide = within < 195 ? sstep(150, 168, within) * (1 - sstep(181, 195, within)) : 0;
    const slack = within >= 195 ? bump(within, 210.5, 13.5) : 0;
    return { order, within, gape: 0.34 * wide + 0.05 * slack, nod: -0.01 + 0.1 * wrenched, turn: aim + 0.26 * wrenched };
  };
  // the head's side axis is level and square to the heading (-0.28, 0.92, 0.28): the dragon
  // stands in the well under the root's arch and gnaws its underside, so a nod is positive off
  // the root
  const side = [0.28, 0, 0.28].map((value) => value / Math.hypot(0.28, 0.28));
  for (const tick of [12, 20, 42, 50, 174, 196, 1000]) {
    // (a turn is kept to about a thousandth of a radian)
    close(vector(track(126, tick)), side.map((value) => value * gnaw(tick).gape), `tick ${tick}: the jaw's turn`, 6e-4);
  }
  const tear = gnaw(191);
  assert.ok(Math.abs(gnaw(174).gape - 0.34) < 1e-9 && Math.abs(tear.nod - 0.09) < 1e-9 && Math.abs(tear.turn - 0.26) < 1e-9, "the tear: the mouth widest at 174, the head lifted off the root and wrenched by 191");
  // the skull nods about its side and turns about its crown, which for a head that looks up is a
  // line along the horizon
  const looking = [-0.28, 0.92, 0.28].map((value) => value / Math.hypot(0.28, 0.92, 0.28));
  const crown = cross(looking, side);
  close(vector(track(125, 191)), [0, 1, 2].map((axis) => 0.45 * (tear.nod * side[axis] + tear.turn * crown[axis])), "the skull takes 0.45 of the nod and the turn", 6e-4);
  // what adds up to a whole turn of the head is the sum down the neck and the skull: the bone at
  // the seam takes a fifth, the next a seventh, and so by halves down to the body, each a few
  // ticks behind the one above; the bones below the neck stay still
  const shares = [0.2, 0.14, 0.1, 0.06, 0.03, 0.012, 0.005, 0.003], delays = [0, 3, 7, 12, 18, 25, 32, 40];
  assert.ok(Math.abs(0.45 + shares.reduce((sum, share) => sum + share, 0) - 1) < 1e-9, "the skull and the neck share the head's motion out to a whole");
  const atTheSeam = [23, 24].map((bone) => length(vector(track(99 + bone, 191))));
  assert.ok(atTheSeam[0] > 0.02 && atTheSeam[1] > atTheSeam[0] * 1.3, `the bone at the seam turns most (${atTheSeam.map((value) => value.toFixed(4)).join(", ")})`);
  for (const bone of [16, 17, 18, 19]) assert.ok(length(vector(track(99 + bone, 191))) < 1e-3, `tick 191: bone ${bone}, below the neck, stays still`);
  // and the head itself turns by that sum: read between a bite and the tear through the plan's
  // palette, as the rotation it is, to the first order of its parts
  const facing = (tick) => {
    const base = world(at(tick), "nidhogg-head").boneBase;
    const skull = at(tick).bones.slice(16 * (base + 26), 16 * (base + 27));
    return [0, 1, 2].map((row) => [skull[row], skull[4 + row], skull[8 + row]]);
  };
  const after = facing(191), before = facing(100);
  const r = after.map((row, i) => before.map((other, j) => row[0] * other[0] + row[1] * other[1] + row[2] * other[2]));
  const w = 0.5 * Math.sqrt(Math.max(1 + r[0][0] + r[1][1] + r[2][2], 0));
  const angle = 2 * Math.acos(Math.min(1, w));
  const bite = gnaw(100);
  let expectedNod = 0.45 * (tear.nod - bite.nod), expectedTurn = 0.45 * (tear.turn - bite.turn);
  shares.forEach((share, k) => {
    const late = gnaw(191 - delays[k]), was = gnaw(100 - delays[k]);
    expectedNod += share * (late.nod - was.nod);
    expectedTurn += share * (late.turn - was.turn);
  });
  // (the parts do not add up as plain vectors when the neck rises as steeply as this one, each
  // bone turning about a crown of its own: the head turns by more than the skull alone and by
  // no more than the whole)
  const skullAlone = 0.45 * Math.hypot(tear.nod - bite.nod, tear.turn - bite.turn), whole = Math.hypot(expectedNod, expectedTurn);
  assert.ok(angle > skullAlone + 0.04 && angle < whole + 0.02, `between a bite and the tear the head turns by more than the skull alone and by no more than the whole of its parts (${angle.toFixed(4)}; the skull alone ${skullAlone.toFixed(4)}, the whole ${whole.toFixed(4)})`);
  // the coil lies still: every bone of the spine below the neck is at rest away from a tear
  for (const bone of [0, 1, 2, 3, 4, 8, 12, 16]) close(vector(track(100 + bone, 100)), [0, 0, 0], `tick 100: bone ${bone}`, 1e-6);
  // at every other tear the tail flicks toward its tip, most at the tip; the fourth bone turns
  // back through the sum of the flick and is moved by what the flick carried it (track 127, a
  // relative place), so the tail wags and nothing beyond it stirs
  const flick = (bone, tick) => { const { order, within } = gnaw(tick); return (1 - bone / 3) * 0.3 * (order % 2 === 0 ? 1 : 0.45) * bump(within, 194 - bone * 6, 20); };
  for (const bone of [0, 1, 2]) {
    const turn = track(100 + bone, 191).y;
    assert.ok(Math.abs(turn - flick(bone, 191)) < 2e-3, `tick 191: bone ${bone} of the tail flicks (${turn.toFixed(4)} against ${flick(bone, 191).toFixed(4)})`);
  }
  assert.ok(flick(0, 191) > flick(1, 191) && flick(1, 191) > flick(2, 191) && flick(2, 191) > 0, "most at the tip");
  close(vector(track(103, 191)), [0, -(flick(0, 191) + flick(1, 191) + flick(2, 191)), 0], "the fourth bone turns back through the sum of the flick", 5e-3);
  assert.ok(flick(0, 191) > 0.27 && flick(0, 431) > 0.1 && flick(0, 431) < 0.15, "and a lighter flick at every other tear");
  assert.ok(flick(2, 176) / 0.1 > 0.75 && flick(0, 176) / 0.3 < 0.04, "the wave sets out from the root of the tail and reaches its tip after it");
  assert.ok(Math.abs(track(100, 431).y - flick(0, 431)) < 2e-3, `tick 431: the lighter flick (${track(100, 431).y.toFixed(4)} against ${flick(0, 431).toFixed(4)})`);
  close(vector(track(127, 100)), [0, 0, 0], "away from a tear the fourth bone is where it was", 1e-6);
  const hide = engine.installManifest().meshes.find((item) => item.id === world(at(0), "nidhogg").meshId);
  const rings = (tick) => skinned(hide, at(tick), world(at(tick), "nidhogg").boneBase, 34);
  const still = rings(100);
  for (const tick of [180, 191]) {
    const moved = rings(tick);
    const off = (joint) => length(sub([moved[171 * joint], moved[171 * joint + 1], moved[171 * joint + 2]], [still[171 * joint], still[171 * joint + 1], still[171 * joint + 2]]));
    assert.ok(off(16) > 0.1, `tick ${tick}: the tail swings (${off(16).toFixed(3)})`);
    for (const joint of [24, 32, 64, 96, 128]) assert.ok(off(joint) < 2e-3, `tick ${tick}: the ring at joint ${joint} of the coil stands still (${off(joint).toFixed(4)})`);
  }
  // the chips let go at every tear: bark from under the teeth, a tenth of a unit under the root
  // (the chips stand at the snout, which is the root's underside), out and down into the well
  assert.ok(alive(at(200), "nidhogg-chips") > 0, "bark flies at a tear");
  assert.equal(alive(at(100), "nidhogg-chips"), 0, "and none between tears");
  // Ratatoskr's errand, from the stops the scene lays down: on its hind legs at the root beside
  // the dragon's snout for the first forty ticks, then in along the root, up the bark a hair off
  // it, round onto the eagle's limb and up on its hind legs there, back down the bark head first
  // with a stop half way, and home along the root
  const route = Array.from(squ_route_debug());
  const stops = [];
  for (let k = 0; k + 9 < route.length; k += 10) stops.push({ tick: route[k], at: route.slice(k + 1, k + 4), ahead: route.slice(k + 4, k + 7), back: route.slice(k + 7, k + 10) });
  const stop = (tick) => stops.find((item) => item.tick === tick);
  const pose = (tick) => { const p = Array.from(squ_pose_debug(tick)); return { at: p.slice(0, 3), facing: p.slice(3, 6), speed: p[9] }; };
  const trunkRadius = (height) => 2.7 * (1 - Math.min(Math.max(height / 19, 0), 1)) ** 0.62 + 0.3;
  const home = stop(0);
  assert.ok(home && home.ahead[1] > 0.8, "it opens on its hind legs on the root");
  close(stop(40).at, home.at, "and stands there while it speaks", 1e-6);
  const snout = [0, 1, 2].map((axis) => world(at(0), "nidhogg-chips").model[12 + axis] + (axis === 1 ? 0.1 : 0));
  const flat = (v) => { const n = Math.hypot(v[0], v[2]); return [v[0] / n, 0, v[2] / n]; };
  const toSnout = sub(snout, home.at);
  assert.ok(dot(flat(home.ahead), flat(toSnout)) > 0.995, `facing the dragon's snout (${toSnout.map((value) => value.toFixed(2)).join(", ")})`);
  close(stop(1350).at, home.at, "home again by tick 1350", 1e-6);
  close(stop(1440).at, home.at, "and where it started a loop later", 1e-6);
  assert.deepEqual(stop(1440).ahead, home.ahead, "facing the dragon again");
  const heading = [Math.cos(2.2), 0, Math.sin(2.2)];
  assert.ok(Math.abs(stop(750).ahead[1] - 0.774) < 2e-3 && Math.abs(dot(stop(750).ahead, heading) - 0.633) < 2e-3, "on the eagle's limb it stands up facing out along it, to the eagle");
  close(stop(684).at, stop(750).at, "and stands there a while", 1e-6);
  assert.ok(stop(670) && dot(stop(670).ahead, stop(750).ahead) > 0.8 && stop(670).ahead[1] < 0.5 && stop(684) && stop(684).ahead[1] > 0.77, "it arrives running out along the limb toward the eagle and rises to face the same way, over fourteen ticks");
  // its paws on the bark from the foot of the ash to the top and down again: 0.17 out from the
  // trunk's axis at every stop, and never more than that nor less than 0.11 between two, where
  // the way round the trunk cuts the corner
  const offBark = (tick) => { const here = pose(tick).at; return Math.hypot(here[0] - 0.05, here[2] + 2) - trunkRadius(here[1]); };
  for (const tick of [190, 216, 346, 560, 910, 1050, 1258]) assert.ok(Math.abs(offBark(tick) - 0.17) < 2e-3, `tick ${tick}: a hair off the bark (${offBark(tick).toFixed(4)})`);
  for (const tick of [370, 390, 410, 430, 450, 470, 490, 510, 530, 550, 920, 940, 960, 980, 1000, 1020, 1040, 1120, 1140, 1160, 1180, 1200, 1220, 1240]) {
    assert.ok(offBark(tick) > 0.11 && offBark(tick) < 0.1705, `tick ${tick}: a hair off the bark (${offBark(tick).toFixed(4)})`);
  }
  // it stands at the foot of the ash from 190 to 360, looking along the bark, and the shot of
  // the trunk is there for the whole climb
  assert.ok(pose(250).speed === 0 && pose(340).speed === 0 && pose(250).at[1] < 3.1, "a look at the foot of the ash first");
  assert.ok(pose(450).speed > 2 && pose(450).at[1] > 4 && pose(550).at[1] > 12, "then it climbs, three units a second, in the shot of the trunk");
  assert.ok(pose(1050).speed === 0 && Math.abs(pose(1050).at[1] - 5.3) < 1e-3 && pose(1114).speed === 0, "and stops half way down, in the shot of the trunk, from tick 1050 to 1115");
  assert.ok(pose(1200).speed > 0.5 && pose(1200).at[1] < pose(1115).at[1] - 0.3, "then goes on down");
  // in the shot of the trunk it is where its track puts it
  const here = vector(track(90, 1060));
  close([0, 1, 2].map((axis) => world(at(1060), "ratatoskr").model[12 + axis]), here, "tick 1060: the squirrel is drawn where its track puts it");
  assert.ok(Math.abs(here[1] - 5.3) < 0.01, "stopped half way down the trunk in its shot");
  // the Norns: three at Urðarbrunnr, and one of them with a horn. Her day is 480 ticks and
  // stands 36 back, so that the pour falls where the shot of the well is nearest: her right
  // arm is down and back as she stoops to fill the horn, up with it at 798, and forward as the
  // water leaves it from 838. The water hangs on the mouth of the horn and leaves it the way
  // the horn points
  assert.equal(engine.observe().entities.filter((entity) => entity.label === "norn").length, 3, "three Norns at Urðarbrunnr");
  assert.equal(engine.observe().entities.filter((entity) => entity.label === "norn-horn").length, 1, "one horn among them");
  const rows = [[0, [0, 0, 0, 0.05, 0.1, 0.05, 0.1]], [200, [0, 0, 0, 0.05, 0.1, 0.05, 0.1]], [290, [-0.3, -0.8, 0.55, 0.3, 0.1, -0.35, 0.1]], [325, [-0.3, -0.8, 0.55, 0.3, 0.1, -0.35, 0.1]], [345, [-0.3, -0.8, 0.55, 0.3, 0.1, 0.45, 0.25]], [360, [0, -0.05, 0, 0.1, 0.15, 1.4, 0.3]], [390, [0, 0.1, -0.25, 0.1, 0.15, 0.2, 0.3]], [420, [0, 0.1, -0.25, 0.1, 0.15, 0.2, 0.3]], [470, [0, 0, 0, 0.05, 0.1, 0.05, 0.1]]];
  const arm = (tick) => {
    const within = (tick + 36) % 480;
    let k = 0;
    while (k < rows.length - 2 && within >= rows[k + 1][0]) k += 1;
    const share = sstep(rows[k][0], rows[k + 1][0], within);
    return rows[k][1][5] + (rows[k + 1][1][5] - rows[k][1][5]) * share;
  };
  for (const tick of [771, 798, 810, 858, 900, 1002]) close([track(45, tick).z], [arm(tick)], `tick ${tick}: her right arm`);
  assert.ok(arm(771) < -0.3 && arm(798) > 0.9 && arm(858) < 0.25, "down into the well, up with the horn, forward over the root");
  // the turn of her hips is a track on her own body, and a relative one: an absolute track
  // took the way she was set to face, toward the well, away with it
  assert.equal(engine.sampleTracks(300).find((sample) => sample.id === 40).relative, true, "the turn of her hips adds to the way she was set");
  const hornEntity = engine.observe().entities.find((entity) => entity.label === "norn-horn");
  const streamEntity = engine.observe().entities.find((entity) => entity.label === "norn-stream");
  assert.equal(streamEntity.parentId, hornEntity.id, "the water hangs on the horn");
  assert.equal(alive(at(800), "norn-stream"), 0, "no water before the horn tips");
  assert.ok(alive(at(860), "norn-stream") > 10 && alive(at(880), "norn-stream") > 10, "the well's water is in the air while the shot of the well stands there");
  // the mouth of the horn is where the chain of her arm puts it: the water, a child of the
  // horn, stands on it at every tick, through the swing and the pour and after it
  const drawOf = (wanted, id) => wanted.draws.find((draw) => draw.id === id);
  const mouthOf = (draw) => [0, 1, 2].map((axis) => draw.model[4 + axis] * 0.105 + draw.model[12 + axis]);
  for (const tick of [812, 826, 840, 852, 864, 880, 900]) {
    const here = at(tick);
    const held = drawOf(here, hornEntity.id);
    const water = drawOf(here, streamEntity.id);
    assert.ok(held && water, `tick ${tick}: the horn and its water are drawn`);
    close([water.model[12], water.model[13], water.model[14]], mouthOf(held), `tick ${tick}: the water stands on the mouth of the horn`, 1e-4);
  }
  // raised to pour, the horn points forward over the water of the well and up, and every drop
  // has left the mouth that way: a drop's flight read back, with the fall taken out of it,
  // lies inside the cone of the horn's own way, at a speed the emitter's own law allows
  const pouring = 854;
  const raised = drawOf(at(pouring), hornEntity.id);
  const pourWay = [raised.model[4], raised.model[5], raised.model[6]];
  const pourUnit = pourWay.map((value) => value / length(pourWay));
  const pourMouth = mouthOf(raised);
  const toWell = flat([-9.6 - pourMouth[0], 0, 3.0 - pourMouth[2]]);
  assert.ok(dot(flat(pourUnit), toWell) > 0.95, `the horn points over the water of the well (${dot(flat(pourUnit), toWell).toFixed(3)})`);
  assert.ok(pourUnit[1] > 0.4 && pourUnit[1] < 0.7, `its mouth up and forward (${Math.asin(pourUnit[1]).toFixed(2)} above the flat)`);
  const isDrawn = (tick, k) => { const m = drawOf(at(tick), streamEntity.id).particleMatrices; return Math.hypot(m[25 * k], m[25 * k + 1], m[25 * k + 2]) > 1e-6; };
  // the matrices are a view on the engine's memory that the next tick overwrites: copied before
  // the ticks before it are read
  const pourDrops = Float32Array.from(drawOf(at(pouring), streamEntity.id).particleMatrices);
  let widest = 0;
  let slowest = Infinity;
  let fastest = 0;
  let read = 0;
  for (let k = 0; k < drawOf(at(pouring), streamEntity.id).particleCount; k += 1) {
    if (!isDrawn(pouring, k)) continue;
    // the tick the drop was born is the first it is drawn at
    let born = pouring;
    while (born > 820 && isDrawn(born - 1, k)) born -= 1;
    const seconds = (pouring - born) / 60;
    if (seconds < 0.1) continue;
    const place = [pourDrops[25 * k + 12], pourDrops[25 * k + 13], pourDrops[25 * k + 14]];
    const thrown = sub(place, pourMouth).map((value, axis) => value / seconds + (axis === 1 ? 2.2 * seconds / 2 : 0));
    const speed = length(thrown);
    widest = Math.max(widest, Math.acos(Math.min(1, dot(thrown, pourUnit) / speed)));
    slowest = Math.min(slowest, speed);
    fastest = Math.max(fastest, speed);
    read += 1;
  }
  // the births are spread over the twenty two ticks of the burst, so at 854 half the drops are six ticks old or more
  assert.ok(read > 25, `${read} drops read back`);
  assert.ok(widest < 0.2, `every drop left the mouth inside the cone of the horn's way (the widest ${widest.toFixed(3)} rad against its spread 0.16)`);
  assert.ok(slowest > 0.95 && fastest < 1.86, `at the speeds the emitter's law gives (${slowest.toFixed(2)} to ${fastest.toFixed(2)})`);
  // it comes down on the water of the well, inside its white stones, and has run out
  const landing = Float32Array.from(drawOf(at(912), streamEntity.id).particleMatrices);
  let lowest = Infinity;
  let where = null;
  for (let k = 0; k < drawOf(at(912), streamEntity.id).particleCount; k += 1) {
    if (Math.hypot(landing[25 * k], landing[25 * k + 1], landing[25 * k + 2]) < 1e-6) continue;
    if (landing[25 * k + 13] < lowest) {
      lowest = landing[25 * k + 13];
      where = [landing[25 * k + 12], landing[25 * k + 14]];
    }
  }
  assert.ok(where && lowest < pourMouth[1] - 0.7, `the water comes down (${lowest.toFixed(2)} against the mouth at ${pourMouth[1].toFixed(2)})`);
  assert.ok(Math.hypot(where[0] + 9.6, where[1] - 3.0) < 1.1, `over the water of the well (${where.map((value) => value.toFixed(2)).join(", ")})`);
  assert.equal(alive(at(960), "norn-stream"), 0, "and has run out");
  assert.ok(world(at(700), "eagle") && world(at(700), "ratatoskr"), "the squirrel before the eagle is on the camera at 700");
  assert.equal(at(860).draws.filter((draw) => draw.label === "norn").length, 3, "all three in their own shot");
  // the eagle's head is a bone at the top of its neck, turned by a track of its own about the
  // upright through it: with the squirrel out on its limb the head is turned right round and
  // down to it, and before the loop closes it is forward again
  const beak = (tick) => {
    const plan = at(tick);
    const draw = world(plan, "eagle");
    const m = draw.model;
    const bone = plan.bones.slice(16 * (draw.boneBase + 1), 16 * (draw.boneBase + 2));
    const direction = [0, 1, 2].map((axis) => m[axis] * bone[0] + m[4 + axis] * bone[1] + m[8 + axis] * bone[2]);
    // the top of its neck, where the head turns: in the rest frame 0.175 ahead and 0.74 up. The
    // camera is up at the crown here, past the box the world origin covers, so the plan's place
    // is read against the plan's own origin
    const origin = [plan.origin.x, plan.origin.y, plan.origin.z];
    const pivot = [0, 1, 2].map((axis) => m[12 + axis] + origin[axis] + m[axis] * 0.175 + m[4 + axis] * 0.74);
    return { direction: direction.map((value) => value / length(direction)), pivot };
  };
  for (const tick of [690, 710, 740]) {
    const { direction, pivot } = beak(tick);
    const to = sub(vector(track(90, tick)), pivot);
    assert.ok(dot(direction, to) / length(to) > 0.98, `tick ${tick}: the eagle's head is turned right round and down to the squirrel on its limb (${(Math.acos(dot(direction, to) / length(to)) * 180 / Math.PI).toFixed(1)} degrees off)`);
  }
  assert.ok(dot(beak(0).direction, heading) > 0.999, "forward at the first tick");
  assert.ok(dot(beak(1436).direction, heading) > 0.999, "and forward again before the loop closes");
  assert.ok(dot(beak(1340).direction, heading) < -0.6 && beak(1340).direction[1] < -0.3, "in its own shot it looks back over its shoulder and down the trunk the squirrel went down");
  // the four of the tale are drawn, and the dragon's skin and horn hang on bones: the dragon
  // where it gnaws at the first tick, the eagle and the squirrel on the limb at 700, the Norns
  // at their well at 860
  for (const [tick, labels] of [[20, ["yggdrasil", "branches", "leaves", "nidhogg", "nidhogg-horn", "nidhogg-eye", "ratatoskr", "hvergelmir", "aurora", "sea", "rocks", "grass", "ferns", "vines"]], [700, ["eagle", "ratatoskr", "yggdrasil", "branches", "leaves", "vines", "aurora", "sea"]], [860, ["norn", "norn-horn", "norn-stream", "urth-well", "rocks", "grass", "ferns"]]]) {
    for (const label of labels) world(at(tick), label);
  }
  assert.ok(world(at(0), "nidhogg").boneBase >= 0 && world(at(0), "leaves").boneBase >= 0, "the dragon is skinned, and the crown sways on bones");
  assert.equal(engine.observe().scatterCount, 2, "the mist and the steam over the well");
  assert.equal(engine.observe().lampCount, 3, "the well, the Norns' lantern and the moon's rim");
  // a surface cut from a relief, which is the geometry's own: the trunk carries what it shows,
  // how it faces and how wet it is, and no map of height
  const trunk = world(at(0), "yggdrasil");
  assert.ok(trunk.textureId > 0 && trunk.normalTextureId > 0 && trunk.roughnessTextureId > 0 && trunk.heightTextureId === 0, "the bark's three maps");
  assert.equal(world(at(0), "leaves").opacityMode, "cutout");
  assert.equal(world(at(0), "nidhogg").normalTextureId > 0, true, "the dragon is in scales");
  // everything is where it was a loop later
  const start = at(0);
  const again = at(1440);
  assert.equal(again.snapshotHashHex, start.snapshotHashHex);
  for (let index = 0; index < start.draws.length; index += 1) {
    assert.ok(start.draws[index].model.every((value, slot) => Math.abs(value - again.draws[index].model[slot]) < 1e-6),
      `${start.draws[index].label} moves across the seam`);
  }
});

test("the eagle skin is one atlas per map: every albedo texel opaque, the head white and the body brown, the bill yellow and glossier than the feathers, the eye the glossiest, each row of the wing darker than the one before, the ramp rows flat, the normal map a unit field", () => {
  const albedo = new Uint8Array(eag_skin_debug(0));
  const normal = new Uint8Array(eag_skin_debug(1));
  const roughness = new Uint8Array(eag_skin_debug(2));
  assert.equal(albedo.length, 1024 * 512 * 4);
  assert.equal(normal.length, 512 * 256 * 4);
  assert.equal(roughness.length, 512 * 256 * 4);
  let leastAlpha = 255;
  for (let at = 3; at < albedo.length; at += 4) leastAlpha = Math.min(leastAlpha, albedo[at]);
  assert.equal(leastAlpha, 255);
  // The atlases are stored bottom row first, and a region is a rectangle x, y from the bottom,
  // width, height, with a three-texel gutter; the roughness is at half the resolution.
  // the body, the neck and the head read one rectangle: `b` runs from the vent to the bill's
  // base, so the chest is its lower third and the head its upper third
  const regions = { body: [0, 286, 512, 70], head: [0, 412, 512, 84], bill: [128, 128, 240, 96] };
  const average = (map, half, [x, y, w, h], channel) => {
    let sum = 0;
    let count = 0;
    for (let row = y + 6; row < y + h - 6; row += 2) {
      for (let column = x + 6; column < x + w - 6; column += 2) {
        const at = ((half ? row >> 1 : row) * (half ? 512 : 1024) + (half ? column >> 1 : column)) * 4 + channel;
        sum += map[at];
        count += 1;
      }
    }
    return sum / count;
  };
  const light = (rect) => (average(albedo, false, rect, 0) + average(albedo, false, rect, 1) + average(albedo, false, rect, 2)) / 3;
  const headLight = light(regions.head);
  const bodyLight = light(regions.body);
  assert.ok(headLight > 170, `the head reads white (${headLight.toFixed(0)})`);
  assert.ok(bodyLight < headLight * 0.3, `the body reads dark brown (${bodyLight.toFixed(0)} against ${headLight.toFixed(0)})`);
  assert.ok(average(albedo, false, regions.body, 0) > average(albedo, false, regions.body, 2) * 1.6, "brown: well more red than blue");
  assert.ok(average(albedo, false, regions.bill, 0) > average(albedo, false, regions.bill, 2) + 70, "the bill's red stands over its blue");
  assert.ok(average(albedo, false, regions.bill, 1) > average(albedo, false, regions.bill, 2) + 50, "and its green too: yellow");
  // four bands of feather up the wing's rectangle, b from its floor: coverts, greater coverts,
  // secondaries, primaries, each darker than the one before
  const band = (index) => [512, 256 + 64 * index, 384, 64];
  for (let index = 1; index < 4; index += 1) {
    assert.ok(light(band(index)) < light(band(index - 1)), `band ${index} (${light(band(index)).toFixed(0)}) is darker than band ${index - 1} (${light(band(index - 1)).toFixed(0)})`);
  }
  assert.ok(light(band(3)) < light(band(0)) * 0.7, "the primaries are much darker than the coverts");
  // roughness
  const bodyRough = average(roughness, true, regions.body, 0) / 255;
  const billRough = average(roughness, true, regions.bill, 0) / 255;
  let leastEye = 255;
  for (let row = 131; row < 221; row += 1) { for (let column = 371; column < 461; column += 1) leastEye = Math.min(leastEye, roughness[((row >> 1) * 512 + (column >> 1)) * 4]);
  }
  assert.ok(bodyRough > 0.8, `the feathers are dull (${bodyRough.toFixed(2)})`);
  assert.ok(billRough < 0.5, `the bill is glossier than the feathers (${billRough.toFixed(2)})`);
  assert.ok(leastEye <= 0.13 * 255 + 1, `the eye's iris is the glossiest thing on the bird (${leastEye})`);
  // the ramp block is 112 x 72 texels at (464, 128); its rows are four texels tall and start three
  // texels above the block's floor: the lid's row is white, its margin's row dark
  const ramp = (row) => {
    const at = ((131 + row * 4 + 2) * 1024 + 520) * 4;
    return albedo[at] + albedo[at + 1] + albedo[at + 2];
  };
  assert.ok(ramp(0) > 600, `the lid's row is white (${ramp(0)})`);
  assert.ok(ramp(1) < 150, `its margin's row is dark (${ramp(1)})`);
  // every normal a unit vector that faces out of its surface
  let worst = 0;
  for (let at = 0; at < normal.length; at += 4) {
    const x = (normal[at] - 127.5) / 127.5;
    const y = (normal[at + 1] - 127.5) / 127.5;
    const z = (normal[at + 2] - 127.5) / 127.5;
    assert.ok(z > 0, `a normal turned into its surface at texel ${at / 4}`);
    worst = Math.max(worst, Math.abs(Math.hypot(x, y, z) - 1));
  }
  assert.ok(worst < 0.03, `every normal a unit vector (the worst is ${worst.toFixed(3)} off)`);
});

test("the ash's eagle is one mesh off the sculpting pipeline, grown to the eagle of the myth and turned to face along its limb, hung on the bone the wind turns the limb on so that it rides the wind with the bark under its feet, its three maps bound, and the moon climbs to the crown", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "yggdrasil"));
  const plan = engine.renderAt(1380);
  const draw = plan.draws.find((item) => item.label === "eagle");
  assert.ok(draw, "the eagle is drawn at the last shot");
  assert.ok(draw.textureId > 0 && draw.normalTextureId > 0 && draw.roughnessTextureId > 0, "its albedo, normal and roughness maps are bound");
  const manifest = engine.installManifest();
  const mesh = manifest.meshes.find((item) => item.id === draw.meshId) ?? manifest.meshes[draw.meshId - 1];
  assert.equal(mesh.vertexCount, 11963, "vertices");
  assert.equal(mesh.indexCount, 56004, "indices");
  assert.equal(mesh.bones.length, 2, "on two bones: itself and its head");
  // the eagle hangs on the bone the wind turns the fifth limb on, which stands at the limb's
  // foot: its place is the limb's tip turned about that foot by the wind's own track (14), to
  // the first order of a turn under 0.024 of a radian, and its heading is the limb's, turned
  // the same way. The last shot's camera stands above the box the world origin covers, so
  // what the plan says is read against the plan's own origin
  const turn = 2.2;
  const heading = [Math.cos(turn), 0, Math.sin(turn)];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const trunkRadius = (height) => 2.7 * (1 - Math.min(Math.max(height / 19, 0), 1)) ** 0.62 + 0.3;
  const foot = [0.05 + 0.5 * trunkRadius(12.3) * heading[0], 12.3, -2 + 0.5 * trunkRadius(12.3) * heading[2]];
  const tip = [foot[0] + 7.9 * heading[0], 12.3 + 2.8 * 0.9 + 0.08, foot[2] + 7.9 * heading[2]];
  const arm = tip.map((value, axis) => value - foot[axis]);
  const wind = (tick) => {
    const value = engine.sampleTracks(tick).find((item) => item.id === 14).value;
    return [value.x, value.y, value.z];
  };
  let widest = 0;
  for (let tick = 0; tick <= 1440; tick += 10) widest = Math.max(widest, Math.hypot(...cross(wind(tick), arm)));
  assert.ok(widest > 0.15, `the wind carries the limb's tip a hand's breadth and more either way (${widest.toFixed(3)}), which is why the bird hangs on its bone`);
  for (const tick of [1250, 1300, 1380, 1436]) {
    const here = engine.renderAt(tick);
    const bird = here.draws.find((item) => item.label === "eagle");
    assert.ok(bird, `the eagle is drawn at tick ${tick}`);
    const w = wind(tick);
    const origin = [here.origin.x, here.origin.y, here.origin.z];
    const place = [0, 1, 2].map((axis) => bird.model[12 + axis] + origin[axis]);
    const expected = tip.map((value, axis) => value + cross(w, arm)[axis]);
    assert.ok(place.every((value, axis) => Math.abs(value - expected[axis]) < 0.003), `tick ${tick}: the eagle rides the wind on the limb's tip (${place.map((value) => value.toFixed(3)).join(", ")} against ${expected.map((value) => value.toFixed(3)).join(", ")})`);
    const first = heading.map((value, axis) => (value + cross(w, heading)[axis]) * 2.2);
    assert.ok([0, 1, 2].every((axis) => Math.abs(bird.model[axis] - first[axis]) < 0.003), `tick ${tick}: it faces along its limb, turned with it (${[bird.model[0], bird.model[1], bird.model[2]].map((value) => value.toFixed(3)).join(", ")})`);
    assert.ok(Math.abs(Math.hypot(bird.model[4], bird.model[5], bird.model[6]) - 2.2) < 2e-3, "and stands 2.2 times a sea eagle");
  }
  // the moon holds over the island for the first four legs and has climbed for the last two
  const moon = (tick) => {
    const sample = engine.sampleTracks(tick).find((item) => item.id === 6).value;
    return [sample.x, sample.y, sample.z];
  };
  const low = moon(0);
  const high = moon(1200);
  // and while the squirrel stands before the eagle (its shot, 590-740) the moon stands over the
  // bird's right shoulder as it does for the bird's own shot, then comes back down before the
  // camera is at the Norns
  const mid = moon(650);
  const shoulder = [0, 6, 0].map((value, axis) => tip[axis] + value + [-heading[2], 0, heading[0]][axis] * 7.5 - heading[axis]);
  assert.ok(mid.every((value, axis) => Math.abs(value - shoulder[axis]) < 0.02), `the moon over the eagle's right shoulder while the squirrel stands before it (${mid.map((value) => value.toFixed(2)).join(", ")} against ${shoulder.map((value) => value.toFixed(2)).join(", ")})`);
  assert.deepEqual(moon(830), low, "and back over the island before the camera reaches the Norns' well at 840");
  assert.ok(Math.abs(low[0] + 9) < 1e-3 && Math.abs(low[1] - 12) < 1e-3 && Math.abs(low[2] - 6) < 1e-3, `the moon over the island (${low.join(", ")})`);
  assert.ok(moon(830).every((value, axis) => Math.abs(value - low[axis]) < 1e-3), "it is back over the island at 830, and climbs again for the eagle's own shot");
  assert.ok(high[1] > low[1] + 6, `it has climbed by the eagle's shot (${high[1].toFixed(2)})`);
});

test("the squirrel skin is one atlas per map: every albedo texel opaque, the back rust and the belly cream, the nose dark and smoother than the coat, the ear's cup darker than its back, the eye the glossiest thing on it, the normal map a unit field", () => {
  const albedo = new Uint8Array(squ_skin_debug(0));
  const normal = new Uint8Array(squ_skin_debug(1));
  const roughness = new Uint8Array(squ_skin_debug(2));
  assert.equal(albedo.length, 1024 * 512 * 4);
  assert.equal(normal.length, 512 * 256 * 4);
  assert.equal(roughness.length, 512 * 256 * 4);
  let leastAlpha = 255;
  for (let at = 3; at < albedo.length; at += 4) leastAlpha = Math.min(leastAlpha, albedo[at]);
  assert.equal(leastAlpha, 255);
  // the axon's rectangle is 640 x 256 at the atlas's left: `a` rounds the squirrel from its belly
  // (the rectangle's left edge) through its right flank to its back (the middle), and `b` runs
  // from the rump to the nose (the top)
  const light = ([x, y, w, h]) => {
    let sum = 0;
    let count = 0;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        const at = (row * 1024 + column) * 4;
        sum += (albedo[at] + albedo[at + 1] + albedo[at + 2]) / 3;
        count += 1;
      }
    }
    return sum / count;
  };
  const red = ([x, y, w, h]) => {
    let sum = 0;
    let blue = 0;
    let count = 0;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        const at = (row * 1024 + column) * 4;
        sum += albedo[at];
        blue += albedo[at + 2];
        count += 1;
      }
    }
    return [sum / count, blue / count];
  };
  const belly = light([8, 290, 24, 50]);
  const back = light([308, 290, 24, 50]);
  assert.ok(belly > 180, `the belly reads cream (${belly.toFixed(0)})`);
  assert.ok(back < belly * 0.6, `the back reads rust (${back.toFixed(0)} against ${belly.toFixed(0)})`);
  const [backRed, backBlue] = red([308, 290, 24, 50]);
  assert.ok(backRed > backBlue * 2, `rust: well more red than blue (${backRed.toFixed(0)} against ${backBlue.toFixed(0)})`);
  // the coat meets itself round the belly's middle line: the rectangle's two edges are the same
  // coat there
  assert.ok(Math.abs(light([6, 290, 6, 50]) - light([628, 290, 6, 50])) < 12, "the coat is one across its seam");
  // the nose is the top row of the axon and smooth; the ear's cup (a quarter of the way round its
  // rectangle) is darker than the ear's back (three quarters)
  const rough = (halfWidth, [x, y, w, h]) => {
    let sum = 0;
    let count = 0;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        sum += roughness[((row >> 1) * halfWidth + (column >> 1)) * 4];
        count += 1;
      }
    }
    return sum / count / 255;
  };
  assert.ok(light([300, 500, 40, 3]) < 45, `the nose reads dark (${light([300, 500, 40, 3]).toFixed(0)})`);
  assert.ok(rough(512, [300, 499, 40, 4]) < 0.5 && rough(512, [300, 290, 40, 50]) > 0.8, `the nose is smoother than the coat (${rough(512, [300, 499, 40, 4]).toFixed(2)} against ${rough(512, [300, 290, 40, 50]).toFixed(2)})`);
  assert.ok(light([30, 155, 20, 12]) < light([30, 216, 20, 12]) * 0.75, `the ear's cup (${light([30, 155, 20, 12]).toFixed(0)}) is darker than its back (${light([30, 216, 20, 12]).toFixed(0)})`);
  let leastEye = 255;
  for (let row = 259; row < 349; row += 1) {
    for (let column = 931; column < 1021; column += 1) leastEye = Math.min(leastEye, roughness[((row >> 1) * 512 + (column >> 1)) * 4]);
  }
  assert.ok(leastEye <= 0.13 * 255 + 1, `the eye's iris is the glossiest thing on the squirrel (${leastEye})`);
  let worst = 0;
  for (let at = 0; at < normal.length; at += 4) {
    const x = (normal[at] - 127.5) / 127.5;
    const y = (normal[at + 1] - 127.5) / 127.5;
    const z = (normal[at + 2] - 127.5) / 127.5;
    assert.ok(z > 0, `a normal turned into its surface at texel ${at / 4}`);
    worst = Math.max(worst, Math.abs(Math.hypot(x, y, z) - 1));
  }
  assert.ok(worst < 0.03, `every normal a unit vector (the worst is ${worst.toFixed(3)} off)`);
});

test("the ash's squirrel is one mesh off the sculpting pipeline on eight bones: its head points the way it goes, up the bark as it climbs and down as it comes down, its back to the bark's outside and a hair off it; its forelegs swing together and its hindlegs kick together as it bounds, and on its hindlegs its forepaws come to its chest and its hindlegs stay planted; and on the eagle's limb it rides the wind with the branch", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "yggdrasil"));
  // a camera of the test's own, three and a half units off the squirrel on the side of the
  // trunk it runs on, so it is drawn at every tick read, on ids past everything the chapter uses
  const used = engine.sampleTracks(0).map((sample) => sample.id);
  // (an id is at most 128 and the chapter's run to 127, so the two it leaves are taken)
  const free = [];
  for (let id = 1; id <= 128 && free.length < 2; id += 1) if (!used.includes(id)) free.push(id);
  const base = free[0];
  const next = free[1];
  const pose = (tick) => { const p = Array.from(squ_pose_debug(tick)); return { at: p.slice(0, 3), facing: p.slice(3, 6), behind: p.slice(6, 9), speed: p[9] }; };
  const look = (tick) => {
    const at = pose(tick).at;
    const eye = [at[0] + 0.5, at[1] + 0.7, at[2] + 3.5];
    engine.track({ id: base, target: 0, property: "cameraPosition", kind: "keys", mode: "loop", interp: "linear", length: 1440, keys: [[0, ...eye], [1440, ...eye]] });
    engine.track({ id: next, target: 0, property: "cameraTarget", kind: "keys", mode: "loop", interp: "linear", length: 1440, keys: [[0, ...at], [1440, ...at]] });
    const draw = engine.renderAt(tick).draws.find((item) => item.label === "ratatoskr");
    assert.ok(draw, `the squirrel is drawn at tick ${tick}`);
    return draw;
  };
  const track = (id, tick) => engine.sampleTracks(tick).find((sample) => sample.id === id).value;
  const vector = (value) => [value.x, value.y, value.z];
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const sub = (a, b) => a.map((value, axis) => value - b[axis]);
  const length = (a) => Math.hypot(...a);
  const column = (model, index) => [model[4 * index], model[4 * index + 1], model[4 * index + 2]];
  // the model's first column is where the rest frame's ahead ends up, twice a unit long; on the
  // bark it points the way the squirrel goes, tipped toward the trunk's axis by the slope it
  // leans to keep its belly on the bark, and its second column is the way out of the bark
  for (const [tick, sign, what] of [[450, 1, "climbing, its head points up the trunk"], [980, -1, "descending, its head points down it"], [1180, -1, "and lower down"]]) {
    const model = look(tick).model;
    const here = pose(tick);
    const nose = column(model, 0);
    assert.ok(sign * nose[1] > 1.9, `${what} (${nose.map((value) => value.toFixed(3)).join(", ")})`);
    assert.ok(dot(column(model, 1), here.behind) > 1.99, `tick ${tick}: its back faces out of the bark`);
    // and its paws are on the bark: the place is a hair off it, lifted as it bounds along its back
    const place = [model[12], model[13], model[14]];
    const lift = sub(place, here.at);
    const moving = Math.min(here.speed / 2.2, 1);
    assert.ok(length(lift) > 0.016 * moving - 1e-3 && length(lift) < 0.046 * moving + 1e-3 && dot(lift, here.behind) / length(lift) > 0.999, `tick ${tick}: a hair off the bark, lifted as it bounds (${length(lift).toFixed(4)})`);
  }
  // on its hindlegs at the root, facing the dragon: the head is up and along the way it faces,
  // and a loop later it is the same
  for (const tick of [20, 1440]) {
    const nose = column(look(tick).model, 0);
    const here = pose(tick);
    assert.ok(nose.every((value, axis) => Math.abs(value - 2 * here.facing[axis]) < 3e-3), `tick ${tick}: on its hindlegs it faces the dragon (${nose.map((value) => value.toFixed(3)).join(", ")})`);
    assert.ok(nose[1] > 1.6, "its head up");
  }
  assert.deepEqual(column(look(1440).model, 0), column(look(0).model, 0), "and it is where it started a loop later");
  // eight bones: the head, the plume and its tip, two forelegs and two hindlegs. A bound is the
  // forelegs together and the hindlegs together, half a stride apart (tracks 96 and 97, 98 and
  // 99); on its hindlegs the forepaws come to its chest and the hindlegs stay planted, the
  // plume and its tip raised
  const mesh = engine.installManifest().meshes.find((item) => item.id === look(300).meshId);
  assert.ok(mesh.vertexCount > 7000 && mesh.vertexCount < 12000, `one mesh of ${mesh.vertexCount} vertices`);
  assert.equal(mesh.bones.length, 8, "on eight bones");
  for (const tick of [0, 100, 300, 420, 600, 990, 1150]) {
    assert.deepEqual(track(96, tick), track(97, tick), `tick ${tick}: the forelegs together`);
    assert.deepEqual(track(98, tick), track(99, tick), `tick ${tick}: the hindlegs together`);
  }
  assert.ok(Math.abs(track(96, 20).z - 0.9) < 1e-4 && Math.abs(track(98, 20).z + 0.25) < 1e-4, "on its hindlegs its forepaws are to its chest and its hindlegs planted");
  assert.ok(Math.abs(track(94, 20).z + 0.5) < 1e-4 && Math.abs(track(95, 20).z + 0.35) < 1e-4, "its plume raised");
  let foreHigh = -Infinity, foreLow = Infinity, hindHigh = -Infinity, hindLow = Infinity;
  for (let tick = 400; tick <= 460; tick += 2) {
    foreHigh = Math.max(foreHigh, track(96, tick).z); foreLow = Math.min(foreLow, track(96, tick).z);
    hindHigh = Math.max(hindHigh, track(98, tick).z); hindLow = Math.min(hindLow, track(98, tick).z);
  }
  assert.ok(foreHigh > 0.3 && foreLow < -0.1 && hindHigh > 0.35 && hindLow < -0.15, `bounding, the forelegs swing (${foreLow.toFixed(3)} to ${foreHigh.toFixed(3)}) and the hindlegs kick (${hindLow.toFixed(3)} to ${hindHigh.toFixed(3)})`);
  // on the eagle's limb it goes where the wind takes the limb: the limb's turn about its foot,
  // the wind's own track (14), carries its place. Standing before the eagle from 690 to 744 it
  // has no bound to lift it, and rises on its hindlegs by a constant, so its place is its place
  // on the still limb, turned, and that rise
  const turn = 2.2;
  const heading = [Math.cos(turn), 0, Math.sin(turn)];
  const trunkRadius = (height) => 2.7 * (1 - Math.min(Math.max(height / 19, 0), 1)) ** 0.62 + 0.3;
  const foot = [0.05 + 0.5 * trunkRadius(12.3) * heading[0], 12.3, -2 + 0.5 * trunkRadius(12.3) * heading[2]];
  const still = pose(690);
  const rise = still.facing[1];
  const stand = 0.17 * rise + 0.14 * Math.sqrt(1 - rise * rise);
  let widest = 0;
  for (let tick = 690; tick <= 744; tick += 6) {
    const w = vector(track(14, tick));
    const arm = sub(still.at, foot);
    const expected = still.at.map((value, axis) => value + cross(w, arm)[axis] + (axis === 1 ? stand : 0));
    const place = vector(track(90, tick));
    widest = Math.max(widest, length(sub(place, expected)));
    assert.ok(place.every((value, axis) => Math.abs(value - expected[axis]) < 3e-3), `tick ${tick}: it rides the wind with the limb (${place.map((value) => value.toFixed(3)).join(", ")} against ${expected.map((value) => value.toFixed(3)).join(", ")})`);
  }
  assert.ok(widest < 2e-3, `the worst gap from the first-order turn is ${widest.toFixed(4)}`);
});

test("the ash's four harts stand on the limbs of its crown and bite the shoots off them: one mesh on seven bones, level on the level outer third of a limb with its hooves on the bark, riding the wind with it; over its cycle of browsing its head is down at its shoot for longer than it looks about, its ears go out and back with its head down and forward while it looks, a hindleg rests by turns, its tail swings and comes back; none stands behind the squirrel in the squirrel's own shot, and harts are on the camera on the climb and at the eagle's", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "yggdrasil"));
  const names = ["Dáinn", "Dvalinn", "Duneyrr", "Duraþrór"];
  const bases = [22, 30, 51, 59];
  const places = Array.from(hrt_places_debug());
  const place = (index) => {
    const p = places.slice(index * 22, index * 22 + 22);
    return { limb: p[0], share: p[2] / 1000, foot: p.slice(3, 6), ahead: p.slice(6, 9), up: p.slice(9, 12), right: p.slice(12, 15), bare: p.slice(15, 18), radius: p[18] / 1000, limbFoot: p.slice(19, 22) };
  };
  const vector = (value) => [value.x, value.y, value.z];
  const track = (id, tick) => engine.sampleTracks(tick).find((sample) => sample.id === id);
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const sub = (a, b) => a.map((value, axis) => value - b[axis]);
  const length = (a) => Math.hypot(...a);
  const column = (model, index) => [model[4 * index], model[4 * index + 1], model[4 * index + 2]];
  const at = (tick) => engine.renderAt(tick);
  const close = (actual, expected, what, tolerance = 1e-4) => assert.ok(actual.every((value, slot) => Math.abs(value - expected[slot]) < tolerance), `${what} (${actual.map((value) => value.toFixed(4)).join(", ")} against ${expected.map((value) => value.toFixed(4)).join(", ")})`);
  // four harts and six bones under each: the head, two ears, two hindlegs and the tail. The
  // forelegs have no bone, since a hart stands on them, and one mesh of the same make each (a
  // mesh carries one skin)
  const entities = engine.observe().entities;
  const harts = entities.filter((entity) => entity.label === "hart");
  assert.equal(harts.length, 4, "four harts");
  assert.equal(entities.filter((entity) => entity.label === "hart-bone").length, 24, "six bones under each");
  const manifest = engine.installManifest();
  // (the mesh a hart wears is read back from its draws over the chapter, since a hart out of the camera is not drawn)
  const worn = new Set();
  for (const tick of [0, 20, 100, 240, 300, 480, 700, 1100, 1340]) for (const draw of at(tick).draws) if (harts.some((hart) => hart.id === draw.id)) worn.add(draw.meshId);
  const meshes = [...worn].map((id) => manifest.meshes.find((mesh) => mesh.id === id));
  assert.equal(meshes.length, 4, "a mesh of its own each");
  for (const mesh of meshes) {
    assert.ok(mesh.vertexCount > 5800 && mesh.vertexCount < 7000, `one mesh of ${mesh.vertexCount} vertices`);
    assert.equal(mesh.bones.length, 7, "on seven bones");
    assert.equal(mesh.vertexCount, meshes[0].vertexCount, "alike");
  }
  // where they stand: four limbs of the crown, none of them one that runs toward the squirrel
  // before the eagle (the second and the seventh), between the forks at 0.66 and 0.9 of the way
  // out, where the limb is level; the soles of the hooves on the crown of the bark, a little
  // above it, since the bark falls away to either side
  assert.deepEqual([0, 1, 2, 3].map((index) => place(index).limb), [11, 0, 5, 1], "the limbs they stand on");
  for (let index = 0; index < 4; index += 1) {
    const here = place(index);
    assert.ok(here.share > 0.7 && here.share < 0.9, `${names[index]} stands between the forks (${here.share})`);
    assert.ok(Math.abs(here.ahead[1]) < 0.17 && Math.abs(length(here.ahead) - 1) < 1e-5, `${names[index]}: the limb is level where it stands (${here.ahead.map((value) => value.toFixed(3)).join(", ")})`);
    assert.ok(here.up[1] > 0.98 && Math.abs(dot(here.ahead, here.up)) < 1e-5, `${names[index]}: upright off the limb`);
    close(here.right, cross(here.ahead, here.up), `${names[index]}: its right is ahead across up`);
    close(here.foot, here.bare.map((value, axis) => value + here.up[axis] * (here.radius + 0.035)), `${names[index]}: its hooves on the bark`, 2e-3);
    assert.ok(here.radius > 0.2 && here.radius < 0.26, `the limb is ${here.radius.toFixed(3)} across under it`);
  }
  // the frame of each: the way it faces along the limb, upright off it, turned by nothing but the
  // wind and the breath (the breath is a relative track: an absolute one replaced the frame with
  // a turn near zero, and every hart stood along the world)
  const world = (plan, draw) => [draw.model[12] + plan.origin.x, draw.model[13] + plan.origin.y, draw.model[14] + plan.origin.z];
  let framed = 0;
  for (const tick of [0, 100, 240, 300, 1436]) {
    const plan = at(tick);
    for (let index = 0; index < 4; index += 1) {
      const draw = plan.draws.find((item) => item.id === harts[index].id);
      if (!draw) continue;
      framed += 1;
      const here = place(index);
      close(column(draw.model, 0).map((value) => value / 1.3), here.ahead, `tick ${tick}: ${names[index]} faces along its limb`, 0.06);
      close(column(draw.model, 1).map((value) => value / 1.3), here.up, `tick ${tick}: ${names[index]} is upright off the limb`, 0.06);
    }
  }
  assert.ok(framed >= 8, `the frames of ${framed} harts read`);
  // it rides the wind with its limb: the limb turns about its foot on the wind's track (10 and
  // the limb), so its place is its place on the still limb, turned, to the first order
  let widest = 0;
  for (const [index, ticks] of [[3, [620, 632, 644, 656, 668, 680, 692, 704, 716, 728, 740, 752]], [1, [620, 660, 700, 740]]]) {
    for (const tick of ticks) {
      const plan = at(tick);
      const here = place(index);
      const turn = vector(track(10 + here.limb, tick).value);
      const expected = here.foot.map((value, axis) => value + cross(turn, sub(here.foot, here.limbFoot))[axis]);
      const got = world(plan, plan.draws.find((draw) => draw.id === harts[index].id));
      widest = Math.max(widest, length(sub(got, expected)));
      close(got, expected, `tick ${tick}: ${names[index]} rides the wind with its limb`, 3e-3);
    }
  }
  assert.ok(widest < 2.5e-3, `the worst gap from the first-order turn is ${widest.toFixed(4)}`);
  // on the camera: the squirrel's own shot (590 to 780) has a hart at its left edge and one low
  // under the eagle, and none behind the squirrel; the climb has one at the right; the eagle's
  // close shot two
  const sight = (plan, draw, lift = 1.2) => {
    const origin = [plan.origin.x, plan.origin.y, plan.origin.z];
    const eye = [plan.camera.position.x + origin[0], plan.camera.position.y + origin[1], plan.camera.position.z + origin[2]];
    const target = [plan.camera.target.x + origin[0], plan.camera.target.y + origin[1], plan.camera.target.z + origin[2]];
    const forward = sub(target, eye).map((value) => value / length(sub(target, eye)));
    const right = cross(forward, [0, 1, 0]).map((value) => value / length(cross(forward, [0, 1, 0])));
    const up = cross(right, forward);
    // (a hart is level, so its middle is a matter of height above its hooves)
    const point = world(plan, draw);
    point[1] += lift;
    const d = sub(point, eye);
    const z = dot(d, forward);
    return { x: dot(d, right) / z, y: dot(d, up) / z, z };
  };
  const inFrame = (seen) => seen.z > 0 && Math.abs(seen.x) * 1.5 * 0.625 < 0.95 && Math.abs(seen.y) * 1.5 < 0.95;
  // (a hart is behind the squirrel when it is in line with it and its hooves are lower than the
  // squirrel's head: then its antlers rise over the squirrel's back, as if they were the squirrel's)
  for (const tick of [600, 620, 640, 660, 680, 700, 720, 740, 760]) {
    const plan = at(tick);
    const squirrelDraw = plan.draws.find((draw) => draw.label === "ratatoskr");
    const squirrel = sight(plan, squirrelDraw);
    const squirrelTop = world(plan, squirrelDraw)[1] + 1.2;
    for (let index = 0; index < 4; index += 1) {
      const draw = plan.draws.find((item) => item.id === harts[index].id);
      if (!draw) continue;
      const seen = sight(plan, draw);
      const behind = Math.abs(seen.x - squirrel.x) < 0.25 && world(plan, draw)[1] > squirrelTop - 0.05;
      assert.ok(!behind, `tick ${tick}: ${names[index]} is not behind the squirrel (${seen.x.toFixed(2)} against ${squirrel.x.toFixed(2)}, its hooves ${world(plan, draw)[1].toFixed(2)} against the squirrel's top at ${squirrelTop.toFixed(2)})`);
    }
  }
  const onCamera = (tick, index, what, lift = 1.2) => {
    const plan = at(tick);
    const draw = plan.draws.find((item) => item.id === harts[index].id);
    assert.ok(draw, `tick ${tick}: ${names[index]} is drawn`);
    const seen = sight(plan, draw, lift);
    assert.ok(inFrame(seen), `${what} (tick ${tick}: ${names[index]} at ${seen.x.toFixed(2)}, ${seen.y.toFixed(2)})`);
  };
  onCamera(700, 1, "a hart at the left edge of the squirrel's shot");
  // (a hart low under the eagle is read at its head: its body is under the frame)
  onCamera(700, 3, "a hart low under the eagle in the squirrel's shot", 2.6);
  onCamera(480, 1, "a hart on the right of the climb");
  onCamera(1340, 1, "a hart behind the eagle's shoulder");
  onCamera(1340, 3, "a hart low under the eagle in its close shot", 2.6);
  // eight tracks each, in the order of the pose table: the head's envelope, the tugs on top of
  // it (relative), an ear each, the tail, a hindleg each and the breath (relative). At every key
  // the track reads what the table says
  for (let index = 0; index < 4; index += 1) {
    const keys = Array.from(hrt_keys_debug(index)).map((row) => Array.from(row));
    const table = (tick) => Array.from(hrt_pose_debug(index, tick));
    for (let part = 0; part < 8; part += 1) {
      const id = bases[index] + part;
      const sample = track(id, 100);
      assert.equal(sample.property, "rotation", `${names[index]}: track ${part} turns`);
      assert.equal(sample.relative, part === 1 || part === 7, `${names[index]}: track ${part} ${sample.relative ? "adds" : "replaces"}`);
      assert.ok(keys[part].length >= 6 && keys[part].length <= 40, `${names[index]}: track ${part} has ${keys[part].length} keys`);
      for (const tick of keys[part]) close(vector(track(id, tick).value), table(tick).slice(3 * part, 3 * part + 3), `${names[index]}: track ${part} at ${tick}`);
    }
  }
  // the browsing: the head is down at its shoot longer than it looks about, and reaches from a
  // nose held high to the shoots under it; the ears go out and back with the head down and forward
  // while it looks; a hindleg rests by turns, never both and never neither for long; the tail
  // swings and comes back
  const phases = [191, 97, 233, 341];
  for (let index = 0; index < 4; index += 1) {
    const base = bases[index];
    const phase = phases[index];
    let down = 0, about = 0, least = Infinity, most = -Infinity, swing = 0, earsOut = 0;
    for (let tick = 0; tick < 1440; tick += 2) {
      const pitch = track(base, tick).value.x;
      least = Math.min(least, pitch);
      most = Math.max(most, pitch);
      if (pitch < -0.5) down += 1; else if (pitch > -0.1) about += 1;
      const earA = vector(track(base + 2, tick).value), earB = vector(track(base + 3, tick).value);
      // out: at least the share the head is down by, and a flick only adds
      assert.ok(earA[0] >= 0.28 * Math.max(-pitch, 0) - 1e-6 && earB[0] <= -0.28 * Math.max(-pitch, 0) + 1e-6, `tick ${tick}: its ears go out with its head down (${earA[0].toFixed(2)}, ${earB[0].toFixed(2)} at a pitch of ${pitch.toFixed(2)})`);
      if (pitch < -0.9) {
        earsOut += 1;
        assert.ok(earA[2] > 0.2 && earB[2] > 0.2, `tick ${tick}: with its head down its ears are back (${earA[2].toFixed(2)}, ${earB[2].toFixed(2)})`);
      }
      swing = Math.max(swing, Math.abs(track(base + 4, tick).value.x));
    }
    assert.ok(earsOut > 80 && least < -0.95 && most > 0.1, `${names[index]}: its nose from ${least.toFixed(2)} to ${most.toFixed(2)}, down at the shoots on ${earsOut} reads`);
    assert.ok(down > about * 1.4, `${names[index]}: down at the shoot for ${down} reads and looking about for ${about}`);
    assert.ok(swing > 0.5, `${names[index]}: its tail swings (${swing.toFixed(2)})`);
    close(vector(track(base + 4, phase).value), [0, 0, 0], `${names[index]}: and comes back`);
    // while it looks about, the first sixty ticks of its cycle, its ears are forward
    for (let over = 0; over <= 60; over += 10) {
      const earA = vector(track(base + 2, (phase + over) % 480).value), earB = vector(track(base + 3, (phase + over) % 480).value);
      assert.ok(Math.abs(earA[0]) < 0.12 && earA[2] < -0.1 && Math.abs(earB[0]) < 0.12 && earB[2] < -0.1, `${names[index]}: while it looks about its ears are forward (${earA.map((value) => value.toFixed(2)).join(", ")})`);
    }
    // the legs change at 440 and 480 of the cycle and again 480 later, with a ramp of 40: away
    // from those one hindleg rests and the other bears
    for (let over = 0; over < 1440; over += 10) {
      if (over % 480 > 425 && over % 480 < 495) continue;
      const rests = [track(base + 5, (over + phase) % 1440).value.z, track(base + 6, (over + phase) % 1440).value.z];
      const one = Math.abs(rests[0] - 0.14) < 1e-4 && Math.abs(rests[1]) < 1e-4;
      const other = Math.abs(rests[1] - 0.14) < 1e-4 && Math.abs(rests[0]) < 1e-4;
      assert.ok(one || other, `tick ${over}: one hindleg rests (${rests.map((value) => value.toFixed(3)).join(", ")})`);
    }
  }
});


test("the hart skin is one atlas per map: every albedo texel opaque, the back darker than the flank and the belly cream, the rump's patch pale, the muzzle dark and smoother than the coat, the legs darker toward black hooves, the tail cream under and bay over, the ear's cup darker than its back, the antler pale bone dark at its burr, the eye black and the glossiest thing on it, the normal map a unit field", () => {
  const albedo = new Uint8Array(hrt_skin_debug(0));
  const normal = new Uint8Array(hrt_skin_debug(1));
  const roughness = new Uint8Array(hrt_skin_debug(2));
  assert.equal(albedo.length, 1024 * 512 * 4);
  assert.equal(normal.length, 512 * 256 * 4);
  assert.equal(roughness.length, 512 * 256 * 4);
  let leastAlpha = 255;
  for (let at = 3; at < albedo.length; at += 4) leastAlpha = Math.min(leastAlpha, albedo[at]);
  assert.equal(leastAlpha, 255);
  // the axon's rectangle is 576 x 256 at the atlas's left and top: `a` rounds the hart from its belly
  // (the rectangle's left edge) through its right flank to its back (the middle) and its left
  // flank to its belly again, and `b` runs from the rump (the bottom) to the nose (the top)
  const light = ([x, y, w, h]) => {
    let sum = 0;
    let count = 0;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        const at = (row * 1024 + column) * 4;
        sum += (albedo[at] + albedo[at + 1] + albedo[at + 2]) / 3;
        count += 1;
      }
    }
    return sum / count;
  };
  const rough = ([x, y, w, h]) => {
    let sum = 0;
    let count = 0;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        sum += roughness[((row >> 1) * 512 + (column >> 1)) * 4];
        count += 1;
      }
    }
    return sum / count / 255;
  };
  const belly = light([6, 340, 8, 50]);
  const back = light([276, 340, 24, 50]);
  const flank = light([150, 340, 24, 50]);
  assert.ok(belly > 160, `the belly reads cream (${belly.toFixed(0)})`);
  assert.ok(Math.abs(light([562, 340, 8, 50]) - belly) < 12, "the coat is one across its seam");
  assert.ok(back < flank * 0.8 && flank < belly * 0.6, `the back reads the darkest bay (${back.toFixed(0)}), the flank between (${flank.toFixed(0)})`);
  assert.ok(light([150, 262, 24, 16]) > flank * 1.8, `the rump's patch is pale (${light([150, 262, 24, 16]).toFixed(0)} against the flank's ${flank.toFixed(0)})`);
  assert.ok(light([156, 433, 8, 8]) > light([156, 452, 8, 8]) * 1.4, `a pale ring of hairs round the eye (${light([156, 433, 8, 8]).toFixed(0)} against ${light([156, 452, 8, 8]).toFixed(0)})`);
  assert.ok(light([150, 488, 20, 8]) < 80 && light([140, 508, 40, 3]) < 35, `the muzzle reads dark and the nose darker (${light([150, 488, 20, 8]).toFixed(0)}, ${light([140, 508, 40, 3]).toFixed(0)})`);
  assert.ok(rough([140, 506, 40, 4]) < 0.5 && rough([140, 340, 40, 50]) > 0.8, `the nose is smoother than the coat (${rough([140, 506, 40, 4]).toFixed(2)} against ${rough([140, 340, 40, 50]).toFixed(2)})`);
  // the leg's rectangle runs down the leg, the hoof's is dark and smoother, the tail's is rounded
  // from its underside
  assert.ok(light([582, 300, 8, 40]) > light([690, 300, 8, 40]) * 1.3, `the leg darkens toward the hoof (${light([582, 300, 8, 40]).toFixed(0)} against ${light([690, 300, 8, 40]).toFixed(0)})`);
  assert.ok(light([712, 272, 28, 28]) < 62 && rough([712, 280, 20, 10]) < 0.55, `the hoof reads dark horn (${light([712, 272, 28, 28]).toFixed(0)}, roughness ${rough([712, 280, 20, 10]).toFixed(2)})`);
  assert.ok(light([775, 262, 30, 20]) > 160 && light([775, 325, 30, 30]) < 90, `the tail is cream under (${light([775, 262, 30, 20]).toFixed(0)}) and bay over (${light([775, 325, 30, 30]).toFixed(0)})`);
  // the ear's cup (a quarter of the way round its rectangle) is darker than the ear's back (three
  // quarters); the antler is pale bone, darker at its burr (the bottom of its rectangle)
  assert.ok(light([840, 286, 20, 10]) < light([840, 350, 20, 10]) * 0.85, `the ear's cup (${light([840, 286, 20, 10]).toFixed(0)}) is darker than its back (${light([840, 350, 20, 10]).toFixed(0)})`);
  assert.ok(light([915, 135, 10, 80]) > 140 && light([840, 132, 10, 8]) < light([915, 135, 10, 80]) * 0.75, `the antler reads pale bone (${light([915, 135, 10, 80]).toFixed(0)}) and darker at its burr (${light([840, 132, 10, 8]).toFixed(0)})`);
  assert.ok(rough([840, 135, 10, 80]) < 0.7, `the antler is smoother than the coat (${rough([840, 135, 10, 80]).toFixed(2)})`);
  // the eye: a black pupil at the centre of its disc, and the glossiest thing on the hart
  assert.ok(light([972, 300, 8, 8]) < 20, `the pupil reads black (${light([972, 300, 8, 8]).toFixed(0)})`);
  let leastEye = 255;
  for (let row = 259; row < 349; row += 1) {
    for (let column = 931; column < 1021; column += 1) leastEye = Math.min(leastEye, roughness[((row >> 1) * 512 + (column >> 1)) * 4]);
  }
  assert.ok(leastEye <= 0.1 * 255 + 1, `the eye is the glossiest thing on the hart (${leastEye})`);
  let worst = 0;
  for (let at = 0; at < normal.length; at += 4) {
    const x = (normal[at] - 127.5) / 127.5;
    const y = (normal[at + 1] - 127.5) / 127.5;
    const z = (normal[at + 2] - 127.5) / 127.5;
    assert.ok(z > 0, `a normal turned into its surface at texel ${at / 4}`);
    worst = Math.max(worst, Math.abs(Math.hypot(x, y, z) - 1));
  }
  assert.ok(worst < 0.03, `every normal a unit vector (the worst is ${worst.toFixed(3)} off)`);
});


test("the Sleipnir skin is one atlas per map: every albedo texel opaque, the belly blackest and the flank lightest with the coat one across its seam, a pale blaze down the bridge of a dark face, the muzzle dark and the nose blacker and smoother than the coat, the leg darkening toward the hoof, the hair near black, the hoof dark horn, the ear's cup lighter than its back, the pupil black in an amber eye that is the glossiest thing on it, the normal map a unit field", () => {
  const albedo = new Uint8Array(sle_skin_debug(0));
  const normal = new Uint8Array(sle_skin_debug(1));
  const roughness = new Uint8Array(sle_skin_debug(2));
  assert.equal(albedo.length, 1024 * 512 * 4);
  assert.equal(normal.length, 512 * 256 * 4);
  assert.equal(roughness.length, 512 * 256 * 4);
  let leastAlpha = 255;
  for (let at = 3; at < albedo.length; at += 4) leastAlpha = Math.min(leastAlpha, albedo[at]);
  assert.equal(leastAlpha, 255);
  // the axon's rectangle is the atlas's left 640 columns, all of its height: `a` rounds the steed from
  // its underside (the left and right edges) through its right flank to its back or the bridge of its
  // face (the middle), and `b` runs from the rump (the bottom) to the nose (the top)
  const light = ([x, y, w, h]) => {
    let sum = 0;
    let count = 0;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        const at = (row * 1024 + column) * 4;
        sum += (albedo[at] + albedo[at + 1] + albedo[at + 2]) / 3;
        count += 1;
      }
    }
    return sum / count;
  };
  const rough = ([x, y, w, h]) => {
    let sum = 0;
    let count = 0;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        sum += roughness[((row >> 1) * 512 + (column >> 1)) * 4];
        count += 1;
      }
    }
    return sum / count / 255;
  };
  const belly = light([2, 110, 8, 40]);
  const back = light([300, 110, 40, 40]);
  const flank = light([150, 110, 30, 40]);
  assert.ok(Math.abs(light([630, 110, 8, 40]) - belly) < 12, "the coat is one across its seam");
  assert.ok(belly < back * 0.8 && back < flank * 0.9, `the belly reads blackest (${belly.toFixed(0)}), the back between (${back.toFixed(0)}), the flank lightest (${flank.toFixed(0)})`);
  const blaze = light([314, 378, 12, 22]);
  const cheek = light([224, 378, 16, 22]);
  assert.ok(blaze > cheek * 3 && blaze > 80, `a pale blaze runs down the bridge of a dark face (${blaze.toFixed(0)} against the cheek's ${cheek.toFixed(0)})`);
  const muzzle = light([64, 448, 16, 8]);
  const nose = light([312, 497, 16, 5]);
  assert.ok(muzzle < 45 && nose < muzzle * 0.75, `the muzzle reads dark (${muzzle.toFixed(0)}) and the nose blacker (${nose.toFixed(0)})`);
  assert.ok(rough([312, 497, 16, 5]) < 0.5 && rough([150, 100, 60, 60]) > 0.8, `the nose is smoother than the coat (${rough([312, 497, 16, 5]).toFixed(2)} against ${rough([150, 100, 60, 60]).toFixed(2)})`);
  // the leg's rectangle runs down the leg along its columns; the hair and the hoof are dark and the hoof smooth
  assert.ok(light([646, 380, 8, 40]) > light([756, 380, 8, 40]) * 1.12, `the leg darkens toward the hoof (${light([646, 380, 8, 40]).toFixed(0)} against ${light([756, 380, 8, 40]).toFixed(0)})`);
  assert.ok(light([800, 380, 40, 40]) < 32, `the hair reads near black (${light([800, 380, 40, 40]).toFixed(0)})`);
  assert.ok(light([912, 276, 32, 24]) < 70 && rough([912, 276, 32, 24]) < 0.55, `the hoof reads dark horn (${light([912, 276, 32, 24]).toFixed(0)}, roughness ${rough([912, 276, 32, 24]).toFixed(2)})`);
  // the ear's cup faces a quarter of the way up its rectangle and its back three quarters
  assert.ok(light([986, 284, 24, 8]) > light([986, 348, 24, 8]) * 1.2, `the ear's cup (${light([986, 284, 24, 8]).toFixed(0)}) is lighter than its back (${light([986, 348, 24, 8]).toFixed(0)})`);
  // the eye: a black pupil at the centre of its disc in an amber iris, and the glossiest thing on the steed
  assert.ok(light([940, 428, 8, 8]) < 20 && light([920, 428, 6, 8]) > 50, `the pupil reads black (${light([940, 428, 8, 8]).toFixed(0)}) in an amber iris (${light([920, 428, 6, 8]).toFixed(0)})`);
  let leastEye = 255;
  for (let row = 387; row < 477; row += 1) {
    for (let column = 899; column < 989; column += 1) leastEye = Math.min(leastEye, roughness[((row >> 1) * 512 + (column >> 1)) * 4]);
  }
  assert.ok(leastEye <= 0.1 * 255 + 1, `the eye is the glossiest thing on the steed (${leastEye})`);
  let worst = 0;
  for (let at = 0; at < normal.length; at += 4) {
    const x = (normal[at] - 127.5) / 127.5;
    const y = (normal[at + 1] - 127.5) / 127.5;
    const z = (normal[at + 2] - 127.5) / 127.5;
    assert.ok(z > 0, `a normal turned into its surface at texel ${at / 4}`);
    worst = Math.max(worst, Math.abs(Math.hypot(x, y, z) - 1));
  }
  assert.ok(worst < 0.03, `every normal a unit vector (the worst is ${worst.toFixed(3)} off)`);
});


test("the four figures of bricks of the rain chapter each read one atlas of albedo, every texel opaque: the face print carries what the head shows (the father's two dark eyes over a stubbled jaw, the son's wide eyes and thin brows, Odin's open eye under a white brow with a scar through the closed one, an assassin's two pale eyes in the dark of its hood), every plain part its own flat colour, and the trunks what is printed on them (the father's coat open over his shirt with its buttons and a gold buckle, the son's zip, Odin's gold on black)", () => {
  const rects = [[0, 352, 224, 128], [256, 0, 64, 64], [320, 0, 64, 64], [288, 352, 224, 128], [384, 0, 64, 64], [448, 0, 64, 64], [256, 64, 64, 64], [320, 64, 64, 64], [384, 64, 64, 64], [0, 128, 256, 192], [448, 64, 64, 64]];
  const [face, head, hair, torso, hips, legs, boots, arms, hands, coat, trim] = rects.map((_, index) => index);
  const [father, son, odin, assassin] = [0, 1, 2, 3].map((figure) => new Uint8Array(rain_brick_atlas_debug(figure)));
  for (const albedo of [father, son, odin, assassin]) {
    assert.equal(albedo.length, 512 * 512 * 4);
    let leastAlpha = 255;
    for (let at = 3; at < albedo.length; at += 4) leastAlpha = Math.min(leastAlpha, albedo[at]);
    assert.equal(leastAlpha, 255, "every albedo texel opaque");
  }
  // a print's `a` rounds the part and `b` runs up it, two texels in from its rectangle's edge
  const patch = (region, a, b, size = 3) => {
    const [x, y, w, h] = rects[region];
    const column = Math.round(x + 1.5 + a * (w - 4)), row = Math.round(y + 1.5 + b * (h - 4));
    return [column - (size >> 1), row - (size >> 1), size, size];
  };
  const mean = (albedo, [x, y, w, h]) => {
    const sum = [0, 0, 0];
    for (let row = y; row < y + h; row += 1) for (let column = x; column < x + w; column += 1) { const at = (row * 512 + column) * 4; for (let axis = 0; axis < 3; axis += 1) sum[axis] += albedo[at + axis]; }
    return sum.map((value) => value / (w * h));
  };
  const light = (rgb) => (rgb[0] + rgb[1] + rgb[2]) / 3;
  const flat = (albedo, region, colour, what) => {
    const [x, y, w, h] = rects[region];
    const rgb = mean(albedo, [x + w / 2 - 4, y + h / 2 - 4, 8, 8]);
    const want = [(colour >> 16) & 255, (colour >> 8) & 255, colour & 255];
    assert.ok(rgb.every((value, axis) => Math.abs(value - want[axis]) <= 3), `${what}: ${rgb.map((value) => value.toFixed(0)).join(",")} against ${want.join(",")}`);
  };
  const at = (albedo, region, a, b, size) => mean(albedo, patch(region, a, b, size));
  // the father: skin 0xD9A577, hair 0x241F1D, shirt 0x596070, coat 0x32537F, a gold buckle, boots near black
  flat(father, hair, 0x241F1D, "the father's hair");
  flat(father, boots, 0x14161A, "the father's boots");
  flat(father, hands, 0x14161A, "the father's hands");
  assert.ok(light(at(father, face, 0.2, 0.3, 6)) > 150, "the father's cheek reads skin");
  assert.ok(light(at(father, face, 0.33, 0.47)) < 30 && light(at(father, face, 0.67, 0.47)) < 30, "his two eyes read black");
  assert.ok(light(at(father, face, 0.5, 0.18)) < light(at(father, face, 0.2, 0.3, 6)) - 25, "his jaw reads stubbled");
  assert.ok(Math.abs(light(at(father, torso, 0.785, 0.5)) - 99) < 4 && Math.abs(light(at(father, torso, 0.25, 0.5, 6)) - 99) < 4, "his shirt shows between the coat's fronts and the torso under it is the shirt");
  const front = at(father, torso, 0.89, 0.5);
  assert.ok(front[2] - front[0] > 60, `the coat's front is blue (${front.map((value) => value.toFixed(0)).join(",")})`);
  assert.ok(light(at(father, torso, 0.75, 0.4)) < 30, "a button down the shirt");
  const buckle = at(father, hips, 0.772, 0.5, 1);
  assert.ok(buckle[0] - buckle[2] > 90, `a gold buckle on his belt (${buckle.map((value) => value.toFixed(0)).join(",")})`);
  // the son: skin 0xE8C09A, hair 0x14161A, jacket 0x2F5560 with a zip in 0x3E7A86
  flat(son, hair, 0x14161A, "the son's hair");
  flat(son, torso, 0x2F5560, "the son's jacket");
  flat(son, hands, 0xE8C09A, "the son's bare hands");
  assert.ok(light(at(son, face, 0.2, 0.3, 6)) > 180 && light(at(son, face, 0.34, 0.545)) < 30 && light(at(son, face, 0.66, 0.545)) < 30, "the son's face reads skin with two wide black eyes");
  assert.ok(light(at(son, face, 0.5, 0.262)) < light(at(son, face, 0.2, 0.3, 6)) - 100, "and a small dark mouth");
  const zip = at(son, torso, 0.75, 0.5);
  assert.ok(zip[1] - zip[0] > 35, `a lighter zip down the jacket's front (${zip.map((value) => value.toFixed(0)).join(",")})`);
  // Odin: skin 0xD8B08E, a grey beard 0xB9BEC4, black armour 0x1C2430 with gold 0xC0913E on it, steel boots 0x3A4552
  flat(odin, hair, 0xB9BEC4, "Odin's beard");
  flat(odin, torso, 0x1C2430, "Odin's armour");
  flat(odin, boots, 0x3A4552, "Odin's steel");
  flat(odin, trim, 0xC0913E, "Odin's gold");
  assert.ok(light(at(odin, face, 0.2, 0.3, 6)) > 170, "Odin's cheek reads weathered skin");
  assert.ok(light(at(odin, face, 0.35, 0.5)) < 25, "his open eye reads black");
  assert.ok(light(at(odin, face, 0.35, 0.684)) > 205, "under a white brow");
  const shut = at(odin, face, 0.58, 0.552);
  assert.ok(shut[0] > 70 && shut[0] < 110 && shut[1] < 75, `the other eye is a shut lid, a line of 0x5A3A2E (${shut.map((value) => value.toFixed(0)).join(",")})`);
  assert.ok(light(at(odin, face, 0.628, 0.5)) > 200, "with a pale scar across it");
  assert.ok(at(odin, torso, 0.75, 0.16)[0] - at(odin, torso, 0.75, 0.16)[2] > 100 && at(odin, hips, 0.75, 0.5)[0] - at(odin, hips, 0.75, 0.5)[2] > 100, "gold bands down his breast and his belt");
  // an assassin: near black throughout, its hood 0x0C0F14, its steel 0x5A6678, two pale eyes 0xE4FBFF
  flat(assassin, hair, 0x0C0F14, "an assassin's hood");
  flat(assassin, torso, 0x12161D, "an assassin's torso");
  flat(assassin, trim, 0x5A6678, "an assassin's blade");
  assert.ok(light(at(assassin, face, 0.5, 0.2)) < 45, "the face under the hood is dark");
  for (const a of [0.34, 0.66]) {
    const eye = at(assassin, face, a, 0.26);
    assert.ok(eye[0] > 215 && eye[2] > 245, `a pale eye at a = ${a} (${eye.map((value) => value.toFixed(0)).join(",")})`);
  }
  // the eyes are lit from an emissive map of their own: black everywhere else, so under the hood's
  // brim (0.19 over the neck against a head 0.43 tall, which is why the eyes sit a quarter of the way up)
  // they are the one thing on an assassin that reads
  const glow = new Uint8Array(rain_brick_glow_debug());
  assert.equal(glow.length, 512 * 512 * 4);
  const lit = [];
  for (let at = 0; at < glow.length; at += 4) if (glow[at] + glow[at + 1] + glow[at + 2] > 0) lit.push([at / 4 % 512, Math.floor(at / 4 / 512), glow[at], glow[at + 1], glow[at + 2]]);
  assert.ok(lit.length > 60 && lit.length < 400, `two lit eyes and nothing else (${lit.length} texels)`);
  assert.ok(lit.every(([x, y, r, g, b]) => x >= 0 && x < 224 && y >= 352 && y < 480 && r > 215 && g > 240 && b > 240), "each lit texel is the pale core of an eye on the face");
  assert.deepEqual([Math.min(...lit.map((t) => t[0])), Math.max(...lit.map((t) => t[0]))], [70, 153], "the eyes stand wide apart, each a third of the face's width from its middle");
  // what lies between the regions is the plain colour of the region nearest it, never a blur
  const besideFace = mean(father, [240, 440, 8, 8]), besideCoat = mean(father, [100, 324, 8, 4]);
  assert.ok(light(besideFace) > 150 && besideCoat[2] - besideCoat[0] > 60, `the gaps read the nearest region's plain colour: skin beside the face (${besideFace.map((value) => value.toFixed(0)).join(",")}), coat under the coat (${besideCoat.map((value) => value.toFixed(0)).join(",")})`);
});


test("the ash's serpents lie in the tree as Grímnismál 34 has them: one climbs the bole in a long S beside the squirrel's way and raises its forebody off the bark, two lie along the tops of limbs and ride the wind with them; each is one mesh on a chain of bones (two of the neck, the head's and the tongue's), over a cycle of 480 ticks the head turns one way and then the other with the turn shared down the chain, and the tongue flicks out four times; and one is on the camera beside the climbing squirrel", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "yggdrasil"));
  const bases = [67, 71, 75];
  const phases = [0, 137, 251];
  const places = Array.from(serp_places_debug());
  const paths = Array.from(serp_paths_debug());
  const place = (index) => {
    const p = places.slice(index * 21, index * 21 + 21);
    return { bole: p[0] === 1, limb: p[1], from: p[2] / 1000, rise: p[3] / 1000, turn: p[4] / 1000, tail: p.slice(6, 9), lift: p.slice(9, 12), skull: p.slice(12, 15), snout: p.slice(15, 18), facing: p.slice(18, 21) };
  };
  const points = (index) => {
    const out = [];
    const base = index * 97 * 3;
    for (let k = 0; k < 97; k += 1) out.push(paths.slice(base + 3 * k, base + 3 * k + 3));
    return out;
  };
  const vector = (value) => [value.x, value.y, value.z];
  const track = (id, tick) => engine.sampleTracks(tick).find((sample) => sample.id === id);
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const sub = (a, b) => a.map((value, axis) => value - b[axis]);
  const length = (a) => Math.hypot(...a);
  const close = (actual, expected, what, tolerance = 1e-4) => assert.ok(actual.every((value, slot) => Math.abs(value - expected[slot]) < tolerance), `${what} (${actual.map((value) => value.toFixed(4)).join(", ")} against ${expected.map((value) => value.toFixed(4)).join(", ")})`);
  const at = (tick) => engine.renderAt(tick);
  // three serpents, four bones under each in a chain (the two of the neck, the head's and the
  // tongue's), and one mesh of the same make each
  const entities = engine.observe().entities;
  const serpents = entities.filter((entity) => entity.label === "serpent");
  assert.equal(serpents.length, 3, "three serpents");
  assert.equal(entities.filter((entity) => entity.label === "serpent-bone").length, 12, "four bones under each");
  const worn = new Set();
  for (const tick of [0, 420, 700]) for (const draw of at(tick).draws) if (serpents.some((serpent) => serpent.id === draw.id)) worn.add(draw.meshId);
  const meshes = [...worn].map((id) => engine.installManifest().meshes.find((mesh) => mesh.id === id));
  assert.equal(meshes.length, 3, "a mesh of its own each");
  for (const mesh of meshes) {
    assert.ok(mesh.vertexCount > 1500 && mesh.vertexCount < 2400, `one mesh of ${mesh.vertexCount} vertices`);
    assert.equal(mesh.bones.length, 5, "on five bones: its own, two of the neck, the head's and the tongue's");
    assert.equal(mesh.vertexCount, meshes[0].vertexCount, "alike");
  }
  // where they lie: the first on the bole, in the face its shots look at and to the left of the
  // squirrel's way round it (78 to 140 degrees); the others along the tops of the fourth and the
  // third limbs, from where their tops have come out of the bole to before their first fork
  assert.deepEqual([0, 1, 2].map((index) => place(index).bole), [true, false, false]);
  assert.deepEqual([1, 2].map((index) => place(index).limb), [3, 2], "the limbs they lie along");
  for (const index of [1, 2]) {
    const here = place(index);
    assert.ok(here.from > 0.12 && here.from + here.rise < 0.4, `limb ${here.limb}: from ${here.from.toFixed(2)} to ${(here.from + here.rise).toFixed(2)}, out of the bole and before the fork`);
  }
  const bole = points(0);
  const trunkRadius = (height) => 2.7 * (1 - Math.min(Math.max(height / 19, 0), 1)) ** 0.62 + 0.3;
  const line = (x, marks) => { let out = marks[0][1]; for (let k = 0; k < marks.length - 1; k += 1) { const [x0, y0] = marks[k]; const [x1, y1] = marks[k + 1]; if (x >= x0) out = y0 + (y1 - y0) * Math.min(Math.max((x - x0) / (x1 - x0), 0), 1); } return out; };
  const axle = (height) => [line(height, [[-0.5, 0.25], [3, -0.12], [7, 0.15], [11, -0.18], [14.5, 0.08]]), line(height, [[-0.5, -2.2], [3, -2.0], [7, -1.9], [11, -2.1], [14.5, -2.0]])];
  let widest = 0;
  for (let k = 0; k <= 69; k += 1) {
    const [x, y, z] = bole[k];
    const axis = axle(y);
    const reach = Math.hypot(x - axis[0], z - axis[1]) - trunkRadius(y);
    widest = Math.max(widest, Math.abs(reach - 0.09));
    const bearing = Math.atan2(z - axis[1], x - axis[0]);
    assert.ok(bearing > 2.5 && bearing < 3.3, `sample ${k}: left of the squirrel's way (${(bearing * 180 / Math.PI).toFixed(0)} degrees)`);
  }
  assert.ok(widest < 0.035, `the body lies on the bark, a belly's height above the bole's spine (the worst gap ${widest.toFixed(3)})`);
  const [snout, lift] = [place(0).snout, place(0).lift];
  assert.ok(snout[1] - lift[1] > 0.8 && Math.hypot(snout[0] - axle(snout[1])[0], snout[2] - axle(snout[1])[1]) - trunkRadius(snout[1]) > 0.5, `the forebody rises off the bark (${(snout[1] - lift[1]).toFixed(2)} up)`);
  // it is clear of the squirrel on the bark, on the way up and on the way down
  const world = (plan, draw) => [draw.model[12] + plan.origin.x, draw.model[13] + plan.origin.y, draw.model[14] + plan.origin.z];
  let nearest = Infinity;
  for (const tick of [400, 420, 440, 460, 480, 500, 520, 540, 560, 940, 970, 1000, 1030, 1060, 1100, 1140, 1180, 1220, 1250]) {
    const plan = at(tick);
    const squirrel = plan.draws.find((draw) => draw.label === "ratatoskr");
    if (!squirrel) continue;
    const here = world(plan, squirrel);
    for (const point of bole) nearest = Math.min(nearest, length(sub(here, point)));
  }
  assert.ok(nearest > 0.45, `the squirrel never comes nearer the serpent than ${nearest.toFixed(2)}`);
  // the two on the limbs ride the wind with them: the limb turns about its foot on the wind's
  // track (10 and the limb), so a point of the serpent is its place on the still limb, turned
  const turns = [0.35, 1.7, 1.25, 3.5, 2.2, 5.0, 3.1, 0.9, 4.0, 2.7, 4.9, 5.75];
  const lifts = [9.4, 7.6, 10.9, 8.4, 12.3, 9.1, 11.4, 8.0, 12.9, 9.8, 10.1, 13.7];
  let worst = 0;
  for (const index of [1, 2]) {
    const limb = place(index).limb;
    const heading = [Math.cos(turns[limb]), 0, Math.sin(turns[limb])];
    const foot = [0.05 + 0.5 * trunkRadius(lifts[limb]) * heading[0], lifts[limb], -2 + 0.5 * trunkRadius(lifts[limb]) * heading[2]];
    const tail = points(index)[0];
    for (const tick of [620, 652, 684, 716, 748]) {
      const plan = at(tick);
      const turn = vector(track(10 + limb, tick).value);
      const expected = tail.map((value, axis) => value + cross(turn, sub(tail, foot))[axis]);
      const draw = plan.draws.find((item) => item.id === serpents[index].id);
      assert.ok(draw, `tick ${tick}: the serpent on limb ${limb} is drawn`);
      const m = draw.model;
      const got = [0, 1, 2].map((axis) => m[axis] * tail[0] + m[4 + axis] * tail[1] + m[8 + axis] * tail[2] + m[12 + axis] + [plan.origin.x, plan.origin.y, plan.origin.z][axis]);
      worst = Math.max(worst, length(sub(got, expected)));
    }
  }
  assert.ok(worst < 3e-3, `the worst gap from the first-order turn is ${worst.toFixed(4)}`);
  // on the camera: beside the climbing squirrel on the bole, and along the limb at the top left
  const sight = (plan, point) => {
    const origin = [plan.origin.x, plan.origin.y, plan.origin.z];
    const eye = [plan.camera.position.x + origin[0], plan.camera.position.y + origin[1], plan.camera.position.z + origin[2]];
    const target = [plan.camera.target.x + origin[0], plan.camera.target.y + origin[1], plan.camera.target.z + origin[2]];
    const forward = sub(target, eye).map((value) => value / length(sub(target, eye)));
    const right = cross(forward, [0, 1, 0]).map((value) => value / length(cross(forward, [0, 1, 0])));
    const up = cross(right, forward);
    const d = sub(point, eye);
    const z = dot(d, forward);
    return { x: dot(d, right) / z, y: dot(d, up) / z, z };
  };
  const inFrame = (seen) => seen.z > 0 && Math.abs(seen.x) * 1.5 * 0.625 < 0.95 && Math.abs(seen.y) * 1.5 < 0.95;
  for (const [tick, index, point, what] of [[420, 0, place(0).lift, "the serpent on the bole, beside the climbing squirrel"], [480, 0, place(0).skull, "its raised head"], [480, 1, points(1)[40], "the serpent along the limb at the top left"]]) {
    const seen = sight(at(tick), point);
    assert.ok(inFrame(seen), `${what} is on the camera at ${tick} (${seen.x.toFixed(2)}, ${seen.y.toFixed(2)})`);
    const squirrel = sight(at(tick), world(at(tick), at(tick).draws.find((draw) => draw.label === "ratatoskr")));
    if (tick === 420) assert.ok(seen.x < squirrel.x - 0.15, "to the left of the squirrel");
  }
  // four tracks each: the first neck bone, the second and the head turn, the tongue's scale; at
  // every key the track reads what the table says. The chain adds the shares: the three turns
  // together swing the forebody one way and then the other, and come back
  for (let index = 0; index < 3; index += 1) {
    const keys = Array.from(serp_keys_debug(index)).map((row) => Array.from(row));
    const table = (tick) => Array.from(serp_pose_debug(index, tick));
    for (let part = 0; part < 4; part += 1) {
      const id = bases[index] + part;
      assert.equal(track(id, 100).property, part === 3 ? "scale" : "rotation", `serpent ${index}: track ${part}`);
      for (const tick of keys[part]) close(vector(track(id, tick).value), table(tick).slice(3 * part, 3 * part + 3), `serpent ${index}: track ${part} at ${tick}`);
    }
    const turn = (over) => [0, 1, 2].map((axis) => [0, 1, 2].reduce((sum, part) => sum + vector(track(bases[index] + part, (over + phases[index]) % 480).value)[axis], 0));
    assert.ok(length(turn(96)) > 0.25 && length(turn(300)) > 0.25 && dot(turn(96), turn(300)) < 0, `serpent ${index}: the head turns one way and then the other (${turn(96).map((value) => value.toFixed(2)).join(", ")} against ${turn(300).map((value) => value.toFixed(2)).join(", ")})`);
    close(turn(0), [0, 0, 0], `serpent ${index}: and comes back`, 1e-4);
    let out = 0;
    for (let tick = 0; tick < 1440; tick += 1) if (track(bases[index] + 3, tick).value.x > 0.5) out += 1;
    assert.ok(out >= 54 && out <= 84, `serpent ${index}: its tongue is out on ${out} ticks of three cycles (six ticks at each of four flicks)`);
    assert.ok(track(bases[index] + 3, (50 + phases[index]) % 480).value.x <= 0.02 + 1e-4 && track(bases[index] + 3, (54 + phases[index]) % 480).value.x > 0.99, `serpent ${index}: a flick is out between 52 and 57`);
  }
});


test("the serpent skin is one atlas per map: every albedo texel opaque, the back a darker olive than the flanks with darker blotches still, the belly pale, the head darker on top with a dark mouth line, the eye amber about a black slit and the glossiest thing on it, the tongue dark red, the body glossier than the hart's coat, the normal map a unit field", () => {
  const albedo = new Uint8Array(serp_skin_debug(0));
  const normal = new Uint8Array(serp_skin_debug(1));
  const roughness = new Uint8Array(serp_skin_debug(2));
  assert.equal(albedo.length, 1024 * 256 * 4);
  assert.equal(normal.length, 512 * 128 * 4);
  assert.equal(roughness.length, 512 * 128 * 4);
  let leastAlpha = 255;
  for (let at = 3; at < albedo.length; at += 4) leastAlpha = Math.min(leastAlpha, albedo[at]);
  assert.equal(leastAlpha, 255);
  // the body's rectangle is 760 x 250 at the atlas's left: `a` rounds the serpent from its belly
  // (the rectangle's left edge) through one side and the back (the middle) to its belly again, and
  // `b` runs from the tail (the bottom) to the snout (the top)
  const light = ([x, y, w, h], least = false) => {
    let sum = 0;
    let count = 0;
    let low = 255;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        const at = (row * 1024 + column) * 4;
        const value = (albedo[at] + albedo[at + 1] + albedo[at + 2]) / 3;
        sum += value;
        count += 1;
        low = Math.min(low, value);
      }
    }
    return least ? low : sum / count;
  };
  const rough = ([x, y, w, h], least = false) => {
    let sum = 0;
    let count = 0;
    let low = 255;
    for (let row = y; row < y + h; row += 1) {
      for (let column = x; column < x + w; column += 1) {
        const value = roughness[((row >> 1) * 512 + (column >> 1)) * 4];
        sum += value;
        count += 1;
        low = Math.min(low, value);
      }
    }
    return least ? low : sum / count / 255;
  };
  const belly = light([4, 60, 6, 120]);
  const back = light([376, 60, 8, 120]);
  const flank = light([188, 60, 8, 120]);
  assert.ok(belly > 140, `the belly reads pale (${belly.toFixed(0)})`);
  assert.ok(Math.abs(light([750, 60, 6, 120]) - belly) < 12, "the coat is one across its seam");
  assert.ok(back < flank * 0.8 && flank < belly * 0.55, `the back reads the darkest olive (${back.toFixed(0)}), the flank between (${flank.toFixed(0)})`);
  assert.ok(light([360, 100, 40, 60], true) < 42, `blotches darker still down the back (${light([360, 100, 40, 60], true).toFixed(0)})`);
  assert.ok(light([376, 228, 8, 8]) < flank, `the head is darker on top (${light([376, 228, 8, 8]).toFixed(0)})`);
  let mouth = 255;
  for (let column = 120; column < 640; column += 1) mouth = Math.min(mouth, light([column, 230, 1, 1]));
  assert.ok(mouth < 22, `the mouth line reads dark (${mouth.toFixed(0)})`);
  // the eye: a black slit at the centre of its disc, amber about it, and the glossiest thing on
  // the serpent; the tongue dark red
  assert.ok(light([808, 213, 4, 4]) < 15, `the slit reads black (${light([808, 213, 4, 4]).toFixed(0)})`);
  let amber = 0;
  for (let row = 180; row < 251; row += 1) {
    for (let column = 776; column < 845; column += 1) {
      const at = (row * 1024 + column) * 4;
      if (albedo[at] > 110 && albedo[at + 2] < 60) amber += 1;
    }
  }
  assert.ok(amber > 1500, `amber about it (${amber} texels)`);
  assert.ok(rough([776, 180, 68, 70], true) <= 0.1 * 255 + 1, `the eye is the glossiest thing on the serpent (${rough([776, 180, 68, 70], true)})`);
  const tongue = (800 * 4 + 30 * 1024 * 4);
  assert.ok(albedo[tongue] > albedo[tongue + 2] * 2 && light([800, 30, 30, 20]) < 60, `the tongue reads dark red (${albedo[tongue]}, ${albedo[tongue + 1]}, ${albedo[tongue + 2]})`);
  assert.ok(rough([100, 60, 200, 120]) > 0.5 && rough([100, 60, 200, 120]) < 0.62, `the body carries a wet sheen (${rough([100, 60, 200, 120]).toFixed(2)})`);
  let worst = 0;
  for (let at = 0; at < normal.length; at += 4) {
    const x = (normal[at] - 127.5) / 127.5;
    const y = (normal[at + 1] - 127.5) / 127.5;
    const z = (normal[at + 2] - 127.5) / 127.5;
    assert.ok(z > 0, `a normal turned into its surface at texel ${at / 4}`);
    worst = Math.max(worst, Math.abs(Math.hypot(x, y, z) - 1));
  }
  assert.ok(worst < 0.03, `every normal a unit vector (the worst is ${worst.toFixed(3)} off)`);
});


test("the dragon's head skin is one atlas per map: every albedo texel opaque, the hide black with a blue cast, as dark as the body's own map, the horn and the teeth the palest things on it, the mouth red and dull, the eye amber about a black slit and the glossiest thing on it, the sockets and the nostrils dark under a lighter crown, the ramp rows flat, the normal map a unit field", () => {
  const albedo = new Uint8Array(nid_skin_debug(0));
  const normal = new Uint8Array(nid_skin_debug(1));
  const roughness = new Uint8Array(nid_skin_debug(2));
  assert.equal(albedo.length, 1024 * 512 * 4);
  assert.equal(normal.length, 512 * 256 * 4);
  assert.equal(roughness.length, 512 * 256 * 4);
  let leastAlpha = 255;
  for (let at = 3; at < albedo.length; at += 4) leastAlpha = Math.min(leastAlpha, albedo[at]);
  assert.equal(leastAlpha, 255);
  // The atlases are stored bottom row first, and a region is a rectangle x, y from the bottom,
  // width, height, with a three-texel gutter; the roughness is at half the resolution.
  const regions = { skull: [0, 256, 512, 256], jaw: [512, 256, 320, 256], horn: [832, 256, 192, 256], palate: [0, 128, 192, 128], floor: [192, 128, 160, 128], tongue: [352, 128, 128, 128], tooth: [480, 128, 96, 128], eye: [576, 128, 128, 128], ramp: [704, 128, 112, 72] };
  const light = (r, g, b) => 0.2126 * r + 0.7152 * g + 0.0722 * b;
  const region = ([x, y, w, h]) => {
    let sum = 0, red = 0, green = 0, blue = 0, leastRough = 255, count = 0;
    for (let row = 3; row < h - 3; row += 1) {
      for (let column = 3; column < w - 3; column += 1) {
        const px = x + column, py = y + row, at = (py * 1024 + px) * 4;
        sum += light(albedo[at], albedo[at + 1], albedo[at + 2]);
        red += albedo[at]; green += albedo[at + 1]; blue += albedo[at + 2];
        count += 1;
        const half = ((py >> 1) * 512 + (px >> 1)) * 4;
        leastRough = Math.min(leastRough, roughness[half], roughness[half + 1], roughness[half + 2]);
      }
    }
    return { light: sum / count, red: red / count, green: green / count, blue: blue / count, leastRough };
  };
  const of = Object.fromEntries(Object.entries(regions).map(([name, rect]) => [name, region(rect)]));
  // the hide of the skull and of the jaw: black, and blue over red
  for (const name of ["skull", "jaw"]) {
    assert.ok(of[name].light < 30, `${name}: the hide reads black (${of[name].light.toFixed(1)})`);
    assert.ok(of[name].blue > of[name].red * 1.25, `${name}: blue over red (${of[name].red.toFixed(0)}, ${of[name].green.toFixed(0)}, ${of[name].blue.toFixed(0)})`);
  }
  // the horn and the teeth are the pale things, and everything else is well under the horn
  assert.ok(of.horn.light > 130, `the horn reads pale (${of.horn.light.toFixed(0)})`);
  assert.ok(of.tooth.light > 190, `the teeth read paler still (${of.tooth.light.toFixed(0)})`);
  for (const name of ["skull", "jaw", "palate", "floor", "tongue", "eye"]) assert.ok(of[name].light < of.horn.light * 0.7, `${name} is darker than the horn (${of[name].light.toFixed(1)} against ${of.horn.light.toFixed(1)})`);
  // the mouth is red and dull
  for (const name of ["palate", "floor", "tongue"]) {
    const part = of[name];
    assert.ok(part.red > part.green * 1.8, `${name}: the mouth reads red (${part.red.toFixed(0)}, ${part.green.toFixed(0)}, ${part.blue.toFixed(0)})`);
    assert.ok(part.leastRough > 0.5 * 255, `${name}: the mouth is dull (its glossiest texel ${part.leastRough})`);
  }
  // the eye is the glossiest thing on the head
  assert.ok(of.eye.leastRough <= 0.11 * 255 + 1, `the eye's iris is glossy (its least roughness ${of.eye.leastRough})`);
  for (const name of ["skull", "jaw", "horn", "palate", "floor", "tongue", "tooth"]) assert.ok(of[name].leastRough > 0.25 * 255, `${name} is duller than the eye (${of[name].leastRough})`);
  // the sockets, the nostrils and the crown between them, in the skull's rectangle: `b` is the
  // station along the snout over its length, `a` half a turn across from the palate's middle,
  // the lips at 0.03 and 0.97 of it (NID_SKULL_SPAN wide), so 0.94 of the width
  const skullAt = (across, along) => {
    const [x, y, w, h] = regions.skull;
    return (Math.round(y + 3 + along / 1.86 * (h - 6)) * 1024 + Math.round(x + 3 + (0.5 + across * 0.94 / 3.1) * (w - 6))) * 4;
  };
  const texel = (at) => light(albedo[at], albedo[at + 1], albedo[at + 2]);
  const socket = Math.max(texel(skullAt(0.35, 0.36)), texel(skullAt(-0.35, 0.36)));
  assert.ok(socket < 16, `the sockets read dark (${socket.toFixed(1)})`);
  assert.ok(texel(skullAt(0.085, 1.675)) < 8, "and the nostril darker still");
  assert.ok(texel(skullAt(0, 0.36)) > socket + 8, "the crown between the sockets is lighter than they are");
  // the eye's rectangle: a black slit up the middle of the iris, amber either side of it
  const [ex, ey, ew, eh] = regions.eye;
  const eyeAt = (dx, dy) => (Math.round(ey + 3 + (0.5 + dy) * (eh - 6)) * 1024 + Math.round(ex + 3 + (0.5 + dx) * (ew - 6))) * 4;
  assert.ok(texel(eyeAt(0, 0)) < 12, `the pupil reads black (${texel(eyeAt(0, 0)).toFixed(1)})`);
  for (const side of [-0.1, 0.1]) {
    const at = eyeAt(side, 0);
    assert.ok(albedo[at] > 130 && albedo[at] > albedo[at + 1] * 1.4, `the iris beside the slit is amber (${albedo[at]}, ${albedo[at + 1]}, ${albedo[at + 2]})`);
  }
  // the ramp block's rows are four texels tall and start three texels above the block's floor:
  // every row one flat colour
  const [rx, ry, rw, rh] = regions.ramp;
  for (let row = 0; row * 4 + 3 < rh; row += 1) {
    const py = ry + 3 + row * 4 + 1;
    const first = albedo[(py * 1024 + rx + 10) * 4];
    for (let px = rx + 6; px < rx + rw - 6; px += 1) assert.equal(albedo[(py * 1024 + px) * 4], first, `ramp row ${row} is flat`);
  }
  let worst = 0;
  for (let at = 0; at < normal.length; at += 4) {
    const length = Math.hypot(normal[at] / 255 * 2 - 1, normal[at + 1] / 255 * 2 - 1, normal[at + 2] / 255 * 2 - 1);
    worst = Math.max(worst, Math.abs(length - 1));
  }
  assert.ok(worst < 0.03, `every normal a unit vector (the worst is ${worst.toFixed(3)} off)`);
});

test("Níðhöggr's head stands unrolled on the neck's last ring, where the hide's scales have lain down, and looks up at the root it gnaws from below, and its jaw opens on a hinge: the seam closes within two millimetres at rest and while the jaw stands open, the chin drops by the closed form of its lever and comes back toward the hinge, the snout stands still in the skull's frame, the belly's plates lie under the neck behind the head and none over its back, the eyes are level, and the film opens on the head", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "yggdrasil"));
  const manifest = engine.installManifest();
  // the head's frame as it stands at rest: the seam on the neck, the head's ahead and side,
  // the neck's direction back from the seam (the fourth entry's second triple), the eyes (the
  // second and the third), and the hinge (the fifth)
  const places = nid_head_debug();
  const at = (index) => places.slice(index * 9, index * 9 + 3);
  const seam = places.slice(0, 3), ahead = places.slice(3, 6), side = places.slice(6, 9), neck = places.slice(30, 33);
  const hinge = at(4);
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const sub = (a, b) => a.map((value, axis) => value - b[axis]);
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const up = cross(ahead, side).map((value) => value / Math.hypot(...cross(ahead, side)));
  assert.ok(Math.abs(at(1)[1] - at(2)[1]) < 1e-4, `the eyes are level (${Math.abs(at(1)[1] - at(2)[1]).toExponential(1)} apart in height)`);
  // it is not rolled, and it looks up at the root it gnaws from below, where the root arcs
  // over the well: the heading the scene gives it, the tip of the snout at the root's underside
  assert.ok(Math.abs(side[1]) < 1e-4, `the head is not rolled (its side ${side.map((value) => value.toFixed(4)).join(", ")})`);
  const heading = [-0.28, 0.92, 0.28];
  assert.ok(ahead.every((value, axis) => Math.abs(value - heading[axis] / Math.hypot(...heading)) < 1e-3), `the head looks up at the root's underside (${ahead.map((value) => value.toFixed(3)).join(", ")})`);
  // and so it stands under the arch: over the well's water (the well is at 1.3, ., 9.2), past
  // the rim of it and above it
  assert.ok(seam[0] > 0.5 && seam[0] < 2.5 && seam[2] > 7 && seam[2] < 9 && seam[1] > 2.0, `the head is under the arch over the well (${seam.map((value) => value.toFixed(2)).join(", ")})`);
  const draw = (plan, label) => {
    const found = plan.draws.find((item) => item.label === label);
    assert.ok(found, `${label} is drawn`);
    return found;
  };
  const meshOf = (label) => manifest.meshes.find((item) => item.id === draw(engine.renderAt(0), label).meshId);
  const hide = meshOf("nidhogg"), head = meshOf("nidhogg-head");
  assert.equal(head.vertexCount, 18136, "vertices of the head");
  assert.equal(head.indexCount, 98628, "indices of the head");
  assert.equal(head.bones.length, 34, "the head hangs on the dragon's 34 bones");
  assert.equal(hide.bones.length, 34, "and so does the hide");
  // the seam: the hide's rings are 56 sides and the wrap, 57 vertices, and its 193rd ring
  // (the vertex 192 x 57) is the seam's, the bare section, its scales laid down over the last
  // third of a unit; the head's vertices that lie in the seam's plane and on that ring at rest
  // are the seam's own
  const point = (vertices, v) => [vertices[8 * v], vertices[8 * v + 1], vertices[8 * v + 2]];
  const ringOf = (positions, first, count) => Array.from({ length: count }, (_, k) => positions.slice(3 * (first + k), 3 * (first + k) + 3));
  const toRing = (q, ring) => {
    let best = Infinity;
    for (let k = 0; k < ring.length - 1; k += 1) {
      const ab = sub(ring[k + 1], ring[k]);
      const t = Math.min(1, Math.max(0, dot(sub(q, ring[k]), ab) / dot(ab, ab)));
      best = Math.min(best, Math.hypot(...sub(q, ring[k].map((value, axis) => value + ab[axis] * t))));
    }
    return best;
  };
  const seamRing = Array.from({ length: 57 }, (_, k) => point(hide.vertices, 192 * 57 + k));
  const onRing = [];
  for (let v = 0; v < head.vertexCount; v += 1) {
    const q = point(head.vertices, v);
    if (Math.abs(dot(sub(q, seam), neck)) < 1e-4 && toRing(q, seamRing) < 0.01) onRing.push(v);
  }
  assert.ok(onRing.length > 80, `${onRing.length} of the head's vertices stand on the seam`);
  // the same ring, both meshes as drawn, at rest and in a bite
  for (const tick of [0, 12]) {
    const plan = engine.renderAt(tick);
    const headAt = skinned(head, plan, draw(plan, "nidhogg-head").boneBase, 34);
    const hideAt = skinned(hide, plan, draw(plan, "nidhogg").boneBase, 34);
    const ring = ringOf(hideAt, 192 * 57, 57);
    let worst = 0;
    for (const v of onRing) worst = Math.max(worst, toRing([headAt[3 * v], headAt[3 * v + 1], headAt[3 * v + 2]], ring));
    assert.ok(worst < 0.002, `tick ${tick}: the seam's farthest vertex stands ${worst.toFixed(4)} off the neck's last ring`);
  }
  // the jaw: the skull is rigid on slot 26, so the skull's frame is the inverse of that
  // palette; the whole head is read in it at rest and with the jaw open
  const read = (tick) => {
    const plan = engine.renderAt(tick);
    const base = draw(plan, "nidhogg-head").boneBase;
    const skull = plan.bones.slice(16 * (base + 26), 16 * (base + 27));
    const positions = skinned(head, plan, base, 34);
    const inSkull = (q) => {
      const d = sub(q, [skull[12], skull[13], skull[14]]);
      return [skull[0] * d[0] + skull[1] * d[1] + skull[2] * d[2], skull[4] * d[0] + skull[5] * d[1] + skull[6] * d[2], skull[8] * d[0] + skull[9] * d[1] + skull[10] * d[2]];
    };
    return { positions, inSkull, point: (v) => inSkull([positions[3 * v], positions[3 * v + 1], positions[3 * v + 2]]) };
  };
  const rest = read(0), opened = read(174);
  // the tip of the snout is the point farthest ahead of the hinge, and it does not move
  let snout = 0, farthest = -Infinity;
  for (let v = 0; v < head.vertexCount; v += 1) {
    const reach = dot(sub(rest.point(v), hinge), ahead);
    if (reach > farthest) { farthest = reach; snout = v; }
  }
  assert.ok(farthest > 1.7 && farthest < 2.0, `the snout stands ${farthest.toFixed(3)} ahead of the hinge`);
  assert.ok(Math.hypot(...sub(opened.point(snout), rest.point(snout))) < 1e-4, "the snout stands still in the skull's frame while the jaw opens");
  // the front of the chin: the lowest point of the skull's frame more than 1.5 ahead of the
  // seam. The jaw turns about the head's side axis through the hinge, by the jaw's track
  // (shut at rest, 0.34 of a radian at the widest, in the tear), so the chin drops by its lever times the sine
  // of the turn and comes back toward the hinge by its lever times one minus the cosine
  let chin = 0, lowest = Infinity;
  for (let v = 0; v < head.vertexCount; v += 1) {
    const q = rest.point(v);
    if (dot(sub(q, seam), ahead) > 1.5 && dot(sub(q, seam), up) < lowest) { lowest = dot(sub(q, seam), up); chin = v; }
  }
  const lever = Math.hypot(...sub(rest.point(chin), hinge));
  const turned = 0.34;
  const drop = dot(sub(rest.point(chin), opened.point(chin)), up);
  const back = dot(sub(rest.point(chin), opened.point(chin)), ahead);
  assert.ok(lever > 1.3 && lever < 1.6, `the front of the chin is ${lever.toFixed(3)} from the hinge`);
  assert.ok(Math.abs(drop - lever * Math.sin(turned)) < 0.01 * lever, `the front of the chin drops ${drop.toFixed(4)}, closed form ${(lever * Math.sin(turned)).toFixed(4)}`);
  assert.ok(Math.abs(back - lever * (1 - Math.cos(turned))) < 0.01 * lever, `and comes back ${back.toFixed(4)} toward the hinge, closed form ${(lever * (1 - Math.cos(turned))).toFixed(4)}`);
  // the belly's plates on the unit of the neck behind the seam: a hide vertex's sixth float is
  // its turn about the axis, and the band of the plates is the middle of it (0.41 to 0.59)
  let band = 0, bandUp = 0, bandAcross = 0, over = 0, others = 0, othersUp = 0;
  const under = cross(neck, side);
  for (let v = 0; v < 193 * 57; v += 1) {
    const d = sub(point(hide.vertices, v), seam);
    const along = dot(d, neck);
    if (along > -0.3 || along < -1.3) continue;
    const radial = sub(d, neck.map((value) => value * along));
    const turn = ((hide.vertices[8 * v + 6] % 1) + 1) % 1;
    const height = dot(radial, under);
    if (turn > 0.41 && turn < 0.59) {
      band += 1; bandUp += height; bandAcross += dot(radial, side);
      if (height > 0.1) over += 1;
    } else {
      others += 1; othersUp += height;
    }
  }
  // (the neck rises straight to the head now, so the band's vertices stand the radius of the
  // neck off its axis, most of it along the throat)
  assert.ok(band > 200 && bandUp / band < -0.35 && Math.abs(bandAcross / band) < 0.05, `the band's ${band} vertices lie on average ${(bandUp / band).toFixed(3)} under the neck's axis and ${(bandAcross / band).toFixed(3)} across it`);
  assert.equal(over, 0, "and none of them over the neck's back");
  assert.ok(othersUp / others > bandUp / band + 0.3, `the scales around it lie higher (${(othersUp / others).toFixed(3)} against ${(bandUp / band).toFixed(3)})`);
  // the film opens on the head: the camera, track 1, stands three and a half units from the
  // middle of the head at the first tick, a little under the snout under the root's arch so the
  // jaw is seen to drop, and has closed to two and a half by tick 240, before it leaves for the
  // coil
  const middle = seam.map((value, axis) => value + ahead[axis] * 0.75);
  const camera = (tick) => {
    const value = engine.sampleTracks(tick).find((sample) => sample.id === 1).value;
    return [value.x, value.y, value.z];
  };
  const from = (tick) => Math.hypot(...sub(camera(tick), middle));
  assert.ok(from(0) > 3 && from(0) < 3.7, `the opening shot stands ${from(0).toFixed(3)} from the head`);
  assert.ok(from(240) > 2.2 && from(240) < 2.8, `and has closed to ${from(240).toFixed(3)}`);
});

test("the skinned bird follows its closed form: every piece within its bound at every tick sampled, the eyes and the rigid pieces exactly", () => {
  const { engine, skin, mesh } = pelican();
  const bind = pel_bird_debug(0);
  // the order the bird is written in, and the farthest a vertex of each piece may sit from the
  // closed form. What a bound holds back is a piece one rigid bone cannot follow: the scarf's
  // tip is two stations of a travelling wave, the tail is nine feathers on one bone, the pouch's
  // back does not swell when the jaw's bone stretches the bag about the beak's root, and the
  // neck's last two rings are under the skin of the head and turn less than the head does
  const names = ["torso", "neck", "head", "crest", "eye-r", "eye-l", "beak", "pouch", "scarf", "tail", "wing-r", "leg-r", "wing-l", "leg-l"];
  const bound = { torso: 0.001, neck: 0.08, head: 0.001, crest: 0.001, "eye-r": 0.001, "eye-l": 0.001, beak: 0.001, pouch: 0.05, scarf: 0.12, tail: 0.03, "wing-r": 0.007, "leg-r": 0.035, "wing-l": 0.007, "leg-l": 0.035 };
  const pieceOf = (v) => {
    let piece = 0;
    while (piece + 1 < names.length && bind.starts[piece + 1] <= v) piece += 1;
    return piece;
  };
  // every fifteenth tick of the loop, and every tick of the four blinks
  const ticks = new Set();
  for (let tick = 0; tick <= 720; tick += 15) ticks.add(tick);
  for (const centre of [95, 296, 314, 640]) {
    for (let tick = centre - 5; tick <= centre + 5; tick += 1) ticks.add(tick);
  }
  const worst = Object.fromEntries(names.map((name) => [name, [0, -1]]));
  let visibleNeck = 0;
  for (const tick of [...ticks].sort((a, b) => a - b)) {
    const positions = skin(tick);
    const reference = pel_bird_debug(tick);
    for (let v = 0; v < bind.vertices; v += 1) {
      const off = Math.hypot(positions[3 * v] - reference.data[v * 8], positions[3 * v + 1] - reference.data[v * 8 + 1], positions[3 * v + 2] - reference.data[v * 8 + 2]);
      const name = names[pieceOf(v)];
      if (off > worst[name][0]) worst[name] = [off, tick];
      if (name === "neck" && v < bind.starts[1] + 14 * 18) visibleNeck = Math.max(visibleNeck, off);
    }
  }
  for (const name of names) {
    assert.ok(worst[name][0] <= bound[name], `${name} sits ${worst[name][0].toFixed(4)} from the closed form at tick ${worst[name][1]} (bound ${bound[name]})`);
  }
  assert.ok(visibleNeck <= 0.015, `the neck's first fourteen rings ${visibleNeck.toFixed(4)} from the closed form`);
  // the rigid pieces are exact, to the fixed point the palettes cross the core in
  assert.ok(worst.torso[0] < 1e-4 && worst.head[0] < 1e-4 && worst["eye-r"][0] < 1e-4 && worst["eye-l"][0] < 1e-4,
    `torso ${worst.torso[0]}, head ${worst.head[0]}, eyes ${worst["eye-r"][0]} / ${worst["eye-l"][0]}`);
  // a seek is another tick: the palettes of a tick read the same whichever ticks came before
  const order = [180, 640, 180, 520, 60, 520];
  const seen = new Map();
  for (const tick of order) {
    const plan = engine.renderAt(tick);
    const base = plan.draws.find((x) => x.label === "pelican").boneBase;
    const palettes = Array.from(plan.bones.subarray(16 * base, 16 * (base + mesh.bones.length)));
    if (seen.has(tick)) assert.deepEqual(palettes, seen.get(tick), `the palettes of tick ${tick} depend on the ticks before it`);
    seen.set(tick, palettes);
  }
  assert.equal(seen.size, 4);
});

test("the pelican skin is one atlas per map: every albedo texel opaque, the ramp rows flat four-texel colours, the normal map a unit field", () => {
  const albedo = new Uint8Array(pel_skin_debug(0));
  const normal = new Uint8Array(pel_skin_debug(1));
  const roughness = new Uint8Array(pel_skin_debug(2));
  assert.equal(albedo.length, 1024 * 512 * 4);
  assert.equal(normal.length, 512 * 256 * 4);
  assert.equal(roughness.length, 512 * 256 * 4);
  // The emission map is black but for the mouth's glow patch, eleven texels by nine under the mouth's
  // ramp texel: deep red at the throat, lighter at the tip and over the tongue in the middle rows.
  const glow = new Uint8Array(pel_skin_debug(3));
  assert.equal(glow.length, 512 * 256 * 4);
  const light = (x, y) => {
    const at = (y * 512 + x) * 4;
    return glow[at] + glow[at + 1] + glow[at + 2];
  };
  let lit = 0;
  let leastGlowAlpha = 255;
  for (let texel = 0; texel < 512 * 256; texel += 1) {
    leastGlowAlpha = Math.min(leastGlowAlpha, glow[texel * 4 + 3]);
    const x = texel % 512;
    const y = Math.floor(texel / 512);
    const inside = x >= 481 && x <= 491 && y >= 84 && y <= 92;
    if (light(x, y) > 0) {
      assert.ok(inside, `a glowing texel outside the mouth's patch at ${x}, ${y}`);
      lit += 1;
    } else {
      assert.ok(!inside, `a dark texel inside the mouth's patch at ${x}, ${y}`);
    }
  }
  assert.equal(leastGlowAlpha, 255);
  assert.equal(lit, 11 * 9);
  assert.ok(light(481, 88) < light(491, 88), "the throat is deeper than the tip");
  assert.ok(light(491, 88) > light(491, 84), "the tongue is lighter than the lip");
  // the bird's opacity is 1, so a texel's alpha below 255 would be a hole in the bird
  let leastAlpha = 255;
  const colours = new Set();
  for (let at = 0; at < albedo.length; at += 4) {
    leastAlpha = Math.min(leastAlpha, albedo[at + 3]);
    colours.add((albedo[at] << 16) | (albedo[at + 1] << 8) | albedo[at + 2]);
  }
  assert.equal(leastAlpha, 255);
  assert.ok(colours.size > 2000, `${colours.size} colours`);
  // the ramp block is 112 x 72 texels at (912, 160), its rows run from three texels above its floor,
  // and the atlases are stored bottom row first
  const ramp = [
    [0xF4, 0xEB, 0xDD], [0x4A, 0x38, 0x30], [0xFD, 0xFB, 0xF6], [0x5E, 0x22, 0x22],
    [0x11, 0x0D, 0x0B], [0xC8, 0x35, 0x2E], [0xE8, 0x92, 0x2C], [0xF4, 0xCB, 0x6C],
    [0xE6, 0x81, 0x30], [0xF1, 0xB9, 0x64], [0xDD, 0xDF, 0xE2], [0xD4, 0x58, 0x2A],
    [0xFF, 0xFF, 0xFF], [0xC9, 0xD3, 0xD8], [0x6F, 0x8A, 0x96], [0x6F, 0x8A, 0x96],
  ];
  for (const [row, colour] of ramp.entries()) {
    for (const y of [163 + 4 * row, 166 + 4 * row]) {
      for (const x of [920, 972, 1018]) {
        const at = (y * 1024 + x) * 4;
        assert.deepEqual([...albedo.slice(at, at + 3)], colour, `ramp row ${row} at ${x}, ${y}`);
      }
    }
  }
  // the first texel above a row belongs to the next one: that is the eyelid's dark margin
  const at = (y) => (y * 1024 + 972) * 4;
  assert.deepEqual([...albedo.slice(at(167), at(167) + 3)], ramp[1], "the margin begins on the next texel");
  // the shader decodes a texel as 2 * texel - 1, so every normal comes back a unit vector
  let shortest = Infinity;
  let tilted = 0;
  for (let at = 0; at < normal.length; at += 4) {
    const nx = normal[at] / 127.5 - 1;
    const ny = normal[at + 1] / 127.5 - 1;
    const nz = normal[at + 2] / 127.5 - 1;
    const length = Math.hypot(nx, ny, nz);
    shortest = Math.min(shortest, length);
    assert.ok(normal[at + 2] >= 128 && Math.abs(length - 1) < 0.02, `normal ${[nx, ny, nz]} of length ${length}`);
    if (normal[at] !== 128 || normal[at + 1] !== 128) tilted += 1;
  }
  assert.ok(shortest > 0.98);
  assert.ok(tilted > normal.length / 8, `${tilted} tilted texels`);
  // feathers are matte and the beak is glossier than them
  let least = 255;
  let most = 0;
  for (let at = 0; at < roughness.length; at += 4) {
    least = Math.min(least, roughness[at]);
    most = Math.max(most, roughness[at]);
  }
  assert.ok(least >= 10 && most <= 250, `roughness ${least} .. ${most}`);
  // (sampled in the half-size maps: body (100, 200), beak (500, 200))
  const body = roughness[(100 * 512 + 50) * 4];
  const beak = roughness[(100 * 512 + 250) * 4];
  assert.ok(beak < body - 10, `beak ${beak} against body ${body}`);
});

test("a track may be the 128th and hold 1024 keys, and no further: one key a tick for seventeen seconds", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0] }).lastSpawned;
  // a key a tick, the dense limit: a straight run of one unit along z
  const keys = Array.from({ length: 1024 }, (_, k) => [k, 0, 0.5, k / 1023]);
  const dense = engine.track({ id: 128, target: orb, property: "position", kind: "keys", length: 1023, keys });
  assert.equal(dense.lastError, 0);
  assert.equal(engine.observe().trackCount, 1);
  const at = (tick) => engine.renderAt(tick).draws[0].position;
  for (const tick of [0, 1, 2, 511, 512, 513, 1021, 1022, 1023, 2000]) {
    const expected = Math.min(tick, 1023) / 1023;
    assert.ok(near(at(tick).z, expected, 0.0001), `tick ${tick}: ${at(tick).z} against ${expected}`);
  }
  assert.equal(engine.sampleTracks(500)[0].id, 128);
  // the same run in two tracks of half the length, the second relative to where the first ends
  const past = engine.track({ id: 129, target: orb, property: "position", kind: "keys", length: 60, keys: [[0, 0, 0, 0]] });
  assert.equal(past.lastError, -5);
  assert.match(past.diagnostics[0].message, /an integer from 1 to 128; got 129/);
  const crowded = engine.track({ id: 127, target: orb, property: "position", kind: "keys", length: 2000, keys: [...keys, [2000, 0, 0.5, 1]] });
  assert.equal(crowded.lastError, -5);
  assert.equal(engine.observe().trackCount, 1);
  assert.equal(engine.clearTrack(128).lastError, 0);
  assert.equal(engine.clearTrack(129).lastError, -4);
  assert.equal(engine.observe().trackCount, 0);
  assert.deepEqual([at(500).x, at(500).y, at(500).z], [0, 0.5, 0]);
});

test("the shared rig's two-link limb keeps each link its length, bends toward its pole and says when a target is out of reach", () => {
  const root = [0, 1, 0];
  const upper = 0.46, lower = 0.44;
  const length = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
  const limb = (target, pole) => {
    const { joint, reached } = rig_debug_two_bone(root, target, upper, lower, pole);
    assert.ok(joint.every(Number.isFinite), `the joint is finite: ${joint}`);
    assert.ok(Math.abs(length(root, joint) - upper) < 1e-5, `the upper link is ${length(root, joint)}`);
    if (reached) {
      assert.ok(Math.abs(length(joint, target) - lower) < 5e-4, `the lower link is ${length(joint, target)}`);
    }
    return { joint, reached };
  };
  // a foot 0.85 below the hip: the knee sits 0.148 from the line of the reach, on the pole's side
  const target = [0, 0.15, 0];
  const front = limb(target, [2, 1, 0]);
  assert.equal(front.reached, true);
  assert.ok(near(front.joint[0], 0.1479, 1e-3) && near(front.joint[1], 0.5644, 1e-3) && near(front.joint[2], 0, 1e-6), `the knee leans forward: ${front.joint}`);
  const back = limb(target, [-2, 1, 0]);
  assert.ok(near(back.joint[0], -0.1479, 1e-3) && near(back.joint[1], 0.5644, 1e-3), `the knee leans the other way: ${back.joint}`);
  const side = limb(target, [0, 1, 2]);
  assert.ok(near(side.joint[2], 0.1479, 1e-3) && near(side.joint[0], 0, 1e-6), `the knee leans sideways: ${side.joint}`);
  // a pole on the line of the reach names no side: the knee still goes somewhere across it
  const level = limb(target, [0, 2, 0]);
  assert.ok(near(Math.abs(level.joint[0]), 0.1479, 1e-3) && near(level.joint[2], 0, 1e-6), `across the reach: ${level.joint}`);
  // beyond reach the limb straightens toward the target, closer than its links can fold it folds as far as it can
  const far = limb([0, -0.5, 0], [2, 1, 0]);
  assert.equal(far.reached, false);
  assert.ok(Math.abs(far.joint[0]) < 0.01 && near(far.joint[1], 0.54, 1e-3), `straight: ${far.joint}`);
  // a foot 0.1 below the hip is still reached, the knee thrown out 0.44; at 0.005 the links cannot fold that far
  const tight = limb([0, 0.9, 0], [2, 1, 0]);
  assert.equal(tight.reached, true);
  assert.ok(near(tight.joint[0], 0.4382, 1e-3) && near(tight.joint[1], 0.86, 1e-3), `nearly folded: ${tight.joint}`);
  const folded = limb([0, 0.995, 0], [2, 1, 0]);
  assert.equal(folded.reached, false);
  assert.ok(near(folded.joint[0], 0.0448, 1e-3) && near(folded.joint[1], 0.5422, 1e-3), `folded as far as the links allow: ${folded.joint}`);
});

test("the shared rig's limb agrees with the planar law of cosines the pelican's legs were drawn with", () => {
  // `pel_leg_angles` as the chapter wrote it: the hip, the pedal round the crank and the two links
  const hip = [-0.14, 1.0, 0.11];
  for (let step = 0; step < 12; step += 1) {
    const phi = step * Math.PI / 6;
    const pedalX = 0.17 * Math.cos(phi);
    const pedalY = 0.30 + 0.17 * Math.sin(phi);
    const ankle = [pedalX - 0.03, pedalY + 0.045, 0.11];
    const towardX = pedalX - 0.03 + 0.14;
    const towardY = pedalY + 0.045 - 1.0;
    const distance = Math.hypot(towardX, towardY);
    const ux = towardX / distance, uy = towardY / distance;
    const along = (0.46 * 0.46 - 0.44 * 0.44 + distance * distance) / (2 * distance);
    const bend = Math.sqrt(0.46 * 0.46 - along * along);
    const expected = [-0.14 + along * ux - bend * uy, 1.0 + along * uy + bend * ux, 0.11];
    const { joint, reached } = rig_debug_two_bone(hip, ankle, 0.46, 0.44, [hip[0] + 1, hip[1] + 1, hip[2]]);
    assert.equal(reached, true, `step ${step}`);
    joint.forEach((value, k) => assert.ok(Math.abs(value - expected[k]) < 2e-6, `step ${step}, the knee's ${"xyz"[k]}: ${value} against ${expected[k]}`));
  }
});

test("the shared rig's rotations are orthonormal: a frame carries the world axes to the directions it was built from, and a turn keeps its axis", () => {
  // how the page applies a rotation: each row of the nine numbers times the vector
  const apply = (m, v) => [0, 1, 2].map((row) => m[3 * row] * v[0] + m[3 * row + 1] * v[1] + m[3 * row + 2] * v[2]);
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const turn = (axis, v, angle) => {
    const c = Math.cos(angle), s = Math.sin(angle), k = dot(axis, v), x = cross(axis, v);
    return v.map((_, i) => v[i] * c + x[i] * s + axis[i] * k * (1 - c));
  };
  const agrees = (actual, expected, what) => actual.forEach((value, k) => assert.ok(Math.abs(value - expected[k]) < 2e-6, `${what}: ${actual} against ${expected}`));
  const axis = [1, 2, 3].map((value) => value / Math.hypot(1, 2, 3));
  const turned = [turn(axis, [1, 0, 0], 0.7), turn(axis, [0, 1, 0], 0.7), turn(axis, [0, 0, 1], 0.7)];
  const frame = Array.from(rig_debug_frame(...turned));
  agrees(apply(frame, [1, 0, 0]), turned[0], "the frame carries the first axis to the first direction");
  agrees(apply(frame, [0, 1, 0]), turned[1], "the frame carries the second axis to the second direction");
  agrees(apply(frame, [0, 0, 1]), turned[2], "the frame carries the third axis to the third direction");
  const about = Array.from(rig_debug_unit(axis, 0.7));
  agrees(apply(about, axis), axis, "the axis of a turn stays where it is");
  // a unit vector across the axis: the part of x the axis does not own
  const flat = [1 - axis[0] * axis[0], -axis[0] * axis[1], -axis[0] * axis[2]];
  const across = flat.map((value) => value / Math.hypot(...flat));
  const carried = apply(about, across);
  assert.ok(near(Math.hypot(...carried), 1, 1e-6) && near(dot(carried, axis), 0, 1e-6), `a vector across the axis stays a unit vector across it: ${carried}`);
  agrees(carried, turn(axis, across, 0.7), "a turn carries a vector across the axis round by its angle");
});

test("the shared rig's carry turns one direction into another the shortest way, about their cross product, and a clean opposite by a half turn across itself", () => {
  const apply = (m, v) => [0, 1, 2].map((row) => m[3 * row] * v[0] + m[3 * row + 1] * v[1] + m[3 * row + 2] * v[2]);
  const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const unit = (v) => v.map((value) => value / Math.hypot(...v));
  const turn = (axis, v, angle) => {
    const c = Math.cos(angle), s = Math.sin(angle), k = dot(axis, v), x = cross(axis, v);
    return v.map((_, i) => v[i] * c + x[i] * s + axis[i] * k * (1 - c));
  };
  const agrees = (actual, expected, what) => actual.forEach((value, k) => assert.ok(Math.abs(value - expected[k]) < 2e-6, `${what}: ${actual.map((n) => n.toFixed(5))} against ${expected.map((n) => n.toFixed(5))}`));
  // a leg reaching for a foot ahead and out, an arm swung forward, two directions off the axes
  const cases = [
    [[0, -1, 0], [0.31, -0.88, 0.35]],
    [[0, -1, 0], [-0.2, -0.93, -0.3]],
    [[1, 0, 0], [0, 1, 0]],
    [[0.3, 0.5, -0.8], [-0.2, 0.9, 0.1]],
    [[0.26, -0.9, 0.35], [0.26, -0.9, 0.35]],
    // the clean opposite, along each world axis
    [[1, 0, 0], [-3, 0, 0]],
    [[0, -1, 0], [0, 1, 0]],
    [[0, 0, 1], [0, 0, -1]],
    [[-0.26, 0.9, -0.35], [0.26, -0.9, 0.35]],
  ];
  const probes = [[0.3, 0.4, 0.5], [1, 0, 0], [0, 1, 0], [0, 0, 1], [-0.5, 0.25, 0.83]];
  for (const [raw, aim] of cases) {
    // a rotation is linear: it carries the direction of `from`, so a vector along it comes back `to`'s length
    const from = unit(raw);
    const to = unit(aim);
    const m = Array.from(rig_debug_carry(raw, to));
    agrees(apply(m, from), to, `carrying ${from} to ${to}`);
    // a rotation, not a reflection: lengths and angles kept, the axes' handedness kept
    const axes = probes.slice(1, 4).map((v) => apply(m, v));
    for (let i = 0; i < 3; i += 1) {
      assert.ok(near(Math.hypot(...axes[i]), 1, 2e-6), `${axes[i]} is unit`);
      for (let j = 0; j < 3; j += 1) assert.ok(near(dot(axes[i], axes[j]), i === j ? 1 : 0, 2e-6), `the carried axes stay at right angles: ${dot(axes[i], axes[j])}`);
    }
    assert.ok(near(dot(cross(axes[0], axes[1]), axes[2]), 1, 2e-6), "the turn keeps its handedness");
    const across = cross(from, to);
    if (Math.hypot(...across) > 1e-4) {
      // the shortest turn: about the cross product, by the angle between them, and nothing more
      const axis = unit(across);
      const angle = Math.atan2(Math.hypot(...across), dot(from, to));
      for (const probe of probes) agrees(apply(m, probe), turn(axis, probe, angle), `carrying ${from} to ${to}, a probe ${probe}`);
    }
  }
  // the same way: nothing turns; the clean opposite of x is a half turn about z
  agrees(Array.from(rig_debug_carry([0.26, -0.9, 0.35], [0.52, -1.8, 0.7])), [1, 0, 0, 0, 1, 0, 0, 0, 1], "parallel directions");
  agrees(Array.from(rig_debug_carry([1, 0, 0], [-3, 0, 0])), Array.from(rig_debug_unit([0, 0, 1], Math.PI)), "a clean half turn");
  agrees(Array.from(rig_debug_carry([0, 0, 1], [0, 0, -1])), Array.from(rig_debug_unit([0, 1, 0], Math.PI)), "the clean opposite of z turns about y");
});

test("an oscillate track is a deterministic sine and repeats at the seam", () => {
  const setup = () => {
    const engine = create_agent_field(bytes);
    engine.reset(9);
    const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0] });
    assert.equal(engine.track({
      id: 1,
      target: orb.lastSpawned,
      property: "position",
      kind: "oscillate",
      mode: "loop",
      length: 60,
      base: [0, 0.5, 0],
      amplitude: [1, 0, 0],
      frequency: 1,
      phase: 0,
    }).lastError, 0);
    return engine;
  };
  const at = (engine, tick) => engine.renderAt(tick).draws[0].position;
  const engine = setup();
  near(at(engine, 0).x, 0);
  near(at(engine, 15).x, 1);
  near(at(engine, 45).x, -1);
  near(at(engine, 60).x, 0);
  near(at(engine, 75).x, 1);
  const twin = setup();
  assert.deepEqual(at(twin, 15), at(engine, 15));
  assert.equal(engine.track({
    id: 2,
    target: 1,
    property: "position",
    kind: "oscillate",
    length: 60,
    base: [0, 0, 0],
    amplitude: [-1, 0, 0],
    frequency: 1,
    phase: 0,
  }).lastError, -5);
  assert.equal(engine.track({
    id: 3,
    target: 1,
    property: "position",
    kind: "oscillate",
    length: 60,
    base: [0, 0, 0],
    amplitude: [1, 0, 0],
    frequency: 0,
    phase: 0,
  }).lastError, -5);

  // a loop holds a whole number of cycles: 100 ticks at 1 Hz hold one and two
  // thirds, so the value would jump at the seam, and the track is refused with
  // the pair named; 120 ticks at half a cycle a second pass, and a pingpong
  // track turns back instead of joining, so it takes the odd length
  const odd = engine.track({
    id: 4,
    target: 1,
    property: "position",
    kind: "oscillate",
    mode: "loop",
    length: 100,
    base: [0, 0, 0],
    amplitude: [1, 0, 0],
    frequency: 1,
    phase: 0,
  });
  assert.equal(odd.lastError, -5);
  assert.match(odd.diagnostics[0].message, /holds a whole number of cycles.*length 100 at frequency 1 Hz holds 1\.66 cycles/);
  assert.equal(odd.diagnostics[0].param, "frequency");
  assert.equal(engine.sampleTracks(0).some((sample) => sample.id === 4), false);
  const whole = engine.track({ id: 4, target: 1, property: "position", kind: "oscillate", mode: "loop", length: 120, base: [0, 0, 0], amplitude: [1, 0, 0], frequency: 0.5, phase: 0 });
  assert.equal(whole.lastError, 0);
  const pingpong = engine.track({ id: 5, target: 1, property: "position", kind: "oscillate", mode: "pingpong", length: 100, base: [0, 0, 0], amplitude: [1, 0, 0], frequency: 1, phase: 0 });
  assert.equal(pingpong.lastError, 0);
});

test("a rate track integrates per-second velocity and repeats at the loop seam", () => {
  const setup = (mode) => {
    const engine = create_agent_field(bytes);
    engine.reset(10);
    const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0] });
    assert.equal(engine.track({
      id: 1,
      target: orb.lastSpawned,
      property: "position",
      kind: "rate",
      mode,
      from: [0, 0.5, 0],
      length: mode === "loop" ? 60 : 120,
      keys: [[0, 1, 0, 0], [60, 2, 0, 0]],
    }).lastError, 0);
    return engine;
  };
  const at = (engine, tick) => engine.renderAt(tick).draws[0].position;
  const engine = setup("clamp");
  near(at(engine, 0).x, 0);
  near(at(engine, 30).x, 0.5);
  near(at(engine, 60).x, 1);
  near(at(engine, 90).x, 2);
  near(at(engine, 120).x, 3);
  const twin = setup("clamp");
  assert.deepEqual(at(twin, 90), at(engine, 90));
  const loop = setup("loop");
  near(at(loop, 60).x, 0, 1e-5);
  near(at(loop, 90).x, 0.5);
  assert.equal(engine.track({
    id: 2,
    target: 1,
    property: "position",
    kind: "rate",
    from: [0, 0, 0],
    length: 120,
    keys: [[0, 1, 0, 0], [60, 100, 0, 0]],
  }).lastError, -5);
  assert.equal(engine.track({
    id: 3,
    target: 1,
    property: "position",
    kind: "rate",
    from: [0, 0, 0],
    length: 120,
    keys: [[60, 1, 0, 0], [30, 1, 0, 0]],
  }).lastError, -5);
});

test("a pattern track joins its last key back to the first at the loop seam", () => {
  const setup = () => {
    const engine = create_agent_field(bytes);
    engine.reset(11);
    const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0] });
    assert.equal(engine.track({
      id: 1,
      target: orb.lastSpawned,
      property: "position",
      kind: "pattern",
      length: 60,
      keys: [[0, 0, 0.5, 0], [30, 1, 0.5, 0]],
    }).lastError, 0);
    return engine;
  };
  const at = (engine, tick) => engine.renderAt(tick).draws[0].position;
  const engine = setup();
  near(at(engine, 0).x, 0);
  near(at(engine, 15).x, 0.5);
  near(at(engine, 30).x, 1);
  near(at(engine, 45).x, 0.5);
  near(at(engine, 60).x, 0);
  const twin = setup();
  assert.deepEqual(at(twin, 45), at(engine, 45));
  assert.equal(engine.track({
    id: 2,
    target: 1,
    property: "position",
    kind: "pattern",
    mode: "clamp",
    length: 60,
    keys: [[0, 0, 0, 0], [30, 1, 0, 0]],
  }).lastError, -5);
  assert.equal(engine.track({
    id: 3,
    target: 1,
    property: "position",
    kind: "pattern",
    interp: "hold",
    length: 60,
    keys: [[0, 0, 0, 0], [30, 1, 0, 0]],
  }).lastError, -5);
  assert.equal(engine.track({
    id: 4,
    target: 1,
    property: "position",
    kind: "pattern",
    length: 60,
    keys: [[0, 0, 0, 0], [60, 1, 0, 0]],
  }).lastError, -5);
});

test("solveIK solves a chain without moving the world", () => {
  const setup = () => {
    const engine = create_agent_field(bytes);
    engine.reset(12);
    const bones = [[0, 0, 0], [1, 0, 0], [2, 0, 0]].map((position) => engine.spawn({ shape: "orb", position, scale: [0.1, 0.1, 0.1] }).lastSpawned);
    return { engine, bones };
  };
  const { engine, bones } = setup();
  const before = engine.observe().stateHashHex;
  const solved = engine.solveIK({ bones, target: [1, 1, 0] });
  assert.equal(solved.code, 0);
  assert.equal(solved.reachable, true);
  assert.ok(solved.residual < 1e-4, JSON.stringify(solved));
  near(solved.positions[2][0], 1);
  near(solved.positions[2][1], 1);
  for (let index = 1; index < solved.positions.length; index += 1) {
    const a = solved.positions[index - 1];
    const b = solved.positions[index];
    near(Math.hypot(b[0] - a[0], b[1] - a[1], b[2] - a[2]), 1);
  }
  const twin = setup();
  assert.deepEqual(twin.engine.solveIK({ bones: twin.bones, target: [1, 1, 0] }).positions, solved.positions);
  const out = engine.solveIK({ bones, target: [4, 0, 0] });
  assert.equal(out.reachable, false);
  near(out.residual, 2);
  assert.deepEqual(out.positions[2], [2, 0, 0]);
  assert.equal(engine.observe().stateHashHex, before);
  assert.equal(engine.solveIK({ bones: [bones[0]], target: [1, 0, 0] }).code, -5);
  assert.equal(engine.solveIK({ bones: [bones[0], 999], target: [1, 0, 0] }).code, -4);
  const same = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1] }).lastSpawned;
  assert.equal(engine.solveIK({ bones: [bones[0], same], target: [1, 0, 0] }).code, -5);
  const bent = [[0, 0, 0], [0, 1, 0], [1, 1, 0]].map((position) => engine.spawn({ shape: "orb", position, scale: [0.1, 0.1, 0.1] }).lastSpawned);
  assert.ok(near(engine.solveIK({ bones: bent, target: [1, 0, 0] }).positions[1][2], 0));
  const poled = engine.solveIK({ bones: bent, target: [1, 0, 0], pole: [0, 0, 1] });
  assert.ok(poled.positions[1][2] > 0.5);
  assert.ok(near(poled.positions[2][0], 1, 1e-3));
  assert.ok(near(poled.positions[2][1], 0, 1e-3));
  assert.ok(near(engine.solveIK({ bones: bent, target: [1, 0, 0], pole: [2, 0, 0] }).positions[1][2], 0));
  assert.equal(engine.solveIK({ bones: bent, target: [1, 0, 0], pole: [0, 0, NaN] }).code, -5);
});

test("bakeIK holds a contact window and returns tracks without moving the world", () => {
  const engine = create_agent_field(bytes);
  engine.reset(13);
  const bones = [[0, 0, 0], [1, 0, 0], [2, 0, 0]].map((position) => engine.spawn({ shape: "orb", position, scale: [0.1, 0.1, 0.1] }).lastSpawned);
  const before = engine.observe().stateHashHex;
  const baked = engine.bakeIK({ bones, windows: [{ start: 0, length: 60, target: [1, 1, 0] }], step: 30 });
  assert.equal(baked.code, 0);
  assert.equal(baked.samples.length, 3);
  assert.ok(baked.samples.every((sample) => sample.reachable && sample.residual < 1e-4));
  near(baked.samples[0].positions[2][1], 1);
  near(baked.samples[2].positions[2][1], 1);
  assert.equal(baked.tracks.length, 3);
  assert.equal(baked.tracks[2].target, bones[2]);
  assert.equal(baked.tracks[2].keys.length, 3);
  near(baked.tracks[2].keys[2][1], 1);
  near(baked.tracks[2].keys[2][2], 1);
  assert.ok(baked.residualMax < 1e-4);
  const out = engine.bakeIK({ bones, windows: [{ start: 0, length: 10, target: [4, 0, 0] }], step: 5 });
  assert.equal(out.code, 0);
  assert.ok(out.samples.every((sample) => !sample.reachable));
  near(out.residualMax, 2);
  assert.equal(engine.observe().stateHashHex, before);
  assert.equal(engine.bakeIK({ bones, windows: [
    { start: 0, length: 10, target: [1, 0, 0] },
    { start: 5, length: 10, target: [1, 0, 0] },
  ] }).code, -5);
  assert.equal(engine.bakeIK({ bones, windows: [{ start: 0, length: 10, target: [1, 0, 0] }], step: 0 }).code, -5);
  const bent = [[0, 0, 0], [0, 1, 0], [1, 1, 0]].map((position) => engine.spawn({ shape: "orb", position, scale: [0.1, 0.1, 0.1] }).lastSpawned);
  const poledBake = engine.bakeIK({ bones: bent, windows: [{ start: 0, length: 10, target: [1, 0, 0] }], step: 5, pole: [0, 0, 1] });
  assert.ok(poledBake.samples.every((sample) => sample.positions[1][2] > 0.5));
  assert.ok(poledBake.samples.every((sample) => Math.abs(sample.positions[2][0] - 1) < 1e-3 && Math.abs(sample.positions[2][1]) < 1e-3));
  assert.equal(engine.bakeIK({ bones: bent, windows: [{ start: 0, length: 10, target: [1, 0, 0] }], step: 5, pole: [0, 0, NaN] }).code, -5);
});

test("the flange chapter is an industrial weld-neck ring: twelve through holes, raised face, forged hub, gasket, tray hardware and a camera that closes its loop", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "flange"));
  const observation = engine.observe();
  const labels = observation.entities.map((entity) => entity.label);
  for (const label of ["flange-body", "flange-hub", "flange-pedestal", "flange-gasket-centering-ring", "flange-gasket-sealing-element", "flange-parts-tray", "flange-stud-1", "flange-stud-2", "flange-surface-plate", "flange-backdrop", "flange-floor"]) {
    assert.ok(labels.includes(label), label);
  }
  assert.equal(observation.lampCount, 2);
  assert.equal(observation.scatterCount, 0);
  assert.ok(observation.entityCount >= 20 && observation.entityCount <= 48, `the entity count: ${observation.entityCount}`);
  const samples = engine.sampleTracks(240);
  const ids = samples.map((sample) => sample.id);
  assert.equal(new Set(ids).size, ids.length, "track ids are distinct");
  assert.equal(ids.length, observation.trackCount, "every track reports a sample");
  assert.deepEqual(samples.map((sample) => sample.property).sort(), ["cameraPosition", "cameraTarget"]);
  const manifest = engine.installManifest();
  const meshOf = (label) => {
    const entity = observation.entities.find((item) => item.label === label);
    return manifest.meshes.find((mesh) => mesh.id === entity.meshId);
  };
  const positions = (mesh) => {
    const list = [];
    for (let index = 0; index < mesh.vertices.length; index += 8) {
      list.push([mesh.vertices[index], mesh.vertices[index + 1], mesh.vertices[index + 2]]);
    }
    return list;
  };
  const radius = (point) => Math.hypot(point[0], point[2]);
  // the hero flange: outer diameter, raised face, bore and the twelve real through holes
  const body = meshOf("flange-body");
  const bodyVertices = positions(body);
  assert.ok(body.vertexCount > 9000 && body.vertexCount < 60000, `the body's vertices: ${body.vertexCount}`);
  assert.ok(Math.abs(Math.max(...bodyVertices.map((point) => radius(point))) - 1.62) < 0.003, "outer diameter");
  assert.ok(Math.abs(Math.max(...bodyVertices.map((point) => point[1])) - 1.205) < 0.002, "raised face stands at 1.205");
  assert.ok(Math.abs(Math.min(...bodyVertices.map((point) => point[1])) - 0.16) < 0.002, "the bore runs down to the pedestal");
  let raised = 0;
  let rim = 0;
  let bore = 0;
  let topFace = 0;
  for (let index = 0; index < body.vertices.length; index += 8) {
    const x = body.vertices[index];
    const y = body.vertices[index + 1];
    const z = body.vertices[index + 2];
    const ny = body.vertices[index + 4];
    const r = Math.hypot(x, z);
    if (Math.abs(y - 1.205) < 0.001 && ny > 0.99 && r > 0.81 && r < 1.05) raised += 1;
    if (Math.abs(r - 1.62) < 0.001 && y > 0.93 && y < 1.13) rim += 1;
    if (Math.abs(r - 0.80) < 0.001 && y > 0.15 && y < 1.20 && ny < 0.2 && ny > -0.2) bore += 1;
    if (Math.abs(y - 1.16) < 0.0005 && ny > 0.99) topFace += 1;
  }
  assert.ok(raised > 200, `raised face annulus: ${raised}`);
  assert.ok(rim > 200, `turned outer rim: ${rim}`);
  assert.ok(bore > 200, `machined bore: ${bore}`);
  assert.ok(topFace > 3000, `top face grid: ${topFace}`);
  for (let hole = 0; hole < 12; hole += 1) {
    const angle = hole * Math.PI * 2 / 12;
    const cx = 1.36 * Math.cos(angle);
    const cz = 1.36 * Math.sin(angle);
    let wall = 0;
    let inside = 0;
    for (let index = 0; index < body.vertices.length; index += 8) {
      const x = body.vertices[index];
      const y = body.vertices[index + 1];
      const z = body.vertices[index + 2];
      const ny = body.vertices[index + 4];
      const d = Math.hypot(x - cx, z - cz);
      if (Math.abs(d - 0.092) < 0.002 && y > 0.89 && y < 1.15 && Math.abs(ny) < 0.2) wall += 1;
      if (Math.abs(y - 1.16) < 0.0005 && ny > 0.99 && d < 0.092) inside += 1;
    }
    assert.ok(wall >= 30, `bolt hole ${hole} wall: ${wall}`);
    assert.equal(inside, 0, `bolt hole ${hole} is open through the top face`);
  }
  // the forged hub: turned neck, cone and fillet reaching the plate underside at radius 1.16
  const hub = meshOf("flange-hub");
  const hubVertices = positions(hub);
  assert.ok(Math.abs(Math.max(...hubVertices.map((point) => point[1])) - 0.88) < 0.003, "hub meets the plate underside");
  assert.ok(Math.abs(Math.min(...hubVertices.map((point) => point[1])) - 0.16) < 0.002, "neck reaches the pedestal");
  let neck = 0;
  let fillet = 0;
  for (const point of hubVertices) {
    if (point[1] > 0.15 && point[1] < 0.53 && Math.abs(radius(point) - 0.90) < 0.001) neck += 1;
    if (point[1] > 0.85 && point[1] < 0.885 && radius(point) > 1.04 && radius(point) < 1.17) fillet += 1;
  }
  assert.ok(neck > 200, `turned neck: ${neck}`);
  assert.ok(fillet > 100, `plate fillet: ${fillet}`);
  const pedestal = positions(meshOf("flange-pedestal"));
  assert.ok(Math.abs(Math.max(...pedestal.map((point) => radius(point))) - 1.32) < 0.003);
  assert.ok(Math.abs(Math.max(...pedestal.map((point) => point[1])) - 0.16) < 0.002);
  // the smaller companion gasket: centring ring with eight holes, and the sealing ring inside it
  const gasket = positions(meshOf("flange-gasket-centering-ring"));
  assert.ok(Math.abs(Math.max(...gasket.map((point) => radius(point))) - 1.0) < 0.003);
  assert.ok(Math.abs(Math.max(...gasket.map((point) => point[1])) - 0.045) < 0.001);
  for (let hole = 0; hole < 8; hole += 1) {
    const angle = hole * Math.PI * 2 / 8;
    const cx = 0.86 * Math.cos(angle);
    const cz = 0.86 * Math.sin(angle);
    let wall = 0;
    for (const point of gasket) {
      const d = Math.hypot(point[0] - cx, point[2] - cz);
      if (Math.abs(d - 0.062) < 0.0015 && point[1] > 0.007 && point[1] < 0.038) wall += 1;
    }
    assert.ok(wall >= 20, `gasket hole ${hole} wall: ${wall}`);
  }
  const seal = positions(meshOf("flange-gasket-sealing-element"));
  assert.ok(Math.abs(Math.max(...seal.map((point) => point[1])) - 0.065) < 0.001);
  assert.ok(Math.abs(Math.min(...seal.map((point) => radius(point))) - 0.50) < 0.002);
  assert.ok(Math.abs(Math.max(...seal.map((point) => radius(point))) - 0.64) < 0.002);
  // a heavy hex nut: across flats 0.32, six flat sides, chamfered, a threaded bore of 0.105
  const nut = positions(meshOf("flange-nut-0"));
  assert.ok(Math.abs(Math.max(...nut.map((point) => point[1])) - 0.085) < 0.001);
  assert.ok(Math.abs(Math.min(...nut.map((point) => point[1])) + 0.085) < 0.001);
  let corner = 0;
  let nutHole = 0;
  for (const point of nut) {
    const r = radius(point);
    if (Math.abs(point[1]) > 0.06 && Math.abs(point[1]) < 0.065) corner = Math.max(corner, r);
    if (Math.abs(r - 0.105) < 0.001) nutHole += 1;
  }
  assert.ok(Math.abs(corner - 0.32 / Math.sqrt(3)) < 0.003, `the hex nut's corners: ${corner}`);
  assert.ok(nutHole >= 40, `the hex nut's bore: ${nutHole}`);
  // a threaded stud: a rod with crests and roots, chamfered at both ends
  const stud = positions(meshOf("flange-stud-1"));
  assert.ok(Math.abs(Math.max(...stud.map((point) => point[1])) - 0.41) < 0.002);
  assert.ok(Math.abs(Math.min(...stud.map((point) => point[1])) + 0.41) < 0.002);
  const radii = new Set(stud.filter((point) => point[1] > -0.3 && point[1] < 0.3).map((point) => radius(point).toFixed(3)));
  assert.ok(radii.has("0.052") && radii.has("0.044"), `threaded stud radii: ${[...radii].slice(0, 8)}`);
  // the camera sweeps round and closes on itself a loop later, and nothing is linted as an error
  const camAt = (tick, property) => engine.sampleTracks(tick).find((sample) => sample.property === property).value;
  const start = camAt(0, "cameraPosition");
  const high = camAt(240, "cameraPosition");
  const low = camAt(480, "cameraPosition");
  assert.ok(high.y > low.y + 1.0, "the sweep lifts over the raised face and drops to a low rim shot");
  assert.ok(Math.hypot(high.x - start.x, high.z - start.z) > 2.0, "the camera sweeps round the flange");
  const end = camAt(720, "cameraPosition");
  assert.ok(Math.hypot(end.x - start.x, end.y - start.y, end.z - start.z) < 0.001, `the camera returns: ${JSON.stringify(end)} against ${JSON.stringify(start)}`);
  for (const tick of [0, 120, 240, 360, 480, 600, 719]) {
    const point = camAt(tick, "cameraPosition");
    assert.ok(Math.max(Math.abs(point.x), Math.abs(point.y), Math.abs(point.z)) < 15, `the camera stays inside the box at ${tick}`);
  }
  const first = engine.renderAt(0);
  const again = engine.renderAt(720);
  assert.equal(again.snapshotHashHex, first.snapshotHashHex, "the chapter closes its loop");
  assert.equal(again.draws.length, first.draws.length);
  assert.ok(first.triangles > 12000, `the frame's triangles: ${first.triangles}`);
  assert.deepEqual(engine.lint().findings.filter((finding) => finding.severity === "error"), []);
});
