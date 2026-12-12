import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";
import buildWatcherHead from "../scripts/agent/scenes/figures/watcher_head.mjs";

const fresh = () => {
  const engine = create_agent_field(bytes);
  const handle = buildWatcherHead(engine);
  return { engine, handle };
};

test("the K1 head blockout sculpts an outward face, layers hair and rebuilds deterministically", () => {
  const { engine, handle } = fresh();
  assert.equal(engine.lastCode, 0);
  // every stroke moved vertices; the face plane, nose, brow and jaw all landed
  assert.ok(handle.moved > 500, `sculpt moved ${handle.moved} vertices`);
  const manifest = engine.installManifest();
  const headMesh = manifest.meshes.find((mesh) => mesh.id === handle.headMesh);
  assert.ok(headMesh, "the head mesh is in the install manifest");
  const vertices = Array.from(headMesh.vertices);
  const count = headMesh.vertexCount;
  let min = [Infinity, Infinity, Infinity];
  let max = [-Infinity, -Infinity, -Infinity];
  let front = 0;
  for (let vertex = 0; vertex < count; vertex += 1) {
    const base = vertex * 8;
    for (const axis of [0, 1, 2]) {
      min[axis] = Math.min(min[axis], vertices[base + axis]);
      max[axis] = Math.max(max[axis], vertices[base + axis]);
    }
    if (vertices[base + 2] > vertices[front * 8 + 2]) front = vertex;
  }
  // the face plane's front-most vertex must face the camera, not the brain (the
  // bug the first blockout exposed: the sculpt normal recompute had the cross
  // product in the opposite order and every recomputed normal pointed inward)
  assert.ok(vertices[front * 8 + 5] > 0.5, `the front-most normal points forward (${vertices[front * 8 + 5]})`);
  // the head is taller than it is wide; the face is not a flattened pancake
  const width = max[0] - min[0];
  const height = max[1] - min[1];
  const depth = max[2] - min[2];
  assert.ok(height >= width * 0.95, `head height ${height} against width ${width}`);
  assert.ok(depth >= width * 0.75, `head depth ${depth} against width ${width}`);
  // the hair is a cap plus nine layered locks, each a real mesh
  assert.equal(handle.hairs.length, 14);
  for (const hair of handle.hairs) {
    const mesh = manifest.meshes.find((item) => item.id === engine.observe().entities.find((entity) => entity.id === hair).meshId);
    assert.ok(mesh && mesh.vertexCount > 10, "a hair lock carries geometry");
  }
  const capMesh = manifest.meshes.find((mesh) => mesh.id === engine.observe().entities.find((entity) => entity.id === handle.cap).meshId);
  assert.ok(capMesh && capMesh.vertexCount > 100, "the hair cap carries geometry");
  // the three-view orbit really moves the camera
  const at = (tick) => engine.renderAt(tick).camera.position;
  assert.ok(Math.abs(at(0).z - at(40).x) < 0.01 && Math.abs(at(0).z) > 0.3, "front and side are different views");
  // the same commands rebuild the same state and plan
  const again = fresh();
  assert.equal(again.engine.observe().stateHashHex, engine.observe().stateHashHex);
  assert.equal(again.engine.renderAt(37).hashHex, engine.renderAt(37).hashHex);
  // and the scene passes the structural checks
  assert.equal(engine.lint().findings.filter((finding) => finding.severity === "error").length, 0);
  assert.equal(engine.checkPhysics().length, 0);
});
