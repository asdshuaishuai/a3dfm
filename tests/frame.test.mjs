import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, scene } from "./helpers.mjs";

// The world frame: a position reaches the core as Q16.16 in an Int64, however
// far it is; a number a double cannot count down to the step, or that is not a
// number at all, is encoded outside every range and refused like 99 is.

test("a position no Q16.16 step can represent is refused on every path that carries one, and leaves the state alone", () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  const before = engine.observe().stateHashHex;
  for (const position of [
    [1e30, 0, 0],
    [-1e12, 0, 0],
    [1e12, -1e12, 1e12],
    [Number.NaN, 0, 0],
    [0, Number.POSITIVE_INFINITY, 0],
    [0, 0, -Number.NaN],
  ]) {
    const where = JSON.stringify(position);
    assert.equal(engine.spawn({ shape: "cube", position }).lastError, -5, `spawn ${where}`);
    assert.equal(engine.move(1, position).lastError, -5, `move ${where}`);
    assert.equal(engine.light(position, 0xffffff).lastError, -5, `light ${where}`);
    assert.equal(engine.camera(position, [0, 0, 0]).lastError, -6, `camera ${where}`);
    assert.equal(engine.camera([0, 0, 6], position).lastError, -6, `camera target ${where}`);
  }
  const after = engine.observe();
  assert.equal(after.stateHashHex, before);
  assert.equal(after.entityCount, 16);
});

// The render frame: a plan carries every position relative to the render origin,
// which is the world origin while the camera is inside the box it covers and
// the camera snapped to the unit grid outside it. So the same scene plans the
// same way wherever it stands, and the page reads world positions back exactly.

function placed(engine, shift, extra = {}) {
  engine.reset(11);
  const orb = engine.spawn({ shape: "orb", position: shift, scale: [1, 1, 1], color: 0xffffff }).lastSpawned;
  const cube = engine.spawn({ shape: "cube", position: [shift[0] + 2.3, shift[1] - 0.7, shift[2] - 2.1], color: 0x808080, ...extra }).lastSpawned;
  assert.equal(engine.camera([shift[0] + 0.25, shift[1] + 0.3, shift[2] + 6], shift).lastError, 0);
  assert.equal(engine.light([shift[0] - 4, shift[1] + 8, shift[2] + 5], 0xfff1d6).lastError, 0);
  return [orb, cube];
}

// a position off the engine is an instance of its own class: compared as plain numbers
const plain = (place) => ({ x: place.x, y: place.y, z: place.z });
const shiftOf = (place, shift) => ({ x: place.x + shift[0], y: place.y + shift[1], z: place.z + shift[2] });
const less = (place, origin) => ({ x: place.x - origin.x, y: place.y - origin.y, z: place.z - origin.z });
const plus = (place, origin) => ({ x: place.x + origin.x, y: place.y + origin.y, z: place.z + origin.z });
const probePixels = [[384, 240], [20, 20], [700, 460], [384, 60], [120, 400]];

test("a scene a million units away plans and picks exactly as the same scene somewhere else outside the box", () => {
  // Both cameras are outside the box, so both plans are relative to the
  // camera's snapped position, and a shift by whole units changes nothing a
  // plan carries but the origin itself.
  const shift = [1_000_000, -2_000_000, 3_000_000];
  const near = create_agent_field(bytes);
  const far = create_agent_field(bytes);
  assert.deepEqual(placed(near, [20, 0, 0]), placed(far, [20 + shift[0], shift[1], shift[2]]));
  const here = near.renderPlan();
  const there = far.renderPlan();
  assert.deepEqual(plain(here.origin), { x: 20, y: 0, z: 6 });
  assert.deepEqual(plain(there.origin), { x: 20 + shift[0], y: shift[1], z: shift[2] + 6 });
  // the plan: the same words, entity for entity
  assert.equal(near.observe().planLength, far.observe().planLength);
  assert.equal(here.entityCount, there.entityCount);
  assert.deepEqual([plain(here.camera.position), plain(here.camera.target), here.camera.focal], [plain(there.camera.position), plain(there.camera.target), there.camera.focal]);
  assert.deepEqual([plain(here.light.position), here.light.color], [plain(there.light.position), there.light.color]);
  const entityWords = (engine) => new Uint8Array(engine.exports.memory.buffer, engine.exports.plan_address() + 104 * 4, engine.exports.plan_length() - 104 * 4).slice();
  assert.deepEqual(entityWords(far), entityWords(near));
  // picking asks the same ray
  for (const [x, y] of probePixels) {
    assert.equal(far.query(x, y).id, near.query(x, y).id, `pixel ${x},${y}`);
  }
  assert.equal(far.query(384, 240).id, 1);
  // while the observation speaks of the world: every position is the near one plus the shift, exactly
  const seenHere = near.observe();
  const seenThere = far.observe();
  assert.deepEqual(plain(seenThere.camera.position), shiftOf(seenHere.camera.position, shift));
  assert.deepEqual(plain(seenThere.camera.target), shiftOf(seenHere.camera.target, shift));
  assert.deepEqual(seenThere.entities.map((entity) => plain(entity.position)), seenHere.entities.map((entity) => shiftOf(entity.position, shift)));
  assert.deepEqual(plain(far.installManifest().light.position), shiftOf(near.installManifest().light.position, shift));
  // the state is another one, so its hashes are; the plan hash carries the origin
  assert.notEqual(seenThere.stateHashHex, seenHere.stateHashHex);
  assert.notEqual(there.hashHex, here.hashHex);
});

test("a shift off the unit grid moves the render origin the same way, so everything keeps its place around the camera", () => {
  const home = create_agent_field(bytes);
  const away = create_agent_field(bytes);
  const shift = [1_000_000.3, -2_000_000.7, 3_000_000.1];
  placed(home, [0, 0, 0]);
  placed(away, shift);
  const here = home.renderPlan();
  const there = away.renderPlan();
  // the origin is the camera snapped to the grid: whole units, one below a negative fraction
  assert.deepEqual(plain(there.origin), { x: 1_000_001, y: -2_000_000, z: 3_000_006 });
  assert.deepEqual(plain(here.origin), { x: 0, y: 0, z: 0 });
  for (let index = 0; index < here.draws.length; index += 1) {
    const aroundHere = less(here.draws[index].position, here.camera.position);
    const aroundThere = less(there.draws[index].position, there.camera.position);
    assert.deepEqual(aroundThere, aroundHere);
  }
  assert.deepEqual(less(there.camera.target, there.camera.position), less(here.camera.target, here.camera.position));
  for (const [x, y] of probePixels) {
    assert.equal(away.query(x, y).id, home.query(x, y).id, `pixel ${x},${y}`);
  }
});

test("the render origin is the world origin while the camera is inside the box, then follows it on the unit grid", () => {
  const step = (value) => Math.round(value * 65536) / 65536;
  const engine = create_agent_field(bytes);
  engine.reset(3);
  assert.equal(engine.spawn({ shape: "orb" }).lastError, 0);
  const origins = [];
  for (const camera of [[0, 0, 6], [16, -16, 15.5], [17, 0, 6], [1_000_020.3, -2_000_000.7, 3_000_000], [-1_000_020.5, 0, 0], [0, 0, 15.9]]) {
    assert.equal(engine.camera(camera, [0, 0, 0]).lastError, 0);
    const plan = engine.renderPlan();
    origins.push(plain(plan.origin));
    // the plan's camera is the world one less the origin, to the step the world stores
    const stored = { x: step(camera[0]), y: step(camera[1]), z: step(camera[2]) };
    assert.deepEqual(plus(plan.camera.position, plan.origin), stored);
    assert.deepEqual(plain(engine.observe().camera.position), stored);
  }
  assert.deepEqual(origins, [
    { x: 0, y: 0, z: 0 },
    { x: 0, y: 0, z: 0 },
    { x: 17, y: 0, z: 6 },
    { x: 1_000_020, y: -2_000_001, z: 3_000_000 },
    // a half rounds up, so a camera on a half lands on the line above it
    { x: -1_000_020, y: 0, z: 0 },
    { x: 0, y: 0, z: 0 },
  ]);
});

test("a position keeps every step the page writes, at a million units and at the edge of the world", () => {
  const step = (value) => Math.round(value * 65536) / 65536;
  const far = [1_000_000.3, -2_000_000.7, 3_000_000.1];
  const engine = create_agent_field(bytes);
  engine.reset(5);
  assert.equal(engine.spawn({ shape: "orb", position: far }).lastError, 0);
  const [orb] = engine.observe().entities;
  assert.deepEqual([orb.position.x, orb.position.y, orb.position.z], far.map(step));
  // a 32-bit float would have landed on the nearest sixteenth of a unit
  assert.notEqual(orb.position.x, Math.fround(1_000_000.3));
  assert.ok(Math.abs(orb.position.x - 1_000_000.3) < 1 / 65536 / 2);
  // one step away is another state
  const hashes = new Set();
  for (const offset of [0, 1 / 65536, -1 / 65536]) {
    const other = create_agent_field(bytes);
    other.reset(5);
    other.spawn({ shape: "orb", position: [far[0] + offset, far[1], far[2]] });
    hashes.add(other.observe().stateHashHex);
  }
  assert.equal(hashes.size, 3);
  // the edge of the world is inside it, the step past it is not
  const edge = 2 ** 30;
  assert.equal(engine.move(orb.id, [edge, -edge, 0]).lastError, 0);
  assert.deepEqual(plain(engine.observe().entities[0].position), { x: edge, y: -edge, z: 0 });
  assert.equal(engine.move(orb.id, [edge + 1 / 65536, 0, 0]).lastError, -5);
  assert.equal(engine.move(orb.id, [-edge - 1 / 65536, 0, 0]).lastError, -5);
  assert.equal(engine.camera([edge, 0, 0], [edge - 1, 0, 0]).lastError, 0);
  assert.equal(engine.camera([edge + 1, 0, 0], [0, 0, 0]).lastError, -6);
});

test("the compact observation speaks of the world frame for a far scene, and only of what changed", () => {
  const engine = create_agent_field(bytes);
  const shift = [1_000_000, -2_000_000, 3_000_000];
  placed(engine, shift);
  const text = engine.observeText().text;
  assert.match(text, /e1 shape=orb position=\[1000000\.0000, -2000000\.0000, 3000000\.0000\]/);
  assert.match(text, /e2 shape=cube position=\[1000002\.3000, -2000000\.7000, 2999997\.9000\]/);
  assert.match(text, /camera position=\[1000000\.2500, -1999999\.7000, 3000006\.0000\] target=\[1000000\.0000, -2000000\.0000, 3000000\.0000\]/);
  assert.match(text, /light position=\[999996\.0000, -1999992\.0000, 3000005\.0000\]/);
  const first = engine.observeText();
  assert.match(first.text, /unchanged: 2 entities and world/);
  engine.move(1, [shift[0] + 0.5, shift[1], shift[2]]);
  const moved = engine.observeText();
  assert.match(moved.text, /~ e1 .*position=\[1000000\.5000, -2000000\.0000, 3000000\.0000\]/);
  assert.match(moved.text, /unchanged: 1 entity and world/);
});

test("the sky irradiance table is built from the light relative to the render origin, which is where the shader reads it", () => {
  // The table is indexed by the light's azimuth in the render frame. Its
  // reference is that frame's origin: the world origin while the camera is in
  // the box, the camera's snapped position outside it. So a scene that moves
  // out of the box keeps its table only if its light keeps its place relative
  // to that origin, not to the scene: ten chapters read the table, so the
  // reference is left as it is and named here.
  const table = (engine) => {
    const texture = engine.renderPlan().frameTextures.find((entry) => entry.key === "sky-irradiance");
    return new Uint8Array(texture.pixels);
  };
  const engine = create_agent_field(bytes);
  placed(engine, [0, 0, 0]);
  engine.environment({ ambientModel: "sky", skyStrength: 1 });
  const home = table(engine);
  // the same scene forty units over: the origin is the camera now, and the light
  // sits six units behind where it sat relative to the origin at home
  placed(engine, [40, 0, 0]);
  engine.environment({ ambientModel: "sky", skyStrength: 1 });
  assert.deepEqual(plain(engine.renderPlan().origin), { x: 40, y: 0, z: 6 });
  assert.deepEqual(plain(engine.renderPlan().light.position), { x: -4, y: 8, z: -1 });
  assert.notDeepEqual(table(engine), home);
  // the light back where it was relative to the origin: the same bytes
  engine.light([36, 8, 11], 0xfff1d6);
  assert.deepEqual(plain(engine.renderPlan().light.position), { x: -4, y: 8, z: 5 });
  assert.deepEqual(table(engine), home);
  // one unit between the light and where it was: another table
  engine.light([37, 8, 11], 0xfff1d6);
  assert.notDeepEqual(table(engine), home);
});
