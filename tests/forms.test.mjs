import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";
import buildMechanical from "../scripts/agent/scenes/forms/mechanical.mjs";
import buildAxial from "../scripts/agent/scenes/forms/axial.mjs";
import buildMultiLeg from "../scripts/agent/scenes/forms/multileg.mjs";
import buildHumanoid from "../scripts/agent/scenes/forms/humanoid.mjs";
import buildWinged from "../scripts/agent/scenes/forms/winged.mjs";
import buildCentaur from "../scripts/agent/scenes/forms/mixedlimbs.mjs";
import buildPlant from "../scripts/agent/scenes/forms/plant.mjs";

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
  assert.equal(report.joints.length, 5);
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
      } else if (joint.type !== "screw") {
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

  // the screw joint turns and rises by its pitch: one full turn is `pitch` units
  const jack = mechanical.parts.find((part) => part.name === "jack");
  const jackJoint = reported.get("jack");
  assert.equal(jackJoint.type, "screw");
  near(jackJoint.pitch, jack.joint.pitch, 1e-6, "screw pitch");
  const jackTurn = range("jack", 0, 120, (tick) => localOf(engine, handle.tracks.jack_rotation, tick).y);
  within(jackTurn, jack.joint);
  for (const tick of [30, 60, 90]) {
    const angle = localOf(engine, handle.tracks.jack_rotation, tick).y;
    const rise = localOf(engine, handle.tracks.jack_position, tick).y - 0.55;
    near(rise, jackJoint.pitch * angle / (2 * Math.PI), 1e-3, `screw lead at ${tick}`);
  }
  const screwAt = (id) => worldOf(engine.renderAt(15), id);
  const screwRelative = multiply(transpose(rotationOf(screwAt(handle.parts.base))), rotationOf(screwAt(handle.parts.jack)));
  const screwAxis = axisOf(screwRelative);
  assert.ok(screwAxis, "the screw turns at a quarter turn");
  near(Math.abs(dot(screwAxis, jack.joint.axis)), 1, 5e-3, "screw axis");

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

test("the multi-legged reference form plants each foot on its closed-form gait target", () => {
  const engine = create_agent_field(bytes);
  const handle = buildMultiLeg(engine);
  const form = handle.spec;
  assert.equal(engine.lastCode, 0);
  const report = engine.skeletonReport({ target: handle.root });
  assert.equal(report.code, 0);
  assert.equal(report.bones, 16);
  assert.equal(report.roots, 1);
  assert.equal(report.joints.length, 11);
  // the trunk and the four legs keep the parents the asset declares
  const observed = engine.observe().entities;
  const entity = (id) => observed.find((item) => item.id === id);
  const expectedParents = {
    torso: 0,
    head: "torso",
    tail1: "torso",
    tail2: "tail1",
    fl_hip: "torso", fl_knee: "fl_hip", fl_foot: "fl_knee",
    fr_hip: "torso", fr_knee: "fr_hip", fr_foot: "fr_knee",
    bl_hip: "torso", bl_knee: "bl_hip", bl_foot: "bl_knee",
    br_hip: "torso", br_knee: "br_hip", br_foot: "br_knee",
  };
  for (const [name, parent] of Object.entries(expectedParents)) {
    assert.equal(entity(handle.parts[name]).parentId, parent === 0 ? 0 : handle.parts[parent], `${name} parent`);
  }
  const reported = new Map(report.joints.map((joint) => [joint.name, joint]));
  for (const [name, joint] of Object.entries({ head: [1, 0, 0], tail1: [0, 1, 0], tail2: [0, 1, 0] })) {
    const item = reported.get(name);
    assert.equal(item.type, "revolute");
    assert.deepEqual(item.axis, joint);
  }
  for (const leg of ["fl", "fr", "bl", "br"]) {
    for (const [suffix, limits] of [["hip", form.jointLimits.hip], ["knee", form.jointLimits.knee]]) {
      const joint = reported.get(`${leg}_${suffix}`);
      assert.equal(joint.type, "revolute");
      assert.deepEqual(joint.axis, [1, 0, 0]);
      near(joint.min, limits.min, 1e-6, `${leg}_${suffix} min`);
      near(joint.max, limits.max, 1e-6, `${leg}_${suffix} max`);
    }
  }
  // the gait the asset promises, written once here and nowhere in the engine
  const target = (leg, tick) => {
    const side = leg[1] === "l" ? -1 : 1;
    const end = leg[0] === "f" ? 1 : -1;
    const phase = (((tick / form.loopTicks) % 1) + form.phases[leg]) % 1;
    return [
      side * form.hipHalfWidth,
      form.ankleY + form.lift * Math.max(0, -Math.sin(2 * Math.PI * phase)),
      end * form.hipHalfLength + form.stride * Math.cos(2 * Math.PI * phase),
    ];
  };
  const footAt = (leg, tick) => {
    const plan = engine.renderAt(tick);
    const foot = worldOf(plan, handle.parts[`${leg}_foot`]);
    return worldPosition(foot);
  };
  for (const tick of [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110]) {
    for (const leg of ["fl", "fr", "bl", "br"]) {
      const want = target(leg, tick);
      const got = footAt(leg, tick);
      for (const axis of [0, 1, 2]) near(got[axis], want[axis], 2e-3, `${leg} foot ${axis} at ${tick}`);
      assert.ok(got[1] >= form.ankleY - 1e-3 && got[1] <= form.ankleY + form.lift + 1e-3, `${leg} foot height at ${tick}`);
    }
  }
  // between two keys the baked angles interpolate; the foot stays near the arc
  for (const leg of ["fl", "fr", "bl", "br"]) {
    const want = target(leg, 5);
    const got = footAt(leg, 5);
    near(length(subtract(got, want)), 0, 5e-2, `${leg} foot between keys`);
  }
  // diagonal pairs are in phase, the other diagonal is half a cycle away
  const offsetAt = (leg, tick) => {
    const side = leg[1] === "l" ? -1 : 1;
    const end = leg[0] === "f" ? 1 : -1;
    const foot = footAt(leg, tick);
    return [foot[0] - side * form.hipHalfWidth, foot[1] - form.ankleY, foot[2] - end * form.hipHalfLength];
  };
  near(length(subtract(offsetAt("fl", 0), offsetAt("br", 0))), 0, 1e-3, "fl and br are the same phase");
  near(length(subtract(offsetAt("fr", 0), offsetAt("bl", 0))), 0, 1e-3, "fr and bl are the same phase");
  near(offsetAt("fl", 0)[2] - offsetAt("fr", 0)[2], 2 * form.stride, 2e-3, "the two diagonals are half a cycle apart");
  // the swing foot is lifted at a quarter after the stance
  near(footAt("fl", 90)[1], form.ankleY + form.lift, 2e-3, "swing lift");
  near(footAt("fl", 30)[1], form.ankleY, 2e-3, "stance height");
  // the same declaration and tick give the same report and plan
  const again = create_agent_field(bytes);
  const second = buildMultiLeg(again);
  assert.equal(again.skeletonReport({ target: second.root }).hashHex, report.hashHex);
  assert.equal(again.renderAt(37).hashHex, engine.renderAt(37).hashHex);
});

test("the humanoid reference form plants its feet and counter-swings its arms", () => {
  const engine = create_agent_field(bytes);
  const handle = buildHumanoid(engine);
  const form = handle.spec;
  assert.equal(engine.lastCode, 0);
  const report = engine.skeletonReport({ target: handle.root });
  assert.equal(report.code, 0);
  assert.equal(report.bones, 15);
  assert.equal(report.roots, 1);
  assert.equal(report.joints.length, 9);
  const observed = engine.observe().entities;
  const entity = (id) => observed.find((item) => item.id === id);
  const expectedParents = {
    pelvis: 0, torso: "pelvis", head: "torso",
    l_shoulder: "torso", l_elbow: "l_shoulder", l_hand: "l_elbow",
    r_shoulder: "torso", r_elbow: "r_shoulder", r_hand: "r_elbow",
    l_hip: "pelvis", l_knee: "l_hip", l_foot: "l_knee",
    r_hip: "pelvis", r_knee: "r_hip", r_foot: "r_knee",
  };
  for (const [name, parent] of Object.entries(expectedParents)) {
    assert.equal(entity(handle.parts[name]).parentId, parent === 0 ? 0 : handle.parts[parent], `${name} parent`);
  }
  const reported = new Map(report.joints.map((joint) => [joint.name, joint]));
  const limitsOf = (name) => ({ head: form.jointLimits.neck, l_shoulder: form.jointLimits.shoulder, r_shoulder: form.jointLimits.shoulder, l_elbow: form.jointLimits.elbow, r_elbow: form.jointLimits.elbow, l_hip: form.jointLimits.hip, r_hip: form.jointLimits.hip, l_knee: form.jointLimits.knee, r_knee: form.jointLimits.knee })[name];
  for (const name of ["head", "l_shoulder", "r_shoulder", "l_elbow", "r_elbow", "l_hip", "r_hip", "l_knee", "r_knee"]) {
    const joint = reported.get(name);
    assert.equal(joint.type, "revolute");
    assert.deepEqual(joint.axis, [1, 0, 0]);
    near(joint.min, limitsOf(name).min, 1e-6, `${name} min`);
    near(joint.max, limitsOf(name).max, 1e-6, `${name} max`);
  }
  // the pelvis bob is the root's position track, and the feet follow their closed form
  const pelvisAt = (tick) => form.pelvisY + form.bob * Math.sin((4 * Math.PI * tick) / form.loopTicks);
  const target = (side, tick) => {
    const phase = (((tick / form.loopTicks) % 1) + form.footPhase[side]) % 1;
    return [
      side === "l" ? -form.hipX : form.hipX,
      form.ankleY + form.lift * Math.max(0, -Math.sin(2 * Math.PI * phase)),
      form.stride * Math.cos(2 * Math.PI * phase),
    ];
  };
  for (const tick of [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110]) {
    const plan = engine.renderAt(tick);
    near(worldPosition(worldOf(plan, handle.parts.pelvis))[1], pelvisAt(tick), 2e-3, `pelvis bob at ${tick}`);
    for (const side of ["l", "r"]) {
      const got = worldPosition(worldOf(plan, handle.parts[`${side}_foot`]));
      const want = target(side, tick);
      for (const axis of [0, 1, 2]) near(got[axis], want[axis], 2e-3, `${side} foot ${axis} at ${tick}`);
    }
  }
  for (const side of ["l", "r"]) {
    const got = (tick) => {
      const plan = engine.renderAt(tick);
      return worldPosition(worldOf(plan, handle.parts[`${side}_foot`]));
    };
    near(length(subtract(got(5), target(side, 5))), 0, 5e-2, `${side} foot between keys`);
  }
  // the legs are opposite each other, and the arms counter-swing the same-side leg
  const pelvisAt0 = worldPosition(worldOf(engine.renderAt(0), handle.parts.pelvis))[1];
  assert.ok(Math.abs(pelvisAt0 - pelvisAt(0)) < 2e-3);
  const footZ = (side, tick) => worldPosition(worldOf(engine.renderAt(tick), handle.parts[`${side}_foot`]))[2];
  near(footZ("l", 0) - footZ("r", 0), 2 * form.stride, 2e-3, "the two feet are half a cycle apart");
  for (const tick of [0, 15, 30, 45, 60]) {
    const left = localOf(engine, handle.tracks.l_shoulder, tick).x;
    const right = localOf(engine, handle.tracks.r_shoulder, tick).x;
    near(left + right, 0, 2e-3, `arms counter-swing at ${tick}`);
    assert.ok(Math.abs(left) <= form.jointLimits.shoulder.max + 1e-6);
    assert.ok(Math.abs(right) <= form.jointLimits.shoulder.max + 1e-6);
  }
  near(localOf(engine, handle.tracks.head, 0).x, 0.06, 1e-3, "head nod up");
  near(localOf(engine, handle.tracks.head, 60).x, -0.06, 1e-3, "head nod down");
  // the same declaration and tick give the same report and plan
  const again = create_agent_field(bytes);
  const second = buildHumanoid(again);
  assert.equal(again.skeletonReport({ target: second.root }).hashHex, report.hashHex);
  assert.equal(again.renderAt(37).hashHex, engine.renderAt(37).hashHex);
});

test("the winged reference form flaps two mirrored three-bone wings", () => {
  const engine = create_agent_field(bytes);
  const handle = buildWinged(engine);
  const form = handle.spec;
  assert.equal(engine.lastCode, 0);
  const report = engine.skeletonReport({ target: handle.root });
  assert.equal(report.code, 0);
  assert.equal(report.bones, 9);
  assert.equal(report.roots, 1);
  assert.equal(report.joints.length, 6);
  const observed = engine.observe().entities;
  const entity = (id) => observed.find((item) => item.id === id);
  const expectedParents = {
    body: 0, head: "body", tail: "body",
    l_shoulder: "body", l_elbow: "l_shoulder", l_tip: "l_elbow",
    r_shoulder: "body", r_elbow: "r_shoulder", r_tip: "r_elbow",
  };
  for (const [name, parent] of Object.entries(expectedParents)) {
    assert.equal(entity(handle.parts[name]).parentId, parent === 0 ? 0 : handle.parts[parent], `${name} parent`);
  }
  const reported = new Map(report.joints.map((joint) => [joint.name, joint]));
  for (const [name, joint] of Object.entries({
    head: [1, 0, 0], tail: [1, 0, 0],
    l_shoulder: [0, 0, 1], r_shoulder: [0, 0, 1],
    l_elbow: [0, 0, 1], r_elbow: [0, 0, 1],
  })) {
    assert.equal(reported.get(name).type, "revolute");
    assert.deepEqual(reported.get(name).axis, joint);
  }
  near(reported.get("l_shoulder").min, form.jointLimits.shoulder.min, 1e-6);
  near(reported.get("l_shoulder").max, form.jointLimits.shoulder.max, 1e-6);
  near(reported.get("l_elbow").min, form.jointLimits.elbow.min, 1e-6);
  near(reported.get("l_elbow").max, form.jointLimits.elbow.max, 1e-6);
  // the two-link chain in closed form, mirrored left and right
  const thetaAt = (tick) => form.flapAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks);
  const phiAt = (tick) => form.foldAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks - form.foldLag);
  const offsetAt = (tick) => {
    const theta = thetaAt(tick);
    const phi = phiAt(tick);
    return [
      form.upperLength * Math.cos(theta) + form.lowerLength * Math.cos(theta + phi),
      form.upperLength * Math.sin(theta) + form.lowerLength * Math.sin(theta + phi),
    ];
  };
  for (const tick of [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110]) {
    const plan = engine.renderAt(tick);
    const offset = offsetAt(tick);
    const at = (id) => worldPosition(worldOf(plan, id));
    const left = at(handle.parts.l_tip);
    const right = at(handle.parts.r_tip);
    const wantLeft = [form.body[0] + form.shoulder[0] + offset[0], form.body[1] + form.shoulder[1] + offset[1], form.body[2] + form.shoulder[2]];
    const wantRight = [form.body[0] - form.shoulder[0] - offset[0], form.body[1] + form.shoulder[1] + offset[1], form.body[2] + form.shoulder[2]];
    for (const axis of [0, 1, 2]) {
      near(left[axis], wantLeft[axis], 2e-3, `left tip ${axis} at ${tick}`);
      near(right[axis], wantRight[axis], 2e-3, `right tip ${axis} at ${tick}`);
    }
    near(left[0] + right[0], 0, 2e-3, `wing tips are mirrored in x at ${tick}`);
    near(left[1], right[1], 2e-3, `wing tips share a height at ${tick}`);
    const leftShoulder = localOf(engine, handle.tracks.l_shoulder, tick).z;
    const rightShoulder = localOf(engine, handle.tracks.r_shoulder, tick).z;
    near(leftShoulder + rightShoulder, 0, 2e-3, `shoulders mirror at ${tick}`);
    assert.ok(Math.abs(leftShoulder) <= form.jointLimits.shoulder.max + 1e-6);
    assert.ok(Math.abs(localOf(engine, handle.tracks.l_elbow, tick).z) <= Math.max(-form.jointLimits.elbow.min, form.jointLimits.elbow.max) + 1e-6);
  }
  // the flap raises the tips at a quarter cycle and lowers them at three quarters
  assert.ok(offsetAt(30)[1] > offsetAt(0)[1] + 0.2, `flap up ${offsetAt(30)[1]}`);
  assert.ok(offsetAt(90)[1] < offsetAt(0)[1] - 0.2, `flap down ${offsetAt(90)[1]}`);
  near(localOf(engine, handle.tracks.head, 0).x, -0.08, 1e-3, "head looks up");
  near(localOf(engine, handle.tracks.tail, 60).x, -0.1, 1e-3, "tail pitches down");
  // the same declaration and tick give the same report and plan
  const again = create_agent_field(bytes);
  const second = buildWinged(again);
  assert.equal(again.skeletonReport({ target: second.root }).hashHex, report.hashHex);
  assert.equal(again.renderAt(37).hashHex, engine.renderAt(37).hashHex);
});

test("the mixed-limb reference form runs a horse gait under a humanoid upper body", () => {
  const engine = create_agent_field(bytes);
  const handle = buildCentaur(engine);
  const form = handle.spec;
  assert.equal(engine.lastCode, 0);
  const report = engine.skeletonReport({ target: handle.root });
  assert.equal(report.code, 0);
  assert.equal(report.bones, 21);
  assert.equal(report.roots, 1);
  assert.equal(report.joints.length, 13);
  const observed = engine.observe().entities;
  const entity = (id) => observed.find((item) => item.id === id);
  const expectedParents = {
    body: 0, torso: "body", head: "torso",
    fl_hip: "body", fl_knee: "fl_hip", fl_foot: "fl_knee",
    fr_hip: "body", fr_knee: "fr_hip", fr_foot: "fr_knee",
    bl_hip: "body", bl_knee: "bl_hip", bl_foot: "bl_knee",
    br_hip: "body", br_knee: "br_hip", br_foot: "br_knee",
    l_shoulder: "torso", l_elbow: "l_shoulder", l_hand: "l_elbow",
    r_shoulder: "torso", r_elbow: "r_shoulder", r_hand: "r_elbow",
  };
  for (const [name, parent] of Object.entries(expectedParents)) {
    assert.equal(entity(handle.parts[name]).parentId, parent === 0 ? 0 : handle.parts[parent], `${name} parent`);
  }
  const reported = new Map(report.joints.map((joint) => [joint.name, joint]));
  for (const leg of ["fl", "fr", "bl", "br"]) {
    for (const [suffix, limits] of [["hip", form.jointLimits.hip], ["knee", form.jointLimits.knee]]) {
      const joint = reported.get(`${leg}_${suffix}`);
      assert.equal(joint.type, "revolute");
      assert.deepEqual(joint.axis, [1, 0, 0]);
      near(joint.min, limits.min, 1e-6, `${leg}_${suffix} min`);
      near(joint.max, limits.max, 1e-6, `${leg}_${suffix} max`);
    }
  }
  for (const side of ["l", "r"]) {
    for (const [suffix, limits] of [["shoulder", form.jointLimits.shoulder], ["elbow", form.jointLimits.elbow]]) {
      const joint = reported.get(`${side}_${suffix}`);
      assert.equal(joint.type, "revolute");
      assert.deepEqual(joint.axis, [1, 0, 0]);
      near(joint.min, limits.min, 1e-6, `${side}_${suffix} min`);
      near(joint.max, limits.max, 1e-6, `${side}_${suffix} max`);
    }
  }
  // the four feet follow the horse gait
  const footTarget = (leg, tick) => {
    const side = leg[1] === "l" ? -1 : 1;
    const end = leg[0] === "f" ? 1 : -1;
    const phase = (((tick / form.loopTicks) % 1) + form.footPhase[leg]) % 1;
    return [
      side * form.hipX,
      form.ankleY + form.lift * Math.max(0, -Math.sin(2 * Math.PI * phase)),
      end * form.hipZ + form.stride * Math.cos(2 * Math.PI * phase),
    ];
  };
  // the two hands follow the arm chain in closed form
  const handTarget = (side, tick) => {
    const phase = (((tick / form.loopTicks) % 1) + form.armPhase[side]) % 1;
    const theta = form.armSwing * Math.cos(2 * Math.PI * phase);
    const phi = form.elbowBend + form.elbowSwing * Math.sin(2 * Math.PI * phase);
    const sign = side === "l" ? -1 : 1;
    return [
      sign * form.armShoulder[0],
      form.bodyY + 0.35 + form.armShoulder[1] - form.upperArm * Math.cos(theta) - form.lowerArm * Math.cos(theta + phi),
      0.65 + form.armShoulder[2] - form.upperArm * Math.sin(theta) - form.lowerArm * Math.sin(theta + phi),
    ];
  };
  for (const tick of [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110]) {
    const plan = engine.renderAt(tick);
    for (const leg of ["fl", "fr", "bl", "br"]) {
      const got = worldPosition(worldOf(plan, handle.parts[`${leg}_foot`]));
      const want = footTarget(leg, tick);
      for (const axis of [0, 1, 2]) near(got[axis], want[axis], 2e-3, `${leg} foot ${axis} at ${tick}`);
    }
    for (const side of ["l", "r"]) {
      const got = worldPosition(worldOf(plan, handle.parts[`${side}_hand`]));
      const want = handTarget(side, tick);
      for (const axis of [0, 1, 2]) near(got[axis], want[axis], 2e-3, `${side} hand ${axis} at ${tick}`);
    }
  }
  // the arms swing opposite each other, and the shoulders stay inside their limits
  const shoulder = (side, tick) => localOf(engine, handle.tracks[`${side}_shoulder`], tick).x;
  near(shoulder("l", 0) + shoulder("r", 0), 0, 2e-3, "arms counter-swing");
  near(shoulder("l", 30) + shoulder("r", 30), 0, 2e-3, "arms counter-swing a quarter on");
  // the diagonal feet are in phase, the other diagonal is half a cycle away
  const offset = (leg, tick) => {
    const side = leg[1] === "l" ? -1 : 1;
    const end = leg[0] === "f" ? 1 : -1;
    const got = worldPosition(worldOf(engine.renderAt(tick), handle.parts[`${leg}_foot`]));
    return [got[0] - side * form.hipX, got[1] - form.ankleY, got[2] - end * form.hipZ];
  };
  near(length(subtract(offset("fl", 0), offset("br", 0))), 0, 1e-3, "fl and br share a phase");
  near(length(subtract(offset("fr", 0), offset("bl", 0))), 0, 1e-3, "fr and bl share a phase");
  near(offset("fl", 0)[2] - offset("fr", 0)[2], 2 * form.stride, 2e-3, "the diagonals are half a cycle apart");
  // the same declaration and tick give the same report and plan
  const again = create_agent_field(bytes);
  const second = buildCentaur(again);
  assert.equal(again.skeletonReport({ target: second.root }).hashHex, report.hashHex);
  assert.equal(again.renderAt(37).hashHex, engine.renderAt(37).hashHex);
});

test("the plant reference form sways every branch two links deep", () => {
  const engine = create_agent_field(bytes);
  const handle = buildPlant(engine);
  const form = handle.spec;
  assert.equal(engine.lastCode, 0);
  const report = engine.skeletonReport({ target: handle.root });
  assert.equal(report.code, 0);
  assert.equal(report.bones, 9);
  assert.equal(report.roots, 1);
  assert.equal(report.joints.length, 8);
  const observed = engine.observe().entities;
  const entity = (id) => observed.find((item) => item.id === id);
  assert.equal(entity(handle.parts.trunk).parentId, 0);
  for (const branch of form.branches) {
    assert.equal(entity(handle.parts[`${branch.key}_lower`]).parentId, handle.parts.trunk);
    assert.equal(entity(handle.parts[`${branch.key}_upper`]).parentId, handle.parts[`${branch.key}_lower`]);
    assert.equal(entity(handle.leaves[branch.key]).parentId, handle.parts[`${branch.key}_upper`]);
  }
  const reported = new Map(report.joints.map((joint) => [joint.name, joint]));
  for (const branch of form.branches) {
    for (const [suffix, limits] of [["lower", form.jointLimits.lower], ["upper", form.jointLimits.upper]]) {
      const joint = reported.get(`${branch.key}_${suffix}`);
      assert.equal(joint.type, "revolute");
      assert.deepEqual(joint.axis, branch.axis);
      near(joint.min, limits.min, 1e-6, `${branch.key}_${suffix} min`);
      near(joint.max, limits.max, 1e-6, `${branch.key}_${suffix} max`);
    }
  }
  // each leaf is the two-link chain of its branch, in closed form
  const rotateAxis = (axis, angle, value) => {
    const [x, y, z] = value;
    const c = Math.cos(angle);
    const s = Math.sin(angle);
    if (axis[0] !== 0) return [x, y * c - z * s, y * s + z * c];
    return [x * c - y * s, x * s + y * c, z];
  };
  const leafAt = (branch, tick) => {
    const lower = form.lowerAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks + branch.phase);
    const upper = form.upperAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks + branch.phase - form.lag);
    const base = [branch.base[0], 0.7 + branch.base[1], branch.base[2]];
    const p1 = rotateAxis(branch.axis, lower, branch.local).map((value, index) => base[index] + value);
    return rotateAxis(branch.axis, lower + upper, branch.local).map((value, index) => p1[index] + value);
  };
  const rest = form.branches.map((branch) => leafAt(branch, 0));
  for (const tick of [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110]) {
    const plan = engine.renderAt(tick);
    form.branches.forEach((branch, index) => {
      const got = worldPosition(worldOf(plan, handle.leaves[branch.key]));
      const want = leafAt(branch, tick);
      for (const axis of [0, 1, 2]) near(got[axis], want[axis], 2e-3, `${branch.key} leaf ${axis} at ${tick}`);
      near(length(subtract(got, rest[index])), 0, length(subtract(want, rest[index])) + 2e-3, `${branch.key} sway at ${tick}`);
    });
  }
  // the branches actually move: the largest leaf excursion over the loop is measurable
  let reach = 0;
  for (const tick of [0, 15, 30, 45, 60, 75, 90, 105]) {
    const plan = engine.renderAt(tick);
    form.branches.forEach((branch, index) => {
      reach = Math.max(reach, length(subtract(worldPosition(worldOf(plan, handle.leaves[branch.key])), rest[index])));
    });
  }
  assert.ok(reach > 0.04, `leaf excursion ${reach}`);
  // the same declaration and tick give the same report and plan
  const again = create_agent_field(bytes);
  const second = buildPlant(again);
  assert.equal(again.skeletonReport({ target: second.root }).hashHex, report.hashHex);
  assert.equal(again.renderAt(37).hashHex, engine.renderAt(37).hashHex);
});
