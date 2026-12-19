// The error contract of the engine's fixed-point numerics, read through the public API and
// held against closed forms in double precision: what a coordinate keeps of an authored
// value, a spring against the equation it solves from critical damping on, the springs at or
// below critical damping as they have always been, an orbit on its ellipse. The readings
// behind the bounds are scripts/check/math/time-numerics.mjs; the bounds and what they
// leave out are in docs/graphics-math-research.md (section 3.4 and section 8).
import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

const STEP = 1 / 65536;
// the step response of a spring in double precision: where the fixed-point track is judged
function springClosed(omega, zeta, seconds) {
  if (zeta < 1) {
    const damped = omega * Math.sqrt(1 - zeta * zeta);
    return 1 - Math.exp(-zeta * omega * seconds) * (Math.cos(damped * seconds) + zeta * omega / damped * Math.sin(damped * seconds));
  }
  if (zeta === 1) return 1 - Math.exp(-omega * seconds) * (1 + omega * seconds);
  // the two exponentials, each decaying: the hyperbolic form overflows long before its
  // product with the decay would be small
  const rate = omega * Math.sqrt(zeta * zeta - 1);
  const ratio = zeta * omega / rate;
  return 1 - ((1 + ratio) * Math.exp(-(zeta * omega - rate) * seconds) + (1 - ratio) * Math.exp(-(zeta * omega + rate) * seconds)) / 2;
}

function spring(engine, omega, damping) {
  engine.reset(31);
  const orb = engine.spawn({ shape: "orb" });
  const set = engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "spring", length: 600, from: [0, 0, 0], to: [1, 0, 0], omega, damping });
  assert.equal(set.lastError, 0);
  return (tick) => engine.sampleTracks(tick)[0].value.x;
}

test("a spring from critical damping on follows the closed form of its equation within sixteen steps", () => {
  const engine = create_agent_field(bytes);
  let worst = 0;
  for (const damping of [1, 1.001, 1.0625, 2, 2.5, 4]) {
    for (const omega of [1, 8, 48]) {
      const at = spring(engine, omega, damping);
      let previous = 0;
      for (let tick = 0; tick <= 600; tick += 3) {
        const value = at(tick);
        const target = springClosed(omega, damping, tick / 60);
        worst = Math.max(worst, Math.abs(value - target));
        // more damping, slower: it climbs to the target one way and never past it; what is
        // left of the way may wobble by an eighth, the fixed-point decay's own error near
        // the asymptote
        const left = 1 - value, before = 1 - previous;
        assert.ok(left <= before + before / 8 + 2 * STEP, `damping ${damping}, omega ${omega}, tick ${tick}: ${value} after ${previous}`);
        previous = value;
      }
    }
  }
  // sixteen steps is 2.4e-4. The grid reads twelve; before 2026-12-17 the overdamped
  // envelope was the critically damped shape at the wrong rate and read 0.708 off
  assert.ok(worst <= 16 * STEP, `worst ${worst / STEP} steps`);
});

test("an overdamped spring is slower than a critical one, and more damping does not speed it up", () => {
  const engine = create_agent_field(bytes);
  // the closed forms a third of a second in, at omega 4
  const expected = [[1, 0.38494], [2.5, 0.20833], [4, 0.14181]];
  let last = 1;
  for (const [damping, target] of expected) {
    const value = spring(engine, 4, damping)(20);
    assert.ok(Math.abs(value - target) < 2.5e-4, `damping ${damping}: ${value} against ${target}`);
    assert.ok(value < last, `damping ${damping} reached ${value} sooner than a lighter damping`);
    last = value;
  }
});

test("the springs at or below critical damping are the values they have always been", () => {
  // omega, damping, and x in steps of the coordinate at ticks 0, 1, 17, 30, 45, 60, 75, 120,
  // 240, 510: read from the build before the overdamped envelope was corrected
  // (2026-12-17), so that correction is held to leave these alone
  const pinned = [
    [8, 0, [0, 582, 107544, 108374, 2610, 75070, 120526, 128298, 10864, 36693]],
    [8, 0.25, [0, 567, 79466, 87638, 54246, 62303, 71091, 66642, 65518, 65536]],
    [48, 0.5, [0, 15528, 65514, 65536, 65536, 65536, 65536, 65536, 65536, 65536]],
    [4, 1, [0, 139, 20521, 38929, 52488, 59536, 62884, 65338, 65536, 65536]],
    [8, 1, [0, 532, 43343, 59536, 64395, 65338, 65514, 65536, 65536, 65536]],
    [16, 0.5, [0, 2122, 73116, 64161, 65706, 65518, 65537, 65536, 65536, 65536]],
  ];
  const engine = create_agent_field(bytes);
  for (const [omega, damping, steps] of pinned) {
    const at = spring(engine, omega, damping);
    assert.deepEqual([0, 1, 17, 30, 45, 60, 75, 120, 240, 510].map((tick) => Math.round(at(tick) / STEP)), steps, `omega ${omega}, damping ${damping}`);
  }
});

test("a coordinate keeps the nearest step of what was authored", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  let worst = 0;
  for (const value of [0.1, 0.2, 0.3, -0.3, 1 / 3, 0.7, 0.9, 1, 12.34, -15.98]) {
    const orb = engine.spawn({ shape: "orb", position: [value, value, value] });
    const kept = engine.observe().entities.find((entity) => entity.id === orb.lastSpawned).position.x;
    worst = Math.max(worst, Math.abs(kept - value));
  }
  // the reading is 0.40 of a step: the nearest step, never the one below
  assert.ok(worst <= 0.5 * STEP, `worst ${worst / STEP} steps`);
});

test("an orbit stays on its ellipse and closes on its start", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  const orb = engine.spawn({ shape: "orb" });
  assert.equal(engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 0, 0], radii: [2, 1], period: 240, yaw: 0 }).lastError, 0);
  let worst = 0;
  for (let tick = 0; tick < 240; tick += 1) {
    const { x, z } = engine.sampleTracks(tick)[0].value;
    worst = Math.max(worst, Math.abs((x / 2) ** 2 + z ** 2 - 1));
  }
  // the reading is 6.25e-5: four steps of the coordinate on a radius of two
  assert.ok(worst <= 1e-4, `worst ${worst}`);
  const end = engine.sampleTracks(240)[0].value;
  assert.ok(Math.abs(end.x - 2) <= STEP && Math.abs(end.z) <= STEP, `the loop ends at ${end.x}, ${end.z}`);
});

// A spline track and a periodic noise track through the public API (GM-14): what the time
// tests hold in the core, said once in the names an author uses, with the diagnostics a
// refused one is given
test("a spline track is the linear one to the bit on keys in a line, and passes a corner without stopping", () => {
  const engine = create_agent_field(bytes);
  engine.reset(35);
  const line = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625] }).lastSpawned;
  const curve = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625] }).lastSpawned;
  const keys = [[0, 0, 1, 2], [30, 0.25, 0, 2.5], [60, 0.5, -1, 3], [90, 0.75, -2, 3.5], [120, 1, -3, 4]];
  assert.equal(engine.track({ id: 1, target: line, property: "position", kind: "keys", interp: "linear", length: 120, keys }).lastError, 0);
  assert.equal(engine.track({ id: 2, target: curve, property: "position", kind: "keys", interp: "spline", length: 120, keys }).lastError, 0);
  const sample = (tick, id) => engine.sampleTracks(tick).find((track) => track.id === id);
  for (let tick = 0; tick <= 120; tick += 3) {
    assert.deepEqual(sample(tick, 2).value, sample(tick, 1).value, `tick ${tick}`);
  }
  // a corner: the linear track stops dead at the second key, the spline is already at half
  // its arriving slope and keeps it
  const corner = [[0, 0, 0, 0], [20, 1, 0, 0], [40, 1, 0, 0], [60, 0, 0, 0]];
  assert.equal(engine.track({ id: 3, target: line, property: "position", kind: "keys", interp: "linear", length: 60, keys: corner }).lastError, 0);
  assert.equal(engine.track({ id: 4, target: curve, property: "position", kind: "keys", interp: "spline", length: 60, keys: corner }).lastError, 0);
  // (the reported velocity is the difference of one tick either side, so the stop shows a tick past the key)
  assert.equal(sample(21, 3).velocity.x, 0);
  // (a velocity is reported per second: the slope of a fortieth of a unit a tick is one and a half)
  assert.ok(sample(21, 4).velocity.x > 1.2 && sample(21, 4).velocity.x < 1.6, `the spline's velocity past the corner: ${sample(21, 4).velocity.x}`);
  // the slope stands the curve off the key's value before it comes back
  assert.ok(sample(30, 4).value.x > 1 && sample(30, 4).value.x < 1.13);
  // a spline that would carry an opacity past one is refused, and says why
  const bead = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625] }).lastSpawned;
  const over = engine.track({ id: 5, target: bead, property: "opacity", kind: "keys", interp: "spline", length: 60, keys: corner });
  assert.equal(over.lastError, -5);
  const inside = engine.track({ id: 5, target: bead, property: "opacity", kind: "keys", interp: "spline", length: 60, keys: [[0, 0, 0, 0], [20, 0.8, 0, 0], [40, 0.8, 0, 0], [60, 0, 0, 0]] });
  assert.equal(inside.lastError, 0);
  // and a spline is for keys
  const off = engine.track({ id: 6, target: bead, property: "position", kind: "noise", interp: "spline", length: 120, base: [0, 0, 0], amplitude: [0.5, 0.25, 0.125], frequency: 2, octaves: 2, seed: 5 });
  assert.equal(off.lastError, -5);
});

test("a periodic noise track loops inside its noise, needs a loop of whole cycles, and is in the schema", () => {
  const engine = create_agent_field(bytes);
  engine.reset(37);
  const mote = engine.spawn({ shape: "orb", scale: [0.0625, 0.0625, 0.0625] }).lastSpawned;
  const noise = { target: mote, property: "position", base: [0, 0, 0], amplitude: [0.5, 0.25, 0.125], frequency: 2, octaves: 2, seed: 5 };
  // two cycles a second over two seconds: four cells of the lattice in a loop
  const made = engine.track({ id: 1, kind: "periodicNoise", mode: "loop", length: 120, ...noise });
  assert.equal(made.lastError, 0, JSON.stringify(made.diagnostics));
  assert.deepEqual(made.diagnostics, []);
  const sample = (tick) => engine.sampleTracks(tick).find((track) => track.id === 1);
  // every loop is the same loop, and the step over the seam is a step of the loop
  for (const tick of [0, 1, 59, 119]) assert.deepEqual(sample(tick + 120).value, sample(tick).value);
  let largest = 0;
  for (let tick = 1; tick < 119; tick += 1) largest = Math.max(largest, stepBetween(sample(tick + 1).value, sample(tick).value));
  assert.ok(stepBetween(sample(0).value, sample(119).value) <= largest);
  // a hundred ticks is a cycle and two thirds: refused, and the diagnostic names the rule
  const short = engine.track({ id: 2, kind: "periodicNoise", mode: "loop", length: 100, ...noise });
  assert.equal(short.lastError, -5);
  assert.equal(short.diagnostics[0].code, "AF202");
  assert.equal(short.diagnostics[0].param, "frequency");
  assert.match(short.diagnostics[0].message, /a periodicNoise track in loop mode holds a whole number of cycles/);
  // not for a track that clamps
  const clamped = engine.track({ id: 2, kind: "periodicNoise", mode: "clamp", length: 120, ...noise });
  assert.equal(clamped.lastError, -5);
  // the faded noise takes any length
  assert.equal(engine.track({ id: 2, kind: "noise", mode: "loop", length: 100, ...noise }).lastError, 0);
  // and both are in the schema an agent reads
  const track = engine.apiSchema().find((entry) => entry.name === "track");
  assert.ok(track.params.find((param) => param.name === "kind").choices.includes("periodicNoise"));
  assert.ok(track.params.find((param) => param.name === "interp").choices.includes("spline"));
});

function stepBetween(a, b) {
  return Math.abs(a.x - b.x) + Math.abs(a.y - b.y) + Math.abs(a.z - b.z);
}
