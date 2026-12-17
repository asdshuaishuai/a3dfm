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
