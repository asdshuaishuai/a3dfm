import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

test("colliders report overlaps, floating bodies, buried emitters and teleporting tracks", () => {
  const build = (engine) => {
    engine.reset(1);
    const ground = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [8, 0.25, 8] });
    // a built-in cube is two units wide: scale 1 is a half-extent of 1
    const resting = engine.spawn({ shape: "cube", position: [1, 1.25, 0] });
    const floating = engine.spawn({ shape: "cube", position: [-1, 2, 0] });
    const sunk = engine.spawn({ shape: "cube", position: [3, 0, 0] });
    const buried = engine.spawn({ shape: "orb", position: [1, 1.25, 0], scale: [0.05, 0.05, 0.05] });
    for (const [entity, isStatic] of [[ground, true], [resting, false], [floating, false], [sunk, false]]) {
      engine.collider({ target: entity.lastSpawned, kind: "box", isStatic });
    }
    engine.emitter({ target: buried.lastSpawned, count: 8, speed: 1, life: 30, period: 30, seed: 1 });
    const mover = engine.spawn({ shape: "cube", position: [0, 1.5, -3] });
    engine.collider({ target: mover.lastSpawned, kind: "box" });
    engine.track({ id: 1, target: mover.lastSpawned, property: "position", kind: "keys", mode: "clamp", length: 60, keys: [[0, 0, 1.5, -3], [60, 0, 1.25, -3]] });
    const jumper = engine.spawn({ shape: "cube", position: [-3, 1.25, -3] });
    engine.track({ id: 2, target: jumper.lastSpawned, property: "position", kind: "keys", mode: "clamp", length: 10, keys: [[0, -3, 1.25, -3], [10, 5, 1.25, -3]] });
    return { ground, resting, floating, sunk, buried, mover, jumper };
  };
  const engine = create_agent_field(bytes);
  const ids = build(engine);
  assert.equal(engine.collider({ target: 99 }).lastError, -4);
  assert.equal(engine.collider({ target: ids.ground.lastSpawned, kind: "lava" }).lastError, -5);
  assert.equal(engine.collider({ target: ids.ground.lastSpawned, kind: "box", isStatic: 2 }).lastError, -5);
  const findings = engine.checkPhysics();
  const rules = findings.map((finding) => finding.rule).sort();
  // the mover starts mid-air at tick 0, so it floats too
  assert.deepEqual(rules, ["emitterInside", "floating", "floating", "outOfBounds", "overlap", "teleport"]);
  const by = (rule) => findings.find((finding) => finding.rule === rule);
  assert.equal(by("floating").a, ids.floating.lastSpawned);
  assert.ok(Math.abs(by("floating").depth - 0.75) < 0.0001, `gap ${by("floating").depth}`);
  assert.deepEqual([by("overlap").a, by("overlap").b].sort(), [ids.ground.lastSpawned, ids.sunk.lastSpawned].sort());
  // the shallowest axis is the ground slab's own 0.5 thickness
  assert.ok(Math.abs(by("overlap").depth - 0.5) < 0.0001, `depth ${by("overlap").depth}`);
  assert.equal(by("outOfBounds").a, ids.sunk.lastSpawned);
  assert.equal(by("emitterInside").a, ids.buried.lastSpawned);
  assert.equal(by("emitterInside").b, ids.resting.lastSpawned);
  assert.equal(by("teleport").a, ids.jumper.lastSpawned);
  assert.equal(by("teleport").b, 2);
  assert.ok(by("teleport").value > 12, `speed ${by("teleport").value}`);
  const twin = create_agent_field(bytes);
  build(twin);
  assert.deepEqual(JSON.parse(JSON.stringify(twin.checkPhysics())), JSON.parse(JSON.stringify(findings)));
  assert.equal(engine.delete(ids.ground.lastSpawned).lastError, -7);
  // the report follows the evaluated tick: the mover lands on the slab
  engine.renderAt(60);
  assert.equal(engine.checkPhysics().filter((finding) => finding.a === ids.mover.lastSpawned).length, 0);
  engine.renderAt(0);
  assert.ok(engine.checkPhysics().some((finding) => finding.rule === "floating" && finding.a === ids.mover.lastSpawned));
  assert.equal(engine.collider({ target: ids.mover.lastSpawned, kind: "none" }).lastError, 0);
  assert.equal(engine.clearTrack(1).lastError, 0);
  assert.equal(engine.delete(ids.mover.lastSpawned).lastError, 0);
});

test("an empty physics report is an empty list, on a bare world and on a static-only one", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  assert.deepEqual(engine.checkPhysics(), []);
  const slab = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [8, 0.25, 8] });
  engine.collider({ target: slab.lastSpawned, kind: "box", isStatic: 1 });
  assert.deepEqual(engine.checkPhysics(), []);
  const first = engine.spawn({ shape: "cube", position: [7, 5, 7] });
  const second = engine.spawn({ shape: "cube", position: [-7, 5, -7] });
  engine.collider({ target: first.lastSpawned, kind: "box" });
  engine.collider({ target: second.lastSpawned, kind: "box" });
  // the report stays a report when the first finding does not start with entity 1
  assert.deepEqual(engine.checkPhysics().map((finding) => finding.rule), ["floating", "floating"]);
});
