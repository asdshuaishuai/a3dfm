import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field, light_view_projection } from "../_build/js/release/build/packages/runtime/runtime.js";
import { ABI, bytes, scene } from "./helpers.mjs";

// The plan is written in two spans: what the frame draws, counted in its header,
// and what it leaves out after it, in the same words. An entity matters to a
// frame when its sphere meets the camera's frustum or the key light's shadow
// box; what acts beyond its own surface never leaves. Nothing the plan says
// about the world is lost: a track's evaluated pose is in `draws`, and in `culled` through the evaluated readout.
// The shadow box is the frame's own: fitted to what the frame shows (never a
// coarser texel than the fixed box it replaces), carried in five words after
// the key light, and the one the renderers build their shadow matrix from.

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

test("the frame's records are what it draws, and what it leaves out follows, named by four words", () => {
  const engine = create_agent_field(bytes);
  const { orb, behind, out } = stage(engine);
  const plan = engine.renderAt(0);
  assert.deepEqual(ids(plan.draws), [orb, behind]);
  assert.deepEqual(ids(plan.culled), [out]);
  assert.deepEqual([plan.entityCount, plan.culledCount], [2, 1]);
  // the header, a record of seventy-four words for each draw (the entity's
  // seventy and the four that key it), four words for what is left out
  assert.equal(engine.exports.plan_length(), (ABI.requestHeaderWords + 2 * ABI.planRecordWords + ABI.culledWords) * 4);
  // the four words are the id and where it stands, the words its record would carry for them
  const named = new Int32Array(engine.exports.memory.buffer, engine.exports.plan_address() + (ABI.requestHeaderWords + 2 * ABI.planRecordWords) * 4, ABI.culledWords);
  assert.equal(named[0], out);
  const floats = new Float32Array(named.buffer, named.byteOffset + 4, 3);
  assert.deepEqual([...floats], [12, 0, 9.5]);
  // what is left out reads as a whole record all the same: completed from the evaluated readout of the tick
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
  // the frame's head: 112 words, the colour space the last of them
  assert.equal(engine.exports.plan_length(), (112 + 3 * 4) * 4);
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

test("what the frame leaves out is completed on first read, and a plan the scene has moved past keeps to its own words", () => {
  const engine = create_agent_field(bytes);
  const { out } = stage(engine);
  // a plan read while it is current gets the whole evaluated record, as before the frame stopped writing it
  const current = engine.renderPlan();
  const left = current.culled[0];
  assert.equal(left.model.length, 16);
  assert.deepEqual([left.scale.x, left.scale.y, left.scale.z], [1, 1, 1]);
  // a plan at another tick, not read until the scene has moved on: the evaluated readout can only
  // evaluate now, and says so by another snapshot hash, so the plan keeps to the id and the place it carries
  const stale = engine.renderAt(1);
  assert.equal(engine.scale(out, [2, 3, 4]).lastError, 0);
  assert.equal(engine.move(out, [12, 3, 9.5]).lastError, 0);
  engine.renderAt(1);
  const kept = stale.culled[0];
  assert.deepEqual([kept.id, kept.position.x, kept.position.y, kept.position.z], [out, 12, 0, 9.5]);
  assert.deepEqual([kept.model.length, kept.normalMatrix.length, kept.scale.x], [0, 0, 0]);
  // the plan that is current again says what the world is now, whichever span the entity is in
  const now = engine.renderPlan();
  const again = [...now.draws, ...now.culled].find((draw) => draw.id === out);
  assert.deepEqual([again.position.y, again.scale.x, again.model.length], [3, 2, 16]);
});

test("a bone the frame neither draws nor names is evaluated all the same for the palette of the skinned draw", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  const mesh = engine.buildMesh({ kind: "box" });
  const skinned = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0] }).lastSpawned;
  // out of the picture, out of the shadow box, and hidden: no record of it in the plan
  const bone = engine.spawn({ shape: "orb", position: [12, 0, 9.5], scale: [0.1, 0.1, 0.1] }).lastSpawned;
  engine.opacityMode(bone, "hidden");
  const perVertex = (quad) => Array.from({ length: mesh.vertexCount }, () => quad).flat();
  assert.equal(engine.skin(mesh.id, { bones: [bone], indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]) }).lastError, 0);
  assert.equal(engine.track({ id: 1, target: bone, property: "position", kind: "keys", length: 10, keys: [[0, 12, 0, 9.5], [10, 12, 3, 9.5]] }).lastError, 0);
  engine.camera([0, 0, 6], [0, 0, 0]);
  const at0 = engine.renderAt(0);
  assert.deepEqual([at0.entityCount, at0.culledCount], [1, 0]);
  // where the bone is against where it was authored: nothing at the first tick, and at the fifth half of
  // the three units it rises over the track
  assert.deepEqual([...at0.bones], [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  const at5 = [...engine.renderAt(5).bones];
  assert.ok(Math.abs(at5[13] - 1.5) < 1e-4, `the palette's translation is ${at5[13]}`);
});

// a floor twenty-four units across with a slab above it, seen from four up
// under a light off to the side: the scene the shadow oracles use
const floorStage = (engine) => {
  engine.reset(9);
  engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [12, 1, 12], color: 0x808080 });
  engine.spawn({ shape: "cube", position: [0, 0.05, 0], scale: [0.25, 0.05, 2], color: 0x808080 });
  engine.camera([-2, 4.2, 0.3], [-2, 0, 0]);
  engine.light([11, 11, 0], 0xffffff);
  engine.environment({ shadowSoftness: 1 });
};

test("the shadow box is the frame's own: five words after the key light, and the shadow matrix is built from them", () => {
  const engine = create_agent_field(bytes);
  floorStage(engine);
  const plan = engine.renderAt(0);
  const box = plan.shadowBox;
  assert.equal(box.fitted, true);
  const words = new Int32Array(engine.exports.memory.buffer, engine.exports.plan_address() + 105 * 4, 5);
  const floats = new Float32Array(words.buffer, words.byteOffset, 5);
  assert.deepEqual([...floats], [box.centre.x, box.centre.y, box.half, box.near, box.far]);
  assert.equal(box.texel, 2 * box.half / 1024);
  // the piece of the floor in view, not the whole floor: about seven across
  assert.ok(box.half > 3 && box.half < 6, `half ${box.half}`);
  // never a coarser texel than the box that never fitted anything, and a sixty-fourth of a unit wide
  assert.ok(box.texel <= 24 / 1024 + 1e-9);
  assert.equal(box.half * 64, Math.floor(box.half * 64));
  assert.ok(box.near >= 0.1 && box.far > box.near);
  // the shadow matrix is the box's: its first row is the width scaled to two,
  // its third the depth range scaled to two (column-major: a row is every fourth float)
  const matrix = light_view_projection(plan);
  const row = (index) => Math.hypot(matrix[index], matrix[index + 4], matrix[index + 8]);
  assert.ok(Math.abs(2 / row(0) - 2 * box.half) < 1e-4, `${2 / row(0)} against ${2 * box.half}`);
  assert.ok(Math.abs(2 / row(2) - (box.far - box.near)) < 1e-4, `${2 / row(2)} against ${box.far - box.near}`);
  // a plan made by hand, without a box, gets the one that never fitted anything
  const bare = light_view_projection({ light: plan.light });
  assert.ok(Math.abs(2 / Math.hypot(bare[0], bare[4], bare[8]) - 24) < 1e-4);
  // the same frame read again is the same box in the same plan
  const again = engine.renderPlan();
  assert.deepEqual([again.shadowBox.centre.x, again.shadowBox.centre.y, again.shadowBox.half, again.shadowBox.near, again.shadowBox.far], [box.centre.x, box.centre.y, box.half, box.near, box.far]);
  assert.equal(again.hashHex, plan.hashHex);
  // the box is in the hash: two frames whose boxes differ never share one
  const other = (() => {
    engine.camera([-2, 4.2, 0.3], [-1.6, 0, 0]);
    return engine.renderPlan();
  })();
  assert.notEqual(other.hashHex, plan.hashHex);
  assert.notDeepEqual([other.shadowBox.centre.x, other.shadowBox.centre.y], [box.centre.x, box.centre.y]);
});

test("shadows follow what the frame shows: a receiver far from the light's axis gets a box of its own, and a frame with nothing to show falls back on the old one", () => {
  const engine = create_agent_field(bytes);
  engine.reset(6);
  // the light at (0, 8, 4) looks down z toward the render origin: x is across its box
  const far = engine.spawn({ shape: "cube", position: [14, 0, 0], scale: [1, 1, 1], color: 0x808080 }).lastSpawned;
  // out of the picture and above it, on the light's way to the cube: a caster
  const caster = engine.spawn({ shape: "cube", position: [14, 5, 2.5], scale: [0.5, 0.5, 0.5], color: 0x808080 }).lastSpawned;
  // behind the camera: nothing to the picture
  const behind = engine.spawn({ shape: "cube", position: [14, 0, 8], scale: [1, 1, 1], color: 0x808080 }).lastSpawned;
  assert.equal(engine.camera([14, 0, 4], [14, 0, 0]).lastError, 0);
  assert.equal(engine.light([0, 8, 4], 0xffffff).lastError, 0);
  const plan = engine.renderAt(0);
  const box = plan.shadowBox;
  assert.equal(box.fitted, true);
  assert.ok(Math.abs(box.centre.x - 14) < 0.01, `centre ${box.centre.x}`);
  // one cube two units wide, counted as its sphere: a box a seventh as wide as
  // the fixed one, a texel nearly seven times finer
  assert.ok(box.half < 2, `half ${box.half}`);
  assert.ok(box.texel * 6 < 24 / 1024);
  assert.deepEqual([ids(plan.draws), ids(plan.culled)], [[far, caster], [behind]]);
  // nothing in the picture: the render origin's own box, and nothing is left out by it
  engine.reset(4);
  engine.spawn({ shape: "cube", position: [0, 0, 14], scale: [1, 1, 1], color: 0x808080 });
  assert.equal(engine.camera([0, 0, 0], [0, 0, -1]).lastError, 0);
  assert.equal(engine.light([4, 8, 4], 0xffffff).lastError, 0);
  const empty = engine.renderPlan();
  assert.equal(empty.shadowBox.fitted, false);
  // the words are floats: the fallback's 0.1 is the float nearest a tenth
  assert.deepEqual(
    [empty.shadowBox.centre.x, empty.shadowBox.centre.y, empty.shadowBox.half, empty.shadowBox.near, empty.shadowBox.far, empty.shadowBox.texel].map((value) => Math.fround(value)),
    [0, 0, 12, Math.fround(0.1), 40, 24 / 1024],
  );
});
