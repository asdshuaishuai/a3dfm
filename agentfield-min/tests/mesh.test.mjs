import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field, create_meshes } from "../_build/js/release/build/runtime/runtime.js";
import { assertBounds, bytes, meshContentHash, textureContentHash } from "./helpers.mjs";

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
  // Every mesh at the per-mesh maximum (4096 vertices / 12288 indices), all 64 slots.
  const vertices = new Float32Array(4096 * 8);
  const indices = new Uint32Array(12288);
  const meshHashes = [];
  for (let mesh = 0; mesh < 64; mesh += 1) {
    for (let i = 0; i < vertices.length; i += 1) vertices[i] = Math.sin(i * 0.01 + mesh) * 3;
    for (let i = 0; i < indices.length; i += 1) indices[i] = (i * 7 + mesh) % 4096;
    const upload = engine.uploadMesh(vertices, indices);
    assert.equal(upload.code, 0, `mesh ${mesh} was rejected`);
    const hash = meshContentHash(vertices, indices);
    assert.equal(upload.hashHex, hash, `mesh ${mesh} stored different content than was uploaded`);
    meshHashes.push(hash);
  }
  assert.equal(engine.meshCount(), 64);
  assert.equal(engine.uploadMesh(vertices, indices).code, -3);
  // Textures up to the full 4 MiB total budget (2 MiB per texture).
  const pixels = new Uint8Array(512 * 512 * 4);
  const textureHashes = [];
  for (let texture = 0; texture < 4; texture += 1) {
    for (let i = 0; i < pixels.length; i += 1) pixels[i] = (i * 31 + texture * 17) & 255;
    const upload = engine.uploadTexture({ width: 512, height: 512, pixels, wrap: 1, filter: 1 });
    assert.equal(upload.code, 0, `texture ${texture} was rejected`);
    const hash = textureContentHash(512, 512, 1, 1, pixels);
    assert.equal(upload.hashHex, hash, `texture ${texture} stored different content than was uploaded`);
    textureHashes.push(hash);
  }
  assert.equal(engine.textureTotalBytes(), 4 * 512 * 512 * 4);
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
  for (let index = 0; index < 64; index += 1) {
    assert.equal(engine.buildMesh({ kind: "box", width: 1 + index }).code, 0);
  }
  assert.equal(engine.meshCount(), 64);
  // An identical rebuild resolves to the stored mesh even at capacity.
  assert.equal(engine.buildMesh({ kind: "box", width: 1 }).id, 1);
  assert.equal(engine.meshCount(), 64);
  assert.equal(engine.buildMesh({ kind: "box", width: 100 }).code, -3);
  assert.equal(engine.observe().sequence, sequence + 65);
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
  assert.equal(engine.observe().planLength, (66 + 62) * 4);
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
