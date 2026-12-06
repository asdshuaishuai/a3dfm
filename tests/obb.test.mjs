import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, near } from "./helpers.mjs";

// The rules used to test every solid as the upright box that encloses it, so a turned box reported a collision
// where only its empty corner met another box, and let a sphere or an emitter into the box's corner as if the
// corner were the box. A box collider is now the box it is: turned with its entity, tested along the directions
// that can part two boxes.

const stage = () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  return engine;
};
const box = (engine, { position = [0, 0, 0], scale = [1, 1, 1], rotation = [0, 0, 0], isStatic = true }) => {
  const id = engine.spawn({ shape: "cube", position, scale, rotation }).lastSpawned;
  assert.equal(engine.collider({ target: id, kind: "box", isStatic }).lastError, 0);
  return id;
};
const quarter = Math.PI / 4;
const overlaps = (engine) => engine.checkPhysics().filter((finding) => finding.rule === "overlap");
const inside = (engine, id) => engine.checkPhysics().filter((finding) => finding.rule === "emitterInside" && finding.a === id).length;

test("a turned box that only meets an upright one with its corner is not in it, and one that pokes into a face is", () => {
  const engine = stage();
  box(engine, {});
  // turned forty-five degrees, the box's corner reaches 1.414 back towards the upright one
  const clear = box(engine, { position: [2.6, 0, 0], rotation: [0, quarter, 0] });
  assert.deepEqual(overlaps(engine), []);
  // at 2.0 the corner is 0.414 inside the upright face
  const poking = stage();
  box(poking, {});
  box(poking, { position: [2.0, 0, 0], rotation: [0, quarter, 0] });
  const found = overlaps(poking);
  assert.equal(found.length, 1);
  assert.ok(found[0].depth > 0.02);
  assert.ok(clear > 0);
});

test("the depth of a meeting is measured along the direction that parts the two boxes least", () => {
  const engine = stage();
  box(engine, { rotation: [0, quarter, 0] });
  // the second stands the same way, moved half a unit and half a unit along the first's own x axis:
  // (cos 45, 0, -sin 45) times 1/sqrt(2) is (0.5, 0, -0.5)
  box(engine, { position: [0.5, 0, -0.5], rotation: [0, quarter, 0] });
  const found = overlaps(engine);
  assert.equal(found.length, 1);
  // two units along that axis, 0.707 of them shared: the upright boxes that enclose them would say 2.328
  assert.ok(Math.abs(found[0].depth - (2 - Math.SQRT1_2)) < 0.002, `depth ${found[0].depth}`);
});

test("a sphere meets a turned box by the box and not by the upright one around it", () => {
  const engine = stage();
  box(engine, { rotation: [0, quarter, 0] });
  // the centre is 1.697 out along the box's own z axis and on its other two: the nearest point of the box
  // is 0.697 away, and the sphere's unit reaches 0.303 past it. Inside the upright box it would read a whole unit
  const orb = engine.spawn({ shape: "orb", position: [1.2, 0, 1.2] }).lastSpawned;
  assert.equal(engine.collider({ target: orb, kind: "sphere", isStatic: true }).lastError, 0);
  const found = overlaps(engine);
  assert.equal(found.length, 1);
  assert.ok(Math.abs(found[0].depth - (1 - (1.2 * Math.SQRT2 - 1))) < 0.002, `depth ${found[0].depth}`);
  // at 1.5 the centre is 2.121 out along the box's own axis, past its unit and the sphere's
  assert.equal(engine.move(orb, [1.5, 0, 1.5]).lastError, 0);
  assert.deepEqual(overlaps(engine), []);
});

test("what stands in the empty corner of a turned box is not inside it", () => {
  const engine = stage();
  box(engine, { rotation: [0, quarter, 0] });
  const corner = engine.spawn({ shape: "orb", position: [1.2, 0, 1.2], scale: [0.05, 0.05, 0.05] }).lastSpawned;
  const emitter = { count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 };
  assert.equal(engine.emitter({ target: corner, ...emitter }).lastError, 0);
  assert.equal(inside(engine, corner), 0);
  // inside the turned box itself it is
  assert.equal(engine.move(corner, [0.5, 0, 0.5]).lastError, 0);
  assert.equal(inside(engine, corner), 1);
});

test("upright boxes read as they always did", () => {
  const engine = stage();
  box(engine, {});
  box(engine, { position: [1.5, 0, 0] });
  const found = overlaps(engine);
  assert.equal(found.length, 1);
  assert.ok(near(found[0].depth, 0.5, 0.0001));
  // a box turned a whole quarter turn three times over is upright again
  const turned = stage();
  box(turned, { rotation: [Math.PI / 2, 0, Math.PI / 2] });
  box(turned, { position: [1.5, 0, 0] });
  assert.ok(near(overlaps(turned)[0].depth, 0.5, 0.0001));
});
