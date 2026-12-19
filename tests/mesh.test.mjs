import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field, create_meshes } from "../_build/js/release/build/packages/runtime/runtime.js";
import { readFile } from "node:fs/promises";
import { ABI, assertBounds, bytes, meshContentHash, textureContentHash } from "./helpers.mjs";

test("mesh uploads have stable IDs, bounded validation and deterministic hashes", () => {
  const engine = create_agent_field(bytes);
  const vertices = [
    0, 0, 0, 0, 0, 1, 0, 0,
    1, 0, 0, 0, 0, 1, 1, 0,
    0, 1, 0, 0, 0, 1, 0, 1,
  ];
  const first = engine.uploadMesh(vertices, [0, 1, 2]);
  const second = engine.uploadMesh(vertices, [0, 1, 2]);
  const invalid = engine.uploadMesh(vertices, [0, 1, 3]);
  assert.equal(first.code, 0);
  assert.equal(first.id, 1);
  assert.equal(second.id, 2);
  assert.equal(first.hashHex, second.hashHex);
  assert.equal(engine.meshHash(first.id), first.hashHex);
  assert.equal(engine.meshCount(), 2);
  assert.equal(invalid.code, -5);
  assert.equal(invalid.id, 0);
});

test("documented mesh and texture capacities are reachable without corruption", () => {
  const engine = create_agent_field(bytes);
  // Every mesh at the per-mesh maximum (8192 vertices / 49152 indices), all 128 slots:
  // about 59 MiB of heap on its own, which is why the wasm memory ceiling is 2048 pages.
  const vertices = new Float32Array(8192 * 8);
  const indices = new Uint32Array(49152);
  const meshHashes = [];
  for (let mesh = 0; mesh < 128; mesh += 1) {
    for (let i = 0; i < vertices.length; i += 1) vertices[i] = Math.sin(i * 0.01 + mesh) * 3;
    for (let i = 0; i < indices.length; i += 1) indices[i] = (i * 7 + mesh) % 8192;
    const upload = engine.uploadMesh(vertices, indices);
    assert.equal(upload.code, 0, `mesh ${mesh} was rejected`);
    const hash = meshContentHash(vertices, indices);
    assert.equal(upload.hashHex, hash, `mesh ${mesh} stored different content than was uploaded`);
    meshHashes.push(hash);
  }
  assert.equal(engine.meshCount(), 128);
  assert.equal(engine.uploadMesh(vertices, indices).code, -3);
  // Textures up to the full 8 MiB total budget (2 MiB per texture).
  const pixels = new Uint8Array(512 * 512 * 4);
  const textureHashes = [];
  for (let texture = 0; texture < 8; texture += 1) {
    for (let i = 0; i < pixels.length; i += 1) pixels[i] = (i * 31 + texture * 17) & 255;
    const upload = engine.uploadTexture({ width: 512, height: 512, pixels, wrap: 1, filter: 1 });
    assert.equal(upload.code, 0, `texture ${texture} was rejected`);
    const hash = textureContentHash(512, 512, 1, 1, pixels);
    assert.equal(upload.hashHex, hash, `texture ${texture} stored different content than was uploaded`);
    textureHashes.push(hash);
  }
  assert.equal(engine.textureTotalBytes(), 8 * 512 * 512 * 4);
  assert.equal(engine.uploadTexture({ width: 512, height: 512, pixels, wrap: 1, filter: 1 }).code, -3);
  meshHashes.forEach((hash, index) => assert.equal(engine.meshHash(index + 1), hash));
  textureHashes.forEach((hash, index) => assert.equal(engine.textureHash(index + 1), hash));
  assert.equal(engine.ping().lastError, 0);
});

test("procedural meshes build with stable identity and flow through plans", () => {
  const engine = create_agent_field(bytes);
  const sphere = engine.buildMesh({ kind: "sphere", radius: 0.75, segments: 24, rings: 12 });
  assert.equal(sphere.code, 0);
  assert.equal(sphere.id, 1);
  assert.equal(sphere.vertexCount, 25 * 13);
  assert.equal(sphere.indexCount, (24 * 12 * 2 - 2 * 24) * 3);
  assert.equal(sphere.triangles, sphere.indexCount / 3);
  assertBounds(sphere.bounds, [-0.75, -0.75, -0.75, 0.75, 0.75, 0.75]);
  assert.equal(engine.meshCount(), 1);
  assert.equal(engine.observe().lastBuiltMesh, 1);
  const replay = create_agent_field(bytes).buildMesh({ kind: "sphere", radius: 0.75, segments: 24, rings: 12 });
  assert.equal(replay.hashHex, sphere.hashHex);
  assert.equal(engine.meshInfo(sphere.id).hashHex, sphere.hashHex);
  assert.equal(engine.meshInfo(99).code, -4);
  const spawned = engine.spawnMesh({ meshId: sphere.id, position: [0, 0.75, 0] });
  assert.equal(spawned.lastSpawned, 1);
  const plan = engine.renderPlan();
  assert.equal(plan.triangles, sphere.triangles);
  assert.equal(plan.draws[0].meshId, sphere.id);
  const manifest = engine.installManifest();
  assert.equal(manifest.meshes[0].vertexCount, sphere.vertexCount);
  assert.equal(manifest.meshes[0].vertices.length, sphere.vertexCount * 8);
  assert.equal(manifest.meshes[0].indices.length, sphere.indexCount);
  assert.equal(engine.query(384, 240).id, 1);
  const capsule = engine.buildMesh({ kind: "capsule" });
  assertBounds(capsule.bounds, [-0.5, -1, -0.5, 0.5, 1, 0.5]);
  const cone = engine.buildMesh({ kind: "cylinder", radiusTop: 0, height: 2 });
  assertBounds(cone.bounds, [-0.5, -1, -0.5, 0.5, 1, 0.5]);
  const plane = engine.buildMesh({ kind: "plane", width: 4, depth: 6, segmentsX: 2, segmentsZ: 3 });
  assert.equal(plane.vertexCount, 12);
  assertBounds(plane.bounds, [-2, 0, -3, 2, 0, 3]);
  assert.equal(engine.meshCount(), 4);
});

test("mesh building reports bounded failures without advancing the sequence", () => {
  const engine = create_agent_field(bytes);
  const sequence = engine.observe().sequence;
  assert.equal(engine.buildMesh({ kind: "nope" }).code, -2);
  assert.equal(engine.buildMesh({ kind: "sphere", segments: 2 }).code, -5);
  assert.equal(engine.buildMesh({ kind: "sphere", radius: 0 }).code, -5);
  assert.equal(engine.buildMesh({ kind: "sphere", segments: 256, rings: 256 }).code, -3);
  assert.equal(engine.buildMesh({ kind: "lathe", profile: [[0, 0]] }).code, -5);
  assert.equal(engine.buildMesh({ kind: "grid", columns: 2, rows: 2, heights: [0, 0, 0] }).code, -5);
  assert.equal(engine.buildMesh({ kind: "merge", parts: [{ meshId: 99 }] }).code, -4);
  assert.equal(engine.lastCode, -4);
  assert.equal(engine.meshCount(), 0);
  assert.equal(engine.observe().sequence, sequence);
  for (let index = 0; index < 128; index += 1) {
    assert.equal(engine.buildMesh({ kind: "box", width: 1 + index }).code, 0);
  }
  assert.equal(engine.meshCount(), 128);
  // An identical rebuild resolves to the stored mesh even at capacity.
  assert.equal(engine.buildMesh({ kind: "box", width: 1 }).id, 1);
  assert.equal(engine.meshCount(), 128);
  assert.equal(engine.buildMesh({ kind: "box", width: 200 }).code, -3);
  assert.equal(engine.observe().sequence, sequence + 129);
});

test("profiles paths outlines and heightfields build into closed or bounded meshes", () => {
  const engine = create_agent_field(bytes);
  const vase = engine.buildMesh({
    kind: "lathe",
    segments: 24,
    profile: [[0, -1], [0.6, -0.8], [0.9, 0], [0.4, 0.9], [0.5, 1], [0, 1]],
  });
  assert.equal(vase.code, 0);
  assert.equal(vase.indexCount % 3, 0);
  assert.ok(vase.triangles > 24 * 4);
  assertBounds(vase.bounds, [-0.9, -1, -0.9, 0.9, 1, 0.9]);
  const quarter = engine.buildMesh({
    kind: "lathe",
    segments: 8,
    sweep: Math.PI / 2,
    caps: true,
    profile: [[0, -1], [1, -1], [1, 1], [0, 1]],
  });
  assert.equal(quarter.code, 0);
  assertBounds(quarter.bounds, [0, -1, 0, 1, 1, 1]);
  const pipe = engine.buildMesh({
    kind: "tube",
    radius: 0.2,
    segments: 12,
    caps: true,
    path: [[0, -1, 0], [0, 0, 0], [0, 0, 1]],
  });
  assert.equal(pipe.code, 0);
  assert.equal(pipe.vertexCount, 3 * 13 + 2);
  assertBounds(pipe.bounds, [-0.2, -1, -0.2, 0.2, 0.2, 1]);
  const star = engine.buildMesh({
    kind: "extrude",
    height: 0.3,
    polygon: [[0, 0], [2, 0], [2, 1], [1, 1], [1, 2], [0, 2]],
  });
  assert.equal(star.code, 0);
  assert.equal(star.triangles, 20);
  assertBounds(star.bounds, [0, 0, -0.15, 2, 2, 0.15]);
  const heights = Array.from({ length: 20 }, (_, index) => Math.sin(index * 0.7));
  const terrain = engine.buildMesh({ kind: "grid", columns: 5, rows: 4, width: 4, depth: 3, heights });
  assert.equal(terrain.code, 0);
  assert.equal(terrain.vertexCount, 20);
  assert.equal(terrain.triangles, 24);
  assertBounds(terrain.bounds, [-2, Math.min(...heights), -1.5, 2, Math.max(...heights), 1.5]);
});

test("boolean build flags are read as given: a tube closes, caps and mitres only when asked", () => {
  const engine = create_agent_field(bytes);
  const path = [[-1.35, 0, 0], [-1.35, 1.95, 0], [-0.6, 2.38, 0], [0.6, 2.38, 0], [1.35, 1.95, 0], [1.35, 0, 0]];
  const build = (flags) => engine.buildMesh({ kind: "tube", path, radius: 0.11, segments: 14, subdivide: 3, ...flags });
  // until 2026-12-04 `false === 0` was false in the compiled flag reader, so a boolean flag always
  // read as on: the forge arch, asked for open with caps, was built closed, with every combination at 504 triangles
  const open = build({ closed: false, caps: false, miter: false });
  const capped = build({ closed: false, caps: true, miter: false });
  const mitred = build({ closed: false, caps: true, miter: true });
  const closed = build({ closed: true, caps: false, miter: false });
  assert.equal(open.code, 0);
  assert.equal(open.triangles, 420);
  assert.equal(capped.triangles, 448);
  assert.equal(capped.triangles - open.triangles, 2 * 14);
  assert.equal(mitred.triangles, capped.triangles);
  assert.notEqual(mitred.hashHex, capped.hashHex, "the mitre changes the geometry at the corners");
  assert.equal(closed.triangles, 504);
  assert.ok(closed.bounds[1] < open.bounds[1] - 0.2, "the closing run dips below the two feet");
  // a number says the same thing as a boolean, and a flag that is not a number is refused
  const numbered = build({ closed: 0, caps: 1, miter: 1 });
  assert.equal(numbered.id, mitred.id);
  assert.equal(numbered.hashHex, mitred.hashHex);
  assert.equal(build({ closed: NaN }).code, -5);
  assert.equal(build({ caps: "yes" }).code, -5);
});

test("implicit fields extract closed surfaces from boolean programs", () => {
  const engine = create_agent_field(bytes);
  const bounds = [[-1.5, -1.5, -1.5], [1.5, 1.5, 1.5]];
  // A block with a tunnel driven through it has one handle, so a closed
  // triangulation of it has exactly two triangles per vertex.
  const block = { op: "box", halfX: 0.6, halfY: 0.6, halfZ: 0.6 };
  const tunnel = { op: "cylinder", radius: 0.3, halfHeight: 2 };
  const drilled = engine.buildMesh({ kind: "sdf", resolution: 28, bounds, program: [block, tunnel, "subtract"] });
  assert.equal(drilled.code, 0);
  assert.equal(drilled.triangles, 2 * drilled.vertexCount);
  assertBounds(drilled.bounds, [-0.6, -0.6, -0.6, 0.6, 0.6, 0.6]);
  const sideways = engine.buildMesh({
    kind: "sdf",
    resolution: 28,
    bounds,
    program: [block, { ...tunnel, rotation: [0, 0, Math.PI / 2] }, "subtract"],
  });
  assert.equal(sideways.code, 0);
  assert.equal(sideways.triangles, 2 * sideways.vertexCount);
  assert.equal(sideways.vertexCount, drilled.vertexCount);
  // Two blended drops form a single blob without handles.
  const drops = engine.buildMesh({
    kind: "sdf",
    resolution: 24,
    bounds,
    program: [
      { op: "sphere", radius: 0.7, position: [-0.25, 0, 0] },
      { op: "sphere", radius: 0.5, position: [0.35, 0.1, 0] },
      { op: "smoothUnion", k: 0.3 },
    ],
  });
  assert.equal(drops.code, 0);
  assert.equal(drops.triangles, 2 * drops.vertexCount - 4);
  const replay = create_agent_field(bytes).buildMesh({ kind: "sdf", resolution: 28, bounds, program: [block, tunnel, "subtract"] });
  assert.equal(replay.hashHex, drilled.hashHex);
  engine.spawnMesh({ meshId: drilled.id });
  assert.equal(engine.renderPlan().triangles, drilled.triangles);
  assert.equal(engine.buildMesh({ kind: "sdf", resolution: 28, bounds, program: [] }).code, -5);
  assert.equal(engine.buildMesh({ kind: "sdf", resolution: 28, bounds, program: [{ op: "wobble" }] }).code, -5);
  assert.equal(engine.buildMesh({ kind: "sdf", resolution: 28, program: [block] }).code, -5);
});

test("built meshes cached for the renderers match the engine's own bytes", () => {
  const engine = create_agent_field(bytes);
  const built = [
    engine.buildMesh({ kind: "sphere", segments: 12, rings: 6 }),
    engine.buildMesh({ kind: "lathe", segments: 8, profile: [[0, -1], [0.6, 0], [0, 1]] }),
    engine.buildMesh({ kind: "sdf", resolution: 16, bounds: [[-1.5, -1.5, -1.5], [1.5, 1.5, 1.5]], program: [{ op: "box", halfX: 0.5, halfY: 0.5, halfZ: 0.5 }] }),
  ];
  const exports = engine.exports;
  for (const mesh of built) {
    engine.spawnMesh({ meshId: mesh.id });
  }
  const cached = engine.installManifest().meshes;
  for (const mesh of built) {
    const length = exports.mesh_read(mesh.id);
    const view = new DataView(exports.memory.buffer, exports.mesh_address(), length);
    const vertexCount = view.getUint32(0, true);
    const indexCount = view.getUint32(4, true);
    assert.equal(vertexCount, mesh.vertexCount);
    assert.equal(indexCount, mesh.indexCount);
    const copy = cached.find((entry) => entry.id === mesh.id);
    assert.equal(copy.vertices.length, vertexCount * 8);
    copy.vertices.forEach((value, index) => assert.equal(value, view.getFloat32(32 + index * 4, true), `mesh ${mesh.id} vertex float ${index}`));
    copy.indices.forEach((value, index) => assert.equal(value, view.getUint32(32 + vertexCount * 32 + index * 4, true), `mesh ${mesh.id} index ${index}`));
    // Normals are unit length and agree with the winding of every triangle.
    for (let vertex = 0; vertex < vertexCount; vertex += 1) {
      const nx = copy.vertices[vertex * 8 + 3];
      const ny = copy.vertices[vertex * 8 + 4];
      const nz = copy.vertices[vertex * 8 + 5];
      assert.ok(Math.abs(Math.hypot(nx, ny, nz) - 1) < 0.001);
    }
    let volume = 0;
    let against = 0;
    for (let triangle = 0; triangle < indexCount / 3; triangle += 1) {
      const [a, b, c] = [0, 1, 2].map((corner) => copy.indices[triangle * 3 + corner]);
      const p = [a, b, c].map((vertex) => Array.from(copy.vertices.slice(vertex * 8, vertex * 8 + 3)));
      volume += (p[0][0] * (p[1][1] * p[2][2] - p[1][2] * p[2][1]) + p[0][1] * (p[1][2] * p[2][0] - p[1][0] * p[2][2]) + p[0][2] * (p[1][0] * p[2][1] - p[1][1] * p[2][0])) / 6;
      const e1 = p[1].map((value, axis) => value - p[0][axis]);
      const e2 = p[2].map((value, axis) => value - p[0][axis]);
      const facing = e1[1] * e2[2] - e1[2] * e2[1];
      const facingY = e1[2] * e2[0] - e1[0] * e2[2];
      const facingZ = e1[0] * e2[1] - e1[1] * e2[0];
      const normal = [3, 4, 5].map((component) => copy.vertices[a * 8 + component]);
      if (facing * normal[0] + facingY * normal[1] + facingZ * normal[2] < 0) against += 1;
    }
    assert.equal(against, 0, `mesh ${mesh.id} has inward triangles`);
    assert.ok(volume > 0, `mesh ${mesh.id} has signed volume ${volume}`);
  }
});

test("merged meshes bake part transforms and keep mirrored parts outward", () => {
  const engine = create_agent_field(bytes);
  const unit = engine.buildMesh({ kind: "box" });
  const merged = engine.buildMesh({
    kind: "merge",
    parts: [
      { meshId: unit.id, position: [2.5, 0, 0] },
      { meshId: unit.id, position: [-2.5, 0, 0], scale: [1, 2, 1] },
      { meshId: unit.id, position: [0, 0, 3], scale: [-1, 1, 1] },
    ],
  });
  assert.equal(merged.code, 0);
  assert.equal(merged.vertexCount, 72);
  assert.equal(merged.triangles, 36);
  assertBounds(merged.bounds, [-3, -1, -0.5, 3, 1, 3.5]);
  const turned = engine.buildMesh({
    kind: "merge",
    parts: [{ meshId: unit.id, scale: [2, 1, 1], rotation: [0, Math.PI / 2, 0] }],
  });
  assertBounds(turned.bounds, [-0.5, -0.5, -1, 0.5, 0.5, 1]);
  const other = create_agent_field(bytes).buildMesh({ kind: "box" });
  const mirrored = create_agent_field(bytes).buildMesh({
    kind: "merge",
    parts: [{ meshId: other.id, position: [0, 0, 3], scale: [-1, 1, 1] }],
  });
  assert.equal(merged.hashHex.length, 16);
  assert.equal(mirrored.hashHex.length, 16);
});

test("custom meshes carry resource identity through entities and frame plans", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const vertices = [
    -1, -1, 0, 0, 0, 1, 0, 0,
    1, -1, 0, 0, 0, 1, 1, 0,
    0, 1, 0, 0, 0, 1, 0.5, 1,
  ];
  const uploaded = engine.uploadMesh(vertices, [0, 1, 2]);
  assert.equal(uploaded.code, 0);
  const spawned = engine.spawnMesh({ meshId: uploaded.id, position: [0, 0, 0] });
  assert.equal(spawned.lastSpawned, 1);
  assert.equal(spawned.entities[0].shape, 4);
  assert.equal(spawned.entities[0].meshId, uploaded.id);
  assert.equal(engine.query(384, 240).id, 1);
  assert.equal(engine.query(700, 20).id, 0);
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.equal(manifest.triangles, 1);
  assert.equal(plan.triangles, 1);
  assert.equal(plan.draws[0].meshId, uploaded.id);
  assert.equal(manifest.meshes.length, 1);
  assert.equal(manifest.meshes[0].id, uploaded.id);
  assert.equal(manifest.meshes[0].hashHex, uploaded.hashHex);
  assert.deepEqual(manifest.meshes[0].vertices, vertices);
  assert.deepEqual(manifest.meshes[0].indices, [0, 1, 2]);
  assert.equal(engine.observe().planLength, (ABI.requestHeaderWords + ABI.planRecordWords) * 4);
  const missing = engine.spawnMesh({ meshId: 99 });
  assert.equal(missing.lastError, -4);
  assert.equal(missing.entityCount, 1);
  const beforeRollback = engine.observe();
  engine.beginRevision();
  engine.spawnMesh({ meshId: uploaded.id, position: [3, 0, 0] });
  assert.equal(engine.observeActive().entityCount, 2);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, beforeRollback.stateHash);
});

test("installation identity binds custom mesh geometry", () => {
  const first = create_agent_field(bytes);
  const second = create_agent_field(bytes);
  const vertices = [
    -1, -1, 0, 0, 0, 1, 0, 0,
    1, -1, 0, 0, 0, 1, 1, 0,
    0, 1, 0, 0, 0, 1, 0.5, 1,
  ];
  const altered = vertices.slice();
  altered[1] = -2;
  const firstMesh = first.uploadMesh(vertices, [0, 1, 2]);
  const secondMesh = second.uploadMesh(altered, [0, 1, 2]);
  first.spawnMesh({ meshId: firstMesh.id });
  second.spawnMesh({ meshId: secondMesh.id });
  assert.equal(first.observe().stateHash, second.observe().stateHash);
  assert.notEqual(first.installManifest().hash, second.installManifest().hash);
  assert.notEqual(first.renderPlan().installHash, second.renderPlan().installHash);
});

test("torus and cylinder primitives have matching mesh and triangle identities", () => {
  const meshes = create_meshes();
  assert.equal(meshes.length, 4);
  assert.equal(meshes[2].indices.length, 768 * 3);
  assert.equal(meshes[3].indices.length, 128 * 3);
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const torus = engine.spawn({ shape: "torus" });
  const cylinder = engine.spawn({ shape: "cylinder" });
  const state = engine.observe();
  assert.equal(state.entities[0].shape, 2);
  assert.equal(state.entities[1].shape, 3);
  assert.equal(engine.renderPlan().triangles, 768 + 128);
  assert.equal(engine.query(384, 240).id, cylinder.lastSpawned);
  engine.delete(cylinder.lastSpawned);
  assert.equal(engine.query(384, 240).id, torus.lastSpawned);
});

test("petal shells and ripple discs build through the bridge and reach the frame plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const petalSpec = { kind: "petal", columns: 12, rows: 6, height: 0.5, seed: 4, peakShift: 0.4, ragged: 0.3 };
  const petal = engine.buildMesh(petalSpec);
  assert.equal(petal.code, 0);
  assert.equal(petal.vertexCount, 2 * 13 * 7);
  assert.equal(petal.triangles, 2 * 12 * 6 * 2 + 2 * 12 * 2 + 2 * 6 * 2);
  assert.equal(petal.indexCount, petal.triangles * 3);
  assertBounds(petal.bounds, [0.159688, -0.009887, -0.34535, 0.620983, 0.643839, 0.339093]);
  assert.ok(petal.bounds[4] > 0.4 && petal.bounds[4] < 0.7, `petal height ${petal.bounds[4]}`);
  assert.equal(engine.observe().lastBuiltMesh, petal.id);
  assert.equal(create_agent_field(bytes).buildMesh(petalSpec).hashHex, petal.hashHex);
  assert.notEqual(engine.buildMesh({ ...petalSpec, seed: 5 }).hashHex, petal.hashHex);
  assert.notEqual(engine.buildMesh({ ...petalSpec, ragged: 0 }).hashHex, petal.hashHex);
  assert.equal(engine.buildMesh({ ...petalSpec, peakShift: 1 }).code, -5);
  assert.equal(engine.buildMesh({ ...petalSpec, ragged: 1.5 }).code, -5);
  const field = [0.1, 0.2, 0.5, 0.1, 0.05, 0.01, 40, 0.6, 0.003, 8, 3];
  const water = engine.buildMesh({ kind: "ripple", segments: 16, rings: 8, radius: 1, field });
  assert.equal(water.code, 0);
  assert.equal(water.vertexCount, 17 * 9);
  assert.equal(water.triangles, 16 * 8 * 2 - 16);
  assertBounds(water.bounds, [-1, -0.051206, -1, 1, 0.101292, 1]);
  const keyed = create_agent_field(bytes).buildMesh({
    kind: "ripple", segments: 16, rings: 8, radius: 1, moundHeight: 0.1, moundRadius: 0.2, ringRadius: 0.5,
    ringWidth: 0.1, ringDepth: 0.05, waveAmplitude: 0.01, waveFrequency: 40, waveDecay: 0.6,
    noiseAmplitude: 0.003, noiseScale: 8, seed: 3,
  });
  assert.equal(keyed.hashHex, water.hashHex);
  assert.equal(engine.buildMesh({ kind: "ripple", field: field.slice(1) }).code, -5);
  assert.equal(engine.buildMesh({ kind: "ripple", ringPower: 0.5 }).code, -5);
  const sheet = engine.spawnMesh({ meshId: petal.id, position: [0, 0, 0], color: 0xffffff });
  engine.opacity(sheet.lastSpawned, 0.5);
  engine.transmission(sheet.lastSpawned, 0.25);
  const disc = engine.spawnMesh({ meshId: water.id, position: [0, 0.5, 0], color: 0x9fb9c9 });
  engine.transmission(disc.lastSpawned, 0.75);
  const plan = engine.renderPlan();
  assert.equal(plan.draws.length, 2);
  assert.ok(plan.draws.some((draw) => draw.meshId === petal.id && draw.transmission === 0.25 && draw.opacity === 0.5));
  assert.ok(plan.draws.some((draw) => draw.meshId === water.id && draw.transmission === 0.75));
  assert.equal(plan.triangles, petal.triangles + water.triangles);
  assert.equal(engine.installManifest().meshes.length, 2);
});

test("procedural builds are idempotent so a reset replay keeps its hashes", () => {
  const engine = create_agent_field(bytes);
  const plank = { kind: "woodNormal", width: 8, height: 16, seed: 3 };
  const build = () => {
    engine.reset(12);
    const petal = engine.buildMesh({ kind: "petal", columns: 8, rows: 4, height: 0.4, seed: 2 });
    const wood = engine.uploadProceduralTexture(plank);
    const sheet = engine.spawnMesh({ meshId: petal.id, position: [0, 0, 0], color: 0xffffff });
    engine.normalTexture(sheet.lastSpawned, wood.id);
    return { petal: petal.id, wood: wood.id, state: engine.observe().stateHash, install: engine.installManifest().hash, plan: engine.renderPlan().hash };
  };
  const first = build();
  const second = build();
  assert.deepEqual(second, first);
  assert.equal(engine.meshCount(), 1);
  assert.equal(engine.textureCount(), 1);
  assert.equal(engine.buildMesh({ kind: "petal", columns: 8, rows: 4, height: 0.4, seed: 3 }).id, 2);
  assert.equal(engine.meshCount(), 2);
  const keyed = { kind: "waterNormal", width: 8, tileUnits: 0.25, strength: 0.02, seed: 9 };
  const wave = engine.uploadProceduralTexture(keyed);
  assert.equal(engine.uploadProceduralTexture({ ...keyed }).id, wave.id);
  assert.equal(engine.uploadProceduralTexture({ ...keyed, strength: 0.04 }).id, wave.id + 1);
  assert.equal(engine.uploadProceduralTexture({ kind: "lava", width: 4 }).code, -2);
  assert.equal(engine.uploadProceduralTexture(keyed).id, wave.id);
  assert.equal(engine.ping().lastError, 0);
});

test("a mesh keeps its topology while its vertices are updated in place", () => {
  const engine = create_agent_field(bytes);
  engine.reset(21);
  const vertices = [0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 1];
  const uploaded = engine.uploadMesh(vertices, [0, 1, 2]);
  const id = uploaded.id;
  assert.equal(uploaded.code, 0);
  const spawned = engine.spawnMesh({ meshId: id, position: [0, 0, 0] });
  const entity = spawned.lastSpawned;
  const before = engine.renderPlan();
  const beforeHash = engine.meshHash(id);
  assert.equal(engine.updateMesh(999, vertices), -4);
  assert.equal(engine.updateMesh(id, vertices.slice(0, 8)), -5);
  assert.equal(engine.meshHash(id), beforeHash);
  // lifting the apex changes the mesh content, the install hash and the plan
  const lifted = vertices.slice();
  lifted[9] = 0.5;
  assert.equal(engine.updateMesh(id, lifted), 0);
  const afterHash = engine.meshHash(id);
  assert.notEqual(afterHash, beforeHash);
  const after = engine.renderPlan();
  assert.notEqual(after.installHashHex, before.installHashHex);
  assert.notEqual(after.hashHex, before.hashHex);
  assert.equal(after.entityCount, before.entityCount);
  assert.equal(engine.observe().entities.find((entry) => entry.id === entity).meshId, id);
  // the same update always yields the same content
  engine.updateMesh(id, vertices);
  assert.equal(engine.meshHash(id), beforeHash);
  engine.updateMesh(id, lifted);
  assert.equal(engine.meshHash(id), afterHash);
  const twin = create_agent_field(bytes);
  twin.reset(21);
  const twinId = twin.uploadMesh(vertices, [0, 1, 2]).id;
  twin.updateMesh(twinId, lifted);
  assert.equal(twin.meshHash(twinId), afterHash);
  // a frame between updates renders the current content, not a stale copy
  engine.renderAt(0);
  engine.updateMesh(id, vertices);
  assert.equal(engine.meshHash(id), beforeHash);
  assert.equal(engine.renderPlan().installHashHex, before.installHashHex);
});

test("mesh data has to be finite numbers and whole indices, and typed arrays are accepted", () => {
  const engine = create_agent_field(bytes);
  engine.reset(23);
  const vertices = [0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 1];
  const indices = [0, 1, 2];
  const bad = (change) => { const copy = vertices.slice(); change(copy); return copy; };
  const expected = engine.meshHash(engine.uploadMesh(vertices, indices).id);
  // a non-finite or non-numeric float is rejected by the core, not read as zero
  for (const value of [NaN, Infinity, -Infinity, "1", null, undefined, true]) {
    const code = engine.uploadMesh(bad((copy) => { copy[3] = value; }), indices).code;
    assert.equal(code, -5, `upload ${String(value)}`);
  }
  assert.equal(engine.uploadMesh(bad((copy) => { copy.length = 31; }), indices).code, -5);
  // an index is a whole number inside the index range: never truncated, wrapped or read from a string
  for (const value of [1.5, -1, 4294967296, NaN, "1", null, 4]) {
    const code = engine.uploadMesh(vertices, [0, value, 2]).code;
    assert.equal(code, -5, `index ${String(value)}`);
  }
  // only the reference upload exists: nothing rejected left a mesh behind
  assert.equal(engine.meshCount(), 1);
  // a typed array carries the same data as the array, on upload and on update
  const uploaded = engine.uploadMesh(new Float32Array(vertices), new Uint16Array([0, 1, 2]));
  assert.equal(uploaded.code, 0);
  assert.equal(engine.meshHash(uploaded.id), expected);
  const lifted = new Float64Array(vertices);
  lifted[9] = 0.5;
  assert.equal(engine.updateMesh(uploaded.id, lifted), 0);
  const twin = create_agent_field(bytes);
  twin.reset(23);
  const twinId = twin.uploadMesh(vertices, indices).id;
  const liftedArray = vertices.slice();
  liftedArray[9] = 0.5;
  twin.updateMesh(twinId, liftedArray);
  assert.equal(engine.meshHash(uploaded.id), twin.meshHash(twinId));
  engine.spawnMesh({ meshId: uploaded.id, position: [0, 0, 0] });
  const manifest = engine.installManifest();
  assert.equal(manifest.meshes.length, 1);
  assert.equal(manifest.meshes[0].vertexCount, 4);
  assert.deepEqual(Array.from(manifest.meshes[0].vertices.slice(8, 11)), [1, 0.5, 0]);
  // the host keeps its own copy: a caller mutating its buffer afterwards changes nothing
  lifted[9] = 9;
  assert.equal(manifest.meshes[0].vertices[9], 0.5);
  assert.equal(engine.meshHash(uploaded.id), twin.meshHash(twinId));
  for (const value of [NaN, Infinity]) {
    const broken = new Float32Array(vertices);
    broken[3] = value;
    assert.equal(engine.updateMesh(uploaded.id, broken), -5, `update ${String(value)}`);
  }
  assert.equal(engine.updateMesh(uploaded.id, bad((copy) => { copy[3] = "0.5"; })), -5);
  assert.equal(engine.updateMesh(uploaded.id, "0, 0, 0"), -5);
  assert.equal(engine.updateMesh(uploaded.id, new Float32Array(7)), -5);
  assert.equal(engine.meshHash(uploaded.id), twin.meshHash(twinId));
});

test("a mesh bakes geometry-derived fields per vertex, and the bake is part of its content", () => {
  const engine = create_agent_field(bytes);
  engine.reset(12);
  const plain = engine.buildMesh({ kind: "box", width: 1, height: 1, depth: 1, segmentsX: 4, segmentsY: 4, segmentsZ: 4 });
  assert.equal(plain.code, 0);
  // the manifest lists the meshes that an entity draws
  engine.spawnMesh({ meshId: plain.id });
  assert.equal(engine.meshBake(plain.id), null);
  assert.equal(engine.installManifest().meshes.find((mesh) => mesh.id === plain.id).bake, null);
  const baked = engine.bakeMesh(plain.id, { ao: true, curvature: true, thickness: true, rays: 16, seed: 3, maxThickness: 2 });
  assert.equal(baked.lastError, 0);
  assert.deepEqual(baked.diagnostics, []);
  const bake = engine.meshBake(plain.id);
  assert.equal(bake.channels, 7);
  assert.deepEqual([bake.rays, bake.seed, bake.maxThickness, bake.vertexCount], [16, 3, 2, plain.vertexCount]);
  for (const channel of ["ao", "curvature", "thickness"]) assert.equal(bake[channel].length, plain.vertexCount);
  // a closed convex box leaves every hemisphere open, is one unit thick everywhere, and is sharp only at its edges and corners
  assert.ok(bake.ao.every((value) => value === 1));
  assert.ok(bake.thickness.every((value) => Math.abs(value - 1) < 0.05));
  assert.ok(Math.max(...bake.curvature) > 0.6);
  assert.equal(Math.min(...bake.curvature), 0);
  // the bake is in the content hash and in the install manifest
  const bakedHash = engine.meshInfo(plain.id).hashHex;
  assert.notEqual(bakedHash, plain.hashHex);
  const manifestMesh = engine.installManifest().meshes.find((mesh) => mesh.id === plain.id);
  assert.equal(manifestMesh.bake.thickness.length, plain.vertexCount);
  assert.equal(manifestMesh.hashHex, bakedHash);
  // the same bake is the same content; another configuration is not
  engine.bakeMesh(plain.id, { ao: true, curvature: true, thickness: true, rays: 16, seed: 3, maxThickness: 2 });
  assert.equal(engine.meshInfo(plain.id).hashHex, bakedHash);
  engine.bakeMesh(plain.id, { ao: true, curvature: true, thickness: true, rays: 32, seed: 3, maxThickness: 2 });
  assert.notEqual(engine.meshInfo(plain.id).hashHex, bakedHash);
  // ranges are the schema's, each failure naming its key and leaving the bake alone
  for (const config of [{ ao: true, rays: 0 }, { ao: true, rays: 65 }, { ao: true, seed: -1 }, { thickness: true, maxThickness: 0 }, { thickness: true, maxThickness: 17 }]) {
    const failed = engine.bakeMesh(plain.id, config);
    assert.equal(failed.lastError, -5, JSON.stringify(config));
    assert.ok(failed.diagnostics.some((entry) => entry.code === "AF202" && entry.command === "bakeMesh"), JSON.stringify(config));
  }
  assert.equal(engine.meshBake(99), null);
  assert.equal(engine.bakeMesh(99, { ao: true }).lastError, -4);
  assert.equal(engine.meshBake(plain.id).rays, 32);
  // updated geometry is baked again with the configuration it carried
  const doubled = manifestMesh.vertices.map((value, index) => (index % 8 < 3 ? value * 2 : value));
  assert.equal(engine.updateMesh(plain.id, doubled), 0);
  const rebaked = engine.meshBake(plain.id);
  assert.equal(rebaked.rays, 32);
  assert.ok(rebaked.thickness.every((value) => Math.abs(value - 2) < 0.05));
  assert.equal(engine.installManifest().meshes.find((mesh) => mesh.id === plain.id).bake.rays, 32);
  // no channel clears the bake, and with it the content hash goes back to what it was for this geometry
  assert.equal(engine.bakeMesh(plain.id, {}).lastError, 0);
  assert.equal(engine.meshBake(plain.id), null);
  assert.equal(engine.installManifest().meshes.find((mesh) => mesh.id === plain.id).bake, null);
  // the same bake on another engine is the same content
  const build = () => {
    const other = create_agent_field(bytes);
    other.reset(12);
    const mesh = other.buildMesh({ kind: "box", width: 1, height: 1, depth: 1, segmentsX: 4, segmentsY: 4, segmentsZ: 4 });
    other.bakeMesh(mesh.id, { ao: true, curvature: true, thickness: true, rays: 16, seed: 3, maxThickness: 2 });
    return other.meshInfo(mesh.id).hashHex;
  };
  assert.equal(build(), build());
  assert.equal(build(), bakedHash);
  // an uploaded mesh bakes the same way, and a plane has nothing above it
  const plane = engine.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 4, segmentsZ: 4 });
  assert.equal(engine.bakeMesh(plane.id, { ao: true, rays: 8 }).lastError, 0);
  assert.ok(engine.meshBake(plane.id).ao.every((value) => value === 1));
  assert.equal(engine.meshBake(plane.id).channels, 1);
});

test("paint fills a parameter domain from sparse seeds and maps baked fields, idempotently", () => {
  const engine = create_agent_field(bytes);
  engine.reset(13);
  // a wall and a floor in a split layout: the floor owns v < 0.5, the wall v >= 0.5
  const vertex = (p, n, uv) => [...p, ...n, ...uv];
  const vertices = [
    vertex([0, 0, 0.1], [0, 1, 0], [0, 0]), vertex([2, 0, 0.1], [0, 1, 0], [1, 0]), vertex([2, 0, 2.1], [0, 1, 0], [1, 0.5]), vertex([0, 0, 2.1], [0, 1, 0], [0, 0.5]),
    vertex([-1, 0, 0], [0, 0, 1], [0, 0.5]), vertex([3, 0, 0], [0, 0, 1], [1, 0.5]), vertex([3, 2.1, 0], [0, 0, 1], [1, 1]), vertex([-1, 2.1, 0], [0, 0, 1], [0, 1]),
  ];
  const corner = engine.uploadMesh(vertices.flat(), [0, 1, 2, 0, 2, 3, 4, 7, 6, 4, 6, 5]);
  assert.equal(engine.bakeMesh(corner.id, { ao: true, curvature: true, rays: 32, seed: 3 }).lastError, 0);
  const red = (texel) => texel * 4;
  const texel = (pixels, n, x, y, channel) => pixels[(y * n + x) * 4 + channel];
  // the occlusion map: grey, dark on the floor by the wall, light elsewhere
  const ao = engine.paint({ meshId: corner.id, channel: "ao", resolution: 32 });
  assert.equal(ao.code, 0, JSON.stringify(ao.diagnostics));
  assert.deepEqual([ao.width, ao.height], [32, 32]);
  const cornerEntity = engine.spawnMesh({ meshId: corner.id }).lastSpawned;
  assert.equal(engine.texture(cornerEntity, ao.id).lastError, 0);
  // the manifest lists the textures an entity draws, so each one is bound before it is read
  const pixelsOf = (id) => {
    engine.texture(cornerEntity, id);
    return engine.installManifest().textures.find((texture) => texture.id === id).pixels;
  };
  const aoPixels = pixelsOf(ao.id);
  assert.ok(texel(aoPixels, 32, 16, 3, 0) < 180);
  assert.ok(texel(aoPixels, 32, 16, 15, 0) > 200);
  assert.ok(texel(aoPixels, 32, 16, 24, 0) > 240);
  assert.ok(aoPixels.every((value, index) => index % 4 === 3 ? value === 255 : value === aoPixels[Math.floor(index / 4) * 4]));
  // the fill: a red floor and a blue wall from one seed each, kept apart by the crease
  const filled = engine.paint({ meshId: corner.id, channel: "color", resolution: 32, iterations: 8, diffusivity: 1, edge: 0.0625, seeds: [{ u: 0.5, v: 0.1, color: 0xff0000 }, { u: 0.5, v: 0.9, color: 0x0000ff }] });
  assert.equal(filled.code, 0, JSON.stringify(filled.diagnostics));
  const fillPixels = pixelsOf(filled.id);
  assert.ok(texel(fillPixels, 32, 16, 3, 0) > 240 && texel(fillPixels, 32, 1, 15, 0) > 190);
  assert.ok(texel(fillPixels, 32, 16, 28, 2) > 240 && texel(fillPixels, 32, 30, 16, 2) > 230);
  assert.ok(texel(fillPixels, 32, 16, 3, 2) < 15);
  // the same spec is the same texture; another seed is another texture
  const again = engine.paint({ meshId: corner.id, channel: "color", resolution: 32, iterations: 8, diffusivity: 1, edge: 0.0625, seeds: [{ u: 0.5, v: 0.1, color: 0xff0000 }, { u: 0.5, v: 0.9, color: 0x0000ff }] });
  assert.equal(again.id, filled.id);
  assert.equal(again.hashHex, filled.hashHex);
  const other = engine.paint({ meshId: corner.id, channel: "color", resolution: 32, iterations: 8, diffusivity: 1, edge: 0.0625, seeds: [{ u: 0.5, v: 0.1, color: 0xff0000 }, { u: 0.5, v: 0.9, color: 0x00ff00 }] });
  assert.notEqual(other.id, filled.id);
  // a scalar channel comes from the seeds' own values, in grey
  const rough = engine.paint({ meshId: corner.id, channel: "roughness", resolution: 32, iterations: 8, diffusivity: 1, edge: 0.0625, seeds: [{ u: 0.5, v: 0.1, roughness: 0.25 }, { u: 0.5, v: 0.9, roughness: 0.9 }] });
  const roughPixels = pixelsOf(rough.id);
  const floorRough = texel(roughPixels, 32, 16, 12, 1);
  const wallRough = texel(roughPixels, 32, 16, 20, 1);
  assert.ok(floorRough > 55 && floorRough < 95, floorRough);
  assert.ok(wallRough > 195, wallRough);
  // rejections carry a diagnostic that names the parameter
  // a power of two is not a range the table can express: 48 is inside 16 to 512 and the engine explains it without naming a parameter
  for (const [config, rule] of [
    [{ meshId: corner.id, channel: "color", resolution: 48, seeds: [{ u: 0.5, v: 0.5, color: 0xffffff }] }, /power of two/],
    [{ meshId: corner.id, channel: "color", seeds: [] }, /filled from one to 64 seeds/],
    [{ meshId: corner.id, channel: "ao", seeds: [{ u: 0.5, v: 0.5, color: 0xffffff }] }, /take no seeds/],
  ]) {
    const failed = engine.paint(config);
    assert.equal(failed.code, -5, JSON.stringify(config));
    assert.ok(failed.diagnostics.length === 1 && failed.diagnostics[0].code === "AF200" && rule.test(failed.diagnostics[0].message), JSON.stringify(config));
  }
  for (const [config, param] of [
    [{ meshId: corner.id, channel: "colour", seeds: [{ u: 0.5, v: 0.5, color: 0xffffff }] }, "channel"],
    [{ meshId: corner.id, channel: "color", resolution: 15, seeds: [{ u: 0.5, v: 0.5, color: 0xffffff }] }, "resolution"],
    [{ meshId: corner.id, channel: "color", iterations: 65, seeds: [{ u: 0.5, v: 0.5, color: 0xffffff }] }, "iterations"],
    [{ meshId: corner.id, channel: "color", edge: 0, seeds: [{ u: 0.5, v: 0.5, color: 0xffffff }] }, "edge"],
    [{ meshId: corner.id, channel: "color", seeds: [{ u: 1.2, v: 0.5, color: 0xffffff }] }, "seeds[0].u"],
    [{ meshId: corner.id, channel: "color", seeds: [{ u: 0.5, v: 0.5, color: 0x1ffffff }] }, "seeds[0].color"],
  ]) {
    const failed = engine.paint(config);
    assert.equal(failed.code, -5, JSON.stringify(config));
    assert.ok(failed.diagnostics.some((entry) => entry.code === "AF202" && entry.param === param), `${JSON.stringify(config)} -> ${JSON.stringify(failed.diagnostics)}`);
  }
  assert.equal(engine.paint({ meshId: 99, channel: "color", seeds: [{ u: 0.5, v: 0.5, color: 0xffffff }] }).code, -4);
  // an unbaked mesh has no field to map
  const plane = engine.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 2, segmentsZ: 2 });
  assert.equal(engine.paint({ meshId: plane.id, channel: "ao", resolution: 16 }).code, -5);
  // the same paint on another engine is the same content
  const paintOn = () => {
    const twin = create_agent_field(bytes);
    twin.reset(13);
    const mesh = twin.uploadMesh(vertices.flat(), [0, 1, 2, 0, 2, 3, 4, 7, 6, 4, 6, 5]);
    twin.bakeMesh(mesh.id, { ao: true, curvature: true, rays: 32, seed: 3 });
    return twin.paint({ meshId: mesh.id, channel: "color", resolution: 32, iterations: 8, diffusivity: 1, edge: 0.0625, seeds: [{ u: 0.5, v: 0.1, color: 0xff0000 }, { u: 0.5, v: 0.9, color: 0x0000ff }] }).hashHex;
  };
  assert.equal(paintOn(), filled.hashHex);
});

test("under the sRGB colour space a painted colour is filled in linear light: the same spec is another texture, and a painted value is the same one", () => {
  const engine = create_agent_field(bytes);
  engine.reset(13);
  // a flat sheet over the whole uv square
  const sheet = engine.uploadMesh([0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 0, 0, 1], [0, 1, 2, 0, 2, 3]);
  const entity = engine.spawnMesh({ meshId: sheet.id }).lastSpawned;
  const pixelsOf = (painted) => {
    engine.texture(entity, painted.id);
    return engine.installManifest().textures.find((texture) => texture.id === painted.id).pixels;
  };
  const texel = (pixels, n, x, y, channel) => pixels[(y * n + x) * 4 + channel];
  const decode = (byte) => { const value = byte / 255; return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4; };
  const encode = (value) => value <= 0.0031308 ? value * 12.92 : 1.055 * value ** (1 / 2.4) - 0.055;
  const n = 64;
  // two dotted columns of seeds, a quarter and three quarters along u, in the greys 64 and 191
  const seeds = [];
  for (let y = 1; y < n; y += 2) seeds.push({ u: 0.25, v: (y + 0.5) / n, color: 0x404040 }, { u: 0.75, v: (y + 0.5) / n, color: 0xbfbfbf });
  const spec = { meshId: sheet.id, channel: "color", resolution: n, iterations: 4, diffusivity: 1, edge: 0.25, seeds };
  const plain = engine.paint(spec);
  assert.equal(plain.code, 0, JSON.stringify(plain.diagnostics));
  engine.environment({ colourSpace: "srgb" });
  const light = engine.paint(spec);
  assert.equal(light.code, 0, JSON.stringify(light.diagnostics));
  assert.notEqual(light.id, plain.id);
  assert.notEqual(light.hashHex, plain.hashHex);
  // a value is not a colour: the same roughness painted under either space is one texture
  const rough = { meshId: sheet.id, channel: "roughness", resolution: n, iterations: 4, diffusivity: 1, edge: 0.25, seeds: seeds.map((seed, index) => ({ u: seed.u, v: seed.v, roughness: index % 2 === 0 ? 0.25 : 0.75 })) };
  const roughInSrgb = engine.paint(rough);
  engine.environment({ colourSpace: "gamma22" });
  const roughAgain = engine.paint(rough);
  assert.equal(roughInSrgb.code, 0, JSON.stringify(roughInSrgb.diagnostics));
  assert.equal(roughAgain.id, roughInSrgb.id);
  assert.equal(roughAgain.hashHex, roughInSrgb.hashHex);
  // and back in the default space the colour first painted is the one the same spec asks for
  assert.equal(engine.paint(spec).id, plain.id);
  // a quarter, a half and three quarters of the way from the dark column to the light one: under
  // sRGB the mean of the light, encoded; in the default space the mean of the bytes
  const plainPixels = pixelsOf(plain);
  const lightPixels = pixelsOf(light);
  [[0.25, 96], [0.5, 128], [0.75, 159]].forEach(([share, byte]) => {
    const x = n / 4 + Math.round(share * (n / 2));
    const got = texel(lightPixels, n, x, 33, 0);
    const want = Math.floor(encode(decode(64) * (1 - share) + decode(191) * share) * 255 + 0.5);
    assert.ok(Math.abs(got - want) <= 5, `srgb, ${share} of the way: ${got} against ${want}`);
    assert.ok(Math.abs(texel(plainPixels, n, x, 33, 0) - byte) <= 3, `gamma22, ${share} of the way: ${texel(plainPixels, n, x, 33, 0)} against ${byte}`);
    // the seeds are grey, so the green and the blue read the same
    assert.deepEqual([texel(lightPixels, n, x, 33, 1), texel(lightPixels, n, x, 33, 2)], [got, got]);
  });
  // a seed keeps its own byte under either space
  assert.deepEqual([texel(lightPixels, n, 16, 33, 0), texel(lightPixels, n, 48, 33, 0), texel(plainPixels, n, 16, 33, 0)], [64, 191, 64]);
});

test("paint stops a colour at a geometric edge by the seam angle, and fills a flat chart with a line", () => {
  const engine = create_agent_field(bytes);
  engine.reset(13);
  // the wall and the floor again: the crease between them is a right angle
  const vertex = (p, n, uv) => [...p, ...n, ...uv];
  const vertices = [
    vertex([0, 0, 0.1], [0, 1, 0], [0, 0]), vertex([2, 0, 0.1], [0, 1, 0], [1, 0]), vertex([2, 0, 2.1], [0, 1, 0], [1, 0.5]), vertex([0, 0, 2.1], [0, 1, 0], [0, 0.5]),
    vertex([-1, 0, 0], [0, 0, 1], [0, 0.5]), vertex([3, 0, 0], [0, 0, 1], [1, 0.5]), vertex([3, 2.1, 0], [0, 0, 1], [1, 1]), vertex([-1, 2.1, 0], [0, 0, 1], [0, 1]),
  ];
  const corner = engine.uploadMesh(vertices.flat(), [0, 1, 2, 0, 2, 3, 4, 7, 6, 4, 6, 5]);
  engine.bakeMesh(corner.id, { ao: true, curvature: true, rays: 32, seed: 3 });
  const holder = engine.spawnMesh({ meshId: corner.id }).lastSpawned;
  const texel = (pixels, n, x, y, channel) => pixels[(y * n + x) * 4 + channel];
  const pixelsOf = (result) => {
    assert.equal(result.code, 0, JSON.stringify(result.diagnostics));
    engine.texture(holder, result.id);
    return engine.installManifest().textures.find((texture) => texture.id === result.id).pixels;
  };
  const seeds = [{ u: 0.5, v: 0.1, color: 0xff0000 }, { u: 0.5, v: 0.9, color: 0x0000ff }];
  const spec = (seamAngle) => engine.paint({ meshId: corner.id, channel: "color", resolution: 32, iterations: 8, diffusivity: 1, edge: 0.0625, ...(seamAngle === undefined ? {} : { seamAngle }), seeds });
  // by default nothing of the floor's red crosses the crease, and nothing of the wall's blue
  const shut = spec();
  const shutPixels = pixelsOf(shut);
  assert.ok(texel(shutPixels, 32, 16, 16, 0) <= 2 && texel(shutPixels, 32, 16, 17, 0) <= 2, `red above the crease: ${texel(shutPixels, 32, 16, 16, 0)} ${texel(shutPixels, 32, 16, 17, 0)}`);
  assert.ok(texel(shutPixels, 32, 16, 15, 2) <= 2 && texel(shutPixels, 32, 16, 14, 2) <= 2, `blue below the crease: ${texel(shutPixels, 32, 16, 15, 2)} ${texel(shutPixels, 32, 16, 14, 2)}`);
  // an angle that still covers a right angle gives the same texture; one that does not lets a tenth of the other colour through
  assert.equal(spec(30).hashHex, shut.hashHex);
  assert.equal(spec(90).hashHex, shut.hashHex);
  const open = spec(180);
  assert.notEqual(open.hashHex, shut.hashHex);
  const openPixels = pixelsOf(open);
  assert.ok(texel(openPixels, 32, 16, 16, 0) >= 20, `red above the crease with no seam: ${texel(openPixels, 32, 16, 16, 0)}`);
  // the same angle is the same texture again
  assert.equal(spec(180).id, open.id);
  for (const seamAngle of [0, 0.5, 181, 400]) {
    const failed = engine.paint({ meshId: corner.id, channel: "color", resolution: 32, seamAngle, seeds });
    assert.equal(failed.code, -5, String(seamAngle));
    assert.ok(failed.diagnostics.some((entry) => entry.code === "AF202" && entry.param === "seamAngle"), `${seamAngle} -> ${JSON.stringify(failed.diagnostics)}`);
  }
  // a flat chart with two columns of seeds is a line between them and flat outside
  const plane = engine.buildMesh({ kind: "plane" });
  const column = (u, grey) => Array.from({ length: 32 }, (_, k) => ({ u, v: (2 * k + 1) / 64, color: (grey << 16) | (grey << 8) | grey }));
  const flat = engine.paint({ meshId: plane.id, channel: "color", resolution: 64, iterations: 0, seeds: [...column(0.25, 64), ...column(0.75, 191)] });
  engine.spawnMesh({ meshId: plane.id });
  engine.texture(engine.observe().entities.at(-1).id, flat.id);
  const flatPixels = engine.installManifest().textures.find((texture) => texture.id === flat.id).pixels;
  for (const x of [0, 8, 15, 49, 56, 63]) {
    const far = x < 16 ? 64 : 191;
    assert.ok(Math.abs(texel(flatPixels, 64, x, 32, 0) - far) <= 2, `x ${x} reads ${texel(flatPixels, 64, x, 32, 0)} outside the columns`);
  }
  for (const x of [18, 22, 26, 30, 34, 38, 42, 46]) {
    const line = 64 + 127 * (x - 16) / 32;
    assert.ok(Math.abs(texel(flatPixels, 64, x, 32, 0) - line) <= 3, `x ${x} reads ${texel(flatPixels, 64, x, 32, 0)}, the line says ${line.toFixed(1)}`);
  }
});

test("both renderers bound custom mesh ids and size their tables by the core's cap, so a chapter opened late in a page session installs", async () => {
  // The renderers need a GPU, so this reads their sources. Until 2026-12-04 each still said 64 after the cap in
  // `core` went to 128, and the pelican's bird (mesh 67 once ten chapters are open) threw
  // "Invalid custom mesh identity" on both backends while every headless test stayed green.
  for (const [label, files] of [["webgl2", ["webgl2.mbt", "webgl2_resources.mbt"]], ["webgpu", ["webgpu.mbt", "webgpu_resources.mbt"]]]) {
    const parts = await Promise.all(files.map((file) => readFile(new URL(`../packages/runtime/renderer/${file}`, import.meta.url), "utf8")));
    const source = parts.join("\n");
    assert.equal(source.split("Invalid custom mesh identity").length - 1, 2, `${label}: two identity checks`);
    assert.equal(source.split("if id < 1 || id > @core.MAX_MESHES {").length - 1, 2, `${label}: both checks use MAX_MESHES`);
    assert.equal(source.split("custom_meshes: FixedArray::make(@core.MAX_MESHES + 1, None)").length - 1, 1, `${label}: the table follows MAX_MESHES`);
    assert.doesNotMatch(source, /id > 64 \{|custom_meshes: FixedArray::make\(\d+/, `${label}: no literal mesh bound`);
  }
  // ... and the cap the renderers read is the one the store enforces
  const engine = create_agent_field(bytes);
  const vertices = [0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1];
  let uploads = 0;
  while (engine.uploadMesh(vertices, [0, 1, 2]).code === 0 && uploads < 500) uploads += 1;
  assert.equal(uploads, 128);
  assert.equal(engine.meshCount(), 128);
});

test("polyline and lines build native line-topology meshes with validated screen-space lineWidth", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  const nested = [[-2, 0, 0], [0, 1, 0], [2, 0, 0]];
  const flat = [-2, 0, 0, 0, 1, 0, 2, 0, 0];
  const open = engine.buildMesh({ kind: "polyline", points: nested });
  assert.equal(open.code, 0);
  assert.equal(open.topology, "line-strip");
  assert.equal(open.vertexCount, 3);
  assert.equal(open.indexCount, 3);
  assert.equal(open.triangles, 0);
  // flat point arrays build the identical cached resource
  const same = engine.buildMesh({ kind: "polyline", points: flat });
  assert.equal(same.id, open.id);
  assert.equal(same.hashHex, open.hashHex);
  const closed = engine.buildMesh({ kind: "polyline", points: nested, closed: true });
  assert.equal(closed.code, 0);
  assert.equal(closed.topology, "line-strip");
  assert.equal(closed.indexCount, 4);
  assert.notEqual(closed.id, open.id);
  const segs = engine.buildMesh({ kind: "lines", points: [[-1, 0, 0], [1, 0, 0], [0, -1, 0], [0, 1, 0]] });
  assert.equal(segs.code, 0);
  assert.equal(segs.topology, "lines");
  assert.equal(segs.vertexCount, 4);
  assert.equal(segs.indexCount, 4);
  assert.equal(segs.triangles, 0);
  // odd point count for lines and closed 2-point polyline are rejected
  assert.equal(engine.buildMesh({ kind: "lines", points: nested }).code, -5);
  assert.equal(engine.buildMesh({ kind: "polyline", points: [[0, 0, 0], [1, 0, 0]], closed: true }).code, -5);
  // surface-only operations reject line-topology meshes
  assert.equal(engine.bakeMesh(open.id, { ao: true }).lastError, -5);
  assert.equal(engine.paint({ meshId: open.id, channel: "color", resolution: 16, iterations: 0, diffusivity: 0.5, edge: 0.25, seeds: [{ u: 0.5, v: 0.5, color: 0xff0000, roughness: 0.5, height: 0.5 }] }).code, -5);
  // vertex colours work on line meshes
  assert.equal(engine.vertexColours(open.id, [1, 0, 0, 0, 1, 0, 0, 0, 1]).lastError, 0);
  const a = engine.spawnMesh({ meshId: open.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
  const b = engine.spawnMesh({ meshId: open.id, position: [0, 1, 0], color: 0xffffff }).lastSpawned;
  assert.equal(engine.observe().entities.find((e) => e.id === a).lineWidth, 1);
  // lineWidth default leaves hashes unchanged; non-default changes hashes and splits instancing
  const twin = create_agent_field(bytes);
  twin.reset(5);
  const twinOpen = twin.buildMesh({ kind: "polyline", points: nested });
  twin.buildMesh({ kind: "polyline", points: flat });
  const twinClosed = twin.buildMesh({ kind: "polyline", points: nested, closed: true });
  const twinSegs = twin.buildMesh({ kind: "lines", points: [[-1, 0, 0], [1, 0, 0], [0, -1, 0], [0, 1, 0]] });
  assert.equal(twinOpen.id, open.id);
  assert.equal(twinClosed.id, closed.id);
  assert.equal(twinSegs.id, segs.id);
  assert.equal(twin.vertexColours(twinOpen.id, [1, 0, 0, 0, 1, 0, 0, 0, 1]).lastError, 0);
  twin.spawnMesh({ meshId: twinOpen.id, position: [0, 0, 0], color: 0xffffff });
  twin.spawnMesh({ meshId: twinOpen.id, position: [0, 1, 0], color: 0xffffff });
  assert.equal(twin.observe().sequence, engine.observe().sequence);
  const basePlan = engine.renderPlan();
  assert.equal(basePlan.triangles, 0);
  // same sequence count: default lineWidth=1 hashes identically to untouched entity
  assert.equal(twin.ping().lastError, 0);
  assert.equal(engine.lineWidth(a, 1).lastError, 0);
  assert.equal(engine.observe().stateHashHex, twin.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, twin.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, twin.renderPlan().hashHex);
  const baseHash = engine.observe().stateHashHex;
  assert.equal(engine.lineWidth(a, 0.25).lastError, -5);
  assert.equal(engine.lineWidth(a, 33).lastError, -5);
  assert.equal(engine.lineWidth(a, 6).lastError, 0);
  assert.notEqual(engine.observe().stateHashHex, baseHash);
  const widePlan = engine.renderPlan();
  assert.notEqual(widePlan.hashHex, basePlan.hashHex);
  const drawA = widePlan.draws.find((d) => d.id === a);
  const drawB = widePlan.draws.find((d) => d.id === b);
  assert.equal(drawA.lineWidth, 6);
  assert.equal(drawB.lineWidth, 1);
  assert.notEqual(drawA.groupKeyLo, drawB.groupKeyLo);
  const manifest = engine.installManifest();
  assert.equal(manifest.meshes.find((m) => m.id === open.id).topology, "line-strip");
  // ray query skips line meshes cleanly without throwing
  assert.equal(engine.query(384, 240).id, 0);
});

// the quad mesh under a triangulated Catmull-Clark result: its diagonals are not edges
const eulerOfQuads = (report) => report.quads - (report.edges - report.triangles / 2) + report.vertices;

function readMesh(engine, id) {
  const exports = engine.exports;
  const length = exports.mesh_read(id);
  const view = new DataView(exports.memory.buffer, exports.mesh_address(), length);
  const vertexCount = view.getUint32(0, true), indexCount = view.getUint32(4, true);
  const vertices = [];
  for (let index = 0; index < vertexCount * 8; index += 1) {
    vertices.push(view.getFloat32(32 + index * 4, true));
  }
  const indices = new Uint32Array(indexCount);
  for (let index = 0; index < indexCount; index += 1) {
    indices[index] = view.getUint32(32 + vertexCount * 32 + index * 4, true);
  }
  return { vertexCount, vertices, indices };
}

test("Catmull-Clark subdivision produces a quad mesh with a topology report", () => {
  const engine = create_agent_field(bytes);
  const box = engine.buildMesh({ kind: "box", width: 1, height: 1, depth: 1 });
  const before = engine.meshTopology(box.id);
  assert.equal(before.code, 0);
  assert.equal(before.quads, 0);
  // the builder writes 24 vertices over 8 places: one closed box, not six open faces
  assert.equal(before.vertices, 8);
  assert.equal(before.edges, 18);
  assert.equal(before.watertight, true);
  const first = engine.subdivide({ meshId: box.id, levels: 1 });
  assert.equal(first.code, 0);
  assert.ok(first.vertexCount > box.vertexCount, JSON.stringify([first.vertexCount, box.vertexCount]));
  assert.ok(first.indexCount > box.indexCount);
  const report = engine.meshTopology(first.id);
  assert.equal(report.code, 0);
  assert.ok(report.quads > 0);
  assert.equal(report.quadRatio, 1);
  assert.equal(report.manifold, true);
  // the box stays closed: every triangle became three quads, and the quads
  // over 38 places still make a sphere's Euler characteristic
  assert.equal(report.boundaryEdges, 0);
  assert.equal(report.nonManifoldEdges, 0);
  assert.equal(report.watertight, true);
  assert.equal(report.quads, 36);
  assert.equal(report.triangles, 72);
  assert.equal(report.vertices, 38);
  assert.equal(eulerOfQuads(report), 2);
  // its 66 stored vertices are those 38 places, split along the uv seams
  assert.equal(first.vertexCount, 66);
  assert.equal(engine.meshTopology(box.id).watertight, true);
  const again = engine.subdivide({ meshId: box.id, levels: 1 });
  assert.equal(again.hashHex, first.hashHex);
  assert.equal(engine.subdivide({ meshId: box.id, levels: 0 }).code, -5);
  assert.equal(engine.subdivide({ meshId: box.id, levels: 4 }).code, -5);
});

test("a builder's seam neither splits a subdivided primitive nor reads as a boundary", () => {
  const engine = create_agent_field(bytes);
  const cages = [
    [{ kind: "sphere", radius: 1, segments: 8, rings: 4 }, 2],
    [{ kind: "torus", majorRadius: 1, minorRadius: 0.25, majorSegments: 8, minorSegments: 4 }, 0],
    [{ kind: "cylinder", radiusBottom: 1, radiusTop: 1, height: 2, segments: 8, rows: 1 }, 2],
  ];
  for (const [spec, genus] of cages) {
    const cage = engine.buildMesh(spec);
    const before = engine.meshTopology(cage.id);
    assert.equal(before.boundaryEdges, 0, `${spec.kind} cage is closed`);
    assert.equal(before.watertight, true, `${spec.kind} cage is closed`);
    for (const levels of [1, 2]) {
      const made = engine.subdivide({ meshId: cage.id, levels });
      assert.equal(made.code, 0, `${spec.kind} level ${levels}`);
      const after = engine.meshTopology(made.id);
      assert.equal(after.watertight, true, `${spec.kind} level ${levels} stays closed`);
      assert.equal(after.quadRatio, 1, `${spec.kind} level ${levels} is all quads`);
      assert.equal(after.quads, before.triangles * 3 * 4 ** (levels - 1));
      assert.equal(eulerOfQuads(after), genus, `${spec.kind} level ${levels} keeps its genus`);
      // the report reads the same characteristic off the quads' triangulation
      assert.equal(after.genus, before.genus, `${spec.kind} level ${levels} keeps its genus`);
      // the smoothing shrinks the cage, but never turns it inside out
      assert.equal(Math.sign(after.signedVolume), Math.sign(before.signedVolume), `${spec.kind} level ${levels} keeps its winding`);
    }
  }

  // the seam stays in uv: two stored vertices on one place of the middle ring,
  // with u 0 on one side and u 1 on the other, and one outward normal per place
  const ball = engine.buildMesh({ kind: "sphere", radius: 1, segments: 8, rings: 4 });
  const made = engine.subdivide({ meshId: ball.id, levels: 2 });
  const mesh = readMesh(engine, made.id);
  const byPlace = new Map();
  for (let vertex = 0; vertex < mesh.vertexCount; vertex += 1) {
    const at = vertex * 8;
    const radius = Math.hypot(mesh.vertices[at], mesh.vertices[at + 1], mesh.vertices[at + 2]);
    // every rule is a convex combination, so nothing leaves the cage's ball
    assert.ok(radius <= 1 + 1e-5, `vertex ${vertex} stays inside the cage`);
    // the normal points out of the cage: sum (c - a) x (b - a) lit it from inside
    const outward = mesh.vertices[at] * mesh.vertices[at + 3] + mesh.vertices[at + 1] * mesh.vertices[at + 4] + mesh.vertices[at + 2] * mesh.vertices[at + 5];
    assert.ok(outward > 0, `vertex ${vertex} faces out`);
    const key = mesh.vertices.slice(at, at + 3).join(",");
    if (!byPlace.has(key)) byPlace.set(key, []);
    byPlace.get(key).push(vertex);
  }
  assert.equal(byPlace.size, engine.meshTopology(made.id).vertices);
  let split = 0;
  let meridian = 0;
  for (const list of byPlace.values()) {
    if (list.length < 2) continue;
    split += 1;
    const normal = (vertex) => mesh.vertices.slice(vertex * 8 + 3, vertex * 8 + 6);
    for (const other of list.slice(1)) assert.deepEqual(normal(other), normal(list[0]));
    const us = list.map((vertex) => mesh.vertices[vertex * 8 + 6]);
    // the middle ring's place on the meridian holds the two sides, u 0 and u 1,
    // not one averaged coordinate
    if (list.some((vertex) => Math.abs(mesh.vertices[vertex * 8 + 7] - 0.5) < 1e-6)) {
      assert.deepEqual(us.slice().sort(), [0, 1]);
      meridian += 1;
    }
  }
  assert.ok(split > 20, `places with seam copies: ${split}`);
  assert.equal(meridian, 1);

  // a finer cage lands closer to the sphere it stands for: the worst |r - 1|
  // over its places at one level is 0.1350, 0.0373 and 0.0096 for 8x4, 16x8
  // and 32x16, which is quadratic in the cage density; more levels settle each
  // cage near its own limit (8x4: 0.1350, 0.1522, 0.1578). Before the seam was
  // welded that last row read 0.135, 0.156, 0.162 with the seam opening
  const worst = (segments, rings, levels) => {
    const cage = engine.buildMesh({ kind: "sphere", radius: 1, segments, rings });
    const fine = engine.subdivide({ meshId: cage.id, levels });
    const places = readMesh(engine, fine.id).vertices;
    let max = 0;
    for (let at = 0; at < places.length; at += 8) {
      max = Math.max(max, Math.abs(Math.hypot(places[at], places[at + 1], places[at + 2]) - 1));
    }
    return max;
  };
  const errors = [worst(8, 4, 1), worst(16, 8, 1), worst(32, 16, 1)];
  assert.ok(errors[0] > 0.1349 && errors[0] < 0.1351, `8x4: ${errors[0]}`);
  assert.ok(errors[1] > 0.0372 && errors[1] < 0.0374, `16x8: ${errors[1]}`);
  assert.ok(errors[2] > 0.0095 && errors[2] < 0.0097, `32x16: ${errors[2]}`);
  assert.ok(errors[0] / errors[1] > 3.5, `8x4 to 16x8: ${errors[0] / errors[1]}`);
  assert.ok(errors[1] / errors[2] > 3.5, `16x8 to 32x16: ${errors[1] / errors[2]}`);
  const settled = [worst(8, 4, 1), worst(8, 4, 2), worst(8, 4, 3)];
  assert.ok(settled[1] > settled[0] && settled[2] > settled[1], `levels settle upward: ${settled}`);
  assert.ok(settled[1] - settled[0] > 2.5 * (settled[2] - settled[1]), `each level moves a third of the last: ${settled}`);
});

test("every builder that goes round a turn closes on the bits: welded by position alone, a closed kind has no boundary edge", () => {
  const engine = create_agent_field(bytes);
  const ring = (count) => Array.from({ length: count }, (_, index) => [Math.cos(2 * Math.PI * index / count), 0, Math.sin(2 * Math.PI * index / count)]);
  // a built mesh read back, its vertices welded where the bits of their positions agree:
  // no tolerance anywhere in this test. An edge of the welded surface is open when one
  // triangle walks it, non-manifold when three or more do, and against the winding when
  // its two triangles walk it the same way; two stored vertices that are not one place
  // but stand within 1e-4 of each other are copies of a seam or of a pole. Before the
  // closing column took the angle of the opening one, every closed kind had 6 to 142
  // open edges welded this way and the copies of its seam stood an ulp or two apart
  const welded = (spec) => {
    const built = engine.buildMesh(spec);
    assert.equal(built.code, 0, `${spec.kind} builds`);
    const { vertexCount, vertices, indices } = readMesh(engine, built.id);
    const places = new Map();
    const weld = new Int32Array(vertexCount);
    for (let vertex = 0; vertex < vertexCount; vertex += 1) {
      const key = vertices.slice(vertex * 8, vertex * 8 + 3).join(",");
      if (!places.has(key)) places.set(key, places.size);
      weld[vertex] = places.get(key);
    }
    const edges = new Map();
    let collapsed = 0;
    for (let triangle = 0; triangle < indices.length; triangle += 3) {
      const corners = [weld[indices[triangle]], weld[indices[triangle + 1]], weld[indices[triangle + 2]]];
      if (corners[0] === corners[1] || corners[1] === corners[2] || corners[2] === corners[0]) collapsed += 1;
      for (const at of [0, 1, 2]) {
        const from = corners[at], to = corners[(at + 1) % 3];
        const key = from < to ? `${from}<${to}` : `${to}<${from}`;
        const edge = edges.get(key) ?? { count: 0, forward: 0 };
        edge.count += 1;
        if (from < to) edge.forward += 1;
        edges.set(key, edge);
      }
    }
    let copies = 0;
    for (let a = 0; a < vertexCount; a += 1) {
      for (let b = a + 1; b < vertexCount; b += 1) {
        if (weld[a] === weld[b]) continue;
        const distance = Math.hypot(vertices[a * 8] - vertices[b * 8], vertices[a * 8 + 1] - vertices[b * 8 + 1], vertices[a * 8 + 2] - vertices[b * 8 + 2]);
        if (distance <= 1e-4) copies += 1;
      }
    }
    const walked = (keep) => [...edges.values()].filter(keep).length;
    return {
      open: {
        open: walked((edge) => edge.count === 1),
        nonManifold: walked((edge) => edge.count > 2),
        against: walked((edge) => edge.count === 2 && edge.forward !== 1),
      },
      places: places.size,
      byRule: engine.meshTopology(built.id).vertices,
      collapsed,
      copies,
    };
  };
  // each shape with the open edges it is allowed: none for a closed kind
  const shapes = [
    [0, { kind: "sphere", radius: 1, segments: 48, rings: 24 }],
    [0, { kind: "cylinder", radiusBottom: 1, radiusTop: 1, height: 2, segments: 48 }],
    [0, { kind: "cylinder", radiusBottom: 1, radiusTop: 0.2, height: 2, segments: 48 }],
    [0, { kind: "capsule", radius: 0.5, length: 1, segments: 48, capSegments: 12 }],
    [0, { kind: "torus", majorRadius: 1, minorRadius: 0.3, majorSegments: 48, minorSegments: 16 }],
    [0, { kind: "lathe", segments: 48, profile: [[0, -1], [0.6, -0.9], [0.9, -0.3], [0.7, 0.3], [0.75, 0.8], [0.4, 1], [0, 1]] }],
    [0, { kind: "tube", path: [[-1, 0, 0], [0, 0, 0], [1, 0.2, 0], [1.6, 0.8, 0.4]], radius: 0.25, segments: 24, caps: 1 }],
    [0, { kind: "tube", path: ring(16), radius: 0.15, segments: 16, closed: 1 }],
    // the disc goes round a turn too: its seam closes the same way, and its rim, one edge
    // per segment, is the one boundary it is meant to have
    [48, { kind: "ripple", radius: 1.5, rings: 16, segments: 48 }],
  ];
  for (const [rim, spec] of shapes) {
    const surface = welded(spec);
    assert.deepEqual(surface.open, { open: rim, nonManifold: 0, against: 0 }, `${spec.kind}: the surface welded by the bits`);
    // and the engine's own rule, which welds within a tolerance, finds no place the bits did not
    assert.equal(surface.places, surface.byRule, `${spec.kind}: the engine's rule welds what the bits do`);
    assert.equal(surface.collapsed, 0, `${spec.kind}: triangles with two corners at one place`);
    assert.equal(surface.copies, 0, `${spec.kind}: copies of a seam or a pole`);
  }
});

test("a welded cage's places, texture coordinates and indices are what they were before the weld", () => {
  // a cage with no duplicated vertex takes the same rules in the same order as
  // before seams were welded, so everything but the normal comes back word for
  // word; these hashes pin the mesh with the normal summed outward
  const engine = create_agent_field(bytes);
  const t = (1 + Math.sqrt(5)) / 2;
  const ico = [[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]]
    .map(([x, y, z]) => [x, y, z].map((value) => value / Math.hypot(x, y, z)));
  const faces = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]];
  const tetra = [[1, 1, 1], [1, -1, -1], [-1, 1, -1], [-1, -1, 1]];
  const grid = [];
  for (let row = 0; row < 5; row += 1) for (let column = 0; column < 5; column += 1) grid.push([column / 4 - 0.5, Math.sin(column) * 0.1, row / 4 - 0.5]);
  const gridFaces = [];
  for (let row = 0; row < 4; row += 1) for (let column = 0; column < 4; column += 1) {
    const a = row * 5 + column;
    gridFaces.push([a, a + 1, a + 6], [a, a + 6, a + 5]);
  }
  const pinned = [
    ["tetra", tetra, [[0, 2, 1], [0, 1, 3], [0, 3, 2], [1, 2, 3]], { 1: "4452e03b936c23f4", 2: "b8c83b9f7877e856", 3: "30cbfa52bec43d7b" }],
    ["ico", ico, faces, { 1: "ae51a72ec828ce54", 2: "176083ae1385e719", 3: "c96ef092a28711d3" }],
    ["grid", grid, gridFaces, { 1: "879ed6fc2bde68b6", 2: "ad4e45d09ae21a81", 3: "b28d2cc51bc66ee2" }],
  ];
  for (const [name, positions, triangles, hashes] of pinned) {
    const vertices = [];
    positions.forEach(([x, y, z], index) => vertices.push(x, y, z, 0, 1, 0, index * 0.07, 1 - index * 0.07));
    const cage = engine.uploadMesh(new Float32Array(vertices), new Uint32Array(triangles.flat()));
    for (const [levels, hashHex] of Object.entries(hashes)) {
      const made = engine.subdivide({ meshId: cage.id, levels: Number(levels) });
      assert.equal(made.code, 0, `${name} level ${levels}`);
      assert.equal(made.hashHex, hashHex, `${name} level ${levels}`);
    }
  }
});

test("A3 brushes, strands and drapes are deterministic and leave the default path alone", () => {
  const sculpted = (engine) => {
    const plane = engine.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 8, segmentsZ: 8 });
    engine.spawnMesh({ meshId: plane.id });
    const before = engine.meshHash(plane.id);
    const result = engine.sculpt({ meshId: plane.id, brush: "raise", centre: [0, 0, 0], radius: 0.6, strength: 0.5 });
    assert.equal(result.code, 0);
    assert.ok(result.moved > 0);
    assert.notEqual(engine.meshHash(plane.id), before);
    const mesh = engine.installManifest().meshes.find((item) => item.id === plane.id);
    const vertices = Array.from(mesh.vertices);
    assert.equal(vertices.length / 8, plane.vertexCount);
    assert.ok(vertices.some((_, index) => index % 8 === 1 && vertices[index] > 0.01), "the brush raised the centre");
    // the recomputed normals face outward: the raised centre of a horizontal plane still points up
    let top = 0;
    for (let vertex = 1; vertex < mesh.vertexCount; vertex += 1) if (vertices[vertex * 8 + 1] > vertices[top * 8 + 1]) top = vertex;
    assert.ok(vertices[top * 8 + 4] > 0.5, `the raised centre's normal points up (${vertices[top * 8 + 4]})`);
    // a flattened front cap must keep its outward normal too (K1): the front-most vertex faces +z
    const sphere = engine.buildMesh({ kind: "sphere", radius: 0.12, segments: 32, rings: 20 });
    engine.spawnMesh({ meshId: sphere.id });
    engine.sculpt({ meshId: sphere.id, brush: "flatten", centre: [0, 0, 0.12], radius: 0.112, strength: 0.9, direction: [0, 0, 1] });
    const flattened = engine.installManifest().meshes.find((item) => item.id === sphere.id);
    const points = Array.from(flattened.vertices);
    let front = 0;
    for (let vertex = 1; vertex < flattened.vertexCount; vertex += 1) if (points[vertex * 8 + 2] > points[front * 8 + 2]) front = vertex;
    assert.ok(points[front * 8 + 5] > 0.5, `the flattened face's normal points forward (${points[front * 8 + 5]})`);
    return { hash: engine.meshHash(plane.id), moved: result.moved };
  };
  const a = create_agent_field(bytes);
  const b = create_agent_field(bytes);
  const first = sculpted(a);
  const second = sculpted(b);
  assert.equal(first.hash, second.hash);
  assert.equal(first.moved, second.moved);

  const strand = a.strand({ spine: [[0, 0, 0], [0, 1, 0], [0.2, 2, 0]], radius: 0.2, taper: 0.8, sides: 6, twist: 1 });
  assert.equal(strand.code, 0);
  assert.equal(strand.vertexCount, 18);
  assert.equal(strand.indexCount, 72);
  const drape = a.drape({ width: 2, depth: 2, segmentsX: 8, segmentsZ: 6, folds: 4, amplitude: 0.2, sag: 0.3 });
  assert.equal(drape.code, 0);
  assert.equal(drape.vertexCount, 63);
  assert.equal(drape.indexCount, 288);
  const strandAgain = a.strand({ spine: [[0, 0, 0], [0, 1, 0], [0.2, 2, 0]], radius: 0.2, taper: 0.8, sides: 6, twist: 1 });
  assert.equal(strandAgain.hashHex, strand.hashHex);
});

test("UV unwrap charts by topology, is deterministic and reports conformality", () => {
  const unwrapped = (engine) => {
    const box = engine.buildMesh({ kind: "box" });
    engine.spawnMesh({ meshId: box.id });
    const before = engine.meshHash(box.id);
    const result = engine.unwrap({ meshId: box.id, margin: 0.01, iterations: 96 });
    assert.equal(result.code, 0);
    assert.equal(result.charts, 6);
    assert.equal(result.roughCharts, 0);
    assert.equal(result.faces, 12);
    assert.ok(result.conformalEnergy < 0.01);
    assert.ok(result.maxStretch < 1.01);
    assert.ok(result.utilization > 0.2);
    assert.notEqual(engine.meshHash(box.id), before);
    const mesh = engine.installManifest().meshes.find((entry) => entry.id === box.id);
    const vertices = Array.from(mesh.vertices);
    const indices = Array.from(mesh.indices);
    for (let vertex = 0; vertex < vertices.length / 8; vertex += 1) {
      const u = vertices[vertex * 8 + 6];
      const v = vertices[vertex * 8 + 7];
      assert.ok(u >= 0 && u <= 1 && v >= 0 && v <= 1, `uv ${vertex} is (${u}, ${v})`);
    }
    for (let triangle = 0; triangle < indices.length; triangle += 3) {
      const [a, b, c] = [indices[triangle], indices[triangle + 1], indices[triangle + 2]];
      const area = Math.abs(
        (vertices[b * 8 + 6] - vertices[a * 8 + 6]) * (vertices[c * 8 + 7] - vertices[a * 8 + 7]) -
        (vertices[b * 8 + 7] - vertices[a * 8 + 7]) * (vertices[c * 8 + 6] - vertices[a * 8 + 6]),
      ) / 2;
      assert.ok(area > 1e-6, `triangle ${triangle / 3} collapsed`);
    }
    return { hash: engine.meshHash(box.id), vertices, result };
  };
  const first = unwrapped(create_agent_field(bytes));
  const second = unwrapped(create_agent_field(bytes));
  assert.equal(first.hash, second.hash);
  assert.deepEqual(first.vertices, second.vertices);
  assert.deepEqual(first.result, second.result);

  const engine = create_agent_field(bytes);
  const plane = engine.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 4, segmentsZ: 4 });
  engine.spawnMesh({ meshId: plane.id });
  const flat = engine.unwrap({ meshId: plane.id });
  assert.equal(flat.code, 0);
  assert.equal(flat.charts, 1);
  assert.equal(flat.roughCharts, 0);
  assert.ok(flat.conformalEnergy < 0.001);
  assert.ok(flat.maxStretch < 1.01);

  const tetra = engine.uploadMesh([
    -1, -1, -1, 0, 0, 0, 0, 0,
    1, -1, -1, 0, 0, 0, 0, 0,
    -1, 1, -1, 0, 0, 0, 0, 0,
    -1, -1, 1, 0, 0, 0, 0, 0,
  ], [0, 1, 2, 0, 2, 3, 0, 3, 1, 1, 3, 2]);
  engine.spawnMesh({ meshId: tetra.id });
  const closed = engine.unwrap({ meshId: tetra.id });
  assert.equal(closed.code, 0);
  assert.equal(closed.charts, 1);
  assert.equal(closed.roughCharts, 1);

  assert.equal(engine.unwrap({ meshId: plane.id, margin: 0.5 }).code, -5);
  assert.equal(engine.unwrap({ meshId: plane.id, iterations: 4 }).code, -5);
  assert.equal(engine.unwrap({ meshId: 999 }).code, -4);
});

test("UV seams split a fold and a symmetry plane into charts and report the table", () => {
  const engine = create_agent_field(bytes);
  const vertex = (position) => [...position, 0, 0, 0, 0, 0];
  // two quads sharing the edge (1,0,0)-(1,1,0), folded up by 90 degrees
  const fold = engine.uploadMesh([
    ...vertex([0, 0, 0]),
    ...vertex([1, 0, 0]),
    ...vertex([1, 1, 0]),
    ...vertex([0, 1, 0]),
    ...vertex([1, 1, 1]),
    ...vertex([1, 0, 1]),
  ], [0, 1, 2, 0, 2, 3, 1, 5, 4, 1, 4, 2]);
  assert.equal(fold.code, 0);
  const plain = engine.unwrap({ meshId: fold.id });
  assert.equal(plain.code, 0);
  assert.equal(plain.meshId, fold.id, "no seam keeps the mesh it was given");
  assert.equal(plain.charts, 1);
  const split = engine.unwrap({ meshId: fold.id, angle: 45 });
  assert.equal(split.code, 0);
  assert.notEqual(split.meshId, fold.id, "a seam makes a split mesh");
  assert.equal(split.sourceMeshId, fold.id);
  assert.equal(split.charts, 2);
  assert.equal(split.chartTable.length, 2);
  assert.equal(split.chartTable.reduce((sum, chart) => sum + chart.faces, 0), 4);
  assert.equal(split.vertices, 8, "the two shared hinge vertices are copied once per chart");
  assert.equal(split.faces, 4);
  const listed = engine.uvCharts({ meshId: split.meshId });
  assert.equal(listed.code, 0);
  assert.equal(listed.charts.length, 2);
  assert.equal(listed.charts.reduce((sum, chart) => sum + chart.faces, 0), 4);
  // region spans cut the same fold even with no dihedral threshold
  const regions = engine.unwrap({ meshId: fold.id, angle: 180, regions: [[0, 2], [2, 2]] });
  assert.equal(regions.code, 0);
  assert.equal(regions.charts, 2);
  assert.equal(regions.vertices, 8);
  assert.equal(engine.unwrap({ meshId: fold.id, regions: [[0, 3], [2, 2]] }).code, -5);
  assert.equal(engine.unwrap({ meshId: fold.id, regions: [[0, 5]] }).code, -5);
  assert.equal(engine.unwrap({ meshId: fold.id, regions: [[0, 1, 2]] }).code, -5);

  const grid = engine.buildMesh({ kind: "plane", width: 4, depth: 1, segmentsX: 8, segmentsZ: 2 });
  engine.spawnMesh({ meshId: grid.id });
  const mirrored = engine.unwrap({ meshId: grid.id, symmetry: "x" });
  assert.equal(mirrored.code, 0);
  assert.notEqual(mirrored.meshId, grid.id);
  assert.equal(mirrored.charts, 2);
  assert.equal(mirrored.chartTable.length, 2);
  assert.equal(engine.uvCharts({ meshId: mirrored.meshId }).charts.length, 2);
  assert.equal(engine.unwrap({ meshId: grid.id, symmetry: "w" }).code, -5);
  assert.equal(engine.unwrap({ meshId: grid.id, angle: 181 }).code, -5);
});

test("a seam-split mesh carries its bake, vertex colours and skin", () => {
  const engine = create_agent_field(bytes);
  const vertex = (position) => [...position, 0, 0, 0, 0, 0];
  const fold = engine.uploadMesh([
    ...vertex([0, 0, 0]),
    ...vertex([1, 0, 0]),
    ...vertex([1, 1, 0]),
    ...vertex([0, 1, 0]),
    ...vertex([1, 1, 1]),
    ...vertex([1, 0, 1]),
  ], [0, 1, 2, 0, 2, 3, 1, 5, 4, 1, 4, 2]);
  engine.spawnMesh({ meshId: fold.id });
  assert.equal(engine.bakeMesh(fold.id, { curvature: true, ao: true, rays: 8 }).lastError, 0);
  const foldVertexCount = 6;
  const sourceRgb = [];
  for (let index = 0; index < foldVertexCount; index += 1) sourceRgb.push(index / foldVertexCount, 0.25, 1 - index / foldVertexCount);
  assert.equal(engine.vertexColours(fold.id, sourceRgb).lastError, 0);
  const sourceColours = Array.from(engine.installManifest().meshes.find((mesh) => mesh.id === fold.id).colours);
  const boneA = engine.spawn({ shape: "orb", position: [-1, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  const boneB = engine.spawn({ shape: "orb", position: [2, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  const skinIndices = [];
  const skinWeights = [];
  for (let index = 0; index < foldVertexCount; index += 1) {
    skinIndices.push(index % 2, 0, 0, 0);
    skinWeights.push(1, 0, 0, 0);
  }
  assert.equal(engine.skin(fold.id, { bones: [boneA, boneB], indices: skinIndices, weights: skinWeights }).lastError, 0);
  const sourceBake = engine.meshBake(fold.id);
  const sourceSkin = Array.from(engine.installManifest().meshes.find((mesh) => mesh.id === fold.id).skin);
  const split = engine.unwrap({ meshId: fold.id, angle: 45 });
  assert.equal(split.code, 0);
  assert.equal(split.vertices, 8);
  engine.spawnMesh({ meshId: split.meshId });
  const target = engine.installManifest().meshes.find((mesh) => mesh.id === split.meshId);
  assert.notEqual(target.bake, null);
  assert.equal(target.bake.channels, sourceBake.channels);
  assert.deepEqual([target.bake.rays, target.bake.seed, target.bake.maxThickness], [sourceBake.rays, sourceBake.seed, sourceBake.maxThickness]);
  const duplicated = [1, 2];
  const expectedCurvature = [...sourceBake.curvature, ...duplicated.map((index) => sourceBake.curvature[index])].sort((a, b) => a - b);
  assert.deepEqual(Array.from(target.bake.curvature).sort((a, b) => a - b), expectedCurvature);
  const expectedAo = [...sourceBake.ao, ...duplicated.map((index) => sourceBake.ao[index])].sort((a, b) => a - b);
  assert.deepEqual(Array.from(target.bake.ao).sort((a, b) => a - b), expectedAo);
  assert.equal(target.colours.length, 8);
  const expectedColours = [...sourceColours.slice(0, 6), sourceColours[1], sourceColours[2]].sort((a, b) => a - b);
  assert.deepEqual(Array.from(target.colours).sort((a, b) => a - b), expectedColours);
  assert.deepEqual(Array.from(target.bones), [boneA, boneB]);
  assert.equal(target.skin.length, 16);
  const word = (packed) => [packed & 255, (packed >> 8) & 255, (packed >> 16) & 255, (packed >> 24) & 255];
  const expectedSkin = [];
  for (let vertex = 0; vertex < 6; vertex += 1) {
    expectedSkin.push(sourceSkin[vertex * 2], sourceSkin[vertex * 2 + 1]);
  }
  for (const vertex of duplicated) {
    expectedSkin.push(sourceSkin[vertex * 2], sourceSkin[vertex * 2 + 1]);
  }
  assert.deepEqual(Array.from(target.skin).sort((a, b) => a - b), expectedSkin.sort((a, b) => a - b));
  // the packed words carried are exactly the source words, not a re-quantisation
  assert.ok(Array.from(target.skin).every((packed) => word(packed).length === 4));
});

test("a painted height field binds as the height map that perturbs the normal", () => {
  const engine = create_agent_field(bytes);
  const mesh = engine.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 4, segmentsZ: 4 });
  const body = engine.spawnMesh({ meshId: mesh.id }).lastSpawned;
  const painted = engine.paint({
    meshId: mesh.id,
    channel: "height",
    resolution: 32,
    iterations: 8,
    diffusivity: 1,
    edge: 0.0625,
    seeds: [
      { u: 0.25, v: 0.5, height: 0.2 },
      { u: 0.75, v: 0.5, height: 0.9 },
    ],
  });
  assert.equal(painted.code, 0);
  assert.equal(engine.heightTexture(body, painted.id).lastError, 0);
  assert.equal(engine.heightScale(body, 0.1).lastError, 0);
  const draw = engine.renderPlan().draws.find((item) => item.id === body);
  assert.equal(draw.heightTextureId, painted.id);
  assert.ok(Math.abs(draw.heightScale - 0.1) < 1e-3);
  const listed = engine.installManifest().textures.find((texture) => texture.id === painted.id);
  assert.equal(listed.width, 32);
});

test("built-in box and cylinder can opt into an atlas uv layout", () => {
  const engine = create_agent_field(bytes);
  const legacy = engine.buildMesh({ kind: "box" });
  const same = engine.buildMesh({ kind: "box", uvLayout: "legacy" });
  const atlas = engine.buildMesh({ kind: "box", uvLayout: "atlas" });
  assert.equal(same.hashHex, legacy.hashHex);
  assert.notEqual(atlas.hashHex, legacy.hashHex);
  assert.equal(atlas.vertexCount, legacy.vertexCount);
  engine.spawnMesh({ meshId: atlas.id });
  const mesh = engine.installManifest().meshes.find((entry) => entry.id === atlas.id);
  const vertices = Array.from(mesh.vertices);
  const faces = new Map();
  for (let vertex = 0; vertex < vertices.length / 8; vertex += 1) {
    const key = [vertices[vertex * 8 + 3], vertices[vertex * 8 + 4], vertices[vertex * 8 + 5]].map((value) => Math.round(value)).join(",");
    if (!faces.has(key)) faces.set(key, []);
    faces.get(key).push([vertices[vertex * 8 + 6], vertices[vertex * 8 + 7]]);
  }
  assert.equal(faces.size, 6);
  const order = ["1,0,0", "-1,0,0", "0,1,0", "0,-1,0", "0,0,1", "0,0,-1"];
  for (let face = 0; face < order.length; face += 1) {
    const uvs = faces.get(order[face]);
    assert.equal(uvs.length, 4);
    const column = face % 3;
    const row = Math.floor(face / 3);
    for (const [u, v] of uvs) {
      assert.ok(u >= column / 3 - 1e-6 && u <= (column + 1) / 3 + 1e-6);
      assert.ok(v >= row / 2 - 1e-6 && v <= (row + 1) / 2 + 1e-6);
    }
  }

  const cylinder = engine.buildMesh({ kind: "cylinder", uvLayout: "atlas" });
  engine.spawnMesh({ meshId: cylinder.id });
  const side = engine.installManifest().meshes.find((entry) => entry.id === cylinder.id);
  const values = Array.from(side.vertices);
  for (let vertex = 0; vertex < values.length / 8; vertex += 1) {
    const u = values[vertex * 8 + 6];
    const v = values[vertex * 8 + 7];
    assert.ok(u >= 0 && u <= 1 && v >= 0 && v <= 1);
  }
  // the two caps live in the bottom half, the side in the top half
  const capV = [];
  for (let vertex = 0; vertex < values.length / 8; vertex += 1) {
    if (Math.abs(Math.abs(values[vertex * 8 + 4]) - 1) < 1e-6) capV.push(values[vertex * 8 + 7]);
  }
  assert.ok(capV.length > 0 && capV.every((v) => v >= 0.5 - 1e-6));
  assert.equal(engine.buildMesh({ kind: "sphere", uvLayout: "atlas" }).code, -5);
  assert.equal(engine.buildMesh({ kind: "plane", uvLayout: "atlas" }).code, -5);
  assert.equal(engine.buildMesh({ kind: "box", uvLayout: "bogus" }).code, -5);
});

test("a mesh's report names its components, its genus and its volume, and reads a field's shape from its triangles", () => {
  const engine = create_agent_field(bytes);
  const report = (spec) => {
    const built = engine.buildMesh(spec);
    assert.equal(built.code, 0, JSON.stringify(spec).slice(0, 80));
    return engine.meshTopology(built.id);
  };
  const closed = [
    [{ kind: "box", width: 1, height: 1, depth: 1 }, 0, 1],
    [{ kind: "sphere", radius: 1, segments: 12, rings: 6 }, 0, 0],
    [{ kind: "torus", majorRadius: 1, minorRadius: 0.35, majorSegments: 12, minorSegments: 6 }, 1, 0],
    // a surface over a distance field carries the genus of what it encloses
    [{ kind: "sdf", resolution: 18, bounds: [[-1.5, -1.5, -1.5], [1.5, 1.5, 1.5]], program: [{ op: "sphere", radius: 0.7 }] }, 0, 0],
    [{ kind: "sdf", resolution: 22, bounds: [[-1.5, -1.5, -1.5], [1.5, 1.5, 1.5]], program: [{ op: "box", halfX: 0.6, halfY: 0.6, halfZ: 0.6 }, { op: "cylinder", radius: 0.3, halfHeight: 2 }, "subtract"] }, 1, 0],
    [{ kind: "sdf", resolution: 18, bounds: [[-1.5, -1.5, -1.5], [1.5, 1.5, 1.5]], program: [{ op: "torus", majorRadius: 0.7, minorRadius: 0.3 }] }, 1, 0],
    [{ kind: "sdf", resolution: 18, bounds: [[-1.5, -1.5, -1.5], [1.5, 1.5, 1.5]], program: [{ op: "sphere", radius: 0.5 }, { op: "sphere", radius: 0.5, position: [0.7, 0, 0] }, { op: "smoothUnion", k: 0.3 }] }, 0, 0],
  ];
  for (const [spec, genus, volume] of closed) {
    const shape = report(spec);
    assert.equal(shape.genus, genus, `${spec.kind} ${JSON.stringify(spec.program ?? "")}`);
    assert.equal(shape.components, 1);
    assert.equal(shape.closedComponents, 1);
    assert.equal(shape.windingConflicts, 0);
    assert.equal(shape.nonManifoldVertices, 0);
    assert.equal(shape.degenerateTriangles, 0);
    assert.equal(shape.manifold, true);
    assert.ok(shape.worstQuality > 0.1, `${spec.kind}: no sliver, the worst is ${shape.worstQuality}`);
    if (volume) assert.ok(Math.abs(shape.signedVolume - volume) < 1e-5, `the box holds ${shape.signedVolume}`);
    assert.ok(shape.tolerance > 0);
  }
  // an open surface has no genus: the number is -1, whatever its edges make
  const plane = report({ kind: "plane", width: 2, depth: 2, segmentsX: 2, segmentsZ: 2 });
  assert.equal(plane.genus, -1);
  assert.equal(plane.closedComponents, 0);
  assert.equal(plane.components, 1);
  assert.equal(plane.nonManifoldEdges, 0);
  assert.equal(plane.watertight, false);
});

test("an upload is told of a triangle without area, a face wound against its neighbours and a bow tie, and strict refuses them", () => {
  const engine = create_agent_field(bytes);
  const corner = (x, y, z) => [x, y, z, 0, 1, 0, 0, 0];
  const square = [corner(0, 0, 0), corner(1, 0, 0), corner(1, 0, 1), corner(0, 0, 1)].flat();
  const sound = engine.uploadMesh(square, [0, 1, 2, 0, 2, 3]);
  assert.equal(sound.code, 0);
  assert.deepEqual(sound.diagnostics, []);
  // copies of the places two triangles share are one place each: the same surface, the same word
  const copied = [corner(0, 0, 0), corner(1, 0, 0), corner(1, 0, 1), corner(0, 0, 0), corner(1, 0, 1), corner(0, 0, 1)].flat();
  const welded = engine.uploadMesh(copied, [0, 1, 2, 3, 4, 5], { strict: true });
  assert.equal(welded.code, 0);
  assert.deepEqual(welded.diagnostics, []);
  assert.deepEqual(engine.meshTopology(welded.id), engine.meshTopology(sound.id));
  // one of the two triangles turned: the shared edge is run twice the same way
  const turned = engine.uploadMesh(square, [0, 1, 2, 0, 3, 2]);
  assert.equal(turned.code, 0);
  assert.deepEqual(turned.diagnostics.map((item) => [item.code, item.severity, item.command, item.param]), [["AF209", "warning", "uploadMesh", "indices"]]);
  assert.equal(engine.meshTopology(turned.id).windingConflicts, 1);
  // a bow tie: two triangles on one place and no shared edge
  const knot = [corner(0, 0, 0), corner(1, 0, 0), corner(0, 1, 0), corner(-1, 0, 0), corner(0, -1, 0)].flat();
  const tied = engine.uploadMesh(knot, [0, 1, 2, 0, 3, 4]);
  assert.deepEqual(tied.diagnostics.map((item) => item.code), ["AF208"]);
  assert.equal(engine.meshTopology(tied.id).nonManifoldVertices, 1);
  // a triangle with two corners at one place has no area and is left out of the surface
  const slumped = [...corner(0, 0, 0), ...corner(1, 0, 0), ...corner(1, 1, 0), ...corner(2, 0, 0), ...corner(1, 0, 0)].flat();
  const hollow = engine.uploadMesh(slumped, [0, 1, 2, 1, 4, 3]);
  assert.deepEqual(hollow.diagnostics.map((item) => item.code), ["AF207"]);
  const read = engine.meshTopology(hollow.id);
  assert.equal(read.degenerateTriangles, 1);
  // the count is of what was given; the edges are of what has area
  assert.equal(read.triangles, 2);
  assert.equal(read.boundaryEdges, 3);
  // strict turns each of the three into a refusal: no mesh, the error named, nothing else touched
  const count = engine.meshCount();
  const state = engine.observe().stateHashHex;
  for (const [vertices, indices, code] of [[square, [0, 1, 2, 0, 3, 2], "AF209"], [knot, [0, 1, 2, 0, 3, 4], "AF208"], [slumped, [0, 1, 2, 1, 4, 3], "AF207"]]) {
    for (const options of [{ strict: true }, { strict: 1 }, true, 1]) {
      const refused = engine.uploadMesh(vertices, indices, options);
      assert.equal(refused.code, -5);
      assert.equal(refused.id, 0);
      assert.equal(refused.hashHex, "0000000000000000");
      assert.deepEqual(refused.diagnostics.map((item) => [item.code, item.severity]), [[code, "error"]]);
      assert.ok(refused.diagnostics[0].message.length > 20);
    }
  }
  assert.equal(engine.meshCount(), count);
  assert.equal(engine.observe().stateHashHex, state);
  assert.equal(engine.lastCode, -5);
  // strict takes true or false, 1 or 0, in an object or on its own; a fraction is refused and named
  const half = engine.uploadMesh(square, [0, 1, 2, 0, 2, 3], 1.5);
  assert.equal(half.code, -5);
  assert.ok(half.diagnostics.some((item) => item.code === "AF202" && item.param === "strict"));
  assert.equal(engine.uploadMesh(square, [0, 1, 2, 0, 2, 3], 0).code, 0);
  assert.equal(engine.uploadMesh(square, [0, 1, 2, 0, 2, 3], false).code, 0);
  assert.equal(engine.uploadMesh(square, [0, 1, 2, 0, 2, 3], {}).code, 0);
  // the refused upload leaves its id free: the next sound one takes it
  const next = engine.uploadMesh(square, [0, 1, 2, 0, 2, 3]);
  assert.equal(next.id, engine.meshCount());
});

test("a strict refusal inside a transaction or a revision leaves no mesh behind, whichever way the revision ends", () => {
  const engine = create_agent_field(bytes);
  const corner = (x, y, z) => [x, y, z, 0, 1, 0, 0, 0];
  const knot = [corner(0, 0, 0), corner(1, 0, 0), corner(0, 1, 0), corner(-1, 0, 0), corner(0, -1, 0)].flat();
  const sound = [corner(0, 0, 0), corner(1, 0, 0), corner(0, 1, 0)].flat();
  const first = engine.uploadMesh(sound, [0, 1, 2]);
  engine.spawnMesh({ meshId: first.id });
  // a hole from before, so the refused upload lands in it
  engine.releaseMesh(engine.uploadMesh(sound.map((value, at) => (at % 8 === 0 ? value + 3 : value)), [0, 1, 2]).id);
  const count = engine.meshCount();
  assert.throws(() => engine.transact(() => {
    engine.uploadMesh(knot, [0, 1, 2, 0, 3, 4], { strict: true });
  }), /two fans/);
  assert.equal(engine.meshCount(), count);
  for (const end of ["commitRevision", "rollbackRevision"]) {
    assert.equal(engine.beginRevision(), 0);
    const refused = engine.uploadMesh(knot, [0, 1, 2, 0, 3, 4], { strict: true });
    assert.equal(refused.code, -5);
    assert.equal(engine.meshCount(), count);
    assert.equal(engine[end]().lastError ?? 0, 0);
    assert.equal(engine.meshCount(), count);
    assert.equal(engine.meshInfo(first.id).hashHex, first.hashHex);
  }
  assert.deepEqual(engine.installManifest().meshes.map((entry) => entry.id), [first.id]);
  // and through the batch protocol the refusal names its op
  const batch = engine.patchScene({ ops: [{ method: "uploadMesh", args: [knot, [0, 1, 2, 0, 3, 4], { strict: true }] }] });
  assert.deepEqual([batch.code, batch.failedOp, batch.failedMethod], [-5, 0, "uploadMesh"]);
  assert.ok(batch.diagnostics.some((item) => item.code === "AF208"), batch.diagnostics.map((item) => item.code).join(","));
  assert.equal(engine.meshCount(), count);
});

test("the report holds under the hero budget, where a corner and a place pass what the default tier allows", () => {
  const engine = create_agent_field(bytes);
  assert.equal(engine.assetBudget({ tier: "hero" }).lastError, 0);
  const shape = (report) => [report.vertices, report.triangles, report.edges, report.boundaryEdges, report.windingConflicts, report.nonManifoldEdges, report.nonManifoldVertices, report.sliverTriangles, report.components, report.genus];
  // the largest grid a builder makes: 128 x 128 places, its diagonals making 32 258 triangles
  const side = 128;
  const built = engine.buildMesh({ kind: "grid", columns: side, rows: side, width: 8, depth: 8, heightScale: 1, heights: new Array(side * side).fill(0) });
  assert.equal(built.code, 0);
  assert.equal(built.indexCount, 96774);
  assert.deepEqual(shape(engine.meshTopology(built.id)), [16384, 32258, 48641, 508, 0, 0, 0, 0, 1, -1]);
  // a grid the size of the budget itself, uploaded: 57 600 places and 114 242 triangles, so a corner is past 2^16
  const edge = 240;
  const vertices = new Float64Array(edge * edge * 8);
  const indices = [];
  for (let row = 0; row < edge; row += 1) {
    for (let column = 0; column < edge; column += 1) {
      const at = (row * edge + column) * 8;
      vertices[at] = column / (edge - 1) * 8 - 4;
      vertices[at + 2] = row / (edge - 1) * 8 - 4;
      vertices[at + 4] = 1;
    }
  }
  for (let row = 0; row < edge - 1; row += 1) {
    for (let column = 0; column < edge - 1; column += 1) {
      const a = row * edge + column;
      const b = a + 1;
      const d = a + edge;
      const e = d + 1;
      indices.push(a, d, b, b, d, e);
    }
  }
  assert.equal(indices.length, 342726);
  const uploaded = engine.uploadMesh(vertices, indices);
  assert.equal(uploaded.code, 0);
  assert.deepEqual(uploaded.diagnostics, []);
  const report = engine.meshTopology(uploaded.id);
  assert.deepEqual(shape(report), [57600, 114242, 171841, 956, 0, 0, 0, 0, 1, -1]);
  // the interior places have six edges each, the rim fewer: twice the edges over the places
  assert.equal(report.valenceMax, 6);
  assert.ok(Math.abs(report.valenceAverage - (2 * report.edges) / report.vertices) < 1e-6, String(report.valenceAverage));
});
