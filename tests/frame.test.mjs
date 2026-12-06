import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, near, scene } from "./helpers.mjs";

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
  const entityWords = (engine) => new Uint8Array(engine.exports.memory.buffer, engine.exports.plan_address() + 105 * 4, engine.exports.plan_length() - 105 * 4).slice();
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

test("the sky irradiance table is built from the light as the camera sees it, so a scene carries it wherever it stands", () => {
  // The table is indexed by the light's azimuth, and by the height of each
  // table normal above the camera's horizon: what a diffuse surface takes from
  // the sky depends on where the light stands relative to the viewer and on
  // nothing else. So the reference is the camera, and a scene moved anywhere,
  // inside the box or a million units out, keeps every byte of its table.
  const table = (engine) => {
    const texture = engine.renderPlan().frameTextures.find((entry) => entry.key === "sky-irradiance");
    return new Uint8Array(texture.pixels);
  };
  const build = (shift) => {
    const engine = create_agent_field(bytes);
    placed(engine, shift);
    engine.environment({ ambientModel: "sky", skyStrength: 1 });
    return engine;
  };
  const home = table(build([0, 0, 0]));
  // the same scene forty units over, and a million: the origin is the camera's now
  const near = build([40, 0, 0]);
  assert.deepEqual(plain(near.renderPlan().origin), { x: 40, y: 0, z: 6 });
  assert.deepEqual(table(near), home);
  const far = build([1_000_000, -2_000_000, 3_000_000]);
  assert.deepEqual(plain(far.renderPlan().light.position), plain(near.renderPlan().light.position));
  assert.deepEqual(table(far), home);
  // the light one unit further from the camera: another table
  assert.equal(near.light([36, 8, 11], 0xfff1d6).lastError, 0);
  assert.notDeepEqual(table(near), home);
  // and the camera along with it: the home table again
  assert.equal(near.camera([40.25, 0.3, 12], [40, 0, 6]).lastError, 0);
  assert.deepEqual(table(near), home);
  // the light behind the camera's back instead of before it: the table turns
  assert.equal(near.light([44, 8, 11], 0xfff1d6).lastError, 0);
  const turned = table(near);
  assert.notDeepEqual(turned, home);
  // a hundredth of a unit: every texel keeps its level. The glow used to be a
  // sum over 400 sample directions, of which two or three lay in the sun's lobe,
  // so a small move of the light moved a texel by half the glow.
  const still = build([0, 0, 0]);
  assert.equal(still.camera([0.26, 0.3, 6], [0, 0, 0]).lastError, 0);
  const moved = table(still);
  let worst = 0;
  for (let index = 0; index < moved.length; index += 1) {
    worst = Math.max(worst, Math.abs(moved[index] - home[index]));
  }
  assert.ok(worst <= 1, `a hundredth of a unit moved a texel by ${worst} levels`);
  // the dome off: the light is no input at all
  const dark = build([0, 0, 0]);
  dark.environment({ ambientModel: "sky", skyStrength: 0 });
  const unlit = table(dark);
  dark.light([9, -8, 11], 0xfff1d6);
  assert.deepEqual(table(dark), unlit);
});

// Tracks in the world frame: an absolute track of places names world places,
// so a far scene moves as the same scene does at the origin, to the step.

test("tracks carry a scene a million units away as they carry one at the origin: every value is the home one plus the shift", () => {
  const shift = [1_000_000, -2_000_000, 3_000_000];
  const lift = (place) => place.map((value, axis) => value + shift[axis]);
  const build = (engine, move) => {
    engine.reset(29);
    const orbs = [0, 1, 2, 3, 4].map(() => engine.spawn({ shape: "orb", position: move([0, 0, 0]), scale: [0.2, 0.2, 0.2] }).lastSpawned);
    const put = (spec) => assert.equal(engine.track(spec).lastError, 0, JSON.stringify(engine.track(spec).diagnostics));
    put({ id: 1, target: orbs[0], property: "position", kind: "keys", mode: "loop", interp: "smooth", length: 120, keys: [[0, ...move([0, 0, 0])], [60, ...move([1, 0.5, -1])], [120, ...move([0, 0, 0])]] });
    put({ id: 2, target: orbs[1], property: "position", kind: "orbit", mode: "loop", length: 360, centre: move([3, 0, -1]), radii: [2, 0.5], period: 360, phase: 90, yaw: 1 / 3 });
    put({ id: 3, target: orbs[2], property: "position", kind: "spring", length: 120, from: move([0, 0, 0]), to: move([1, 1, 2]), omega: 16, damping: 0.5 });
    put({ id: 4, target: orbs[3], property: "position", kind: "noise", mode: "loop", length: 120, base: move([0, 0, 0]), amplitude: [0.25, 0.125, 0.5], frequency: 1, octaves: 3, seed: 7 });
    put({ id: 5, target: orbs[4], property: "position", kind: "keys", relative: true, length: 60, keys: [[0, 0.25, 0, 0], [60, -0.5, 0.125, 0]] });
    put({ id: 6, target: 0, property: "cameraPosition", kind: "orbit", mode: "loop", length: 240, centre: move([0, 1, 6]), radii: [0.5, 0.25], period: 240 });
    put({ id: 7, target: 0, property: "lightPosition", kind: "keys", length: 90, keys: [[0, ...move([-4, 8, 5])], [90, ...move([-2, 9, 4])]] });
    assert.equal(engine.camera(move([0, 0, 6]), move([0, 0, 0])).lastError, 0);
    assert.equal(engine.light(move([-4, 8, 5]), 0xfff1d6).lastError, 0);
    return orbs;
  };
  const home = create_agent_field(bytes);
  const away = create_agent_field(bytes);
  const homeOrbs = build(home, (place) => place);
  const awayOrbs = build(away, lift);
  const world = (plan, draw) => plus(draw.position, plan.origin);
  const apart = (place, other) => less(place, other);
  for (const tick of [0, 17, 45, 60, 61, 119, 130, 240, 359]) {
    const here = home.renderAt(tick);
    const there = away.renderAt(tick);
    for (let index = 0; index < 5; index += 1) {
      const a = here.draws.find((draw) => draw.id === homeOrbs[index]);
      const b = there.draws.find((draw) => draw.id === awayOrbs[index]);
      const moved = apart(world(there, b), world(here, a));
      for (let axis = 0; axis < 3; axis += 1) {
        assert.ok(near([moved.x, moved.y, moved.z][axis], shift[axis], 0.00002), `tick ${tick} orb ${index} axis ${axis}`);
      }
    }
    // the orbiting camera and the tracked light: the home ones plus the shift
    const eye = apart(plus(there.camera.position, there.origin), plus(here.camera.position, here.origin));
    const light = apart(plus(there.light.position, there.origin), plus(here.light.position, here.origin));
    for (const moved of [eye, light]) {
      assert.ok(near(moved.x, shift[0], 0.00002) && near(moved.y, shift[1], 0.00002) && near(moved.z, shift[2], 0.00002), `tick ${tick}`);
    }
    // the samples speak of the world: an absolute track's value is the home one plus the shift, exactly; a relative one is the same offset
    const homeSamples = home.sampleTracks(tick);
    const awaySamples = away.sampleTracks(tick);
    assert.equal(homeSamples.length, 7);
    for (let index = 0; index < 7; index += 1) {
      const a = homeSamples[index].value;
      const b = awaySamples[index].value;
      if (awaySamples[index].relative) {
        assert.deepEqual([b.x, b.y, b.z], [a.x, a.y, a.z]);
      } else {
        assert.deepEqual([b.x - a.x, b.y - a.y, b.z - a.z], shift);
      }
      assert.ok(near(awaySamples[index].velocity.x, homeSamples[index].velocity.x, 0.001) && near(awaySamples[index].velocity.z, homeSamples[index].velocity.z, 0.001));
    }
    for (const [x, y] of probePixels) {
      assert.equal(away.query(x, y).id, home.query(x, y).id, `tick ${tick} pixel ${x},${y}`);
    }
  }
  // the far scene is another state
  assert.notEqual(away.observe().stateHashHex, home.observe().stateHashHex);
  assert.notEqual(away.installManifest().hashHex, home.installManifest().hashHex);
});

test("a track's place is written to the step a million units out, and one past the edge of the world is refused", () => {
  const step = (value) => Math.round(value * 65536) / 65536;
  const engine = create_agent_field(bytes);
  engine.reset(5);
  const far = [1_000_000.3, -2_000_000.7, 3_000_000.1];
  const orb = engine.spawn({ shape: "orb", position: far }).lastSpawned;
  const end = [1_000_000.9, -2_000_000.1, 3_000_000.6];
  assert.equal(engine.track({ id: 1, target: orb, property: "position", kind: "keys", length: 60, keys: [[0, ...far], [60, ...end]] }).lastError, 0);
  const [first, last] = [engine.sampleTracks(0)[0].value, engine.sampleTracks(60)[0].value];
  assert.deepEqual([first.x, first.y, first.z], far.map(step));
  assert.deepEqual([last.x, last.y, last.z], end.map(step));
  // a relative track is an offset and stays within sixteen units
  assert.equal(engine.track({ id: 2, target: orb, property: "position", kind: "keys", relative: true, length: 60, keys: [[0, 0, 0, 0], [60, 20, 0, 0]] }).lastError, -5);
  // the edge of the world: one step past it is refused, on every kind
  const edge = 2 ** 30;
  const beyond = { base: 0, target: orb, length: 60 };
  assert.equal(engine.track({ ...beyond, id: 2, property: "position", kind: "keys", keys: [[0, ...far], [60, edge + 1 / 65536, 0, 0]] }).lastError, -5);
  assert.equal(engine.track({ ...beyond, id: 2, property: "position", kind: "orbit", centre: [edge, 0, 0], radii: [1, 0], period: 60 }).lastError, -5);
  assert.equal(engine.track({ ...beyond, id: 2, property: "position", kind: "spring", from: [0, 0, 0], to: [edge + 1 / 65536, 0, 0], omega: 16, damping: 1 }).lastError, -5);
  // and a spring that would swing past where it aims, past the edge
  assert.equal(engine.track({ ...beyond, id: 2, property: "position", kind: "spring", from: [edge - 1, 0, 0], to: [edge - 0.25, 0, 0], omega: 16, damping: 0.5 }).lastError, -5);
  assert.equal(engine.track({ ...beyond, id: 2, property: "position", kind: "noise", base: [edge - 0.25, 0, 0], amplitude: [0.25, 0, 0], frequency: 1, octaves: 1, seed: 1 }).lastError, -5);
  assert.equal(engine.track({ ...beyond, id: 2, property: "position", kind: "orbit", centre: [edge - 1, 0, 0], radii: [1, 0], period: 60 }).lastError, 0);
  // ... while one centred a unit inside may reach exactly the edge: tick 0 sits at centre plus the radius
  assert.equal(engine.sampleTracks(0).find((track) => track.id === 2).value.x, edge);
});

// The anchor: particles, colliders and scatter fields are written in the
// frame of a 32-bit origin, so what carries them has to stand within 16 units
// of it, and the anchor has to stand where it covers them.

test("a jet and its field plan exactly the same a million units away, with the anchor where the scene stands", () => {
  const shift = [1_000_000, -2_000_000, 3_000_000];
  const lift = (place) => place.map((value, axis) => value + shift[axis]);
  const build = (engine, move) => {
    engine.reset(31);
    // the anchor first: nothing may emit outside its box
    assert.equal(engine.anchor(move([0, 0, 0])).lastError, 0);
    const nozzle = engine.spawn({ shape: "orb", position: move([0, 1, 0]), scale: [0.15, 0.15, 0.15], color: 0xffffff }).lastSpawned;
    const put = (result) => assert.equal(result.lastError, 0, JSON.stringify(result.diagnostics));
    put(engine.track({ id: 1, target: nozzle, property: "position", kind: "keys", mode: "loop", length: 120, keys: [[0, ...move([0, 1, 0])], [60, ...move([0.5, 1.4, -0.3])], [120, ...move([0, 1, 0])]] }));
    put(engine.emitter({ target: nozzle, count: 24, speed: 2, spread: 0.3, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 5, floor: -1 }));
    // the field's box is written in the anchor frame, so it is the same box in both scenes
    put(engine.scatter({ target: nozzle, resolution: 4, iterations: 2, diffusivity: 0.5, centre: [0, 0.5, 0], halfExtent: [2, 2, 2] }));
    assert.equal(engine.camera(move([0.25, 1.3, 6]), move([0, 0.5, 0])).lastError, 0);
    assert.equal(engine.light(move([-4, 8, 5]), 0xfff1d6).lastError, 0);
    return nozzle;
  };
  const near = create_agent_field(bytes);
  const far = create_agent_field(bytes);
  const nearNozzle = build(near, (place) => place.map((value, axis) => value + [20, 0, 0][axis]));
  const farNozzle = build(far, lift);
  const region = (engine, name) => {
    const memory = engine.exports.memory;
    const length = engine.exports[`${name}_length`]();
    return length > 0 ? new Uint8Array(memory.buffer, engine.exports[`${name}_address`](), length).slice() : new Uint8Array();
  };
  assert.deepEqual(plain(near.observe().anchor), { x: 20, y: 0, z: 0 });
  assert.deepEqual(plain(far.observe().anchor), { x: shift[0], y: shift[1], z: shift[2] });
  for (const tick of [0, 7, 23, 45, 60, 61, 119]) {
    const here = near.renderAt(tick);
    const there = far.renderAt(tick);
    // the nozzle, the camera and the light: the same words in both plans
    assert.deepEqual(plain(here.camera.position), plain(there.camera.position));
    assert.deepEqual(plain(here.light.position), plain(there.light.position));
    const a = here.draws.find((draw) => draw.id === nearNozzle);
    const b = there.draws.find((draw) => draw.id === farNozzle);
    assert.deepEqual([plain(b.position), b.model], [plain(a.position), a.model]);
    // the particles, and the field past the header that names the origin
    assert.deepEqual(region(far, "particles"), region(near, "particles"));
    assert.deepEqual(region(far, "scatter").subarray(40), region(near, "scatter").subarray(40));
    assert.equal(there.snapshotHashHex.length, 16);
    // the field's box is where it was relative to the camera; the sample speaks of the world
    assert.deepEqual(plain(there.scatters[0].centre), plain(here.scatters[0].centre));
    const homeCentre = near.sampleScatter(tick)[0].centre;
    const awayCentre = far.sampleScatter(tick)[0].centre;
    // the near scene itself stands twenty units over
    assert.deepEqual([awayCentre.x - homeCentre.x, awayCentre.y - homeCentre.y, awayCentre.z - homeCentre.z], [shift[0] - 20, shift[1], shift[2]]);
    assert.deepEqual([homeCentre.x, homeCentre.y, homeCentre.z], [20, 0.5, 0]);
    for (const [x, y] of probePixels) {
      assert.equal(far.query(x, y).id, near.query(x, y).id, `tick ${tick} pixel ${x},${y}`);
    }
  }
  assert.equal(near.renderAt(23).draws.find((draw) => draw.id === nearNozzle).particleCount, 24);
});

test("the anchor is an evaluation parameter: it covers what is written in its frame, moves no hash and comes home on reset", () => {
  const engine = create_agent_field(bytes);
  engine.reset(7);
  const home = engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.2, 0.2, 0.2] }).lastSpawned;
  assert.equal(engine.emitter({ target: home, count: 8, speed: 1, spread: 0.2, tilt: 0, gravity: 1, life: 30, period: 60, seed: 1, floor: -1 }).lastError, 0);
  const before = engine.observe();
  // moving the anchor, as long as its box still covers the emitter, changes no hash and no sequence
  assert.equal(engine.anchor([10, 0, 0]).lastError, 0);
  const moved = engine.observe();
  assert.deepEqual(plain(moved.anchor), { x: 10, y: 0, z: 0 });
  assert.equal(moved.stateHashHex, before.stateHashHex);
  assert.equal(moved.installHashHex, before.installHashHex);
  assert.equal(moved.sequence, before.sequence);
  assert.equal(engine.renderPlan().hashHex.length, 16);
  // an anchor that would leave the emitter outside its box is refused, and says why
  const away = engine.anchor([1_000_000, 0, 0]);
  assert.equal(away.lastError, -5);
  assert.match(away.diagnostics[0].message, /anchor/);
  assert.deepEqual(plain(engine.observe().anchor), { x: 10, y: 0, z: 0 });
  // nothing may emit, collide or carry a field outside the box
  const far = engine.spawn({ shape: "orb", position: [1_000_000, 0, 1], scale: [0.2, 0.2, 0.2] }).lastSpawned;
  const jet = engine.emitter({ target: far, count: 8, speed: 1, spread: 0.2, tilt: 0, gravity: 1, life: 30, period: 60, seed: 1, floor: -1 });
  assert.equal(jet.lastError, -5);
  assert.match(jet.diagnostics[0].message, /anchor/);
  assert.equal(engine.collider({ target: far, kind: "box" }).lastError, -5);
  // nor may a track take what emits out of the box, which stands around the anchor at ten
  const out = engine.track({ id: 1, target: home, property: "position", kind: "keys", length: 60, keys: [[0, 0, 1, 0], [60, 30, 1, 0]] });
  assert.equal(out.lastError, -5);
  assert.equal(engine.track({ id: 1, target: home, property: "position", kind: "keys", length: 60, keys: [[0, 0, 1, 0], [60, 20, 1, 0]] }).lastError, 0);
  // the anchor moves to the far orb once nothing emits near the origin, and only then may the orb emit
  assert.equal(engine.anchor([1_000_000, 0, 0]).lastError, -5);
  engine.clearTrack(1);
  engine.clearEmitter(home);
  assert.equal(engine.anchor([1_000_000, 0, 0]).lastError, 0);
  assert.equal(engine.emitter({ target: far, count: 8, speed: 1, spread: 0.2, tilt: 0, gravity: 1, life: 30, period: 60, seed: 1, floor: -1 }).lastError, 0);
  assert.equal(engine.collider({ target: far, kind: "box" }).lastError, 0);
  assert.equal(engine.camera([1_000_000.25, 0.3, 7], [1_000_000, 0, 1]).lastError, 0);
  assert.deepEqual(plain(engine.renderPlan().draws.find((draw) => draw.id === far).position), { x: 0, y: 0, z: -6 });
  // reset brings the anchor home
  engine.reset(3);
  assert.deepEqual(plain(engine.observe().anchor), { x: 0, y: 0, z: 0 });
});
