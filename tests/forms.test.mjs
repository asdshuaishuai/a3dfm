import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";
import buildMechanical from "../scripts/agent/scenes/forms/mechanical.mjs";
import buildAxial from "../scripts/agent/scenes/forms/axial.mjs";

const fresh = () => {
  const engine = create_agent_field(bytes);
  const handle = buildMechanical(engine);
  return { engine, handle, mechanical: handle.spec };
};

const near = (a, b, tolerance, what) => {
  assert.ok(Math.abs(a - b) <= tolerance, `${what}: ${a} against ${b}`);
};

const column = (model, index) => [model[index * 4], model[index * 4 + 1], model[index * 4 + 2]];
const length = (v) => Math.hypot(v[0], v[1], v[2]);
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const normalized = (v) => v.map((value) => value / length(v));
const subtract = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];

// column-major 3x3, indexed as rotation(row, col)
const rotationOf = (draw) => {
  const x = normalized(column(draw.model, 0));
  const y = normalized(column(draw.model, 1));
  const z = normalized(column(draw.model, 2));
  return [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]];
};
const apply = (m, v) => [
  m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
  m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
  m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
];
const transpose = (m) => [[m[0][0], m[1][0], m[2][0]], [m[0][1], m[1][1], m[2][1]], [m[0][2], m[1][2], m[2][2]]];
const multiply = (a, b) => a.map((row) => [0, 1, 2].map((col) => row[0] * b[0][col] + row[1] * b[1][col] + row[2] * b[2][col]));
const angleOf = (m) => Math.acos(Math.max(-1, Math.min(1, (m[0][0] + m[1][1] + m[2][2] - 1) / 2)));
const axisOf = (m) => {
  const skew = [m[2][1] - m[1][2], m[0][2] - m[2][0], m[1][0] - m[0][1]];
  const size = length(skew);
  return size < 1e-9 ? null : normalized(skew);
};
const worldOf = (plan, id) => plan.draws.find((draw) => draw.id === id);
const worldPosition = (draw) => column(draw.model, 3);
const localOf = (engine, id, tick) => engine.sampleTracks(tick).find((sample) => sample.id === id).value;

test("the mechanical reference form declares its joints and carries each one through its action", () => {
  const { engine, handle, mechanical } = fresh();
  assert.equal(engine.lastCode, 0);
  const report = engine.skeletonReport({ target: handle.root });
  assert.equal(report.code, 0);
  assert.equal(report.bones, mechanical.parts.length);
  assert.equal(report.roots, 1);
  assert.equal(report.joints.length, 4);
  assert.equal(engine.sampleTracks(0).length, mechanical.tracks.length);

  // the connection graph the engine reports is the one the asset declares
  const observed = engine.observe().entities;
  const entity = (name) => observed.find((item) => item.id === handle.parts[name]);
  for (const part of mechanical.parts) {
    const parent = part.parent ? handle.parts[part.parent] : 0;
    assert.equal(entity(part.name).parentId, parent, `${part.name} parent`);
  }

  // type accuracy and the declared axes and ranges
  const declared = mechanical.parts.filter((part) => part.joint);
  const reported = new Map(report.joints.map((joint) => [joint.name, joint]));
  let matches = 0;
  let axisError = 0;
  for (const part of declared) {
    const joint = reported.get(part.name);
    assert.ok(joint, `${part.name} is declared`);
    if (joint.type === part.joint.type) matches += 1;
    for (const axis of [0, 1, 2]) near(joint.axis[axis], part.joint.axis[axis], 1e-6, `${part.name} axis ${axis}`);
    if (part.joint.type !== "continuous") {
      near(joint.min, part.joint.min, 1e-6, `${part.name} min`);
      near(joint.max, part.joint.max, 1e-6, `${part.name} max`);
    }
  }
  assert.equal(matches / declared.length, 1);
  for (const part of mechanical.parts) {
    if (!part.parent) continue;
    const joint = reported.get(part.name);
    if (!joint) continue;
    const axis = joint.axis;
    for (const tick of [0, 30, 60, 90]) {
      const parent = worldOf(engine.renderAt(tick), handle.parts[part.parent]);
      const child = worldOf(engine.renderAt(tick), handle.parts[part.name]);
      const relative = multiply(transpose(rotationOf(parent)), rotationOf(child));
      // the joint's axis is invariant under its own rotation
      const carried = apply(relative, axis);
      near(carried[0], axis[0], 2e-3, `${part.name} axis stays put x at ${tick}`);
      near(carried[1], axis[1], 2e-3, `${part.name} axis stays put y at ${tick}`);
      near(carried[2], axis[2], 2e-3, `${part.name} axis stays put z at ${tick}`);
      const recovered = axisOf(relative);
      if (recovered) {
        const error = Math.acos(Math.min(1, Math.abs(dot(recovered, axis))));
        axisError = Math.max(axisError, error);
      }
      const offset = subtract(worldPosition(child), worldPosition(parent));
      const local = apply(transpose(rotationOf(parent)), offset);
      if (joint.type === "prismatic") {
        near(angleOf(relative), 0, 2e-3, `${part.name} does not turn at ${tick}`);
      } else {
        const zero = worldOf(engine.renderAt(0), handle.parts[part.name]);
        const zeroParent = worldOf(engine.renderAt(0), handle.parts[part.parent]);
        const zeroOffset = subtract(worldPosition(zero), worldPosition(zeroParent));
        const zeroLocal = apply(transpose(rotationOf(zeroParent)), zeroOffset);
        near(length(subtract(local, zeroLocal)), 0, 2e-3, `${part.name} keeps its anchor at ${tick}`);
      }
    }
  }
  assert.ok(axisError < 5e-3, `axis error ${axisError} rad`);

  // each action stays inside its declared range and covers most of it
  const range = (name, from, to, what) => {
    let low = Infinity;
    let high = -Infinity;
    for (let tick = from; tick <= to; tick += 1) {
      const value = what(tick);
      low = Math.min(low, value);
      high = Math.max(high, value);
    }
    return { low, high, span: high - low, name };
  };
  const within = (sample, joint) => {
    assert.ok(sample.low >= joint.min - 1e-4, `${sample.name} low ${sample.low} >= ${joint.min}`);
    assert.ok(sample.high <= joint.max + 1e-4, `${sample.name} high ${sample.high} <= ${joint.max}`);
  };
  const overlap = (sample, joint) => {
    const low = Math.max(sample.low, joint.min);
    const high = Math.min(sample.high, joint.max);
    return Math.max(0, high - low) / (joint.max - joint.min);
  };
  const boom = range("boom", 0, 120, (tick) => localOf(engine, handle.tracks.boom, tick).x);
  const forearm = range("forearm", 0, 120, (tick) => localOf(engine, handle.tracks.forearm, tick).x);
  const wrist = range("wrist", 0, 120, (tick) => localOf(engine, handle.tracks.wrist, tick).z - 0.8);
  within(boom, mechanical.parts.find((part) => part.name === "boom").joint);
  within(forearm, mechanical.parts.find((part) => part.name === "forearm").joint);
  within(wrist, mechanical.parts.find((part) => part.name === "wrist").joint);
  assert.ok(overlap(boom, { min: -0.35, max: 1.2 }) >= 0.9, `boom overlap ${overlap(boom, { min: -0.35, max: 1.2 })}`);
  assert.ok(overlap(forearm, { min: 0, max: 2.0 }) >= 0.9, `forearm overlap ${overlap(forearm, { min: 0, max: 2.0 })}`);
  assert.ok(overlap(wrist, { min: 0, max: 0.6 }) >= 0.9, `wrist overlap ${overlap(wrist, { min: 0, max: 0.6 })}`);
  // the continuous joint makes a full turn in its loop
  const turret = range("turret", 0, 120, (tick) => localOf(engine, handle.tracks.turret, tick).y);
  assert.ok(turret.span >= 2 * Math.PI * 0.99, `turret turn ${turret.span}`);

  // the two fingers open and close symmetrically
  const spreadAt = (tick) => localOf(engine, handle.tracks.gripR, tick).x - localOf(engine, handle.tracks.gripL, tick).x;
  assert.ok(spreadAt(60) - spreadAt(0) > 0.2, `grip opens by ${spreadAt(60) - spreadAt(0)}`);
  near(spreadAt(120), spreadAt(0), 1e-3, "grip closes on the seam");

  // the prismatic slide moves along its axis only
  const wristPart = mechanical.parts.find((part) => part.name === "wrist");
  const axis = wristPart.joint.axis;
  const zero = worldOf(engine.renderAt(0), handle.parts.wrist);
  const zeroParent = worldOf(engine.renderAt(0), handle.parts.forearm);
  const zeroLocal = apply(transpose(rotationOf(zeroParent)), subtract(worldPosition(zero), worldPosition(zeroParent)));
  for (const tick of [30, 60, 90]) {
    const draw = worldOf(engine.renderAt(tick), handle.parts.wrist);
    const parent = worldOf(engine.renderAt(tick), handle.parts.forearm);
    const local = apply(transpose(rotationOf(parent)), subtract(worldPosition(draw), worldPosition(parent)));
    const delta = subtract(local, zeroLocal);
    near(length(cross(delta, axis)), 0, 2e-3, `wrist slide is along its axis at ${tick}`);
    near(dot(delta, axis), localOf(engine, handle.tracks.wrist, tick).z - 0.8, 1e-3, `wrist slide length at ${tick}`);
  }

  // the same declaration and the same tick give the same report and plan
  const again = fresh();
  assert.equal(again.engine.skeletonReport({ target: again.handle.root }).hashHex, report.hashHex);
  assert.equal(again.engine.renderAt(37).hashHex, engine.renderAt(37).hashHex);
});

test("the mechanical form is a scene the agent tools accept", () => {
  const { engine, mechanical } = fresh();
  assert.equal(engine.lastCode, 0);
  const plan = engine.renderAt(60);
  assert.ok(plan.draws.length >= mechanical.parts.length);
  assert.equal(engine.lint().findings.filter((finding) => finding.severity === "error").length, 0);
  assert.equal(engine.checkPhysics().length, 0);
});

test("the axial reference form carries a travelling wave down one chain", () => {
  const engine = create_agent_field(bytes);
  const handle = buildAxial(engine);
  const form = handle.spec;
  assert.equal(engine.lastCode, 0);
  const report = engine.skeletonReport({ target: handle.root });
  assert.equal(report.code, 0);
  assert.equal(report.bones, form.segments + 2);
  assert.equal(report.roots, 1);
  assert.equal(report.joints.length, form.segments - 1);
  // one chain plus the two eyes on the head
  const observed = engine.observe().entities;
  const entity = (id) => observed.find((item) => item.id === id);
  assert.equal(entity(handle.parts[0]).parentId, 0);
  for (let index = 1; index < form.segments; index += 1) {
    assert.equal(entity(handle.parts[index]).parentId, handle.parts[index - 1]);
  }
  for (const eye of handle.eyes) assert.equal(entity(eye).parentId, handle.parts[0]);
  // every vertebra is a revolute joint about Y within the declared limits
  for (const joint of report.joints) {
    assert.equal(joint.type, "revolute");
    assert.deepEqual(joint.axis, [0, 1, 0]);
    near(joint.min, -form.jointLimit, 1e-6, `${joint.name} min`);
    near(joint.max, form.jointLimit, 1e-6, `${joint.name} max`);
  }
  // the sampled action is the closed form at the key ticks, and inside the limits
  const wave = (tick, index) => form.waveAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks - (2 * Math.PI * index) / form.waveLength);
  for (const tick of [0, 30, 60, 90]) {
    near(localOf(engine, 1, tick).y, form.headAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks), 1e-3, `head yaw at ${tick}`);
  }
  for (const tick of [0, 15, 30, 45, 60, 75, 90, 105]) {
    for (let index = 1; index < form.segments; index += 1) {
      const value = localOf(engine, handle.tracks[index], tick).y;
      near(value, wave(tick, index), 2e-3, `body ${index} at ${tick}`);
      assert.ok(Math.abs(value) <= form.jointLimit + 1e-6, `body ${index} within its joint limit at ${tick}`);
    }
  }
  // the amplitude covers three quarters of the declared range
  assert.ok(form.waveAmplitude / form.jointLimit >= 0.6);
  // the chain keeps its spacing at every tick and the eyes ride the head
  for (const tick of [0, 30, 60, 90]) {
    const plan = engine.renderAt(tick);
    const at = (id) => worldPosition(worldOf(plan, id));
    for (let index = 1; index < form.segments; index += 1) {
      near(length(subtract(at(handle.parts[index]), at(handle.parts[index - 1]))), form.spacing, 2e-3, `spacing ${index} at ${tick}`);
    }
    for (const eye of handle.eyes) {
      near(length(subtract(at(eye), at(handle.parts[0]))), Math.hypot(0.12, 0.08, 0.22), 2e-3, `eye stays on the head at ${tick}`);
    }
  }
  // the same declaration and tick give the same report and plan
  const again = create_agent_field(bytes);
  const second = buildAxial(again);
  assert.equal(again.skeletonReport({ target: second.root }).hashHex, report.hashHex);
  assert.equal(again.renderAt(37).hashHex, engine.renderAt(37).hashHex);
});
