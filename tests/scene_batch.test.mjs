import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, scene } from "./helpers.mjs";

const fresh = () => create_agent_field(bytes);
const sceneOps = () => {
  const ops = [{ method: "spawn", args: [{ shape: "cube", position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a }] }];
  for (let index = 0; index < 12; index += 1) {
    const angle = index * Math.PI * 2 / 12;
    ops.push({ method: "spawn", args: [{ shape: "orb", position: [Math.cos(angle) * 3.5, 0.5, Math.sin(angle) * 3.5], scale: [0.5, 0.5, 0.5], color: 0x55ddff }] });
  }
  ops.push(
    { method: "spawn", args: [{ shape: "cube", position: [0, 1.4, 0], scale: [1.2, 1.2, 1.2], color: 0xffa94d }] },
    { method: "spawn", args: [{ shape: "orb", position: [-2, 1.5, 1], scale: [0.7, 0.7, 0.7], color: 0xff6f91 }] },
    { method: "spawn", args: [{ shape: "cube", position: [2, 1.8, -1], scale: [0.65, 0.65, 0.65], color: 0x9cf27d }] },
    { method: "camera", args: [[8, 6, 10], [0, 0.5, 0]] },
    { method: "light", args: [[-4, 8, 5], 0xfff1d6] },
  );
  return ops;
};
const codes = (batch) => batch.diagnostics.map((entry) => [entry.code, entry.op, entry.param]);

test("a batch reaches the state, sequence and plan of the same commands one by one", () => {
  const batch = fresh();
  const applied = batch.applyScene({ seed: 9, ops: sceneOps() });
  assert.equal(applied.code, 0);
  assert.equal(applied.ops, 18);
  assert.equal(applied.failedOp, -1);
  assert.equal(applied.state.staged, false);
  assert.deepEqual(applied.diagnostics, []);
  const stepwise = fresh();
  scene(stepwise);
  const direct = stepwise.observe();
  assert.equal(applied.state.stateHashHex, direct.stateHashHex);
  assert.equal(applied.state.sequence, direct.sequence);
  assert.equal(applied.state.seed, direct.seed);
  assert.equal(applied.state.entityCount, direct.entityCount);
  assert.equal(applied.state.tick, 0);
  assert.equal(batch.renderPlan().hashHex, stepwise.renderPlan().hashHex);
  assert.equal(batch.lastCode, 0);
  // a patch is the same commands on top of the current state
  const patch = [
    { method: "move", args: [3, [1, 0.5, -2]] },
    { method: "material", args: [4, { roughness: 0.2, metallic: 1 }] },
    { method: "scale", args: [5, [1, 2, 1]] },
    { method: "rotate", args: [6, [0, 0.75, 0]] },
    { method: "label", args: [6, "rotated"] },
    { method: "environment", args: [{ exposure: 1.25, aoStrength: 0.5 }] },
    { method: "cameraFocal", args: [[6, 4, 8], [0, 0.5, 0], 2] },
  ];
  const patched = batch.patchScene({ ops: patch });
  assert.equal(patched.code, 0);
  assert.equal(patched.ops, patch.length);
  for (const op of patch) stepwise[op.method](...op.args);
  assert.equal(patched.state.stateHashHex, stepwise.observe().stateHashHex);
  assert.equal(patched.state.sequence, stepwise.observe().sequence);
  assert.equal(batch.renderPlan().hashHex, stepwise.renderPlan().hashHex);
  assert.equal(stepwise.lastCode, 0);
  // an empty patch changes nothing and starts nothing
  const empty = batch.patchScene({ ops: [] });
  assert.deepEqual([empty.code, empty.ops, empty.state.stateHashHex], [0, 0, patched.state.stateHashHex]);
});

test("the first op the engine rejects rolls the whole batch back and names the op", () => {
  const engine = fresh();
  scene(engine);
  const before = engine.observe();
  const plan = engine.renderPlan().hashHex;
  const meshes = engine.meshCount();
  const labels = engine.installManifest().entities.map((entity) => entity.label);
  const rejected = engine.patchScene({
    ops: [
      { method: "spawn", args: [{ shape: "orb", position: [2, 2, 2] }] },
      { method: "buildMesh", args: [{ kind: "sphere" }] },
      { method: "track", args: [{ id: 1, target: 17, property: "position", kind: "orbit", centre: [0, 1, 0], radii: [2, 2], period: 240, length: 240 }] },
      { method: "lamp", args: [{ target: 17, color: 0xffffff, intensity: 1 }] },
      { method: "label", args: [1, "floor"] },
      { method: "move", args: [2, [0, 5, 0]] },
      { method: "move", args: [99, [0, 1, 0]] },
      { method: "spawn", args: [{ shape: "orb", position: [3, 3, 3] }] },
    ],
  });
  assert.equal(rejected.code, -4);
  assert.equal(rejected.ops, 8);
  assert.equal(rejected.failedOp, 6);
  assert.equal(rejected.failedMethod, "move");
  assert.equal(rejected.error, "entity not found");
  assert.deepEqual(codes(rejected), [["AF204", 6, ""]]);
  assert.equal(rejected.state.staged, false);
  assert.equal(engine.lastCode, -4);
  // the compact observation names the op
  assert.equal(
    engine.observeText().text,
    "error patchScene op 6 (move) (code -4)\n  AF204 move: there is no entity or resource with that id (ids come from lastSpawned, buildMesh or reset)",
  );
  // everything the first six ops did is gone
  const after = engine.observe();
  assert.equal(after.stateHashHex, before.stateHashHex);
  assert.equal(after.sequence, before.sequence);
  assert.equal(after.entityCount, before.entityCount);
  assert.equal(after.trackCount, before.trackCount);
  assert.equal(after.lampCount, before.lampCount);
  assert.equal(engine.meshCount(), meshes);
  assert.equal(engine.move(17, [0, 0, 0]).lastError, -4);
  assert.deepEqual(engine.installManifest().entities.map((entity) => entity.label), labels);
  assert.equal(engine.renderPlan().hashHex, plan);
  assert.equal(engine.move(3, [0, 0.5, 0]).lastError, 0);
  assert.equal(engine.lastCode, 0);
  assert.match(engine.observeText().text, /^ok /);
});

test("an op that throws is a rejection like any other: the batch rolls back and names it", () => {
  const engine = fresh();
  scene(engine);
  const before = engine.observe().stateHashHex;
  const thrown = engine.patchScene({ ops: [{ method: "move", args: [1, [0, -0.5, 0]] }, { method: "camera" }, { method: "move", args: [2, [0, 0, 0]] }] });
  assert.deepEqual([thrown.code, thrown.failedOp, thrown.failedMethod, thrown.error], [-1, 1, "camera", "malformed command"]);
  assert.deepEqual(codes(thrown), [["AF102", 1, ""]]);
  assert.match(thrown.diagnostics[0].message, /^the call threw: Cannot read properties of undefined/);
  assert.equal(engine.observe().stateHashHex, before);
  assert.equal(engine.observe().staged, false);
  // the engine is not left inside a revision
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.rollbackRevision(), 0);
  const nulled = engine.patchScene({ ops: [{ method: "environment", args: [null] }] });
  assert.deepEqual([nulled.code, nulled.failedOp, nulled.failedMethod], [-1, 0, "environment"]);
  assert.equal(engine.observe().stateHashHex, before);
});

test("applyScene replaces the scene and starts at tick 0; a failed one leaves everything", () => {
  const engine = fresh();
  scene(engine);
  const mesh = engine.buildMesh({ kind: "box" });
  engine.renderAt(120);
  const before = engine.observe();
  const revision = engine.exports.revision();
  engine.observeText();
  const failed = engine.applyScene({ seed: 3, ops: [{ method: "spawn", args: [{ shape: "orb" }] }, { method: "move", args: [99, [0, 0, 0]] }] });
  assert.deepEqual([failed.code, failed.failedOp, failed.failedMethod], [-4, 1, "move"]);
  // the reset was rolled back with the rest: state, tick, resources and revision are what they were
  const after = engine.observe();
  assert.equal(after.stateHashHex, before.stateHashHex);
  assert.equal(after.tick, 120);
  assert.equal(after.sequence, before.sequence);
  assert.equal(engine.exports.revision(), revision);
  assert.equal(engine.meshCount(), 1);
  assert.equal(engine.renderPlan().hashHex, engine.renderPlan().hashHex);
  // a seed that is not a whole number is the reset's fault
  const seeded = engine.applyScene({ seed: NaN, ops: [] });
  assert.deepEqual([seeded.code, seeded.failedOp, seeded.failedMethod], [-5, 0, "reset"]);
  assert.equal(engine.observe().stateHashHex, before.stateHashHex);
  // a good one publishes a fresh world that still reaches the earlier meshes
  const applied = engine.applyScene({ seed: 3, ops: [{ method: "spawnMesh", args: [{ meshId: mesh.id, position: [0, 1, 0] }] }, { method: "label", args: [1, "box"] }] });
  assert.equal(applied.code, 0);
  assert.equal(applied.state.tick, 0);
  assert.equal(applied.state.seed, 3);
  assert.equal(applied.state.entityCount, 1);
  assert.equal(applied.state.entities[0].meshId, mesh.id);
  assert.equal(applied.state.trackCount, 0);
  const text = engine.observeText().text;
  assert.match(text, /tick=0 entities=1 /);
  assert.ok(text.includes('- e16'));
  assert.ok(text.includes('~ e1 "box" shape=mesh position=[0.0000, 1.0000, 0.0000]'));
});

test("the whole batch is checked before anything runs", () => {
  const engine = fresh();
  scene(engine);
  const before = engine.observe();
  const state = () => engine.observe().stateHashHex;
  const reject = (ops) => engine.patchScene({ ops });
  let rejected = reject(undefined);
  assert.equal(rejected.code, -5);
  assert.deepEqual(codes(rejected), [["AF202", -1, "ops"]]);
  assert.match(rejected.diagnostics[0].message, /^ops must be an array of \{ method, args \}$/);
  assert.equal(rejected.failedOp, -1);
  rejected = reject({ method: "move", args: [1, [0, 0, 0]] });
  assert.deepEqual([rejected.code, codes(rejected)], [-5, [["AF202", -1, "ops"]]]);
  rejected = reject(["move"]);
  assert.deepEqual([rejected.code, rejected.ops, codes(rejected)], [-1, 1, [["AF102", 0, "ops"]]]);
  assert.match(rejected.diagnostics[0].message, /^op 0 must be an object \{ method, args \}$/);
  rejected = reject([{ args: [1] }]);
  assert.deepEqual([rejected.code, codes(rejected)], [-1, [["AF102", 0, "method"]]]);
  assert.match(rejected.diagnostics[0].message, /op 0 needs a method name/);
  rejected = reject([{ method: "move", args: 5 }]);
  assert.deepEqual([rejected.code, codes(rejected)], [-1, [["AF102", 0, "args"]]]);
  // a name that is not a scene command is unknown, with a suggestion when one is close
  rejected = reject([{ method: "mov", args: [1, [0, 0, 0]] }]);
  assert.deepEqual([rejected.code, codes(rejected)], [-2, [["AF101", 0, "method"]]]);
  assert.match(rejected.diagnostics[0].message, /op 0: method mov is not a scene command; did you mean move\?$/);
  for (const [method, reason] of [
    ["reset", /reset is what applyScene does first/],
    ["frameSize", /changes runtime state that a rolled-back batch would leave behind/],
    ["updateMesh", /changes runtime state that a rolled-back batch would leave behind/],
    ["still", /method still is not a scene command/],
    ["transact", /method transact is not a scene command$/],
    ["observeText", /method observeText is not a scene command$/],
  ]) {
    rejected = reject([{ method }]);
    assert.equal(rejected.code, -2, method);
    assert.match(rejected.diagnostics[0].message, reason, method);
  }
  // every check that failed left the world alone
  assert.equal(state(), before.stateHashHex);
  assert.equal(engine.observe().sequence, before.sequence);
  assert.equal(engine.lastCode, -2);
  // an unknown key inside an op is a warning, and the op still runs
  const warned = reject([{ method: "move", args: [1, [0, -0.5, 0]], position: [9, 9, 9] }, { method: "scale", args: [2, [1, 1, 1]], arg: [] }]);
  assert.equal(warned.code, 0);
  assert.deepEqual(codes(warned), [["AF201", 0, "position"], ["AF201", 1, "arg"]]);
  assert.match(warned.diagnostics[1].message, /did you mean args\?$/);
  assert.equal(engine.observe().entities.find((entity) => entity.id === 1).position.y, -0.5);
  // an unknown key next to ops is reported like any command's
  const misspelt = engine.patchScene({ opss: [] });
  assert.equal(misspelt.code, -5);
  assert.ok(codes(misspelt).some(([code, , param]) => code === "AF201" && param === "opss"));
});

test("a batch carries at most 512 ops", () => {
  const engine = fresh();
  const spawn = (index) => ({ method: "spawn", args: [{ shape: "orb", position: [(index % 8) - 4, Math.floor(index / 8) - 4, 0], scale: [0.4, 0.4, 0.4] }] });
  const ops = Array.from({ length: 64 }, (_, index) => spawn(index));
  while (ops.length < 512) ops.push({ method: "material", args: [(ops.length % 64) + 1, { roughness: ((ops.length % 20) + 1) / 21 }] });
  const full = engine.applyScene({ ops });
  assert.deepEqual([full.code, full.ops, full.state.entityCount], [0, 512, 64]);
  const stepwise = fresh();
  stepwise.reset(1);
  for (const op of ops) stepwise[op.method](...op.args);
  assert.equal(full.state.stateHashHex, stepwise.observe().stateHashHex);
  const before = engine.observe().stateHashHex;
  const oversized = engine.patchScene({ ops: [...ops, spawn(0)] });
  assert.equal(oversized.code, -3);
  assert.deepEqual([oversized.ops, oversized.failedOp, codes(oversized)], [513, -1, [["AF301", -1, "ops"]]]);
  assert.match(oversized.diagnostics[0].message, /^a batch carries at most 512 ops; got 513$/);
  assert.equal(engine.observe().stateHashHex, before);
});

test("every finding says which op it came from", () => {
  const engine = fresh();
  const batch = engine.applyScene({
    ops: [
      { method: "spawn", args: [{ shape: "orb", colour: 0xff0000 }] },
      { method: "spawn", args: [{ shape: "orb" }] },
      { method: "material", args: [2, { roughness: 0.5, metalic: 1 }] },
      { method: "lamp", args: [{ target: 2, intensity: 9 }] },
    ],
  });
  assert.equal(batch.code, -5);
  assert.equal(batch.failedOp, 3);
  assert.deepEqual(
    batch.diagnostics.map((entry) => [entry.code, entry.severity, entry.command, entry.op, entry.param]),
    [["AF201", "warning", "spawn", 0, "colour"], ["AF201", "warning", "material", 2, "metalic"], ["AF202", "error", "lamp", 3, "intensity"]],
  );
  assert.equal(batch.state.entityCount, 0);
});

test("a batch cannot nest in a transaction, and a transaction cannot nest in a batch", () => {
  const engine = fresh();
  assert.throws(() => {
    engine.transact(() => engine.patchScene({ ops: [] }));
  }, /revision already active/);
  assert.equal(engine.observe().staged, false);
  const nested = engine.patchScene({ ops: [{ method: "transact", args: [] }, { method: "beginRevision", args: [] }] });
  assert.equal(nested.code, -2);
  assert.deepEqual(codes(nested), [["AF101", 0, "method"], ["AF101", 1, "method"]]);
  assert.equal(engine.observe().staged, false);
});

test("a batch joins a revision that beginRevision opened: it stays staged on success and takes the whole revision down on failure", () => {
  const engine = fresh();
  scene(engine);
  engine.renderAt(120);
  const before = engine.observeActive();
  const added = before.entityCount + 1;
  assert.equal(engine.beginRevision(), 0);
  const staged = engine.patchScene({ ops: [{ method: "spawn", args: [{ shape: "orb" }] }, { method: "label", args: [added, "staged"] }] });
  assert.deepEqual([staged.code, staged.joined, staged.state.staged, staged.state.entityCount], [0, true, true, added]);
  // the published world waits for the owner to commit; what reads the active world sees the candidate
  assert.equal(engine.observe().entityCount, before.entityCount);
  assert.match(engine.observeText({ all: true }).text, new RegExp(`e${added} "staged" shape=orb`));
  assert.equal(engine.commitRevision().entityCount, added);
  assert.equal(engine.observe().entities.find((entity) => entity.id === added).label, "staged");
  const committed = engine.observeActive();
  const plan = engine.renderPlan().hashHex;
  // a failed batch inside the revision undoes all of it, not only its own ops
  assert.equal(engine.beginRevision(), 0);
  const replaced = engine.applyScene({ seed: 4, ops: [{ method: "spawn", args: [{ shape: "torus" }] }] });
  assert.deepEqual([replaced.code, replaced.joined, replaced.state.tick, replaced.state.staged], [0, true, 0, true]);
  const failed = engine.patchScene({ ops: [{ method: "spawn", args: [{ shape: "orb" }] }, { method: "move", args: [99, [0, 0, 0]] }] });
  assert.deepEqual([failed.code, failed.joined, failed.failedOp, failed.state.staged], [-4, true, 1, false]);
  const after = engine.observeActive();
  assert.equal(after.stateHashHex, committed.stateHashHex);
  assert.equal(after.entityCount, added);
  assert.equal(after.tick, 120);
  assert.equal(engine.renderPlan().hashHex, plan);
  // rolling back by hand brings back the tick a staged reset moved
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.applyScene({ ops: [] }).state.tick, 0);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.observeActive().tick, 120);
  assert.equal(engine.renderPlan().hashHex, plan);
  // and a transaction whose reset is followed by a rejected command ends where it began
  assert.throws(() => engine.transact(() => {
    engine.reset(7);
    engine.move(99, [0, 0, 0]);
  }), /there is no entity or resource with that id/);
  assert.equal(engine.observeActive().tick, 120);
  assert.equal(engine.renderPlan().hashHex, plan);
});

test("the batch methods are exactly the scene commands", () => {
  const engine = fresh();
  const names = Object.keys(engine).filter((key) => typeof engine[key] === "function").sort();
  // a method is a scene command when the batch does not refuse its name: an
  // empty argument list then fails inside the revision instead of at the check
  const allowed = names.filter((method) => {
    const result = fresh().patchScene({ ops: [{ method, args: [] }] });
    return !(result.code === -2 && result.failedOp === -1 && result.diagnostics.some((entry) => entry.code === "AF101"));
  });
  assert.deepEqual(allowed, [
    "absorption", "anchor", "aoTexture", "assetBudget", "bakeMesh", "bakeTexture", "bind", "buildMesh", "camera", "cameraFocal", "celestial",
    "clearCelestial", "clearEmitter", "clearLamp", "clearScatter", "clearSkin", "clearSpaceTime", "clearTrack",
    "collider", "color", "delete", "drape", "emissiveTexture", "emitter", "environment", "heightScale", "heightTexture", "ior",
    "label", "lamp", "light", "lightRamp", "lineWidth", "material", "metallicTexture", "move", "normalTexture", "opacity", "opacityMode",
    "outline", "paint", "parent", "releaseMesh", "releaseTexture", "rotate", "roughnessTexture", "scale", "scatter", "shell", "skeleton", "skin",
    "spaceTime", "spawn", "spawnMesh", "specular", "strand", "subdivide", "texture", "track", "transmission", "uploadMesh",
    "uploadProceduralTexture", "uploadTexture", "uvTransform", "vertexColours", "worldBudget",
  ]);
  // every documented command is either batchable or left out on purpose
  const leftOut = ["bakeIK", "canonicalDigest", "diffusionDenoise", "diffusionEvaluate", "diffusionLearn", "diffusionLearnTexture", "diffusionLearnTextures", "diffusionReset", "diffusionTextureField", "exportBundle", "frameSize", "importBundle", "meshTopology", "observeText", "rsi", "sculpt", "skeletonReport", "solveIK", "still", "unwrap", "uvCharts", "warmSimulation"];
  const documented = engine.apiSchema().map((entry) => entry.name);
  assert.deepEqual(documented.filter((name) => !allowed.includes(name) && name !== "applyScene" && name !== "patchScene").sort(), leftOut);
  assert.ok(documented.includes("applyScene") && documented.includes("patchScene"));
});
