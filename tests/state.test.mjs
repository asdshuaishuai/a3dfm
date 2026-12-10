import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field, orb_mesh } from "../_build/js/release/build/packages/runtime/runtime.js";
import { quality_tier_config, simulate_quality_auto, simulate_quality_model } from "../_build/js/release/build/demo/src/src.js";
import { ABI, bytes, near, scene } from "./helpers.mjs";

test("Wasm exports memory and a versioned scalar ABI", () => {
  const engine = create_agent_field(bytes);
  assert.equal(engine.exports.protocol_version(), 62);
  assert.equal(engine.exports.plan_version(), 66);
  assert.equal(ABI.protocolVersion, engine.exports.protocol_version());
  assert.equal(ABI.planVersion, engine.exports.plan_version());
  assert.equal(engine.exports.frame_width(), 768);
  assert.equal(engine.exports.frame_height(), 480);
  assert.ok(engine.exports.memory instanceof WebAssembly.Memory);
  assert.equal(engine.ping().lastError, 0);
});

test("camera focal reaches the frame plan and keeps the world state hash", () => {
  const engine = create_agent_field(bytes);
  const wide = engine.observe();
  assert.ok(near(wide.camera.focal, 1.35, 0.0001));
  const tuned = engine.cameraFocal([0, 2.4, 7], [0, 0.4, 0], 3.2);
  assert.equal(tuned.lastError, 0);
  assert.ok(near(engine.observe().camera.focal, 3.2, 0.0001));
  const plan = engine.renderPlan();
  assert.ok(near(plan.camera.focal, 3.2, 0.0001));
  // The focal is part of the frame plan but not of the world state.
  const other = create_agent_field(bytes);
  other.cameraFocal([0, 2.4, 7], [0, 0.4, 0], 4.0);
  assert.notEqual(other.renderPlan().hashHex, plan.hashHex);
  assert.equal(other.observe().stateHash, engine.observe().stateHash);
  engine.camera([1, 2.4, 7], [0, 0.4, 0]);
  assert.ok(near(engine.observe().camera.focal, 3.2, 0.0001));
  assert.equal(engine.cameraFocal([1, 2.4, 7], [0, 0.4, 0], 0.1).lastError, -5);
  assert.equal(engine.cameraFocal([1, 2.4, 7], [0, 0.4, 0], 40).lastError, -5);
  assert.ok(near(engine.observe().camera.focal, 3.2, 0.0001));
  engine.reset(1);
  assert.ok(near(engine.observe().camera.focal, 1.35, 0.0001));
});

test("entity rotations stay rigid for combined angles", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const spawned = engine.spawn({ shape: "cube", rotation: [0.3, 0.5, 0.2] });
  const model = engine.installManifest().entities.find((entity) => entity.id === spawned.lastSpawned).model;
  const columns = [0, 1, 2].map((column) => model.slice(column * 4, column * 4 + 3));
  const dot = (a, b) => a.reduce((sum, value, axis) => sum + value * b[axis], 0);
  for (const column of columns) assert.ok(Math.abs(Math.hypot(...column) - 1) < 0.00001);
  assert.ok(Math.abs(dot(columns[0], columns[1])) < 0.00001);
  assert.ok(Math.abs(dot(columns[0], columns[2])) < 0.00001);
  assert.ok(Math.abs(dot(columns[1], columns[2])) < 0.00001);
  const [a, b, c] = columns;
  const determinant = a[0] * (b[1] * c[2] - b[2] * c[1]) - b[0] * (a[1] * c[2] - a[2] * c[1]) + c[0] * (a[1] * b[2] - a[2] * b[1]);
  assert.ok(Math.abs(determinant - 1) < 0.00001);
});

test("hierarchy transforms carry evaluated affine matrices through plans", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const parent = engine.spawn({ shape: "cube", position: [1, 0, 0], scale: [2, 1, 1] });
  const child = engine.spawn({ shape: "cube", position: [1, 0, 0], rotation: [0, 0, Math.PI / 2] });
  assert.equal(engine.parent(child.lastSpawned, parent.lastSpawned).lastError, 0);
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.equal(state.entities[1].parentId, parent.lastSpawned);
  assert.equal(manifest.entities[1].parentId, parent.lastSpawned);
  assert.equal(plan.draws[1].parentId, parent.lastSpawned);
  assert.equal(plan.draws[1].model.length, 16);
  assert.equal(plan.draws[1].normalMatrix.length, 9);
  assert.ok(Math.abs(plan.draws[1].model[12] - 3) < 0.0001);
  assert.ok(Math.abs(plan.draws[1].model[13]) < 0.0001);
  const beforeParentMove = plan.hash;
  engine.move(parent.lastSpawned, [2, 0, 0]);
  assert.notEqual(engine.renderPlan().hash, beforeParentMove);
  const movedInstallHash = engine.installManifest().hash;
  engine.beginRevision();
  engine.parent(child.lastSpawned, 0);
  assert.equal(engine.observeActive().entities[1].parentId, 0);
  engine.rollbackRevision();
  assert.equal(engine.observe().entities[1].parentId, parent.lastSpawned);
  assert.equal(engine.installManifest().hash, movedInstallHash);
  assert.equal(engine.parent(parent.lastSpawned, child.lastSpawned).lastError, -5);
  assert.equal(engine.delete(parent.lastSpawned).lastError, -7);
  engine.parent(child.lastSpawned, 0);
  assert.equal(engine.delete(parent.lastSpawned).lastError, 0);
});

test("static spatial commands update observable state", () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  const state = engine.observe();
  assert.equal(state.entityCount, 16);
  assert.equal(state.lastError, 0);
  assert.equal(state.resolution[0], 768);
  assert.equal(state.entities.length, 16);
  assert.equal(typeof state.stateHash, "bigint");
  assert.equal(state.stateHashHex.length, 16);
  assert.equal(engine.step, undefined);
  assert.equal(engine.velocity, undefined);
});

test("linear frame plans are deterministic across replay", () => {
  const first = create_agent_field(bytes);
  const second = create_agent_field(bytes);
  scene(first);
  scene(second);
  assert.equal(first.observe().stateHash, second.observe().stateHash);
  const firstPlan = first.renderPlan();
  const secondPlan = second.renderPlan();
  assert.deepEqual(firstPlan, secondPlan);
  assert.equal(firstPlan.draws.length, 16);
  assert.equal(firstPlan.triangles, 12 * 3 + 1280 * 13);
  assert.equal(first.observe().planLength, (ABI.requestHeaderWords + 16 * ABI.planRecordWords) * 4);
  assert.equal(firstPlan.hashHex.length, 16);
});

test("built-in orb mesh is a level-3 icosphere with unit-radius vertices and axis poles", () => {
  const mesh = orb_mesh();
  assert.equal(mesh.vertices.length, 642 * 6);
  assert.equal(mesh.indices.length, 1280 * 3);
  const reach = [0, 0, 0];
  for (let i = 0; i < 642; i += 1) {
    const x = mesh.vertices[i * 6];
    const y = mesh.vertices[i * 6 + 1];
    const z = mesh.vertices[i * 6 + 2];
    assert.ok(near(Math.hypot(x, y, z), 1, 1e-5));
    reach[0] = Math.max(reach[0], Math.abs(x));
    reach[1] = Math.max(reach[1], Math.abs(y));
    reach[2] = Math.max(reach[2], Math.abs(z));
  }
  for (const axis of reach) assert.ok(near(axis, 1, 1e-5));
});

test("install manifest and frame request have separate identities", () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  const manifest = engine.installManifest();
  const request = engine.renderPlan();
  assert.equal(manifest.version, 1);
  assert.equal(manifest.entityCount, 16);
  assert.equal(manifest.revision, request.revision);
  assert.equal(manifest.hash, request.installHash);
  assert.equal(manifest.hashHex, request.installHashHex);
  assert.equal(request.installation.revision, manifest.revision);
  assert.notEqual(manifest.hash, request.hash);
});

test("structured ray query complements pixel output", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const spawned = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1] });
  assert.equal(spawned.lastSpawned, 1);
  assert.equal(engine.query(384, 240).id, 1);
  const empty = create_agent_field(bytes);
  empty.reset(1);
  assert.equal(empty.query(0, 0).id, 0);
});

test("staged revisions isolate preview from published state", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [1, 1, 1] });
  const published = engine.observe();
  assert.equal(engine.beginRevision(), 0);
  engine.spawn({ shape: "orb", position: [2, 0, 0], scale: [1, 1, 1] });
  const active = engine.observeActive();
  assert.equal(active.staged, true);
  assert.equal(active.entityCount, 2);
  assert.equal(engine.observe().entityCount, 1);
  const preview = engine.renderPlan();
  assert.equal(preview.staged, true);
  assert.equal(preview.draws.length, 2);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.observe().stateHash, published.stateHash);
  assert.equal(engine.observeActive().staged, false);
});

test("committed revisions publish atomically", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe();
  const { state } = engine.transact(() => {
    engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1], rotation: [0, 0.4, 0] });
  });
  assert.equal(state.entityCount, 1);
  assert.notEqual(state.stateHash, before.stateHash);
  const plan = engine.renderPlan();
  assert.equal(plan.staged, false);
  assert.ok(Math.abs(plan.draws[0].rotation.y - 0.4) < 0.0001);
});

test("spawn returns candidate identity inside a revision", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  engine.beginRevision();
  const first = engine.spawn({ shape: "cube" });
  const second = engine.spawn({ shape: "orb" });
  assert.equal(first.lastSpawned, 1);
  assert.equal(second.lastSpawned, 2);
  assert.equal(first.staged, true);
  engine.rollbackRevision();
  assert.equal(engine.observe().entityCount, 0);
});

test("selection identity participates in the render plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1] });
  const before = engine.renderPlan();
  assert.equal(before.selectedId, 0);
  assert.equal(engine.query(384, 240).id, 1);
  const after = engine.renderPlan();
  assert.equal(after.selectedId, 1);
  assert.notEqual(after.hash, before.hash);
});

test("failed staged commands can be rolled back", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe();
  engine.beginRevision();
  engine.move(99, [0, 0, 0]);
  assert.equal(engine.lastCode, -4);
  assert.equal(engine.observeActive().stateHash, before.stateHash);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, before.stateHash);
});

test("a failed command anywhere inside a transaction aborts the whole transaction", () => {
  const engine = create_agent_field(bytes);
  engine.reset(7);
  engine.spawn({ shape: "cube" });
  const before = engine.observe().stateHashHex;
  assert.throws(() => {
    engine.transact(() => {
      engine.spawn({ shape: "orb" });
      engine.move(99, [1, 2, 3]);
      engine.spawn({ shape: "orb" });
    });
  }, /command failed inside the transaction/);
  assert.equal(engine.observe().stateHashHex, before);
  assert.equal(engine.observe().entityCount, 1);
  engine.transact(() => { engine.spawn({ shape: "orb" }); });
  assert.equal(engine.observe().entityCount, 2);
});

test("the install manifest follows a reset even when the command count repeats", () => {
  const engine = create_agent_field(bytes);
  const build = (color) => {
    engine.reset(1);
    engine.spawn({ shape: "cube", position: [0, 0, 0], color });
    engine.move(1, [1, 0, 0]);
    return engine.observe().sequence;
  };
  const first = build(0xff0000);
  const firstHash = engine.installManifest().hashHex;
  const firstPlan = engine.renderPlan().hashHex;
  for (let frame = 0; frame < 5; frame += 1) assert.equal(engine.renderPlan().hashHex, firstPlan);
  assert.equal(build(0x00ff00), first);
  assert.notEqual(engine.installManifest().hashHex, firstHash);
  assert.doesNotThrow(() => engine.renderPlan());
  assert.notEqual(engine.renderPlan().hashHex, firstPlan);
  const mesh = engine.buildMesh({ kind: "box" });
  engine.spawnMesh({ meshId: mesh.id });
  assert.equal(engine.installManifest().meshes[0].id, mesh.id);
  assert.doesNotThrow(() => engine.renderPlan());
});

test("MoonBit bridge accepts object vectors and rolls back thrown transactions", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const spawned = engine.spawn({ shape: "cube", position: { x: 0, y: 0, z: 0 } });
  engine.move(spawned.lastSpawned, { x: 1, y: 2, z: 3 });
  engine.scale(spawned.lastSpawned, { x: 2, y: 2, z: 2 });
  engine.rotate(spawned.lastSpawned, { x: 0.1, y: 0.2, z: 0.3 });
  engine.camera({ x: 8, y: 6, z: 10 }, { x: 1, y: 2, z: 3 });
  engine.light({ x: -4, y: 8, z: 5 }, 0xfff1d6);
  const state = engine.observe();
  assert.equal(state.entities[0].position.x, 1);
  assert.equal(state.entities[0].position.y, 2);
  assert.equal(state.entities[0].position.z, 3);
  assert.equal(state.entities[0].scale.x, 2);
  assert.ok(Math.abs(state.entities[0].rotation.y - 0.2) < 0.0001);
  assert.throws(() => engine.transact(() => {
    engine.move(spawned.lastSpawned, { x: 9, y: 9, z: 9 });
    throw new Error("abort candidate");
  }), /abort candidate/);
  assert.equal(engine.observeActive().staged, false);
  assert.equal(engine.observe().entities[0].position.x, 1);
});

test("the frame size is runtime state that plans are laid out for", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  engine.spawn({ shape: "cube" });
  let plan = engine.renderPlan();
  assert.deepEqual([plan.width, plan.height], [768, 480]);
  assert.deepEqual([engine.observe().frameWidth, engine.observe().frameHeight], [768, 480]);
  // only whole multiples of four no larger than the full frame: a smaller frame is a lower internal resolution
  for (const [width, height] of [[60, 480], [1924, 1080], [768, 40], [382, 240], [1920, 1084], [1922, 1080], [0, 0]]) {
    assert.equal(engine.frameSize(width, height).lastError, -5, `${width}x${height}`);
  }
  assert.deepEqual([engine.observe().frameWidth, engine.observe().frameHeight], [768, 480]);
  assert.equal(engine.frameSize(384, 240).lastError, 0);
  plan = engine.renderPlan();
  assert.deepEqual([plan.width, plan.height], [384, 240]);
  assert.deepEqual([engine.observe().frameWidth, engine.observe().frameHeight], [384, 240]);
  // the same commands in the same order give the same plan on another engine
  const twin = create_agent_field(bytes);
  twin.reset(1);
  twin.spawn({ shape: "cube" });
  twin.frameSize(384, 240);
  assert.equal(twin.renderPlan().hashHex, plan.hashHex);
  // runtime state, not scene state: a reset keeps the frame and does not disturb the state hash
  const before = engine.observe().stateHashHex;
  engine.reset(1);
  engine.spawn({ shape: "cube" });
  const fresh = create_agent_field(bytes);
  fresh.reset(1);
  fresh.spawn({ shape: "cube" });
  assert.equal(engine.observe().stateHashHex, fresh.observe().stateHashHex);
  assert.notEqual(before, undefined);
  assert.deepEqual([engine.observe().frameWidth, engine.observe().frameHeight], [384, 240]);
  assert.deepEqual([engine.renderPlan().width, engine.renderPlan().height], [384, 240]);
  assert.equal(engine.frameSize(768, 480).lastError, 0);
  assert.deepEqual([engine.renderPlan().width, engine.renderPlan().height], [768, 480]);
  // the cap is 1920 by 1080
  assert.equal(engine.frameSize(1920, 1080).lastError, 0);
  assert.deepEqual([engine.renderPlan().width, engine.renderPlan().height], [1920, 1080]);
  assert.equal(engine.frameSize(3840, 2160).lastError, -5);
  assert.equal(engine.frameSize(768, 480).lastError, 0);
});

test("still renders a tick on the bound renderer and validates like a command", () => {
  const engine = create_agent_field(bytes);
  engine.reset(3);
  engine.spawn({ shape: "cube" });
  // without a renderer it is a setup error, not a scene error
  assert.throws(() => engine.still({}), /setRenderer/);
  const calls = [];
  engine.setRenderer({
    ensureInstallation: (manifest) => ({ id: `test-${manifest.revision}`, revision: manifest.revision, hash: manifest.hashHex, capacity: 0 }),
    renderStill: (plan, graph, samples, aperture, focus) => calls.push({ hash: plan.hashHex, graph, samples, aperture, focus }),
  });
  const before = engine.observe().stateHashHex;
  // defaults: the current tick, 16 samples, no depth of field
  const observation = engine.still();
  assert.equal(observation.lastError, 0);
  assert.deepEqual(calls, [{ hash: engine.renderPlan().hashHex, graph: undefined, samples: 16, aperture: 0, focus: 1 }]);
  assert.equal(engine.observe().stateHashHex, before);
  // an explicit tick is rendered like renderAt would
  engine.still({ tick: 7, samples: 4, aperture: 0.02, focus: 3 });
  assert.deepEqual(calls[1], { hash: engine.renderAt(7).hashHex, graph: undefined, samples: 4, aperture: 0.02, focus: 3 });
  // the schema's ranges, each failure naming its key
  for (const config of [{ tick: -1 }, { tick: 5_184_001 }, { samples: 0 }, { samples: 65 }, { aperture: 2 }, { focus: 0.1 }]) {
    const failed = engine.still(config);
    assert.equal(failed.lastError, -5, JSON.stringify(config));
    assert.ok(failed.diagnostics.some((entry) => entry.code === "AF202" && entry.command === "still"), JSON.stringify(config));
  }
  assert.equal(calls.length, 2);
  // an unknown key is a warning with a suggestion, and the still still renders
  const warned = engine.still({ sample: 4 });
  assert.equal(warned.lastError, 0);
  assert.ok(warned.diagnostics.some((entry) => entry.code === "AF201" && /did you mean samples\?/.test(entry.message)));
  assert.equal(calls.length, 3);
});

test("a plan is evaluated once per tick and revision", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  const orb = engine.spawn({ shape: "orb" }).lastSpawned;
  engine.emitter({ target: orb, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 });
  engine.scatter({ target: orb, resolution: 8, iterations: 4, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [1, 1, 1] });
  // the field's cells are a view on wasm memory: the same view means nothing was evaluated again
  const first = engine.renderPlan();
  assert.ok(engine.renderPlan().scatters[0].data === first.scatters[0].data);
  assert.ok(engine.renderAt(0).scatters[0].data === first.scatters[0].data);
  // another tick evaluates again, and so does the same tick after anything that can change the plan
  const fifth = engine.renderAt(5);
  assert.ok(fifth.scatters[0].data !== first.scatters[0].data);
  assert.ok(engine.renderAt(5).scatters[0].data === fifth.scatters[0].data);
  engine.scale(orb, [0.5, 0.5, 0.5]);
  const scaled = engine.renderPlan();
  assert.ok(scaled.scatters[0].data !== fifth.scatters[0].data);
  engine.query(384, 240);
  const picked = engine.renderPlan();
  assert.ok(picked.scatters[0].data !== scaled.scatters[0].data);
  // a revision that is rolled back leaves the published world as it was, so its plan is still the one held
  engine.beginRevision();
  engine.rollbackRevision();
  const rolled = engine.renderPlan();
  assert.ok(rolled.scatters[0].data === picked.scatters[0].data);
  assert.equal(rolled.hashHex, picked.hashHex);
  // while the revision is staged the candidate world is evaluated, and it is a different plan even before any command
  engine.beginRevision();
  const staged = engine.renderPlan();
  assert.ok(staged.scatters[0].data !== picked.scatters[0].data);
  engine.rollbackRevision();
});

test("the page's tiers name every lever: final is everything, preview the reflection's filter, interactive the edge filter and the volume's", () => {
  const levers = ["antialias", "ssrDenoise", "aoBilateral", "volumeDenoise", "parallaxOcclusion", "refraction", "sceneIndirect"];
  const on = (tier) => levers.filter((key) => quality_tier_config(tier)[key] === true);
  assert.deepEqual(on("final"), levers);
  assert.deepEqual(on("preview"), ["antialias", "ssrDenoise", "volumeDenoise", "parallaxOcclusion", "refraction", "sceneIndirect"]);
  assert.deepEqual(on("interactive"), ["antialias", "volumeDenoise"]);
  // every opt-in lever is named, on or off, so the whole statement never falls back by accident
  for (const tier of ["interactive", "preview", "final"]) {
    const config = quality_tier_config(tier);
    for (const key of [...levers, "ssr", "ao", "bloom"]) assert.equal(typeof config[key], "boolean", `${tier}: ${key}`);
    assert.equal(config.antialias, true);
    // a filter never runs without the effect it filters
    if (config.aoBilateral) assert.equal(config.ao, true);
    if (config.ssrDenoise) assert.equal(config.ssr, true);
    assert.ok(config.anisotropy >= 1 && config.volumeResolution > 0 && config.volumeResolution <= 1 && config.volumeSteps >= 1);
  }
  // the resolutions and anisotropy climb with the tier, and an unknown name is the final tier
  assert.ok(quality_tier_config("interactive").volumeResolution < quality_tier_config("preview").volumeResolution);
  assert.ok(quality_tier_config("preview").anisotropy < quality_tier_config("final").anisotropy);
  assert.deepEqual(quality_tier_config("no-such-tier"), quality_tier_config("final"));
});

test("auto quality judges each window by its mean, walks the internal resolution down under load and up on fast windows, and leaves a tier only on a second slow window", () => {
  const fill = (n, value) => Array.from({ length: n }, () => value);
  const window = 12;
  // a single slow window lowers the resolution by an eighth; the tier is kept
  const burst = simulate_quality_auto("final", [...fill(window, 55), ...fill(window, 22)]);
  assert.equal(burst.tier, "final");
  assert.equal(burst.level, 14);
  assert.equal(burst.resolution, 0.875);
  assert.equal(burst.switches, 0);
  // a spike inside a window is averaged away: (11 x 22 + 120) / 12 is under the line
  const spike = simulate_quality_auto("final", [22, 22, 22, 22, 22, 1000, ...fill(18, 22)]);
  assert.equal(spike.level, 16);
  assert.equal(spike.switches, 0);
  // the mean is what counts, not the last frames of the window
  const stalled = simulate_quality_auto("final", [...fill(11, 55), 10]);
  assert.equal(stalled.level, 14);
  // sustained load walks down to the quarter resolution; each tier is left only on a second slow window
  const slow = simulate_quality_auto("final", fill(8 * window, 55));
  assert.equal(slow.level, 4);
  assert.equal(slow.tier, "interactive");
  assert.equal(slow.switches, 2);
  const edge = simulate_quality_auto("final", fill(window, 55), 9);
  assert.equal(edge.level, 9, "one slow window does not turn an effect off");
  assert.equal(edge.tier, "final");
  assert.equal(simulate_quality_auto("final", fill(2 * window, 55), 9).level, 7);
  // two fast windows raise it by a sixteenth, all the way back to the top
  const climb = simulate_quality_auto("interactive", fill(24 * window, 12), 4);
  assert.equal(climb.level, 16);
  assert.equal(climb.tier, "final");
  assert.equal(climb.switches, 2);
  // in a neutral band the level lost to the burst comes back at the slow cadence: one level per 24 quiet windows
  assert.equal(simulate_quality_auto("final", [...fill(window, 55), ...fill(24 * window, 22)]).level, 15);
  assert.equal(simulate_quality_auto("final", [...fill(window, 55), ...fill(48 * window, 22)]).level, 16);
});

test("auto quality in the loop with a frame-time model settles on the highest level that is not slow and tries the level above it only at the slow cadence", () => {
  const window = 12;
  // the model is called with the current level for each frame and returns null once the run is long enough
  const run = (level, ms, windows) => {
    let frames = 0;
    return simulate_quality_model(level, (current) => (frames += 1) > windows * window ? null : ms(current));
  };
  // a frame shorter than the interval shows as the interval
  const vsync = (ms) => (level) => Math.max(16.7, ms(level));
  // too slow at the top and at seven eighths, 37.75 ms (neutral) at three quarters: it settles there
  const heavy = run(16, vsync((level) => 4 + 60 * (level / 16) ** 2), 27);
  assert.equal(heavy.level, 12);
  assert.equal(heavy.ceiling, 12);
  assert.equal(heavy.tier, "final");
  assert.equal(heavy.switches, 0);
  // the 24th quiet window tries the level above; 43 ms is slow, so it goes straight back
  assert.equal(run(16, vsync((level) => 4 + 60 * (level / 16) ** 2), 26).level, 13);
  // climbing: two fast windows per level up to 10 (19.6 ms), then one level per 24 neutral windows
  const slow = (level) => 4 + 40 * (level / 16) ** 2;
  assert.equal(run(4, slow, 14).level, 11);
  const settled = run(4, slow, 135);
  assert.equal(settled.level, 15);
  assert.equal(settled.ceiling, 15);
  assert.equal(settled.tier, "final");
  assert.equal(settled.switches, 2);
  // the long tail: a scene that fits every level climbs out of half resolution in sixteen windows
  const fits = run(8, vsync((level) => 4 + 12 * (level / 16) ** 2), 17);
  assert.equal(fits.level, 16);
  assert.equal(fits.switches, 0);
});

test("rolling back a transaction reclaims staged mesh and texture quotas and clears procedural caches", async () => {
  const engine = await create_agent_field(bytes);
  const committedMesh = engine.buildMesh({ kind: "box", width: 1, height: 1, depth: 1 });
  const committedTex = engine.uploadTexture({
    width: 2,
    height: 2,
    pixels: new Uint8Array(16).fill(255),
  });
  assert.equal(committedMesh.id, 1);
  assert.equal(committedTex.id, 1);
  let stagedMeshId = 0;
  let stagedTexId = 0;
  let stagedProcTexId = 0;
  assert.throws(() => {
    engine.transact(() => {
      stagedMeshId = engine.buildMesh({ kind: "sphere", radius: 0.5, segments: 12, rings: 8 }).id;
      stagedTexId = engine.uploadTexture({
        width: 2,
        height: 2,
        pixels: new Uint8Array(16).fill(120),
      }).id;
      stagedProcTexId = engine.uploadProceduralTexture({ kind: "wood", width: 16, height: 16, seed: 5 }).id;
      // a position beyond the world is what fails here: 999 is inside it since the world widened
      engine.spawn({ shape: "cube", position: [2_000_000_000, 0, 0] });
    });
  }, /position must be from -1073741824 to 1073741824/);
  assert.equal(stagedMeshId, 2);
  assert.equal(stagedTexId, 2);
  assert.equal(stagedProcTexId, 3);
  // Staged IDs must be gone and reclaimed on the next real upload/build
  const nextMesh = engine.buildMesh({ kind: "sphere", radius: 0.5, segments: 12, rings: 8 });
  const nextTex = engine.uploadTexture({
    width: 2,
    height: 2,
    pixels: new Uint8Array(16).fill(80),
  });
  const nextProc = engine.uploadProceduralTexture({ kind: "wood", width: 16, height: 16, seed: 5 });
  assert.equal(nextMesh.id, 2);
  assert.equal(nextTex.id, 2);
  assert.equal(nextProc.id, 3);
  const spawned = engine.spawnMesh({ meshId: nextMesh.id, position: [0, 0, 0] });
  assert.equal(spawned.lastError, 0);
  assert.equal(engine.texture(spawned.lastSpawned, nextProc.id).lastError, 0);
  assert.equal(engine.installManifest().textures.length, 1);
  assert.equal(engine.installManifest().textures[0].id, 3);
});

