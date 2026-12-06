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
