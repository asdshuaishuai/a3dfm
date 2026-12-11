import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { ABI, bytes } from "./helpers.mjs";

// The entity table is a budget the author declares, in four tiers. Nothing the
// engine itself looks at guesses a scene's budget from its shape: a world
// starts at sixty-four entities, the table is full there with a message that
// says how to raise it, and a raised table keeps every entity in its slot.

const TIERS = [64, 256, 1024, 4096];
// `count` small cubes on a 16 × 16 × 16 grid a unit apart, each a shade of its own
const fill = (engine, count) => {
  const ids = [];
  for (let index = 0; index < count; index += 1) {
    const x = (index % 16) - 8;
    const y = (((index / 16) | 0) % 16) - 8;
    const z = ((index / 256) | 0) - 8;
    ids.push(engine.spawn({ shape: "cube", position: [x, y, z], scale: [0.25, 0.25, 0.25], color: 0x404040 + index }).lastSpawned);
  }
  return ids;
};
const whole = (plan) => [...plan.draws, ...plan.culled];

test("a world starts at sixty-four entities, and the table is full there with a message that says how to raise it", () => {
  const engine = create_agent_field(bytes);
  assert.equal(engine.observe().capacity, 64);
  const ids = fill(engine, 64);
  assert.deepEqual([ids[0], ids[63]], [1, 64]);
  const full = engine.spawn({ shape: "cube" });
  assert.equal(full.lastError, -3);
  assert.equal(full.diagnostics[0].code, "AF301");
  assert.match(full.diagnostics[0].message, /the entity table is full at 64: raise it first with worldBudget\(\{ entities: 65 \}\) or more, up to 4096/);
  // and a mesh finds the same table full
  const mesh = engine.buildMesh({ kind: "box" });
  const meshFull = engine.spawnMesh({ meshId: mesh.id });
  assert.equal(meshFull.lastError, -3);
  assert.match(meshFull.diagnostics[0].message, /the entity table is full at 64/);
  assert.equal(engine.observe().entityCount, 64);
  // the largest tier says that it is the largest
  engine.worldBudget({ entities: 4096 });
  fill(engine, 4096 - 64);
  const atTop = engine.spawn({ shape: "cube" });
  assert.equal(atTop.lastError, -3);
  assert.match(atTop.diagnostics[0].message, /the entity table is full at 4096, the largest budget a world can be given/);
});

test("a budget takes the smallest tier that holds it, and every table follows", () => {
  const engine = create_agent_field(bytes);
  for (const asked of [1, 64, 65, 200, 256, 257, 900, 1024, 1025, 4096]) {
    const result = engine.worldBudget({ entities: asked });
    assert.equal(result.lastError, 0, `entities ${asked}`);
    assert.equal(result.capacity, TIERS.find((tier) => tier >= asked), `entities ${asked}`);
  }
  // entities already in the table keep their slots and everything they carry
  const ids = fill(engine, 60);
  engine.worldBudget({ entities: 200 });
  fill(engine, 196);
  assert.equal(engine.observe().capacity, 256);
  assert.equal(engine.observe().entityCount, 256);
  assert.equal(engine.observe().lastSpawned, 256);
  engine.worldBudget({ entities: 1000 });
  const plan = engine.renderAt(0);
  assert.equal(plan.installation.capacity, 0, "no renderer is bound, so no installation is checked");
  assert.equal(engine.installManifest().capacity, 1024);
  // a record of seventy-four words for each draw, four for each entity the frame leaves out
  assert.equal(engine.exports.plan_length(), (ABI.requestHeaderWords + plan.entityCount * ABI.planRecordWords + plan.culledCount * ABI.culledWords) * 4);
  assert.equal(whole(plan).length, 256);
  const last = plan.draws.find((draw) => draw.id === 256) ?? plan.culled.find((draw) => draw.id === 256);
  assert.equal(last.color, "#404103");
  assert.ok(plan.draws.length > 0);
  // the entity that left the first tier behind is drawn like any other
  assert.ok(whole(plan).some((draw) => draw.id === ids[59]));
  fill(engine, 768);
  const full = engine.renderAt(0);
  assert.equal(whole(full).length, 1024);
  assert.equal(engine.exports.plan_length(), (ABI.requestHeaderWords + full.entityCount * ABI.planRecordWords + full.culledCount * ABI.culledWords) * 4);
});

test("one content hashes alike at every tier: no hash names the budget", () => {
  const hashes = (engine) => {
    // the install is emitted by the first frame, so the frame comes first
    const plan = engine.renderAt(30);
    const observed = engine.observe();
    return [observed.stateHashHex, observed.installHashHex, plan.hashHex, JSON.stringify(whole(plan).map((draw) => [draw.id, draw.position, draw.model]))].join("|");
  };
  const first = create_agent_field(bytes);
  first.reset(3);
  fill(first, 10);
  // a budget inside the current tier changes nothing and is still a command,
  // so the three worlds have the same command count
  first.worldBudget({ entities: 64 });
  const second = create_agent_field(bytes);
  second.reset(3);
  second.worldBudget({ entities: 300 });
  fill(second, 10);
  const third = create_agent_field(bytes);
  third.reset(3);
  fill(third, 10);
  third.worldBudget({ entities: 4096 });
  assert.deepEqual([first.observe().capacity, second.observe().capacity, third.observe().capacity], [64, 1024, 4096]);
  assert.equal(hashes(first), hashes(second));
  assert.equal(hashes(first), hashes(third));
  assert.equal(hashes(first).split("|")[0], first.observe().stateHashHex);
  // and reset returns to the first tier
  third.reset(3);
  assert.equal(third.observe().capacity, 64);
  assert.equal(third.observe().entityCount, 0);
});

test("a budget that would cut off an alive entity is refused, and says which one keeps the tier up", () => {
  const engine = create_agent_field(bytes);
  engine.reset(3);
  engine.worldBudget({ entities: 256 });
  fill(engine, 100);
  const before = engine.observe();
  const refused = engine.worldBudget({ entities: 64 });
  assert.equal(refused.lastError, -5);
  assert.equal(refused.capacity, 256);
  assert.equal(refused.sequence, before.sequence);
  assert.equal(refused.stateHashHex, before.stateHashHex);
  assert.equal(refused.diagnostics[0].code, "AF202");
  assert.equal(refused.diagnostics[0].param, "entities");
  assert.match(refused.diagnostics[0].message, /an entity sits in slot 99, so entities 256 is the smallest budget that keeps what is alive; got 64/);
  // thirty-six empty slots at the bottom do not help: the slots are kept
  for (let id = 1; id <= 36; id += 1) engine.delete(id);
  assert.equal(engine.worldBudget({ entities: 64 }).lastError, -5);
  for (let id = 65; id <= 100; id += 1) engine.delete(id);
  const lowered = engine.worldBudget({ entities: 64 });
  assert.equal(lowered.lastError, 0);
  assert.equal(lowered.capacity, 64);
  // twenty-eight are left, the ones in the slots below sixty-four
  assert.equal(lowered.entityCount, 28);
  const plan = engine.renderAt(0);
  assert.equal(plan.draws.length + plan.culled.length, 28);
  assert.ok(plan.draws.find((draw) => draw.id === 37) ?? plan.culled.find((draw) => draw.id === 37));
  // what nothing holds is outside the parameter, not a rule of the world
  for (const asked of [0, -1, 4097, 1e9]) {
    const outside = engine.worldBudget({ entities: asked });
    assert.equal(outside.lastError, -5, `entities ${asked}`);
    assert.equal(outside.diagnostics[0].code, "AF202");
    assert.match(outside.diagnostics[0].message, /entities must be .*; got/);
  }
  const missing = engine.worldBudget({});
  assert.equal(missing.lastError, -5);
  assert.match(missing.diagnostics[0].message, /entities is missing/);
  const typed = engine.worldBudget({ entities: "many" });
  assert.equal(typed.lastError, -5);
  assert.match(typed.diagnostics[0].message, /entities must be an integer from 1 to 4096; got many/);
  // something that is not a count at all is reported as that, not as a rule of the slots
  const listed = engine.worldBudget({ entities: [100] });
  assert.equal(listed.lastError, -5);
  assert.match(listed.diagnostics[0].message, /a value is outside what worldBudget accepts/);
  const positional = engine.worldBudget(100);
  assert.equal(positional.lastError, -5);
  assert.match(positional.diagnostics[0].message, /entities is missing/);
  // an unknown key is a warning, and the command still runs
  const warned = engine.worldBudget({ entities: 100, why: "bones" });
  assert.equal(warned.lastError, 0);
  assert.equal(warned.capacity, 256);
  assert.equal(warned.diagnostics[0].code, "AF201");
  assert.match(warned.diagnostics[0].message, /unknown key why/);
});

test("the budget is a staged command: a revision carries it and a rollback takes it back", () => {
  const engine = create_agent_field(bytes);
  engine.beginRevision();
  assert.equal(engine.worldBudget({ entities: 256 }).lastError, 0);
  // what is published still says sixty-four until the revision commits
  assert.deepEqual([engine.observe().capacity, engine.observeActive().staged], [64, true]);
  assert.deepEqual([engine.observeActive().capacity, engine.observeActive().staged], [256, true]);
  engine.rollbackRevision();
  assert.deepEqual([engine.observe().capacity, engine.observeActive().staged], [64, false]);
  engine.beginRevision();
  engine.worldBudget({ entities: 256 });
  const ids = fill(engine, 100);
  engine.commitRevision();
  assert.deepEqual([engine.observe().capacity, engine.observe().entityCount], [256, 100]);
  // a transaction that fails after raising the budget leaves the budget it started from
  assert.throws(() => engine.transact(() => {
    engine.worldBudget({ entities: 4096 });
    fill(engine, 300);
    engine.spawn({ shape: "nope" });
  }));
  assert.deepEqual([engine.observe().capacity, engine.observe().entityCount], [256, 100]);
  // a batch raises the budget for the entities it spawns, or fails whole
  const batch = create_agent_field(bytes);
  const ops = [{ method: "worldBudget", args: [{ entities: 300 }] }, ...Array.from({ length: 200 }, (_, index) => ({ method: "spawn", args: [{ shape: "cube", position: [(index % 16) - 8, 0, ((index / 16) | 0) - 8] }] }))];
  const applied = batch.applyScene({ ops });
  assert.equal(applied.code, 0);
  assert.deepEqual([applied.state.capacity, applied.state.entityCount], [1024, 200]);
  // a budget of one hundred is the tier of 256, and three hundred do not fit in it: the batch fails whole
  const many = Array.from({ length: 300 }, (_, index) => ({ method: "spawn", args: [{ shape: "cube", position: [(index % 16) - 8, 0, ((index / 16) | 0) - 8] }] }));
  const short = create_agent_field(bytes);
  const failed = short.applyScene({ ops: [{ method: "worldBudget", args: [{ entities: 100 }] }, ...many] });
  assert.equal(failed.code, -3);
  assert.equal(failed.failedOp, 257);
  assert.equal(failed.diagnostics.find((entry) => entry.code === "AF301").message, "the entity table is full at 256: raise it first with worldBudget({ entities: 257 }) or more, up to 4096");
  assert.deepEqual([short.observe().capacity, short.observe().entityCount], [64, 0]);
});

test("the last tier holds four thousand and ninety-six entities, and the frame carries all of them", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  engine.worldBudget({ entities: 4096 });
  const ids = fill(engine, 4096);
  assert.equal(ids[4095], 4096);
  const observed = engine.observe();
  assert.deepEqual([observed.capacity, observed.entityCount], [4096, 4096]);
  const plan = engine.renderAt(0);
  assert.equal(engine.exports.plan_length(), (ABI.requestHeaderWords + plan.entityCount * ABI.planRecordWords + plan.culledCount * ABI.culledWords) * 4);
  assert.equal(whole(plan).length, 4096);
  assert.equal(plan.draws.length, plan.entityCount);
  assert.equal(plan.culled.length, plan.culledCount);
  // the last one stands where it was put: (7, 7, 7)
  const last = whole(plan).find((draw) => draw.id === 4096);
  assert.deepEqual([last.model[12], last.model[13], last.model[14]], [7, 7, 7]);
  const lint = engine.lint();
  assert.equal(lint.entities, 4096);
  const text = engine.observeText();
  assert.ok(text.text.length > 0);
  assert.equal(engine.checkPhysics().length, 0);
  assert.equal(engine.installManifest().capacity, 4096);
});

test("the palettes of a frame are budgeted by draw: past the budget the frame is refused and says so", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  engine.worldBudget({ entities: 1024 });
  const mesh = engine.buildMesh({ kind: "box" });
  const bones = [];
  for (let index = 0; index < 64; index += 1) {
    const bone = engine.spawn({ shape: "orb", position: [index + 1, 0, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
    engine.opacityMode(bone, "hidden");
    bones.push(bone);
  }
  const perVertex = (fill) => Array.from({ length: mesh.vertexCount }, () => fill).flat();
  assert.equal(engine.skin(mesh.id, { bones, indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]) }).lastError, 0);
  const bodies = [];
  for (let index = 0; index < 256; index += 1) {
    // a grid four units either way: every body in the frame's picture, so that
    // the frame draws all 256 of them (the shadow box follows what it shows)
    bodies.push(engine.spawnMesh({ meshId: mesh.id, position: [((index % 16) - 8) * 0.5, 0, (((index / 16) | 0) - 8) * 0.5] }).lastSpawned);
  }
  // 256 draws of 64 bones is the whole budget: 16384 slots of sixteen floats
  let plan = engine.renderPlan();
  assert.equal(plan.bones.length, 16384 * 16);
  const extra = engine.spawnMesh({ meshId: mesh.id, position: [0, 3, 0] }).lastSpawned;
  assert.throws(() => engine.renderPlan(), /AF301: the frame's skinned draws need more palette slots than a frame holds \(256 draws of at most 64 bones\)/);
  // a hidden draw writes no palette
  engine.opacityMode(extra, "hidden");
  plan = engine.renderPlan();
  assert.equal(plan.bones.length, 16384 * 16);
  engine.opacityMode(extra, "auto");
  // nor does a draw of a mesh that lost its skin
  engine.clearSkin(mesh.id);
  plan = engine.renderPlan();
  assert.equal(plan.bones, null);
  // the bones are hidden, so only the bodies are in the plan
  assert.equal(whole(plan).length, 257);
});

test("the asset budget is a declaration outside the state, install and plan hashes", () => {
  const plain = create_agent_field(bytes);
  const hero = create_agent_field(bytes);
  for (const [engine, tier] of [[plain, "default"], [hero, "hero"]]) {
    engine.reset(5);
    assert.equal(engine.assetBudget({ tier }).lastError, 0);
    engine.spawn({ shape: "orb" });
    engine.renderPlan();
  }
  assert.equal(plain.assetBudgetTier(), "default");
  assert.equal(hero.assetBudgetTier(), "hero");
  const left = plain.observe();
  const right = hero.observe();
  assert.equal(left.stateHashHex, right.stateHashHex);
  assert.equal(left.installHashHex, right.installHashHex);
  assert.equal(left.planHashHex, right.planHashHex);
  // a tier the table does not name is refused and named
  const bad = plain.assetBudget({ tier: "cinematic" });
  assert.equal(bad.lastError, -5);
  assert.equal(bad.diagnostics[0].code, "AF202");
  // reset returns to the default; a batch may declare it as its first op
  plain.reset(5);
  assert.equal(plain.assetBudgetTier(), "default");
  const batch = plain.applyScene({ ops: [
    { method: "assetBudget", args: [{ tier: "hero" }] },
    { method: "spawn", args: [{ shape: "orb" }] },
  ] });
  assert.equal(batch.code, 0);
  assert.equal(plain.assetBudgetTier(), "hero");
});

test("the hero tier reaches the larger assets and the default tier refuses them", () => {
  const engine = create_agent_field(bytes);
  const vertices = new Float32Array(60_000 * 8);
  const indices = new Uint32Array(180_000);
  for (let i = 0; i < vertices.length; i += 1) vertices[i] = Math.sin(i * 0.001) * 2;
  for (let i = 0; i < indices.length; i += 1) indices[i] = (i * 7) % 60_000;
  // default: the same mesh and the 4096² texture are past its declaration
  assert.ok(engine.uploadMesh(vertices, indices).code < 0);
  assert.ok(engine.uploadTexture({ width: 4096, height: 4096, pixels: new Uint8Array(4096 * 4096 * 4), wrap: 1, filter: 1 }).code < 0);
  assert.equal(engine.assetBudget({ tier: "hero" }).lastError, 0);
  const mesh = engine.uploadMesh(vertices, indices);
  assert.equal(mesh.code, 0);
  const info = engine.meshInfo(mesh.id);
  assert.equal(info.vertexCount, 60_000);
  assert.equal(info.indexCount, 180_000);
  const texture = engine.uploadTexture({ width: 4096, height: 4096, pixels: new Uint8Array(4096 * 4096 * 4), wrap: 1, filter: 1 });
  assert.equal(texture.code, 0);
  assert.equal(texture.width, 4096);
  assert.equal(texture.height, 4096);
  assert.equal(engine.textureTotalBytes(), 4096 * 4096 * 4);
});

test("lint reports a mesh over the declared asset budget, naming the entities that draw it", () => {
  const engine = create_agent_field(bytes);
  engine.assetBudget({ tier: "hero" });
  const vertices = new Float32Array(8193 * 8);
  for (let i = 0; i < vertices.length; i += 1) vertices[i] = Math.sin(i * 0.01) * 0.5;
  const mesh = engine.uploadMesh(vertices, [0, 1, 2]);
  assert.equal(mesh.code, 0);
  const entity = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0] }).lastSpawned;
  engine.camera([0, 0, 5], [0, 0, 0]);
  engine.assetBudget({ tier: "default" });
  const finding = engine.lint().findings.find((item) => item.code === "AF318");
  assert.ok(finding, JSON.stringify(engine.lint().findings));
  assert.match(finding.message, /8193 vertices/);
  assert.ok(finding.entities.includes(entity));
});
