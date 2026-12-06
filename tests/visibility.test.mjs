import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, scene } from "./helpers.mjs";

// The plan is written in two spans: what the frame draws, counted in its header,
// and what it leaves out after it, in the same words. An entity matters to a
// frame when its sphere meets the camera's frustum or the key light's shadow
// box; what acts beyond its own surface never leaves. Nothing the plan says
// about the world is lost: a track's evaluated pose is in `draws` or in `culled`.

const stage = (engine, shift = [0, 0, 0]) => {
  engine.reset(23);
  const at = (place) => place.map((value, axis) => value + shift[axis]);
  const unit = [1, 1, 1];
  const orb = engine.spawn({ shape: "orb", position: at([0, 0, 0]), scale: unit, color: 0xffffff }).lastSpawned;
  // behind the camera and out of its frustum, inside the shadow box
  const behind = engine.spawn({ shape: "cube", position: at([4, 0, 4]), scale: unit, color: 0x808080 }).lastSpawned;
  // beside the shadow box and behind the camera: in neither
  const out = engine.spawn({ shape: "cube", position: at([12, 0, 9.5]), scale: unit, color: 0x808080 }).lastSpawned;
  assert.equal(engine.camera(at([0, 0, 6]), at([0, 0, 0])).lastError, 0);
  assert.equal(engine.light(at([-4, 8, 5]), 0xfff1d6).lastError, 0);
  return { orb, behind, out };
};
const ids = (span) => span.map((draw) => draw.id);
const world = (plan, draw) => ({ x: draw.position.x + plan.origin.x, y: draw.position.y + plan.origin.y, z: draw.position.z + plan.origin.z });

test("the frame's draws come first and what it leaves out follows, in the same words and the same length of plan", () => {
  const engine = create_agent_field(bytes);
  const { orb, behind, out } = stage(engine);
  const plan = engine.renderAt(0);
  assert.deepEqual(ids(plan.draws), [orb, behind]);
  assert.deepEqual(ids(plan.culled), [out]);
  assert.deepEqual([plan.entityCount, plan.culledCount], [2, 1]);
  // the plan is as long as it was before the split: three entities, sixty-seven words each
  assert.equal(engine.exports.plan_length(), (104 + 3 * 67) * 4);
  // what is left out is a whole record, with its evaluated pose and its matrix
  const left = plan.culled[0];
  assert.equal(left.model.length, 16);
  assert.deepEqual([left.model[12], left.model[13], left.model[14]], [12, 0, 9.5]);
  assert.deepEqual([left.position.x, left.position.y, left.position.z], [12, 0, 9.5]);
  assert.equal(left.shape, 0);
  // a repeated read is the same plan
  assert.equal(engine.renderPlan().hashHex, plan.hashHex);
});

test("an entity the frame left out becomes a draw when it comes into the picture, and one behind the camera leaves only when the shadow box lets it go", () => {
  const engine = create_agent_field(bytes);
  const { orb, behind, out } = stage(engine);
  assert.equal(engine.move(out, [0, 2, 0]).lastError, 0);
  let plan = engine.renderPlan();
  assert.deepEqual(ids(plan.draws), [orb, behind, out]);
  assert.deepEqual(plan.culled, []);
  // looking away from everything, with the light's shadow box far off: nothing matters
  assert.equal(engine.camera([0, 0, 6], [0, 0, 20]).lastError, 0);
  assert.equal(engine.light([60, 50, 60], 0xfff1d6).lastError, 0);
  plan = engine.renderPlan();
  assert.deepEqual([ids(plan.draws), ids(plan.culled)], [[], [orb, behind, out]]);
  assert.equal(engine.exports.plan_length(), (104 + 3 * 67) * 4);
  // the key light's shadow box alone keeps an entity that is out of the picture
  assert.equal(engine.light([-4, 8, 5], 0xfff1d6).lastError, 0);
  plan = engine.renderPlan();
  assert.deepEqual([ids(plan.draws), ids(plan.culled)], [[orb, behind, out], []]);
});

test("a track's evaluated pose is in the plan whether the frame draws the entity or leaves it out, and the compact text reads it too", () => {
  const engine = create_agent_field(bytes);
  const { out } = stage(engine);
  assert.equal(engine.track({ id: 1, target: out, property: "rotation", kind: "keys", length: 60, keys: [[0, 0, 0, 0], [60, 0, 1, 0]] }).lastError, 0);
  assert.equal(engine.track({ id: 2, target: out, property: "position", kind: "keys", length: 60, keys: [[0, 12, 0, 9.5], [60, 12, 4, 9.5]] }).lastError, 0);
  const plan = engine.renderAt(30);
  assert.deepEqual(ids(plan.culled), [out]);
  const left = plan.culled[0];
  assert.ok(Math.abs(left.rotation.y - 0.5) < 1e-6, `rotation ${left.rotation.y}`);
  assert.ok(Math.abs(left.position.y - 2) < 1e-6, `position ${left.position.y}`);
  // the model agrees with the pose, and with what the track says
  assert.ok(Math.abs(left.model[13] - 2) < 1e-6);
  const track = engine.sampleTracks(30).find((item) => item.id === 1);
  assert.ok(Math.abs(track.value.y - left.rotation.y) < 1e-6, `${track.value.y} against ${left.rotation.y}`);
  // the compact observation speaks of the evaluated state of what is left out
  const text = engine.observeText().text;
  const line = text.split("\n").find((row) => row.startsWith(`e${out} `));
  assert.ok(line, text);
  assert.ok(line.includes("position=[12.0000, 2.0000, 9.5000]"), line);
  assert.ok(line.includes("rotation=[0.0000, 0.5000, 0.0000]"), line);
});

test("what acts beyond its surface is never left out: an emitter, and a body under a lamp while lamp shadows are on", () => {
  const engine = create_agent_field(bytes);
  const { orb, behind, out } = stage(engine);
  assert.equal(engine.emitter({ target: out, count: 8, speed: 1, spread: 0.2, tilt: 0, gravity: 2, life: 20, period: 30, seed: 3, floor: -8 }).lastError, 0);
  let plan = engine.renderAt(12);
  assert.deepEqual(ids(plan.culled), []);
  assert.ok(plan.draws.find((draw) => draw.id === out).particleCount > 0);
  assert.equal(engine.clearEmitter(out).lastError, 0);
  // a lamp above the cube: its light reaches the picture without the holder, so
  // the holder and the cube are left out until the lamp casts shadows
  const holder = engine.spawn({ shape: "orb", position: [12, 8, 9.5], scale: [0.1, 0.1, 0.1], color: 0xffffff }).lastSpawned;
  assert.equal(engine.lamp({ target: holder, color: 0xffe0b0, intensity: 1 }).lastError, 0);
  plan = engine.renderPlan();
  assert.deepEqual(ids(plan.draws), [orb, behind]);
  assert.deepEqual(ids(plan.culled), [out, holder]);
  assert.equal(engine.environment({ lampShadows: 1 }).lastError, 0);
  plan = engine.renderPlan();
  // the cube stands in the lamp's shadow cone; the holder is above the lamp's eye
  assert.deepEqual(ids(plan.draws), [orb, behind, out]);
  assert.deepEqual(ids(plan.culled), [holder]);
});

test("lint judges a frame by both spans of its plan", () => {
  const engine = create_agent_field(bytes);
  const { orb, behind, out } = stage(engine);
  let report = engine.lint();
  assert.equal(report.entities, 3);
  assert.ok(report.inView >= 1);
  const unseen = report.findings.find((finding) => finding.code === "AF313");
  assert.ok(unseen.entities.includes(out), JSON.stringify(report.findings));
  // nothing in view is still an error, and the scene is not called empty
  assert.equal(engine.camera([0, 0, 6], [0, 0, 20]).lastError, 0);
  assert.equal(engine.light([60, 50, 60], 0xfff1d6).lastError, 0);
  assert.deepEqual(engine.renderPlan().culled.map((draw) => draw.id), [orb, behind, out]);
  report = engine.lint();
  assert.equal(report.entities, 3);
  assert.ok(report.findings.some((finding) => finding.code === "AF314"), JSON.stringify(report.findings));
  assert.ok(!report.findings.some((finding) => finding.code === "AF311"));
});

test("the same scene a million units away leaves the same entities out, at the same places relative to the camera", () => {
  // both cameras outside the box the world origin covers, so both plans are
  // relative to the snapped camera and the shadow box, which looks at that
  // origin, is the same box around the same scene
  const home = [20, -20, 40];
  const shift = [1_000_000, -2_000_000, 3_000_000];
  const near = create_agent_field(bytes);
  const far = create_agent_field(bytes);
  const here = stage(near, home);
  const there = stage(far, home.map((value, axis) => value + shift[axis]));
  const a = near.renderPlan();
  const b = far.renderPlan();
  assert.deepEqual(ids(a.draws), ids(b.draws));
  assert.deepEqual(ids(a.culled), ids(b.culled));
  for (let index = 0; index < a.culled.length; index += 1) {
    const moved = world(b, b.culled[index]);
    const home = world(a, a.culled[index]);
    assert.ok([moved.x - home.x - shift[0], moved.y - home.y - shift[1], moved.z - home.z - shift[2]].every((value) => Math.abs(value) < 1e-6));
  }
  assert.equal(a.hashHex === b.hashHex, false);
  assert.equal(there.out, here.out);
});

test("the reference scene draws everything it holds", () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  const plan = engine.renderPlan();
  assert.equal(plan.draws.length, 16);
  assert.equal(plan.culledCount, 0);
});
