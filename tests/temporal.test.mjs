// The rules of the declared render history (next-version design §17.49): how much of the
// frame before it a frame keeps, when the history starts over, where in a pixel each frame
// is sampled, that the reset is settled before the place is chosen, and which frames go
// through the history at all. The two renderers hold the state; the rules are theirs and
// are tried here without a GPU, with the page's tiers, which name the lever.
import test from "node:test";
import assert from "node:assert/strict";
import { temporal_begin, temporal_frame, temporal_history_weight, temporal_jitter, temporal_state_new, temporal_wanted, temporal_weight } from "../_build/js/release/build/packages/runtime/runtime.js";
import { quality_level_config, quality_tier_config } from "../_build/js/release/build/demo/src/src.js";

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

test("a frame goes through the history only when it is shaded under a size it is shown at, and never a still", () => {
  const state = temporal_state_new();
  state.enabled = true;
  // no output size named: the frame is shown as it is shaded
  assert.equal(temporal_wanted(state, false, 384, 240), false);
  state.output_width = 768;
  state.output_height = 480;
  assert.equal(temporal_wanted(state, false, 384, 240), true);
  // the output size is the plan's own: nothing to rebuild
  assert.equal(temporal_wanted(state, false, 768, 480), false);
  // wider on one side only: the frame is lifted on that side
  assert.equal(temporal_wanted(state, false, 768, 240), true);
  // smaller than the plan on either side is not a lift, and stays on the plain path
  assert.equal(temporal_wanted(state, false, 1024, 480), false);
  assert.equal(temporal_wanted(state, false, 768, 960), false);
  // a still is accumulated from its own samples and presents the shaded size
  assert.equal(temporal_wanted(state, true, 384, 240), false);
  // and the lever off is the path every frame took before
  state.enabled = false;
  assert.equal(temporal_wanted(state, false, 384, 240), false);
});

test("a page tier that shades under the base size rebuilds the frame from the history, and the final tier keeps its own path", () => {
  // every opt-in lever is named, on or off, so the whole statement never falls back by accident
  for (const tier of ["interactive", "preview", "final"]) {
    assert.equal(typeof quality_tier_config(tier).temporalUp, "boolean", tier);
  }
  assert.equal(quality_tier_config("interactive").temporalUp, true);
  assert.equal(quality_tier_config("preview").temporalUp, true);
  assert.equal(quality_tier_config("final").temporalUp, false);
  // an unknown name is the final tier
  assert.equal(quality_tier_config("no-such-tier").temporalUp, false);
  // and so it is on the ladder of the automatic mode: every rung under the full resolution, and not the top one
  for (let level = 0; level <= 16; level += 1) {
    const config = quality_level_config(level);
    assert.equal(typeof config.temporalUp, "boolean", String(level));
    assert.equal(config.temporalUp, level < 16, String(level));
  }
});

test("whether a film starts over is settled before its first frame is sampled, so a first frame never depends on what stood before it", () => {
  const whole = temporal_state_new();
  const wholeJitter = [];
  const halves = temporal_state_new();
  const halfJitter = [];
  whole.enabled = true;
  halves.enabled = true;
  // a film of six frames, a jump, and a film of three: the weights and the places in a pixel agree
  const film = [10, 11, 12, 12, 13, 14, 900, 900, 901];
  for (const tick of film) {
    wholeJitter.push(temporal_jitter(whole.frames));
    const weight = temporal_frame(whole, tick, "a", 768, 480, 384, 240);
    // the halves: the decision first, then the place in a pixel, then the weight once the frame is drawn
    const moved = temporal_begin(halves, tick, "a", 768, 480, 384, 240);
    halfJitter.push(temporal_jitter(halves.frames));
    const halved = temporal_weight(halves);
    assert.equal(halved, weight, `tick ${tick}`);
    // the first frame of a film keeps nothing and says so
    assert.equal(moved, weight === 0, `tick ${tick}`);
  }
  // with the decision taken first, the frame after a jump is sampled where a film's first
  // frame is; taken after, as the first renderers did, it kept the place the last film
  // had reached, and a first frame depended on what stood before it
  assert.deepEqual(halfJitter.slice(6, 9), halfJitter.slice(0, 3));
  assert.notDeepEqual(wholeJitter.slice(6, 9), wholeJitter.slice(0, 3));
  assert.equal(whole.frames, halves.frames);
  assert.equal(whole.tick, halves.tick);
});
