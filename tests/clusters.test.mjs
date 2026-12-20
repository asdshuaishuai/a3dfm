// The blocks of what a frame draws (GM-15's cluster culling): a mesh's index buffer cut
// into blocks, each with the sphere that holds it, and per frame which blocks each class of
// passes draws. The plan does not change — the words are derived from it and join no hash —
// and what a class leaves out lies wholly outside what that class projects, block by block,
// on the chapters that have something to leave out. Switched off (`cluster_culling`), every
// draw is whole and the plan is the same.
import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field, frame_cost } from "../_build/js/release/build/packages/runtime/runtime.js";
import { headless_build_scene, headless_scene_list } from "../_build/js/release/build/demo/src/src.js";
import { ABI, bytes, sameBytes } from "./helpers.mjs";

const HEADER = ABI.clusterHeaderWords;
const WORDS = ABI.clusterWords;
const BLOCK = ABI.clusterIndices;
// the pool follows the records the plan has
const pool = (words) => HEADER + words[3] * WORDS;
const VIEW = 0;
const CAST = 1;
// a floor of 144 tiles a unit across, 512 triangles each: a block is one tile, so
// what the frame leaves out is read tile by tile
const TILES = 12;
const TILE_TRIANGLES = 512;
const FLOOR_TRIANGLES = TILES * TILES * TILE_TRIANGLES;
const CUBE = 0;
const ORB = 1;
const TORUS = 2;
const CYLINDER = 3;
const MESH = 4;
// a built-in shape's own triangles, and the radius of the sphere about its origin that holds it
const SHAPE_TRIANGLES = { [CUBE]: 12, [ORB]: 1280, [TORUS]: 768, [CYLINDER]: 128 };
const SHAPE_RADIUS = { [CUBE]: Math.sqrt(3), [ORB]: 1, [TORUS]: Math.sqrt(2.0625), [CYLINDER]: Math.sqrt(3) };

// the floor, and a cube on it; the camera looks along the floor from one corner
function floored() {
  const engine = create_agent_field(bytes);
  const tile = engine.buildMesh({ kind: "plane", width: 1, depth: 1, segmentsX: 16, segmentsZ: 16 });
  assert.equal(tile.code, 0, "the tile is built");
  assert.equal(tile.triangles, TILE_TRIANGLES);
  assert.equal(TILE_TRIANGLES * 3, BLOCK, "a tile is one block");
  const parts = [];
  for (let row = 0; row < TILES; row += 1) {
    for (let column = 0; column < TILES; column += 1) parts.push({ meshId: tile.id, position: [column - (TILES - 1) / 2, 0, row - (TILES - 1) / 2] });
  }
  const floor = engine.buildMesh({ kind: "merge", parts });
  assert.equal(floor.code, 0, "the floor is built");
  assert.equal(floor.triangles, FLOOR_TRIANGLES);
  engine.spawnMesh({ meshId: floor.id, position: [0, -0.5, 0], scale: [1, 1, 1], color: 0x808080 });
  const cube = engine.spawn({ shape: "cube", position: [0.4, 0, 0.2], scale: [0.5, 0.5, 0.5], color: 0xff8844 }).lastSpawned;
  engine.cameraFocal([-2, 2.2, 3.4], [0.8, -0.2, -0.6], 2.4);
  // a frame that meets a mesh's geometry for the first time only notes it: a mesh updated
  // every frame is never read by blocks, and never pays to be. So the floor is noted on
  // this frame and read from the next on
  engine.renderPlan();
  again(engine, cube);
  return { engine, cube };
}

// a command that moves no pixel and lays the plan out again: the same tick of the same
// revision is evaluated once
const again = (engine, cube) => engine.label(cube, "again");

// what a record of the plan says of its blocks for a class: whole, none, or the runs
function cover(words, record, class_) {
  const count = words[HEADER + record * WORDS + class_ * 2 + 1];
  if (count === 0) return { kind: "whole", runs: [] };
  if (count === -1) return { kind: "none", runs: [] };
  const first = words[HEADER + record * WORDS + class_ * 2];
  const runs = [];
  const at = pool(words) + first;
  for (let run = 0; run < count; run += 1) runs.push([words[at + run * 2], words[at + run * 2 + 1]]);
  return { kind: "runs", runs };
}

test("clusters: the plan is the same with its blocks read and not, and the words name the plan they were written for", () => {
  const { engine, cube } = floored();
  engine.exports.cluster_culling(0);
  again(engine, cube);
  const off = engine.renderPlan();
  const offWords = off.clusters.slice();
  assert.equal(engine.exports.cluster_left_view(), 0);
  assert.equal(engine.exports.cluster_reads(), 0, "nothing is read block by block");
  // switched off, every record is whole and the pool is empty: the header alone
  assert.equal(offWords[0], 0x434c5354);
  assert.equal(offWords[1], 1);
  assert.equal(offWords[2], BLOCK);
  assert.equal(offWords[3], off.entityCount);
  assert.equal(offWords[4], 0);
  assert.equal(offWords.length, HEADER + off.entityCount * WORDS);
  for (let word = HEADER; word < offWords.length; word += 1) assert.equal(offWords[word], 0);
  // the words are what the renderer reads, not what a tool observes
  assert.equal(Object.keys(off).includes("clusters"), false);
  engine.exports.cluster_culling(1);
  again(engine, cube);
  const on = engine.renderPlan();
  // the plan's own words and hashes are what they were: the blocks join nothing
  sameBytes(on.words, off.words);
  assert.equal(on.planHashHex, off.planHashHex);
  assert.equal(on.snapshotHashHex, off.snapshotHashHex);
  // and the header carries the plan's hash and its record count
  const words = on.clusters;
  assert.equal(words[3], on.entityCount);
  assert.equal(words[5] | 0, on.words[22] | 0);
  assert.equal(words[6] | 0, on.words[23] | 0);
  const floor = on.draws.findIndex((draw) => draw.shape === MESH);
  const view = cover(words, floor, VIEW);
  assert.equal(view.kind, "runs", "the floor is read block by block for the camera");
  assert.ok(view.runs.length >= 2, "in more than one run");
  assert.ok(view.runs.every(([first, count]) => first >= 0 && count >= 1 && first + count <= TILES * TILES));
  assert.ok(view.runs.every(([first], index) => index === 0 || first > view.runs[index - 1][0] + view.runs[index - 1][1]), "the runs are in the order of the index buffer, none touching the next");
  // the cube has no blocks: whole for the camera
  const small = cover(words, on.draws.findIndex((draw) => draw.shape === CUBE), VIEW);
  assert.equal(small.kind, "whole");
  assert.ok(engine.exports.cluster_left_view() > FLOOR_TRIANGLES / 4, "more than a quarter of the floor is left out of the frame");
  assert.ok(engine.exports.cluster_left_cast() >= 0);
  // the cube, a shape, is never read; the floor is, by the sides it can leave out by
  assert.ok(engine.exports.cluster_reads() >= 1 && engine.exports.cluster_reads() <= 2, `${engine.exports.cluster_reads()} reads: the floor's, for a class at the most each`);
  // the cost model counts what each pass draws: no more with the blocks than without
  const tier = {};
  const before = frame_cost(off, engine.installManifest(), tier);
  const after = frame_cost(on, engine.installManifest(), tier);
  for (const backend of ["webgl2", "webgpu"]) {
    assert.ok(after[backend].total < before[backend].total, `${backend}: ${after[backend].total} against ${before[backend].total}`);
  }
});

// the camera's six sides as their signed distances, from the plan's own camera the way the
// renderers build their view-projection (double precision here)
const sub = (a, b) => a.map((value, lane) => value - b[lane]);
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const unit = (a) => a.map((value) => value / Math.sqrt(dot(a, a)));
const cameraSides = (plan) => {
  const eye = [plan.camera.position.x, plan.camera.position.y, plan.camera.position.z];
  const f = unit(sub([plan.camera.target.x, plan.camera.target.y, plan.camera.target.z], eye));
  const r = unit(cross(f, [0, 1, 0]));
  const u = cross(r, f);
  const across = (p) => dot(sub(p, eye), r);
  const slopeX = plan.width / plan.height / plan.camera.focal;
  const slopeY = 1 / plan.camera.focal;
  const normX = Math.sqrt(1 + slopeX * slopeX);
  const normY = Math.sqrt(1 + slopeY * slopeY);
  return [
    (p) => dot(sub(p, eye), f) - 0.05,
    (p) => 200 - dot(sub(p, eye), f),
    (p) => -(across(p) - slopeX * dot(sub(p, eye), f)) / normX,
    (p) => (across(p) + slopeX * dot(sub(p, eye), f)) / normX,
    (p) => -(dot(sub(p, eye), u) - slopeY * dot(sub(p, eye), f)) / normY,
    (p) => (dot(sub(p, eye), u) + slopeY * dot(sub(p, eye), f)) / normY,
  ];
};
// the key light's shadow box, in the light's own frame as `light_view_projection` places it
const shadowSides = (plan) => {
  const eye = [plan.light.position.x, plan.light.position.y, plan.light.position.z];
  const z = unit(eye);
  const x = unit(cross([0, 1, 0], z));
  const y = cross(z, x);
  const box = plan.shadowBox;
  return [
    (p) => box.half - (dot(sub(p, eye), x) - box.centre.x),
    (p) => box.half + (dot(sub(p, eye), x) - box.centre.x),
    (p) => box.half - (dot(sub(p, eye), y) - box.centre.y),
    (p) => box.half + (dot(sub(p, eye), y) - box.centre.y),
    (p) => -dot(sub(p, eye), z) - box.near,
    (p) => box.far + dot(sub(p, eye), z),
  ];
};
// is the triangle wholly past one of the sides, by a margin at least?
const past = (sides, points, margin) => sides.some((side) => points.every((point) => side(point) < -margin));
// is the sphere wholly past one of the sides?
const pastSphere = (sides, centre, radius) => sides.some((side) => side(centre) + radius < -0.001);

// every triangle of every block a class leaves out lies wholly outside what the class
// projects, and a shape left out whole is outside by its sphere; what a frame leaves out
// is returned, in triangles, per class
function leavesOut(plan, manifest, engine) {
  const words = plan.clusters;
  assert.ok(words, "the plan carries its block words");
  assert.equal(words[5] | 0, plan.words[22] | 0);
  assert.equal(words[6] | 0, plan.words[23] | 0);
  assert.equal(words[3], plan.entityCount);
  const meshes = new Map(manifest.meshes.map((mesh) => [mesh.id, mesh]));
  const camera = cameraSides(plan);
  // a lamp's cone is not read by sides here: what casts is judged where no lamp casts
  const shadows = plan.environment.lampShadows > 0 ? null : shadowSides(plan);
  const left = [0, 0];
  let runs = 0;
  for (let record = 0; record < plan.entityCount; record += 1) {
    const draw = plan.draws[record];
    const read = [cover(words, record, VIEW), cover(words, record, CAST)];
    if (draw.particleCount > 0) {
      for (const class_ of [VIEW, CAST]) assert.equal(read[class_].kind, "whole", `record ${record} (${draw.id}), a particle system's draw, is whole`);
      continue;
    }
    if (draw.shape !== MESH) {
      // a built-in shape has no blocks: none of it is drawn in a class only when the
      // sphere the frame reads it by is wholly outside what the class projects
      const centre = [draw.position.x, draw.position.y, draw.position.z];
      const radius = SHAPE_RADIUS[draw.shape] * Math.max(Math.abs(draw.scale.x), Math.abs(draw.scale.y), Math.abs(draw.scale.z));
      for (const [class_, sides] of [[VIEW, camera], [CAST, shadows]]) {
        assert.notEqual(read[class_].kind, "runs", `shape ${draw.id} has no blocks to read`);
        if (read[class_].kind !== "none" || sides === null) continue;
        assert.ok(pastSphere(sides, centre, radius), `shape ${draw.id} is left out of ${class_ === VIEW ? "the frame" : "the shadow box"} and its sphere reaches into it`);
        left[class_] += SHAPE_TRIANGLES[draw.shape];
      }
      continue;
    }
    const mesh = meshes.get(draw.meshId);
    if (!mesh || mesh.indices.length % 3 !== 0) continue;
    const indices = mesh.indices;
    const vertices = mesh.vertices;
    const m = draw.model;
    const place = (index) => {
      const at = indices[index] * 8;
      return [
        m[0] * vertices[at] + m[4] * vertices[at + 1] + m[8] * vertices[at + 2] + m[12],
        m[1] * vertices[at] + m[5] * vertices[at + 1] + m[9] * vertices[at + 2] + m[13],
        m[2] * vertices[at] + m[6] * vertices[at + 1] + m[10] * vertices[at + 2] + m[14],
      ];
    };
    const blocks = Math.ceil(indices.length / BLOCK);
    for (const [class_, sides] of [[VIEW, camera], [CAST, shadows]]) {
      const kept = new Uint8Array(blocks);
      if (read[class_].kind === "runs") {
        runs += 1;
        for (const [first, count] of read[class_].runs) for (let block = first; block < first + count; block += 1) kept[block] = 1;
      }
      if (read[class_].kind === "whole" || sides === null) continue;
      for (let block = 0; block < blocks; block += 1) {
        if (kept[block]) continue;
        for (let index = block * BLOCK; index < Math.min(indices.length, (block + 1) * BLOCK); index += 3) {
          const points = [place(index), place(index + 1), place(index + 2)];
          assert.ok(past(sides, points, 0.001), `draw ${draw.id}, block ${block}, triangle ${index / 3} of ${indices.length / 3} is left out of ${class_ === VIEW ? "the frame" : "the shadow box"} and reaches into it: ${JSON.stringify(points)}`);
          left[class_] += 1;
        }
      }
    }
  }
  assert.equal(left[VIEW], engine.exports.cluster_left_view(), "what the host says it left out of the frame");
  assert.equal(left[CAST], engine.exports.cluster_left_cast(), "what the host says it left of what casts");
  // every record read in runs was a read; a read may also find the draw whole
  assert.ok(engine.exports.cluster_reads() >= runs, `${runs} records in runs of ${engine.exports.cluster_reads()} reads`);
  return { left, runs };
}

test("clusters: what the frame leaves out lies wholly outside the frame and the shadow box, block by block", () => {
  const { engine } = floored();
  const plan = engine.renderPlan();
  const { left, runs } = leavesOut(plan, engine.installManifest(), engine);
  assert.ok(left[VIEW] > FLOOR_TRIANGLES / 4, `the floor: ${left.join(" + ")} triangles left out`);
  assert.ok(runs >= 1, `${runs} class readings in runs`);
});

test("clusters: the chapters that have something to leave out leave out only what no pass can show", () => {
  const ticks = { lens: [90, 200], solar: [120, 200], pelican: [180, 260] };
  const metas = headless_scene_list().filter((meta) => ticks[meta.id]);
  assert.deepEqual(metas.map((meta) => meta.id).sort(), Object.keys(ticks).sort());
  let whole = 0;
  let left = 0;
  let runs = 0;
  for (const meta of metas) {
    const engine = create_agent_field(bytes);
    engine.transact(() => headless_build_scene(engine, meta.id));
    // the first frame only notes each mesh's geometry: read from the second on
    engine.renderAt(ticks[meta.id][0]);
    engine.label(engine.observe().entities[0].id, "noted");
    for (const tick of ticks[meta.id]) {
      const plan = engine.renderAt(tick);
      const out = leavesOut(plan, engine.installManifest(), engine);
      whole += plan.triangles;
      left += out.left[VIEW];
      runs += out.runs;
    }
  }
  // the reading is not vacuous: these frames leave a share of what they submit out of the
  // frame, some of it block by block
  assert.ok(left > whole * 0.1, `${left} of ${whole} triangles left out of the frame`);
  assert.ok(runs >= 4, `${runs} class readings in runs`);
});
