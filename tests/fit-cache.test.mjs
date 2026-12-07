import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

// The shadow box a frame fits is the one the frame before made whenever
// nothing it depends on moved: the same frustum and the same light's frame, no
// change that may have reached an entity counted since, no track that may move
// one, every entity where it stood, and every mesh with the bounds it had. The
// reuse is a speed-up and nothing else: switched off (`fit_cache`; the frame
// cache is not touched), every frame fits the box again and the plan is the
// same word for word.

// the plan the wasm host wrote last, as its words
const words = (engine) => new Int32Array(engine.exports.memory.buffer, engine.exports.plan_address(), engine.exports.plan_length() / 4).slice();
const same = (a, b) => {
  assert.equal(a.length, b.length);
  for (let index = 0; index < a.length; index += 1) assert.equal(a[index], b[index], `word ${index}`);
};
// a frame at a tick, by the host's own render_at: one fit, and how many
// entities it left as they stood (the bridge's renderAt may serve a plan it
// already holds and render nothing)
const fit = (engine, tick) => {
  assert.equal(engine.exports.render_at(tick), 0);
  const kept = engine.exports.fit_kept();
  const plan = words(engine);
  return { kept, plan };
};
// the same tick with the reuse on and with it off: the same words
const both = (engine, tick) => {
  engine.exports.fit_cache(1);
  const on = fit(engine, tick);
  engine.exports.fit_cache(0);
  const off = fit(engine, tick);
  assert.equal(off.kept, 0);
  same(on.plan, off.plan);
  return on.kept;
};
const stage = (engine, seed) => {
  engine.reset(seed);
  const ids = {};
  ids.floor = engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [8, 1, 8], color: 0x808080 }).lastSpawned;
  ids.orbs = [];
  for (let index = 0; index < 6; index += 1) {
    ids.orbs.push(engine.spawn({ shape: "orb", position: [index - 3, 2, (index % 3) - 1], scale: [0.5, 0.5, 0.5], color: 0xff8040 + index }).lastSpawned);
  }
  ids.cubes = [];
  for (let index = 0; index < 6; index += 1) {
    ids.cubes.push(engine.spawn({ shape: "cube", position: [(index - 2) * 2, 0.5, -2], scale: [0.5, 0.25, 0.5], rotation: [index * 0.3, index * 0.4, 0.2], color: 0x80a0ff }).lastSpawned);
  }
  ids.parent = engine.spawn({ shape: "orb", position: [3, 3, 2], scale: [0.125, 0.125, 0.125], color: 0xffffff }).lastSpawned;
  ids.child = engine.spawn({ shape: "cube", position: [3, 4, 2], scale: [0.25, 0.25, 0.25], color: 0x80ff80 }).lastSpawned;
  assert.equal(engine.parent(ids.child, ids.parent).lastError, 0);
  assert.equal(engine.camera([6, 4, 8], [0, 0.5, 0]).lastError, 0);
  assert.equal(engine.light([-4, 8, 5], 0xfff1d6).lastError, 0);
  return ids;
};
const count = (engine) => engine.observe().entityCount;

// a sheet of two triangles that can rise: updateMesh moves its bounds, and no
// change to an entity is counted for it
const sheet = (height) => [
  [-1, 0, -1, 0, 1, 0, 0, 0],
  [1, 0, -1, 0, 1, 0, 1, 0],
  [0, height, 0, 0, 1, 0, 0.5, 0.5],
  [-1, 0, 1, 0, 1, 0, 0, 1],
  [1, 0, 1, 0, 1, 0, 1, 1],
].flat();

test("a frame in which nothing moved has the box the frame before made: the first frame fits, the next leaves every entity as it stood", () => {
  const engine = create_agent_field(bytes);
  stage(engine, 51);
  assert.equal(both(engine, 0), 0);
  for (const tick of [1, 2, 3, 60, 240]) assert.equal(both(engine, tick), count(engine));
});

test("a camera or a light on the move, or a frame of another shape, fits again; standing still, the box is taken again", () => {
  const engine = create_agent_field(bytes);
  stage(engine, 52);
  assert.equal(both(engine, 0), 0);
  assert.equal(both(engine, 1), count(engine));
  // a camera that holds for a while, then turns. The track is a command that
  // may have reached an entity: one frame is fitted again after it
  assert.equal(engine.track({ id: 1, target: 0, property: "cameraPosition", kind: "keys", keys: [[0, 6, 4, 8], [30, 6, 4, 8], [60, 5, 3, 9], [90, 5, 3, 9]], length: 90 }).lastError, 0);
  assert.equal(both(engine, 10), 0);
  assert.equal(both(engine, 20), count(engine));
  // between the keys the camera moves every tick: nothing is left, tick after tick
  assert.equal(both(engine, 45), 0);
  assert.equal(both(engine, 46), 0);
  // past the last key it holds, but where it has not stood before: that frame
  // is fitted, and from then on the box is taken again
  assert.equal(both(engine, 75), 0);
  assert.equal(both(engine, 76), count(engine));
  assert.equal(both(engine, 95), count(engine));
  // the track cleared, the camera back where the command put it: fitted once more
  assert.equal(engine.clearTrack(1).lastError, 0);
  assert.equal(both(engine, 96), 0);
  assert.equal(both(engine, 97), count(engine));
  assert.equal(engine.light([-4, 8.5, 5], 0xfff1d6).lastError, 0);
  assert.equal(both(engine, 98), 0);
  assert.equal(both(engine, 99), count(engine));
  // a frame of the same shape, only smaller: the same frustum, so the same box
  assert.equal(engine.frameSize(384, 240).lastError, 0);
  assert.equal(both(engine, 100), count(engine));
  // another shape is another frustum
  assert.equal(engine.frameSize(640, 480).lastError, 0);
  assert.equal(both(engine, 101), 0);
  assert.equal(both(engine, 102), count(engine));
  assert.equal(engine.frameSize(768, 480).lastError, 0);
  assert.equal(both(engine, 103), 0);
  assert.equal(both(engine, 104), count(engine));
});

test("a track that may move an entity fits again every frame, before it has moved anything", () => {
  const engine = create_agent_field(bytes);
  const ids = stage(engine, 53);
  assert.equal(both(engine, 0), 0);
  assert.equal(both(engine, 1), count(engine));
  // an orb on a line that starts where the orb stands
  assert.equal(engine.track({ id: 2, target: ids.orbs[1], property: "position", kind: "keys", keys: [[0, -2, 2, 0], [60, -2, 4, 0]], length: 60 }).lastError, 0);
  assert.equal(both(engine, 2), 0);
  assert.equal(both(engine, 3), 0);
  assert.equal(engine.clearTrack(2).lastError, 0);
  assert.equal(both(engine, 4), 0);
  assert.equal(both(engine, 5), count(engine));
  // a scale track on a cube: how wide it is is part of what the fit takes
  assert.equal(engine.track({ id: 3, target: ids.cubes[0], property: "scale", kind: "keys", keys: [[0, 0.5, 0.25, 0.5], [60, 0.75, 0.25, 0.5]], length: 60 }).lastError, 0);
  assert.equal(both(engine, 6), 0);
  assert.equal(both(engine, 7), 0);
  assert.equal(engine.clearTrack(3).lastError, 0);
  assert.equal(both(engine, 8), 0);
  assert.equal(both(engine, 9), count(engine));
  // a track on a parent may move its child too
  assert.equal(engine.track({ id: 4, target: ids.parent, property: "position", kind: "keys", keys: [[0, 3, 3, 2], [60, 3, 3.5, 2]], length: 60 }).lastError, 0);
  assert.equal(both(engine, 10), 0);
  assert.equal(both(engine, 11), 0);
});

test("every command that may have reached an entity fits again once: a cube turned where it stands, one moved, one gone, another there", () => {
  const engine = create_agent_field(bytes);
  const ids = stage(engine, 54);
  assert.equal(both(engine, 0), 0);
  assert.equal(both(engine, 1), count(engine));
  // turned, as wide as it was: only the count of changes knows
  assert.equal(engine.rotate(ids.cubes[2], [0.9, 0.3, 0]).lastError, 0);
  assert.equal(both(engine, 2), 0);
  assert.equal(both(engine, 3), count(engine));
  assert.equal(engine.move(ids.orbs[3], [0, 2.5, 1]).lastError, 0);
  assert.equal(both(engine, 4), 0);
  assert.equal(both(engine, 5), count(engine));
  assert.equal(engine.delete(ids.cubes[5]).lastError, 0);
  assert.equal(both(engine, 6), 0);
  assert.equal(both(engine, 7), count(engine));
  const born = engine.spawn({ shape: "orb", position: [5, 1, 5], scale: [1, 1, 1], color: 0xff4040 }).lastSpawned;
  assert.equal(both(engine, 8), 0);
  assert.equal(both(engine, 9), count(engine));
  // a colour is a change to an entity too, though the box could not care less
  assert.equal(engine.material(born, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 }).lastError, 0);
  assert.equal(both(engine, 10), 0);
  assert.equal(both(engine, 11), count(engine));
});

test("a mesh whose bounds updateMesh moves is fitted again", () => {
  const engine = create_agent_field(bytes);
  stage(engine, 55);
  const mesh = engine.uploadMesh(sheet(0), [0, 1, 2, 2, 1, 4, 2, 4, 3, 2, 3, 0]);
  assert.equal(mesh.code, 0);
  engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], scale: [3, 3, 3], color: 0x80c0ff });
  assert.equal(both(engine, 0), 0);
  assert.equal(both(engine, 1), count(engine));
  assert.equal(engine.updateMesh(mesh.id, sheet(1.5)), 0);
  // no command was issued: the bounds of the mesh are what say it
  assert.equal(both(engine, 2), 0);
  assert.equal(both(engine, 3), count(engine));
  assert.equal(engine.updateMesh(mesh.id, sheet(2)), 0);
  assert.equal(both(engine, 4), 0);
  assert.equal(both(engine, 5), count(engine));
});

test("a revision fits again on its way in and on either way out, and so does a scene reset to the same number of entities", () => {
  const engine = create_agent_field(bytes);
  const ids = stage(engine, 56);
  assert.equal(both(engine, 0), 0);
  assert.equal(both(engine, 1), count(engine));
  // the tick the revision starts from: a rollback renders there itself when
  // the revision moved the tick on, and that frame is the first after it
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.move(ids.orbs[0], [0, 3, 0]).lastError, 0);
  assert.equal(both(engine, 2), 0);
  assert.equal(both(engine, 3), count(engine));
  // the host's tick back on the one the revision started from, so that the
  // rollback has no frame of its own to draw (it draws one at that tick when
  // the revision moved the tick on, and that frame is then the first fit)
  assert.equal(engine.exports.render_at(1), 0);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(both(engine, 4), 0);
  assert.equal(both(engine, 5), count(engine));
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.move(ids.orbs[0], [0, 3, 0]).lastError, 0);
  assert.equal(both(engine, 6), 0);
  assert.equal(engine.commitRevision().lastError, 0);
  assert.equal(both(engine, 7), 0);
  assert.equal(both(engine, 8), count(engine));
  // the same scene under another seed, and then another scene of as many
  // entities: the ids start again and so does the count of sequences
  stage(engine, 57);
  assert.equal(both(engine, 9), 0);
  assert.equal(both(engine, 10), count(engine));
  engine.reset(58);
  for (let index = 0; index < 15; index += 1) engine.spawn({ shape: "cube", position: [index - 7, 1 + (index % 5), -(index % 4)], scale: [0.3, 0.3, 0.3], color: 0xff8866 });
  assert.equal(both(engine, 11), 0);
  assert.equal(both(engine, 12), count(engine));
});

test("a camera far from home lays the frame out from another origin: crossing a unit of the grid fits again", () => {
  const engine = create_agent_field(bytes);
  engine.reset(60);
  const far = 100;
  for (let index = 0; index < 8; index += 1) engine.spawn({ shape: "orb", position: [far + index - 4, 1, 0], scale: [0.5, 0.5, 0.5], color: 0x55ddff });
  assert.equal(engine.camera([far + 2, 3, 6], [far, 0.5, 0]).lastError, 0);
  assert.equal(engine.light([far - 4, 8, 5], 0xfff1d6).lastError, 0);
  assert.equal(both(engine, 0), 0);
  assert.equal(both(engine, 1), count(engine));
  // the same frame, so the same box; another camera is another frame
  assert.equal(engine.camera([far + 2, 3.5, 6], [far, 0.5, 0]).lastError, 0);
  assert.equal(both(engine, 2), 0);
  assert.equal(both(engine, 3), count(engine));
});

test("a new entity budget is a new fit, and with the reuse switched off every frame is the one a build without it made", () => {
  const plain = create_agent_field(bytes);
  const reused = create_agent_field(bytes);
  stage(plain, 61);
  stage(reused, 61);
  plain.exports.fit_cache(0);
  assert.equal(both(reused, 0), 0);
  assert.equal(both(reused, 1), count(reused));
  assert.equal(reused.worldBudget({ entities: 256 }).lastError, 0);
  assert.equal(both(reused, 2), 0);
  assert.equal(both(reused, 3), count(reused));
  plain.worldBudget({ entities: 256 });
  reused.exports.fit_cache(1);
  for (const tick of [0, 1, 2, 3, 4]) {
    const a = fit(reused, tick);
    const b = fit(plain, tick);
    same(a.plan, b.plan);
  }
  assert.equal(reused.exports.fit_kept(), count(reused));
});
