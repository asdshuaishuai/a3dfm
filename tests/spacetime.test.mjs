import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, near, scene } from "./helpers.mjs";

// a hidden carrier with a Schwarzschild structure on it
const structure = (engine, extra = {}) => {
  const target = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  engine.opacityMode(target, "hidden");
  const result = engine.spaceTime({ target, radius: 0.5, ...extra });
  return { target, result };
};
const matter = (engine, target, extra = {}) => engine.celestial({ target, inner: 3, outer: 9, temperature: 5500, brightness: 1, timeScale: 1, loop: 0, turbulence: 1, ...extra });

test("a world without a structure carries no structure words anywhere", () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  const plan = engine.renderPlan();
  assert.equal(plan.spaceTime, null);
  assert.equal(plan.celestial, null);
  assert.equal(engine.observe().spaceTime, null);
  assert.equal(engine.observe().celestial, null);
  assert.equal(engine.installManifest().spaceTime, null);
  assert.equal(engine.installManifest().celestial, null);
  assert.deepEqual(plan.draws.map((draw) => draw.id).sort(), engine.observe().entities.map((entity) => entity.id).sort());
  assert.equal(engine.observe().environment.starField, 0);
});

test("a structure is one world component: it validates, hashes, replaces and guards its carrier", () => {
  const engine = create_agent_field(bytes);
  engine.reset(23);
  const before = engine.observe();
  assert.equal(engine.observe().spaceTime, null);
  assert.equal(engine.clearSpaceTime(1).lastError, -4);
  assert.equal(engine.spaceTime({ target: 99, radius: 0.5 }).lastError, -4);
  assert.match(engine.spaceTime({ target: 99, radius: 0.5 }).diagnostics[0].message, /target 99/);
  assert.equal(engine.observe().stateHash, before.stateHash);
  const first = structure(engine);
  // an observation reports the install hash of the last render, so the manifest is read directly
  const built = engine.observe();
  const installed = engine.installManifest().hash;
  assert.equal(first.result.lastError, 0);
  assert.equal(built.spaceTime.id, first.target);
  assert.equal(built.spaceTime.metric, "schwarzschild");
  assert.ok(built.stateHash !== before.stateHash);
  assert.notEqual(installed, before.installHash);
  // every rejected form leaves the world as it was
  for (const [key, value] of [["radius", 0.05], ["radius", 2.5], ["extent", 33]]) {
    const rejected = engine.spaceTime({ target: first.target, radius: 0.5, [key]: value });
    assert.equal(rejected.lastError, -5, key);
    assert.deepEqual(rejected.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", key]], key);
  }
  // an unknown metric is a choice, and a reach shorter than four radii is a relation
  assert.ok(engine.spaceTime({ target: first.target, radius: 0.5, metric: "kerr" }).lastError < 0);
  const short = engine.spaceTime({ target: first.target, radius: 0.5, extent: 1 });
  assert.equal(short.lastError, -5);
  assert.equal(short.diagnostics[0].code, "AF200");
  assert.match(short.diagnostics[0].message, /extent is how far out/);
  // an unknown key is a warning; the command still runs with the default
  const typo = engine.spaceTime({ target: first.target, radius: 0.5, raduis: 2 });
  assert.equal(typo.lastError, 0);
  assert.deepEqual(typo.diagnostics.map((entry) => [entry.code, entry.param]), [["AF201", "raduis"]]);
  assert.match(typo.diagnostics[0].message, /did you mean radius\?/);
  assert.ok(near(engine.observe().spaceTime.radius, 0.5));
  // both ends of every range are accepted
  for (const [key, low, high] of [["radius", 0.0625, 2]]) {
    assert.equal(engine.spaceTime({ target: first.target, radius: low }).lastError, 0, `${key} low`);
    assert.equal(engine.spaceTime({ target: first.target, radius: high }).lastError, 0, `${key} high`);
  }
  assert.equal(engine.spaceTime({ target: first.target, radius: 0.5, extent: 2 }).lastError, 0);
  assert.equal(engine.spaceTime({ target: first.target, radius: 0.5, extent: 32 }).lastError, 0);
  assert.equal(engine.spaceTime({ target: first.target, radius: 0.5 }).lastError, 0);
  const after = engine.observe();
  // without an extent the structure reaches as far as the weak-field shortcut did: thirty-two radii
  assert.deepEqual(((s) => ({ id: s.id, radius: s.radius, extent: s.extent, metric: s.metric }))(after.spaceTime), { id: first.target, radius: 0.5, extent: 16, metric: "schwarzschild" });
  assert.ok(near(after.spaceTime.position.y, 0), "position");
  assert.deepEqual(((m) => [m.id, m.radius, m.extent])(engine.installManifest().spaceTime), [first.target, 0.5, 16]);
  assert.equal(engine.delete(first.target).lastError, -7);
  // one structure per world: the second replaces the first and frees its carrier
  const second = structure(engine, { radius: 0.25, extent: 8 });
  assert.equal(second.result.lastError, 0);
  const replaced = engine.observe();
  assert.equal(replaced.spaceTime.id, second.target);
  assert.ok(near(replaced.spaceTime.radius, 0.25));
  assert.ok(near(replaced.spaceTime.extent, 8));
  assert.equal(engine.clearSpaceTime(first.target).lastError, -4);
  assert.equal(engine.delete(second.target).lastError, -7);
  assert.equal(engine.clearSpaceTime(second.target).lastError, 0);
  assert.equal(engine.observe().spaceTime, null);
  assert.equal(engine.delete(second.target).lastError, 0);
  assert.equal(engine.delete(first.target).lastError, 0);
  assert.equal(engine.installManifest().spaceTime, null);
  structure(engine);
  engine.reset(23);
  assert.equal(engine.observe().spaceTime, null);
  assert.equal(engine.renderPlan().spaceTime, null);
});

test("matter is only met inside a structure: it sits on the structure's carrier and leaves before it", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  const loose = engine.spawn({ shape: "orb", position: [3, 0, 0] }).lastSpawned;
  const bare = matter(engine, loose);
  assert.equal(bare.lastError, -5);
  assert.equal(bare.diagnostics[0].code, "AF200");
  assert.match(bare.diagnostics[0].message, /spaceTime first/);
  const { target } = structure(engine);
  assert.equal(matter(engine, loose).lastError, -5, "matter on another carrier");
  const before = engine.observe().stateHash;
  for (const [key, value] of [
    ["inner", 1.4], ["inner", 9], ["outer", 1], ["outer", 17], ["temperature", 999], ["temperature", 40001],
    ["brightness", -1], ["brightness", 17], ["timeScale", 65], ["loop", -1], ["turbulence", 1.2],
  ]) {
    const rejected = matter(engine, target, { [key]: value });
    assert.equal(rejected.lastError, -5, key);
    assert.deepEqual(rejected.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", key]], key);
  }
  assert.ok(matter(engine, target, { kind: "star" }).lastError < 0, "an unknown kind");
  const inverted = matter(engine, target, { inner: 5, outer: 4 });
  assert.equal(inverted.lastError, -5);
  assert.equal(inverted.diagnostics[0].code, "AF200");
  assert.match(inverted.diagnostics[0].message, /outer is at least inner/);
  assert.equal(engine.observe().stateHash, before);
  assert.equal(matter(engine, target, { inner: 8, outer: 8 }).lastError, 0);
  for (const [key, low, high] of [
    ["inner", 1.5, 8], ["outer", 2, 16], ["temperature", 1000, 40000], ["brightness", 0, 16],
    ["timeScale", 0, 64], ["loop", 0, 5184000], ["turbulence", 0, 1],
  ]) {
    // the inner edge follows the outer one down, so the lowest outer edge still lies beyond it
    const edges = key === "outer" ? { inner: 1.5 } : {};
    assert.equal(matter(engine, target, { ...edges, [key]: low }).lastError, 0, `${key} low`);
    assert.equal(matter(engine, target, { [key]: high }).lastError, 0, `${key} high`);
  }
  assert.equal(matter(engine, target).lastError, 0);
  const withMatter = engine.observe();
  assert.deepEqual(
    ((c) => ({ id: c.id, kind: c.kind, inner: c.inner, outer: c.outer, temperature: c.temperature, brightness: c.brightness, timeScale: c.timeScale, loop: c.loop, turbulence: c.turbulence }))(withMatter.celestial),
    { id: target, kind: "accretionDisk", inner: 3, outer: 9, temperature: 5500, brightness: 1, timeScale: 1, loop: 0, turbulence: 1 },
  );
  assert.ok(near(withMatter.celestial.axis.y, 1), "axis");
  assert.ok(withMatter.stateHash !== before);
  assert.deepEqual(((m) => [m.id, m.outer])(engine.installManifest().celestial), [target, 9]);
  // the matter holds its carrier and its structure until it is cleared
  assert.equal(engine.delete(target).lastError, -7);
  assert.equal(engine.clearSpaceTime(target).lastError, -7);
  const other = engine.spawn({ shape: "orb", position: [0, 2, 0] }).lastSpawned;
  assert.equal(engine.spaceTime({ target: other, radius: 0.5 }).lastError, -7, "the structure cannot leave its matter");
  assert.equal(engine.clearCelestial(target + 100).lastError, -4);
  assert.equal(engine.clearCelestial(target).lastError, 0);
  assert.equal(engine.clearCelestial(target).lastError, -4);
  assert.equal(engine.observe().celestial, null);
  assert.equal(engine.clearSpaceTime(target).lastError, 0);
  assert.equal(engine.delete(target).lastError, 0);
  assert.equal(engine.installManifest().celestial, null);
  // a structure that replaces one with matter keeps the matter: the carrier is the same
  const again = structure(engine);
  matter(engine, again.target);
  assert.equal(engine.spaceTime({ target: again.target, radius: 0.25 }).lastError, 0);
  assert.equal(engine.observe().celestial.id, again.target);
});

test("the carrier is a pose, not a body: a hidden entity rides the plan and draws nothing", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  scene(engine);
  const { target } = structure(engine);
  matter(engine, target, { timeScale: 2 });
  engine.renderAt(0);
  const plan = engine.renderPlan();
  assert.equal(plan.spaceTime.id, target);
  assert.equal(plan.celestial.id, target);
  assert.equal(plan.draws.some((draw) => draw.id === target), false);
  assert.equal(plan.entityCount, plan.draws.length);
  assert.equal(engine.observe().entities.some((entity) => entity.id === target), true);
  assert.equal(engine.observe().entities.find((entity) => entity.id === target).opacityMode, "hidden");
  // the install manifest lists every authored entity, the carrier among them
  assert.equal(engine.installManifest().entities.some((entity) => entity.id === target), true);
  assert.equal(engine.installManifest().hashHex, plan.installHashHex);
  assert.equal(engine.installManifest().hash, plan.installHash);
  // the carrier's up axis is the disk's axis: a quarter turn about z lays it along -x
  engine.rotate(target, [0, 0, Math.PI / 2]);
  let turned = engine.renderPlan().celestial;
  assert.ok(near(turned.axis.x, -1, 0.001), `axis ${JSON.stringify(turned.axis)}`);
  assert.ok(near(turned.axis.y, 0, 0.001));
  engine.rotate(target, [0, 0, 0]);
  const still = engine.renderPlan().hashHex;
  // a track moves the structure like any entity, and the plan hash follows
  engine.track({ id: 1, target, property: "position", kind: "orbit", centre: [0, 0, 0], radii: [2, 1], period: 60, length: 60 });
  engine.renderAt(15);
  const moved = engine.renderPlan();
  assert.ok(near(moved.spaceTime.position.x, 0, 0.001), `x ${moved.spaceTime.position.x}`);
  assert.ok(near(moved.spaceTime.position.z, 1, 0.001), `z ${moved.spaceTime.position.z}`);
  assert.ok(near(moved.celestial.time, 0.5, 0.0001), `time ${moved.celestial.time}`);
  assert.notEqual(moved.hashHex, still);
  assert.equal(engine.observe().spaceTime.id, target);
  // the authored observation reports the authored pose
  assert.ok(near(engine.observe().spaceTime.position.z, 0, 0.001));
  assert.equal(engine.sampleTracks(15).length, 1);
  // loop seconds are loop ticks over the tick rate
  matter(engine, target, { loop: 120 });
  assert.ok(near(engine.renderPlan().celestial.loop, 2, 0.0001));
  // the lint reads the structure as what the frame shows, and names a carrier that is drawn as a body
  let report = engine.lint();
  assert.equal(report.findings.some((finding) => finding.code === "AF317"), false);
  engine.opacityMode(target, "auto");
  report = engine.lint();
  assert.equal(report.findings.some((finding) => finding.code === "AF317"), true);
  assert.equal(report.findings.find((finding) => finding.code === "AF317").entities[0], target);
  assert.equal(engine.renderPlan().draws.some((draw) => draw.id === target), true);
  engine.opacityMode(target, "hidden");
  // any entity can be hidden: it keeps its transform and simply is not drawn
  const plain = engine.spawn({ shape: "cube", position: [0, 1, 0] }).lastSpawned;
  const drawn = engine.renderPlan().draws.length;
  assert.equal(engine.opacityMode(plain, "hidden").lastError, 0);
  assert.equal(engine.renderPlan().draws.length, drawn - 1);
  assert.equal(engine.opacityMode(plain, "additive").lastError, 0);
  assert.equal(engine.renderPlan().draws.length, drawn);
  assert.ok(engine.opacityMode(plain, "zzz").lastError < 0);
});

test("revisions stage a structure and its matter like every other component", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  const published = engine.observe().stateHash;
  const { target } = structure(engine);
  matter(engine, target);
  const built = engine.observe().stateHash;
  engine.beginRevision();
  assert.equal(engine.clearCelestial(target).lastError, 0);
  assert.equal(engine.observeActive().celestial, null);
  assert.equal(engine.observe().celestial.id, target);
  engine.rollbackRevision();
  assert.equal(engine.observe().celestial.id, target);
  assert.equal(engine.observe().stateHash, built);
  engine.beginRevision();
  assert.equal(engine.spaceTime({ target, radius: 1 }).lastError, 0);
  assert.equal(matter(engine, target, { inner: 4 }).lastError, 0);
  assert.ok(near(engine.observeActive().spaceTime.radius, 1));
  assert.ok(near(engine.observe().spaceTime.radius, 0.5));
  engine.commitRevision();
  assert.ok(near(engine.observe().spaceTime.radius, 1));
  assert.ok(near(engine.observe().celestial.inner, 4));
  engine.beginRevision();
  const staged = structure(engine, { radius: 0.125 });
  // the matter of the published world is still there in the candidate and holds the old carrier
  assert.equal(staged.result.lastError, -7);
  assert.equal(engine.delete(target).lastError, -7);
  assert.equal(engine.clearCelestial(target).lastError, 0);
  assert.equal(engine.spaceTime({ target: staged.target, radius: 0.125 }).lastError, 0);
  assert.equal(engine.observeActive().spaceTime.id, staged.target);
  assert.equal(engine.delete(target).lastError, 0);
  assert.equal(engine.observe().spaceTime.id, target);
  engine.rollbackRevision();
  assert.equal(engine.observe().spaceTime.id, target);
  assert.equal(engine.observe().celestial.id, target);
  assert.equal(engine.observe().entities.some((entity) => entity.id === target), true);
  assert.notEqual(engine.observe().stateHash, published);
});

test("the same command sequence gives the same structure hashes", () => {
  const build = (engine) => {
    engine.reset(17);
    scene(engine);
    const { target } = structure(engine, { radius: 0.75, extent: 12 });
    matter(engine, target, { inner: 3, outer: 12, temperature: 7000, brightness: 0.5, timeScale: 3, loop: 240, turbulence: 0.4 });
    engine.rotate(target, [0.2, 0, 0.4]);
    engine.environment({ starField: 0.8 });
    engine.renderAt(48);
    const observation = engine.observe();
    return [observation.stateHashHex, observation.installHashHex, engine.renderPlan().hashHex, JSON.stringify(engine.renderPlan().spaceTime), JSON.stringify(engine.renderPlan().celestial)];
  };
  const first = build(create_agent_field(bytes));
  const second = build(create_agent_field(bytes));
  assert.deepEqual(first, second);
  assert.equal(first[4].includes('"loop":4'), true);
  assert.equal(first[4].includes('"time":2.4'), true);
});
