import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, near } from "./helpers.mjs";

// A rotation's keys have two more ways to go from one to the next, both opt-in and both the short way round:
// `shortest` takes each component the shortest angular step (the keys are unwrapped once, when the track is set)
// and `slerp` takes the whole orientation along the shortest arc. Whatever a track evaluates is hashed, so
// `slerp` is integer fixed-point arithmetic throughout. A rotation's reported velocity is the difference taken
// the short way round, so a track that turns a whole circle reads one speed across its loop seam.

const TAU = 2 * Math.PI;
const degrees = (angle) => (angle * Math.PI) / 180;
const trackOf = (engine, tick, id) => engine.sampleTracks(tick).find((track) => track.id === id);
const fresh = (engine, id, extra) => {
  engine.reset(7);
  const target = engine.spawn({ shape: "orb", position: [0, 0, 0] }).lastSpawned;
  const result = engine.track({ id, target, property: "rotation", kind: "keys", length: 60, keys: [[0, 0, 0, 0], [60, 0, 0, 0]], ...extra });
  return { target, result };
};
// the quaternion of Euler angles in the engine's order: z, then x, then y
const quaternion = ([x, y, z]) => {
  const half = [x / 2, y / 2, z / 2];
  const c = half.map(Math.cos);
  const s = half.map(Math.sin);
  const qx = [c[0], s[0], 0, 0];
  const qy = [c[1], 0, s[1], 0];
  const qz = [c[2], 0, 0, s[2]];
  const mul = (a, b) => [
    a[0] * b[0] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3],
    a[0] * b[1] + a[1] * b[0] + a[2] * b[3] - a[3] * b[2],
    a[0] * b[2] - a[1] * b[3] + a[2] * b[0] + a[3] * b[1],
    a[0] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[0],
  ];
  return mul(mul(qy, qx), qz);
};
const turnBetween = (a, b) => 2 * Math.acos(Math.min(1, Math.abs(a.reduce((sum, value, index) => sum + value * b[index], 0))));

test("linear and smooth are what they were; shortest takes each component the short way and does not jump at a key", () => {
  const engine = create_agent_field(bytes);
  const { target } = fresh(engine, 1, { keys: [[0, 0.2, 3.0, -0.4], [60, 0.2, -3.0, -0.4]] });
  const half = Math.PI;
  assert.ok(near(trackOf(engine, 30, 1).value.y, 0, 1e-5), "linear goes through zero, the long way");
  assert.equal(engine.track({ id: 1, target, property: "rotation", kind: "keys", interp: "shortest", length: 60, keys: [[0, 0.2, 3.0, -0.4], [60, 0.2, -3.0, -0.4]] }).lastError, 0);
  // halfway it has turned the half of the short step, and it lands on the angle nearest its key
  assert.ok(near(trackOf(engine, 30, 1).value.y, 3.0 + (TAU - 6.0) / 2, 2e-5));
  assert.ok(Math.abs(trackOf(engine, 30, 1).value.y - half) < 0.002);
  assert.ok(near(trackOf(engine, 60, 1).value.y, -3.0 + TAU, 2e-5));
  // the other two components are carried as they are
  assert.ok(near(trackOf(engine, 30, 1).value.x, 0.2, 1e-5));
  assert.ok(near(trackOf(engine, 30, 1).value.z, -0.4, 1e-5));
  // the plan carries it: the entity is turned through pi
  const draw = engine.renderAt(30).draws.find((entry) => entry.id === target);
  assert.ok(Math.abs(draw.rotation.y - half) < 0.002);
  // back the other way from the key it came to read: no jump at the key in the middle
  assert.equal(engine.track({ id: 2, target, property: "rotation", kind: "keys", interp: "shortest", length: 20, keys: [[0, 0, 3.0, 0], [10, 0, -3.0, 0], [20, 0, 3.0, 0]] }).lastError, 0);
  const landed = -3.0 + TAU;
  assert.ok(near(trackOf(engine, 10, 2).value.y, landed, 2e-5));
  assert.ok(near(trackOf(engine, 11, 2).value.y, landed + (3.0 - landed) / 10, 2e-5));
  assert.ok(near(trackOf(engine, 15, 2).value.y, landed + (3.0 - landed) / 2, 2e-5));
  assert.ok(near(trackOf(engine, 20, 2).value.y, 3.0, 2e-5));
  // a whole turn is no turn: the shortest way from an angle to itself is to stand still
  assert.equal(engine.track({ id: 3, target, property: "rotation", kind: "keys", interp: "shortest", length: 60, keys: [[0, 0, 0, 0], [60, 0, 0, TAU]] }).lastError, 0);
  assert.ok(near(trackOf(engine, 30, 3).value.z, 0, 2e-4));
});

test("what a shortest key comes to read has to stay inside the rotation's range", () => {
  const engine = create_agent_field(bytes);
  const { target } = fresh(engine, 1, {});
  // from 15.9 the nearest reading of 12.5 is 12.5 + a whole turn, past the 16 a rotation may reach
  const refused = engine.track({ id: 1, target, property: "rotation", kind: "keys", interp: "shortest", length: 10, keys: [[0, 0, 15.9, 0], [10, 0, 12.5, 0]] });
  assert.equal(refused.lastError, -5);
  // read as an angle that may turn many times, it is in range
  assert.equal(engine.track({ id: 1, target, property: "rotation", kind: "keys", interp: "shortest", angles: true, length: 10, keys: [[0, 0, 15.9, 0], [10, 0, 12.5, 0]] }).lastError, 0);
  assert.ok(near(trackOf(engine, 10, 1).value.y, 12.5 + TAU, 2e-4));
});

test("slerp walks the shortest arc at one angular speed, in integer arithmetic", () => {
  const engine = create_agent_field(bytes);
  const { target } = fresh(engine, 1, { interp: "slerp", keys: [[0, 0, 0, 0], [60, 0, 0, degrees(350)]] });
  // 350 degrees is 10 short of a whole turn: halfway is 5 degrees back
  assert.ok(Math.abs(trackOf(engine, 30, 1).value.z - degrees(-5)) < 0.0005);
  // halfway to a half turn about y is a quarter turn
  assert.equal(engine.track({ id: 2, target, property: "rotation", kind: "keys", interp: "slerp", length: 60, keys: [[0, 0, 0, 0], [60, 0, degrees(180), 0]] }).lastError, 0);
  const quarter = trackOf(engine, 30, 2).value;
  assert.ok(Math.abs(quarter.y - degrees(90)) < 0.001 && Math.abs(quarter.x) < 0.001 && Math.abs(quarter.z) < 0.001);
  // two orientations nothing alike: every tenth of the way turns through the same angle
  const from = [degrees(20), degrees(-70), degrees(160)];
  const to = [degrees(-110), degrees(40), degrees(-30)];
  assert.equal(engine.track({ id: 3, target, property: "rotation", kind: "keys", interp: "slerp", length: 120, keys: [[0, ...from], [120, ...to]] }).lastError, 0);
  const facing = [0, ...Array.from({ length: 12 }, (_, index) => (index + 1) * 10)].map((tick) => {
    const value = trackOf(engine, tick, 3).value;
    return quaternion([value.x, value.y, value.z]);
  });
  const steps = facing.slice(1).map((quat, index) => turnBetween(facing[index], quat));
  const whole = turnBetween(quaternion(from), quaternion(to));
  for (const step of steps) assert.ok(Math.abs(step / whole - 1 / 12) < 0.02 / 12, `a tenth of the arc reads ${(step / whole * 12).toFixed(4)} of it`);
  // the ends are the ends, and every value is an angle in (-pi, pi]
  for (const [tick, expected] of [[0, from], [120, to]]) {
    const value = trackOf(engine, tick, 3).value;
    for (const [got, want] of [[value.x, expected[0]], [value.y, expected[1]], [value.z, expected[2]]]) {
      const gap = Math.abs(got - want);
      assert.ok(Math.min(gap, TAU - gap) < 0.002);
    }
  }
  for (let tick = 0; tick <= 120; tick += 1) {
    const value = trackOf(engine, tick, 3).value;
    for (const got of [value.x, value.y, value.z]) assert.ok(got > -Math.PI - 1e-6 && got <= Math.PI + 1e-6);
  }
  // and it is the same on every run: two engines with nothing but this track plan the same frame
  const scene = () => {
    const freshEngine = create_agent_field(bytes);
    fresh(freshEngine, 3, { interp: "slerp", length: 120, keys: [[0, ...from], [120, ...to]] });
    return freshEngine;
  };
  assert.equal(scene().renderAt(37).hashHex, scene().renderAt(37).hashHex);
});

test("the short ways are for the keys of a rotation, and slerp is for absolute tracks", () => {
  const engine = create_agent_field(bytes);
  const { target } = fresh(engine, 1, {});
  const codes = (result) => [result.lastError, result.diagnostics.map((entry) => entry.code).join(",")];
  assert.deepEqual(codes(engine.track({ id: 1, target, property: "rotation", kind: "keys", interp: "slerp", relative: true, length: 60, keys: [[0, 0, 0, 0], [60, 0, 0, 1]] })), [-5, "AF200"]);
  assert.deepEqual(codes(engine.track({ id: 1, target, property: "position", kind: "keys", interp: "shortest", length: 60, keys: [[0, 0, 0, 0], [60, 1, 0, 0]] })), [-5, "AF200"]);
  assert.deepEqual(codes(engine.track({ id: 1, target, property: "rotation", kind: "orbit", interp: "slerp", length: 60, centre: [0, 0, 0], radii: [1, 1], period: 60 })), [-5, "AF200"]);
  // a name that is no interpolation is a parameter outside its choices
  const named = engine.track({ id: 1, target, property: "rotation", kind: "keys", interp: "zzz", length: 60, keys: [[0, 0, 0, 0], [60, 0, 0, 1]] });
  assert.deepEqual(codes(named), [-5, "AF202"]);
  assert.match(named.diagnostics[0].message, /interp must be one of linear, smooth, shortest, slerp, hold, ease, spline; got zzz/);
});

test("a rotation's velocity is taken the short way round, so a full circle reads one speed across its seam", () => {
  const engine = create_agent_field(bytes);
  const { target } = fresh(engine, 1, { angles: true, mode: "loop", length: 240, keys: [[0, 0, 0, 0], [240, 0, 0, TAU]] });
  const expected = (TAU / 240) * 60;
  for (const tick of [0, 1, 120, 239, 240, 241, 480]) {
    const speed = trackOf(engine, tick, 1).velocity.z;
    assert.ok(Math.abs(speed / expected - 1) < 0.05, `tick ${tick}: ${speed} against ${expected}`);
  }
  // a place is not an angle: its speed is the plain difference
  assert.equal(engine.track({ id: 2, target, property: "position", kind: "keys", mode: "loop", length: 60, keys: [[0, 0, 0, 0], [60, 2, 0, 0]] }).lastError, 0);
  // across the seam the loop comes back two units: the difference is the jump it makes
  assert.ok(near(trackOf(engine, 0, 2).velocity.x, -58, 0.5));
  assert.ok(near(trackOf(engine, 30, 2).velocity.x, 2, 0.05));
});
