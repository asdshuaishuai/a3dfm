// The rules of the declared render history (next-version design §17.49): how much of the
// frame before it a frame keeps, when the history starts over, and where in a pixel each
// frame is sampled. The two renderers hold the state; the rules are theirs and are tried
// here without a GPU.
import test from "node:test";
import assert from "node:assert/strict";
import { temporal_frame, temporal_history_weight, temporal_jitter, temporal_state_new } from "../_build/js/release/build/packages/runtime/runtime.js";

test("a frame keeps nothing, then half, then at most fifteen sixteenths of the frame before it", () => {
  assert.equal(temporal_history_weight(0), 0);
  assert.equal(temporal_history_weight(1), 0.5);
  assert.equal(temporal_history_weight(-3), 0);
  const near = (a, b) => Math.abs(a - b) < 1e-6;
  assert.ok(near(temporal_history_weight(15), 15 / 16));
  assert.equal(temporal_history_weight(16), temporal_history_weight(15));
  assert.equal(temporal_history_weight(4000), temporal_history_weight(16));
});

test("with the history off a frame never keeps anything, whatever the ticks do", () => {
  const state = temporal_state_new();
  assert.equal(state.enabled, false);
  for (const tick of [0, 1, 2, 1, 900, 900]) {
    assert.equal(temporal_frame(state, tick, "a", 768, 480, 384, 240), 0);
    assert.equal(state.frames, 0);
  }
});

test("the history starts over on an installation, a size or a seek, and grows on a held tick", () => {
  const state = temporal_state_new();
  state.enabled = true;
  // the first frame has nothing behind it; the next ones keep more and more
  assert.equal(temporal_frame(state, 10, "a", 768, 480, 384, 240), 0);
  assert.equal(temporal_frame(state, 11, "a", 768, 480, 384, 240), 0.5);
  const near = (a, b) => Math.abs(a - b) < 1e-6;
  assert.ok(near(temporal_frame(state, 12, "a", 768, 480, 384, 240), 2 / 3));
  // a tick held is no seek: the same frame settles into the history
  assert.ok(near(temporal_frame(state, 12, "a", 768, 480, 384, 240), 0.75));
  // a jump forward is
  assert.equal(temporal_frame(state, 40, "a", 768, 480, 384, 240), 0);
  assert.equal(temporal_frame(state, 41, "a", 768, 480, 384, 240), 0.5);
  // and so is a step back
  assert.equal(temporal_frame(state, 39, "a", 768, 480, 384, 240), 0);
  assert.equal(temporal_frame(state, 40, "a", 768, 480, 384, 240), 0.5);
  // another installation
  assert.equal(temporal_frame(state, 41, "b", 768, 480, 384, 240), 0);
  // another output size, then another scene size
  assert.equal(temporal_frame(state, 42, "b", 640, 400, 384, 240), 0);
  assert.equal(temporal_frame(state, 43, "b", 640, 400, 288, 180), 0);
  assert.equal(temporal_frame(state, 44, "b", 640, 400, 288, 180), 0.5);
  // and the count is what the frames were
  assert.equal(state.frames, 2);
  assert.equal(state.tick, 44);
  assert.equal(state.install, "b");
});

test("the jitter walks eight places of a pixel and comes back to the first", () => {
  const seen = new Set();
  let sumX = 0;
  let sumY = 0;
  for (let index = 0; index < 8; index += 1) {
    const [x, y] = temporal_jitter(index);
    assert.ok(x >= -0.5 && x < 0.5 && y >= -0.5 && y < 0.5, `${index}: ${x}, ${y}`);
    sumX += x;
    sumY += y;
    seen.add(`${x},${y}`);
  }
  // eight different places, centred on the pixel to well within a tenth of it
  assert.equal(seen.size, 8);
  assert.ok(Math.abs(sumX / 8) < 0.001 && Math.abs(sumY / 8) < 0.001, `${sumX / 8}, ${sumY / 8}`);
  assert.deepEqual(temporal_jitter(8), temporal_jitter(0));
  assert.deepEqual(temporal_jitter(1000), temporal_jitter(1000 % 8));
});
