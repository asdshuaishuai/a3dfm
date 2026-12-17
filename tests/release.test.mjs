import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, meshContentHash, textureContentHash } from "./helpers.mjs";

const fresh = () => create_agent_field(bytes);
// a triangle in the xy plane, its first vertex lifted along x
const triangle = (lift) => [
  lift, 0, 0, 0, 0, 1, 0, 0,
  1, 0, 0, 0, 0, 1, 1, 0,
  0, 1, 0, 0, 0, 1, 0, 1,
];
const TRIANGLE = [0, 1, 2];
// a square in the xy plane, the same lift on its first vertex
const quad = (lift) => [
  lift, 0, 0, 0, 0, 1, 0, 0,
  1, 0, 0, 0, 0, 1, 1, 0,
  1, 1, 0, 0, 0, 1, 1, 1,
  0, 1, 0, 0, 0, 1, 0, 1,
];
const QUAD = [0, 1, 2, 0, 2, 3];
const plain = (value) => ({ width: 1, height: 1, pixels: new Uint8Array([value, value, value, 255]), wrap: 1, filter: 0 });
const GONE = "0000000000000000";
const meshIds = (engine) => engine.installManifest().meshes.map((entry) => entry.id);

test("a released mesh frees its id: the next upload takes the lowest free one, whatever came before", () => {
  const engine = fresh();
  const first = engine.uploadMesh(triangle(0), TRIANGLE);
  const second = engine.uploadMesh(triangle(0.5), TRIANGLE);
  const third = engine.uploadMesh(triangle(0.25), TRIANGLE);
  assert.deepEqual([first.id, second.id, third.id], [1, 2, 3]);
  assert.equal(engine.meshCount(), 3);
  const before = engine.observe();
  const released = engine.releaseMesh(second.id);
  assert.deepEqual([released.code, released.diagnostics, engine.lastCode], [0, [], 0]);
  // the count is what the store holds, and a release touches no entity
  assert.equal(engine.meshCount(), 2);
  assert.equal(engine.meshHash(second.id), GONE);
  assert.equal(engine.observe().stateHashHex, before.stateHashHex);
  assert.equal(engine.observe().sequence, before.sequence);
  const fourth = engine.uploadMesh(triangle(0.75), TRIANGLE);
  assert.equal(fourth.id, second.id, "the lowest free id is used before a new one");
  assert.equal(fourth.hashHex, meshContentHash(triangle(0.75), TRIANGLE));
  assert.equal(engine.meshHash(fourth.id), fourth.hashHex);
  assert.equal(engine.meshCount(), 3);
  const fifth = engine.uploadMesh(triangle(0.125), TRIANGLE);
  assert.equal(fifth.id, 4);
  assert.equal(engine.meshCount(), 4);
  // the same uploads in a fresh engine hand out the same ids and hashes
  const direct = fresh();
  const ids = [triangle(0), triangle(0.75), triangle(0.25), triangle(0.125)].map((vertices) => direct.uploadMesh(vertices, TRIANGLE).id);
  assert.deepEqual(ids, [1, 2, 3, 4]);
  assert.equal(direct.meshHash(2), fourth.hashHex);
  // an id that is not a number is out of range, one that holds nothing is not found
  const stray = engine.releaseMesh("two");
  assert.equal(stray.code, -5);
  assert.deepEqual(stray.diagnostics.map((entry) => [entry.code, entry.command]), [["AF200", "releaseMesh"]]);
  assert.match(stray.diagnostics[0].message, /Accepted: id: an integer from 1 to 128/);
  assert.equal(engine.releaseMesh(0).code, -4);
  assert.equal(engine.releaseMesh(129).code, -4);
  assert.equal(engine.releaseMesh(3).code, 0);
  assert.equal(engine.releaseMesh(3).code, -4);
  assert.equal(engine.meshCount(), 3);
});

test("a mesh an entity draws is refused with that entity named, and nothing else changes", () => {
  const engine = fresh();
  const mesh = engine.buildMesh({ kind: "sphere" });
  const holder = engine.spawnMesh({ meshId: mesh.id }).lastSpawned;
  engine.camera([0, 0, 5], [0, 0, 0]);
  const before = engine.observe();
  const busy = engine.releaseMesh(mesh.id);
  assert.deepEqual([busy.code, engine.lastCode], [-7, -7]);
  assert.deepEqual(busy.diagnostics.map((entry) => [entry.code, entry.severity, entry.command, entry.param]), [["AF302", "error", "releaseMesh", "id"]]);
  assert.equal(busy.diagnostics[0].message, `mesh ${mesh.id} is still used by entity ${holder}: delete that entity, or point it at another mesh, first`);
  const after = engine.observe();
  assert.equal(after.stateHashHex, before.stateHashHex);
  assert.equal(after.sequence, before.sequence);
  assert.equal(engine.meshHash(mesh.id), mesh.hashHex);
  assert.equal(engine.meshCount(), 1);
  assert.deepEqual(meshIds(engine), [mesh.id]);
  // the entity gone, the mesh goes
  assert.equal(engine.delete(holder).lastError, 0);
  assert.equal(engine.releaseMesh(mesh.id).code, 0);
  assert.deepEqual(meshIds(engine), []);
  assert.equal(engine.meshCount(), 0);
  assert.equal(engine.spawnMesh({ meshId: mesh.id }).lastError, -4);
});

test("inside a revision a rollback brings a released mesh back as it was and forgets one that filled a hole", () => {
  const engine = fresh();
  const first = engine.uploadMesh(triangle(0), TRIANGLE);
  const second = engine.uploadMesh(triangle(0.5), TRIANGLE);
  const third = engine.uploadMesh(triangle(0.25), TRIANGLE);
  const holder = engine.spawnMesh({ meshId: first.id }).lastSpawned;
  engine.camera([0, 0, 5], [0, 0, 0]);
  assert.equal(engine.releaseMesh(second.id).code, 0);
  assert.equal(engine.beginRevision(), 0);
  // the hole is the lowest free id for a build as well
  const filler = engine.buildMesh({ kind: "sphere" });
  assert.equal(filler.id, second.id);
  // the candidate no longer draws the first mesh, so it can go
  assert.equal(engine.delete(holder).lastError, 0);
  assert.equal(engine.releaseMesh(first.id).code, 0);
  assert.equal(engine.spawnMesh({ meshId: filler.id }).lastError, 0);
  assert.deepEqual(meshIds(engine), [filler.id]);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.meshHash(first.id), first.hashHex, "the released mesh is back");
  assert.equal(engine.meshHash(second.id), GONE, "what the revision built into the hole is gone");
  assert.equal(engine.meshHash(third.id), third.hashHex);
  assert.equal(engine.meshCount(), 2);
  const manifest = engine.installManifest();
  assert.deepEqual(manifest.meshes.map((entry) => [entry.id, entry.hashHex, entry.vertices]), [[first.id, first.hashHex, triangle(0)]]);
  assert.ok(manifest.entities.some((entity) => entity.id === holder));
  assert.equal(engine.buildMesh({ kind: "sphere" }).id, second.id, "the hole is free again");
  // a baked mesh that the revision then releases comes back as it was before the bake
  assert.equal(engine.beginRevision(), 0);
  engine.bakeMesh(first.id, { curvature: true });
  const baked = engine.meshHash(first.id);
  assert.notEqual(baked, first.hashHex);
  assert.equal(engine.delete(holder).lastError, 0);
  assert.equal(engine.releaseMesh(first.id).code, 0);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.meshHash(first.id), first.hashHex);
  assert.deepEqual(engine.installManifest().meshes.map((entry) => [entry.id, entry.hashHex]), [[first.id, first.hashHex]]);
  // a commit keeps the release
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.releaseMesh(third.id).code, 0);
  assert.equal(engine.commitRevision().lastError, 0);
  assert.equal(engine.meshHash(third.id), GONE);
  // and so does a transaction that fails after it: the rollback brings the mesh back
  const fourth = engine.uploadMesh(triangle(0.75), TRIANGLE);
  assert.equal(fourth.id, third.id);
  assert.throws(() => engine.transact(() => {
    engine.releaseMesh(fourth.id);
    engine.move(99, [0, 0, 0]);
  }), /there is no entity or resource with that id/);
  assert.equal(engine.meshHash(fourth.id), fourth.hashHex);
  assert.deepEqual(meshIds(engine), [first.id]);
  // the first, the sphere built into the second's hole and the fourth
  assert.equal(engine.meshCount(), 3);
});

test("what a revision made itself is nobody's to put back: released or coloured in the same revision, a rollback leaves nothing of it", () => {
  const engine = fresh();
  const first = engine.uploadMesh(triangle(0), TRIANGLE);
  const second = engine.uploadMesh(triangle(0.5), TRIANGLE);
  // a hole from before the revision is the lowest free id for what it makes
  assert.equal(engine.releaseMesh(first.id).code, 0);
  // made and released in one revision
  assert.equal(engine.beginRevision(), 0);
  const made = engine.uploadMesh(triangle(0.25), TRIANGLE);
  assert.equal(made.id, first.id);
  assert.equal(engine.releaseMesh(made.id).code, 0);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.meshHash(first.id), GONE);
  assert.equal(engine.meshCount(), 1);
  // made and given vertex colours in one revision
  assert.equal(engine.beginRevision(), 0);
  const coloured = engine.uploadMesh(triangle(0.25), TRIANGLE);
  assert.equal(coloured.id, first.id);
  assert.equal(engine.vertexColours(coloured.id, [1, 0, 0, 1, 0, 0, 1, 0, 0]).lastError, 0);
  // a colouring refused for the wrong count is refused before the store is touched: it changes nothing
  assert.equal(engine.vertexColours(coloured.id, [1, 0, 0]).lastError, -5);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.meshHash(first.id), GONE);
  assert.equal(engine.meshCount(), 1);
  // built into the hole, then released
  assert.equal(engine.beginRevision(), 0);
  const filler = engine.buildMesh({ kind: "sphere" });
  assert.equal(filler.id, first.id);
  assert.equal(engine.releaseMesh(filler.id).code, 0);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.meshHash(first.id), GONE);
  assert.equal(engine.meshCount(), 1);
  // the hole is free again: the next upload takes it
  assert.equal(engine.uploadMesh(triangle(0.125), TRIANGLE).id, first.id);
  // a mesh the revision releases whose slot it then fills and bakes: the one that comes back is the original
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.releaseMesh(second.id).code, 0);
  const refill = engine.uploadMesh(triangle(0.75), TRIANGLE);
  assert.equal(refill.id, second.id);
  assert.equal(engine.bakeMesh(refill.id, { curvature: true }).lastError, 0);
  assert.notEqual(engine.meshHash(refill.id), refill.hashHex);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.meshHash(second.id), second.hashHex);
  assert.equal(engine.meshCount(), 2);
  // a commit keeps a release of what the revision made
  assert.equal(engine.beginRevision(), 0);
  const gone = engine.buildMesh({ kind: "sphere" });
  assert.notEqual(gone.id, first.id);
  assert.equal(engine.releaseMesh(gone.id).code, 0);
  assert.equal(engine.commitRevision().lastError, 0);
  assert.equal(engine.meshHash(gone.id), GONE);
  assert.equal(engine.meshCount(), 2);
  // the texture twin
  const tone = engine.uploadTexture(plain(7));
  const other = engine.uploadTexture(plain(9));
  assert.equal(engine.releaseTexture(tone.id).code, 0);
  assert.equal(engine.beginRevision(), 0);
  const madeTexture = engine.uploadTexture(plain(5));
  assert.equal(madeTexture.id, tone.id);
  assert.equal(engine.releaseTexture(madeTexture.id).code, 0);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.textureCount(), 1);
  assert.equal(engine.uploadTexture(plain(3)).id, tone.id);
  assert.equal(other.id, 2);
});

test("a mesh uploaded into a released id is a new mesh to everything that reads the id", () => {
  const engine = fresh();
  const one = engine.uploadMesh(triangle(0), TRIANGLE);
  const two = engine.uploadMesh(triangle(0.5), TRIANGLE);
  const three = engine.uploadMesh(triangle(0.25), TRIANGLE);
  assert.equal(engine.releaseMesh(two.id).code, 0);
  const square = engine.uploadMesh(quad(0), QUAD);
  assert.equal(square.id, two.id);
  assert.equal(square.hashHex, meshContentHash(quad(0), QUAD));
  // updateMesh goes by the vertex count of what sits there now
  assert.equal(engine.updateMesh(square.id, triangle(0.75)), -5);
  assert.equal(engine.meshHash(square.id), square.hashHex);
  const flat = new Array(32).fill(0);
  assert.equal(engine.updateMesh(square.id, flat), 0);
  assert.equal(engine.meshHash(square.id), meshContentHash(flat, QUAD));
  // the manifest lists meshes in id order, whatever order they came in
  for (const mesh of [three, square, one]) engine.spawnMesh({ meshId: mesh.id });
  assert.deepEqual(meshIds(engine), [one.id, square.id, three.id]);
  assert.equal(engine.installManifest().meshes[1].vertices.length, 32);
});

test("a released texture hands its bytes back, is refused while an entity uses it, and takes its id back", () => {
  const engine = fresh();
  const bright = engine.uploadTexture({ width: 2, height: 2, pixels: new Uint8Array(16).fill(200), wrap: 1, filter: 0 });
  const dim = engine.uploadTexture({ width: 2, height: 2, pixels: new Uint8Array(16).fill(100), wrap: 1, filter: 0 });
  assert.deepEqual([bright.id, dim.id], [1, 2]);
  const holder = engine.spawn({ shape: "orb" }).lastSpawned;
  assert.equal(engine.texture(holder, bright.id).lastError, 0);
  assert.equal(engine.textureTotalBytes(), 32);
  const busy = engine.releaseTexture(bright.id);
  assert.deepEqual([busy.code, busy.diagnostics[0].code, engine.lastCode], [-7, "AF302", -7]);
  assert.equal(busy.diagnostics[0].message, `texture ${bright.id} is still used by entity ${holder}: delete that entity, or point it at another texture, first`);
  assert.equal(engine.textureTotalBytes(), 32);
  assert.equal(engine.texture(holder, 0).lastError, 0);
  const released = engine.releaseTexture(bright.id);
  assert.deepEqual([released.code, released.diagnostics], [0, []]);
  assert.equal(engine.textureTotalBytes(), 16);
  assert.equal(engine.textureCount(), 1);
  assert.equal(engine.textureHash(bright.id), GONE);
  const wide = new Uint8Array(64).fill(50);
  const next = engine.uploadTexture({ width: 4, height: 4, pixels: wide, wrap: 1, filter: 0 });
  assert.equal(next.id, bright.id);
  assert.equal(next.hashHex, textureContentHash(4, 4, 1, 0, wide));
  assert.equal(engine.textureTotalBytes(), 80);
  assert.equal(engine.textureCount(), 2);
  assert.equal(engine.releaseTexture(0).code, -4);
  assert.equal(engine.releaseTexture(65).code, -4);
  assert.equal(engine.releaseTexture("one").code, -5);
  // the id holds the 4x4 texture now, so it is that one the release takes
  assert.equal(engine.releaseTexture(bright.id).code, 0);
  assert.equal(engine.releaseTexture(bright.id).code, -4);
  assert.equal(engine.textureTotalBytes(), 16);
  assert.equal(engine.texture(holder, dim.id).lastError, 0);
  // a rollback brings a released texture back, and what filled its slot goes
  assert.equal(engine.beginRevision(), 0);
  // the candidate no longer uses it once the entity is gone
  assert.equal(engine.releaseTexture(dim.id).code, -7);
  assert.equal(engine.delete(holder).lastError, 0);
  assert.equal(engine.releaseTexture(dim.id).code, 0);
  const filler = engine.uploadTexture({ width: 2, height: 2, pixels: new Uint8Array(16).fill(25), wrap: 1, filter: 0 });
  assert.equal(filler.id, 1, "the hole the earlier release left comes first");
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.textureHash(dim.id), dim.hashHex);
  assert.equal(engine.textureHash(1), GONE);
  assert.equal(engine.textureTotalBytes(), 16);
  assert.deepEqual([1, 3].map(() => engine.uploadTexture(plain(7)).id), [1, 3]);
});

test("the spec caches forget a released texture, so the same spec makes a new one", () => {
  const engine = fresh();
  const spec = { kind: "wood", width: 4, height: 4, seed: 1 };
  const wood = engine.uploadProceduralTexture(spec);
  assert.equal(engine.uploadProceduralTexture(spec).id, wood.id, "the same spec answers with the texture that exists");
  assert.equal(engine.releaseTexture(wood.id).code, 0);
  const taker = engine.uploadTexture(plain(9));
  assert.equal(taker.id, wood.id, "the released id is the lowest free one");
  const again = engine.uploadProceduralTexture(spec);
  assert.notEqual(again.id, taker.id, "the spec does not answer with the texture that took the id");
  assert.equal(again.hashHex, wood.hashHex);
  assert.equal(engine.textureHash(taker.id), taker.hashHex);
  // the same for a texture painted over a mesh
  const mesh = engine.buildMesh({ kind: "plane" });
  const paint = { meshId: mesh.id, channel: "color", resolution: 16, iterations: 2, diffusivity: 1, edge: 0.0625, seeds: [{ u: 0.5, v: 0.5, color: 0xff0000 }] };
  const painted = engine.paint(paint);
  assert.equal(painted.code, 0);
  assert.equal(engine.paint(paint).id, painted.id);
  assert.equal(engine.releaseTexture(painted.id).code, 0);
  const second = engine.uploadTexture(plain(7));
  assert.equal(second.id, painted.id);
  assert.notEqual(engine.paint(paint).id, second.id);
  assert.equal(engine.textureHash(second.id), second.hashHex);
});

test("a full store takes an upload again once a slot is released", () => {
  const engine = fresh();
  for (let index = 1; index <= 128; index += 1) {
    assert.equal(engine.uploadMesh(triangle(0), TRIANGLE).id, index);
  }
  assert.equal(engine.uploadMesh(triangle(0), TRIANGLE).code, -3);
  assert.equal(engine.meshCount(), 128);
  for (const id of [7, 40, 128]) assert.equal(engine.releaseMesh(id).code, 0);
  assert.equal(engine.meshCount(), 125);
  assert.deepEqual([7, 40, 128].map(() => engine.uploadMesh(triangle(0), TRIANGLE).id), [7, 40, 128]);
  assert.equal(engine.uploadMesh(triangle(0), TRIANGLE).code, -3);
  assert.equal(engine.releaseMesh(3).code, 0);
  assert.equal(engine.buildMesh({ kind: "sphere" }).id, 3);
  assert.equal(engine.meshCount(), 128);
  // the texture budget is bytes: eight 1 MiB textures fill it, a ninth waits for a release
  const pixels = new Uint8Array(512 * 512 * 4);
  const big = { width: 512, height: 512, pixels, wrap: 1, filter: 1 };
  for (let index = 0; index < 8; index += 1) assert.equal(engine.uploadTexture(big).code, 0);
  assert.equal(engine.uploadTexture(big).code, -3);
  assert.equal(engine.releaseTexture(5).code, 0);
  assert.equal(engine.uploadTexture(big).id, 5);
  assert.equal(engine.textureCount(), 8);
  assert.equal(engine.uploadTexture(big).code, -3);
});

test("the batch protocol releases, names a refused release, and rolls one back with everything else", () => {
  const engine = fresh();
  const mesh = engine.buildMesh({ kind: "sphere" });
  const holder = engine.spawnMesh({ meshId: mesh.id }).lastSpawned;
  const card = engine.uploadTexture({ width: 1, height: 1, pixels: new Uint8Array([200, 0, 0, 255]), wrap: 1, filter: 0 });
  engine.texture(holder, card.id);
  const spare = engine.uploadMesh(triangle(0), TRIANGLE);
  const done = engine.patchScene({ ops: [{ method: "releaseMesh", args: [spare.id] }] });
  assert.deepEqual([done.code, done.failedOp, done.created.length, engine.meshHash(spare.id)], [0, -1, 0, GONE]);
  const refused = engine.patchScene({ ops: [{ method: "releaseTexture", args: [card.id] }] });
  assert.deepEqual([refused.code, refused.failedOp, refused.failedMethod, refused.error], [-7, 0, "releaseTexture", "still in use"]);
  assert.deepEqual(refused.diagnostics.map((entry) => [entry.code, entry.op, entry.param]), [["AF302", 0, "id"]]);
  const before = engine.observe().stateHashHex;
  // a release sits in the revision like any other op: a later failure brings it back,
  // and what a build put into the released slot goes
  const undone = engine.patchScene({
    ops: [
      { method: "delete", args: [holder] },
      { method: "releaseMesh", args: [mesh.id] },
      { method: "releaseTexture", args: [card.id] },
      { method: "buildMesh", args: [{ kind: "sphere" }] },
      { method: "move", args: [99, [0, 0, 0]] },
    ],
  });
  assert.deepEqual([undone.code, undone.failedOp, undone.failedMethod], [-4, 4, "move"]);
  assert.equal(engine.meshHash(mesh.id), mesh.hashHex);
  assert.equal(engine.textureHash(card.id), card.hashHex);
  assert.equal(engine.meshCount(), 1);
  assert.deepEqual(meshIds(engine), [mesh.id]);
  assert.equal(engine.observe().stateHashHex, before);
  // a committed batch leaves the release, and the manifest follows
  const kept = engine.patchScene({
    ops: [{ method: "delete", args: [holder] }, { method: "releaseMesh", args: [mesh.id] }, { method: "releaseTexture", args: [card.id] }],
  });
  assert.deepEqual([kept.code, engine.meshHash(mesh.id), engine.textureHash(card.id), meshIds(engine)], [0, GONE, GONE, []]);
  // a build after that takes the lowest free id, and applyScene reports it
  const scene = engine.applyScene({
    ops: [{ method: "buildMesh", args: [{ kind: "sphere" }] }, { method: "spawnMesh", args: [{ meshId: 1 }] }],
  });
  assert.equal(scene.code, 0);
  assert.deepEqual(scene.created.map((entry) => [entry.op, entry.method, entry.id]).slice(0, 1), [[0, "buildMesh", 1]]);
  assert.deepEqual(meshIds(engine), [1]);
});
