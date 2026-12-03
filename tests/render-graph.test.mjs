import test from "node:test";
import assert from "node:assert/strict";
import { build_instance_groups,
  build_render_graph, create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

test("instance groups preserve entities while batching identical signatures", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "cube", position: [-1, 0, 0] });
  engine.spawn({ shape: "cube", position: [0, 0, 0] });
  engine.spawn({ shape: "cube", position: [1, 0, 0] });
  const plan = engine.renderPlan();
  const groups = build_instance_groups(plan);
  assert.equal(groups.length, 1);
  assert.equal(groups[0].count, 3);
  assert.equal(groups[0].draws.length, 3);
  assert.equal(plan.hash, engine.renderPlan().hash);
  engine.material(first.lastSpawned, { roughness: 0.2 });
  assert.equal(build_instance_groups(engine.renderPlan()).length, 2);
  engine.query(384, 240);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 3);
});

test("backend-neutral render graph is stable and identity-bound", () => {
  const plan = {
    revision: 35,
    installHash: 0xd0558b7142f99c8fn,
    installHashHex: "d0558b7142f99c8f",
    width: 768,
    height: 480,
    selectedId: 0,
    draws: Array.from({ length: 16 }, () => ({})),
  };
  const first = build_render_graph(plan);
  const second = build_render_graph(plan);
  assert.deepEqual(first, second);
  assert.equal(first.version, 1);
  assert.deepEqual(first.passes.map((pass) => pass.kind), ["shadow", "color"]);
  assert.equal(first.passes.reduce((sum, pass) => sum + pass.drawCount, 0), 32);
  assert.notEqual(first.hashHex, build_render_graph({ ...plan, selectedId: 16 }).hashHex);
});

test("a shadow pass per lamp joins the graph only while lamp shadows are on", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "orb", position: [1, 1.2, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
  const second = engine.spawn({ shape: "orb", position: [-1, 1.2, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
  engine.lamp({ target: first, color: 0xffffff, intensity: 1 });
  engine.lamp({ target: second, color: 0xffc080, intensity: 0.5 });
  const off = build_render_graph(engine.renderPlan());
  assert.deepEqual(off.passes.map((pass) => pass.kind), ["shadow", "color"]);
  engine.environment({ lampShadows: 1 });
  const on = build_render_graph(engine.renderPlan());
  assert.deepEqual(on.passes.map((pass) => pass.name), ["shadow", "lampShadow0", "lampShadow1", "color"]);
  assert.deepEqual(on.passes.filter((pass) => pass.kind === "lampShadow").map((pass) => pass.lamp), [0, 1]);
  for (const pass of on.passes.filter((entry) => entry.kind === "lampShadow")) {
    assert.deepEqual([pass.drawCount, pass.sampleCount, pass.loadOp, pass.storeOp, pass.attachments], [on.drawCount, 1, "clear", "store", "depth"]);
  }
  assert.notEqual(on.hashHex, off.hashHex);
  // a scene without lamps gains nothing from the switch
  engine.clearLamp(first);
  engine.clearLamp(second);
  assert.deepEqual(build_render_graph(engine.renderPlan()).passes.map((pass) => pass.kind), ["shadow", "color"]);
});

test("instance groups track per-group snapshot hashes so static groups stay untouched", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const moving = engine.spawn({ shape: "cube", position: [-1, 0, 0], color: 0xff4040 }).lastSpawned;
  engine.spawn({ shape: "orb", position: [1, 0, 0], color: 0x4080ff });
  const tracked = engine.track({
    id: 1,
    target: moving,
    property: "position",
    kind: "keys",
    length: 60,
    keys: [[0, -1, 0, 0], [60, 1, 0, 0]],
  });
  assert.equal(tracked.lastError, 0);
  const at0 = build_instance_groups(engine.renderAt(0));
  const at30 = build_instance_groups(engine.renderAt(30));
  const hashOf = (groups, shape) => groups.find((group) => group.first.shape === shape).snapshotHash;
  assert.notEqual(hashOf(at0, 0), hashOf(at30, 0));
  assert.equal(hashOf(at0, 1), hashOf(at30, 1));
});
