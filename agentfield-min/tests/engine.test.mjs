import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { build_instance_groups, build_render_graph, create_agent_field, create_meshes } from "../_build/js/release/build/runtime/runtime.js";

const bytes = await readFile(new URL("../_build/wasm/release/build/wasm/wasm.wasm", import.meta.url));

function scene(engine) {
  engine.reset(9);
  engine.spawn({ shape: "cube", position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a });
  for (let index = 0; index < 12; index += 1) {
    const angle = index * Math.PI * 2 / 12;
    engine.spawn({
      shape: "orb",
      position: [Math.cos(angle) * 3.5, 0.5, Math.sin(angle) * 3.5],
      scale: [0.5, 0.5, 0.5],
      color: 0x55ddff,
    });
  }
  engine.spawn({ shape: "cube", position: [0, 1.4, 0], scale: [1.2, 1.2, 1.2], color: 0xffa94d });
  engine.spawn({ shape: "orb", position: [-2, 1.5, 1], scale: [0.7, 0.7, 0.7], color: 0xff6f91 });
  engine.spawn({ shape: "cube", position: [2, 1.8, -1], scale: [0.65, 0.65, 0.65], color: 0x9cf27d });
  engine.camera([8, 6, 10], [0, 0.5, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
}

const HASH_MASK = (1n << 64n) - 1n;
const HASH_PRIME = 10995951162821n;
const HASH_SEED = 14694088237337031017n;
const hashScratch = new Float32Array(1);
const hashBits = new Uint32Array(hashScratch.buffer);
function hashFloat(hash, value) {
  hashScratch[0] = value;
  return ((hash ^ BigInt(hashBits[0])) * HASH_PRIME) & HASH_MASK;
}
function hashWord(hash, value) {
  return ((hash ^ BigInt(value >>> 0)) * HASH_PRIME) & HASH_MASK;
}
function hashHex(hash) {
  return hash.toString(16).padStart(16, "0");
}
// Mirrors mesh_hash in core/mesh.mbt over the stored Float32 data, so a mesh
// that arrives corrupted is caught even when its upload-time hash agrees with
// the corrupted content.
function meshContentHash(vertices, indices) {
  let hash = hashFloat(HASH_SEED, vertices.length);
  for (const value of vertices) hash = hashFloat(hash, value);
  hash = hashFloat(hash, indices.length);
  for (const index of indices) hash = hashWord(hash, index);
  return hashHex(hash);
}
// Mirrors texture_hash in core/texture.mbt.
function textureContentHash(width, height, wrap, filter, pixels) {
  let hash = HASH_SEED;
  for (const word of [width, height, wrap, filter]) hash = hashWord(hash, word);
  for (const pixel of pixels) hash = hashWord(hash, pixel);
  return hashHex(hash);
}

test("Wasm exports memory and a versioned scalar ABI", () => {
  const engine = create_agent_field(bytes);
  assert.equal(engine.exports.protocol_version(), 22);
  assert.equal(engine.exports.plan_version(), 23);
  assert.equal(engine.exports.frame_width(), 768);
  assert.equal(engine.exports.frame_height(), 480);
  assert.ok(engine.exports.memory instanceof WebAssembly.Memory);
  assert.equal(engine.ping().lastError, 0);
});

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
  // Textures up to the full 2 MiB budget.
  const pixels = new Uint8Array(512 * 512 * 4);
  const textureHashes = [];
  for (let texture = 0; texture < 2; texture += 1) {
    for (let i = 0; i < pixels.length; i += 1) pixels[i] = (i * 31 + texture * 17) & 255;
    const upload = engine.uploadTexture({ width: 512, height: 512, pixels, wrap: 1, filter: 1 });
    assert.equal(upload.code, 0, `texture ${texture} was rejected`);
    const hash = textureContentHash(512, 512, 1, 1, pixels);
    assert.equal(upload.hashHex, hash, `texture ${texture} stored different content than was uploaded`);
    textureHashes.push(hash);
  }
  assert.equal(engine.textureTotalBytes(), 2 * 512 * 512 * 4);
  meshHashes.forEach((hash, index) => assert.equal(engine.meshHash(index + 1), hash));
  textureHashes.forEach((hash, index) => assert.equal(engine.textureHash(index + 1), hash));
  assert.equal(engine.ping().lastError, 0);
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
  assert.equal(engine.observe().planLength, (38 + 57) * 4);;;;;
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

test("UV textures have bounded deterministic resources and material identity", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const pixels = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 255, 255, 255];
  const first = engine.uploadTexture({ width: 2, height: 2, pixels, wrap: 0, filter: 1 });
  const second = engine.uploadTexture({ width: 2, height: 2, pixels, wrap: 0, filter: 1 });
  assert.equal(first.code, 0);
  assert.equal(first.id, 1);
  assert.equal(second.id, 2);
  assert.equal(first.hashHex, second.hashHex);
  assert.equal(engine.textureHash(first.id), first.hashHex);
  assert.equal(engine.textureCount(), 2);
  assert.equal(engine.textureTotalBytes(), 32);
  assert.equal(engine.uploadTexture({ width: 2, height: 2, pixels: pixels.slice(1) }).code, -5);
  assert.equal(engine.uploadTexture({ width: 2, height: 2, pixels: [256, ...pixels.slice(1)] }).code, -5);
  assert.equal(engine.uploadTexture({ width: 2, height: 2, pixels, wrap: 2 }).code, -5);
  const vertices = [
    -1, -1, 0, 0, 0, 1, 0, 0,
    1, -1, 0, 0, 0, 1, 1, 0,
    0, 1, 0, 0, 0, 1, 0.5, 1,
  ];
  const mesh = engine.uploadMesh(vertices, [0, 1, 2]);
  const spawned = engine.spawnMesh({ meshId: mesh.id });
  engine.texture(spawned.lastSpawned, first.id);
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.equal(state.entities[0].textureId, first.id);
  assert.equal(plan.draws[0].textureId, first.id);
  assert.equal(manifest.textures.length, 1);
  assert.equal(manifest.textures[0].id, first.id);
  assert.equal(manifest.textures[0].hashHex, first.hashHex);
  assert.deepEqual(manifest.textures[0].pixels, pixels);
  assert.equal(engine.texture(spawned.lastSpawned, 99).lastError, -4);
  assert.equal(engine.observe().stateHash, state.stateHash);
  engine.texture(spawned.lastSpawned, 0);
  assert.equal(engine.observe().entities[0].textureId, 0);
  assert.equal(engine.installManifest().textures.length, 0);
  engine.texture(spawned.lastSpawned, first.id);
  const boundHash = engine.observe().stateHash;
  const boundInstallHash = engine.installManifest().hash;
  engine.beginRevision();
  engine.texture(spawned.lastSpawned, second.id);
  assert.equal(engine.observeActive().entities[0].textureId, second.id);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  assert.equal(engine.installManifest().hash, boundInstallHash);
});

test("installation identity binds texture pixel data", () => {
  const first = create_agent_field(bytes);
  const second = create_agent_field(bytes);
  const red = [255, 0, 0, 255];
  const blue = [0, 0, 255, 255];
  const firstTexture = first.uploadTexture({ width: 1, height: 1, pixels: red });
  const secondTexture = second.uploadTexture({ width: 1, height: 1, pixels: blue });
  const firstEntity = first.spawn({ shape: "cube" });
  const secondEntity = second.spawn({ shape: "cube" });
  first.texture(firstEntity.lastSpawned, firstTexture.id);
  second.texture(secondEntity.lastSpawned, secondTexture.id);
  assert.equal(first.observe().stateHash, second.observe().stateHash);
  assert.notEqual(first.installManifest().hash, second.installManifest().hash);
  assert.notEqual(first.renderPlan().installHash, second.renderPlan().installHash);
});

test("normal textures have independent material and installation identity", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const flat = [128, 128, 255, 255];
  const tilted = [128, 64, 255, 255];
  const normal = engine.uploadTexture({ width: 1, height: 1, pixels: tilted, wrap: 1, filter: 1 });
  const spawned = engine.spawn({ shape: "cube" });
  engine.normalTexture(spawned.lastSpawned, normal.id);
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.equal(state.entities[0].textureId, 0);
  assert.equal(state.entities[0].normalTextureId, normal.id);
  assert.equal(plan.draws[0].normalTextureId, normal.id);
  assert.equal(manifest.textures.length, 1);
  assert.deepEqual(manifest.textures[0].pixels, tilted);
  const boundHash = state.stateHash;
  assert.equal(engine.normalTexture(spawned.lastSpawned, 99).lastError, -4);
  assert.equal(engine.observe().stateHash, boundHash);
  engine.beginRevision();
  engine.normalTexture(spawned.lastSpawned, 0);
  assert.equal(engine.observeActive().entities[0].normalTextureId, 0);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  const first = create_agent_field(bytes);
  const second = create_agent_field(bytes);
  const firstTexture = first.uploadTexture({ width: 1, height: 1, pixels: flat });
  const secondTexture = second.uploadTexture({ width: 1, height: 1, pixels: tilted });
  const firstEntity = first.spawn({ shape: "cube" });
  const secondEntity = second.spawn({ shape: "cube" });
  first.normalTexture(firstEntity.lastSpawned, firstTexture.id);
  second.normalTexture(secondEntity.lastSpawned, secondTexture.id);
  assert.notEqual(first.installManifest().hash, second.installManifest().hash);
});

test("hierarchy transforms carry evaluated affine matrices through plans", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const parent = engine.spawn({ shape: "cube", position: [1, 0, 0], scale: [2, 1, 1] });
  const child = engine.spawn({ shape: "cube", position: [1, 0, 0], rotation: [0, 0, Math.PI / 2] });
  assert.equal(engine.parent(child.lastSpawned, parent.lastSpawned).lastError, 0);
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.equal(state.entities[1].parentId, parent.lastSpawned);
  assert.equal(manifest.entities[1].parentId, parent.lastSpawned);
  assert.equal(plan.draws[1].parentId, parent.lastSpawned);
  assert.equal(plan.draws[1].model.length, 16);
  assert.equal(plan.draws[1].normalMatrix.length, 9);
  assert.ok(Math.abs(plan.draws[1].model[12] - 3) < 0.0001);
  assert.ok(Math.abs(plan.draws[1].model[13]) < 0.0001);
  const beforeParentMove = plan.hash;
  engine.move(parent.lastSpawned, [2, 0, 0]);
  assert.notEqual(engine.renderPlan().hash, beforeParentMove);
  const movedInstallHash = engine.installManifest().hash;
  engine.beginRevision();
  engine.parent(child.lastSpawned, 0);
  assert.equal(engine.observeActive().entities[1].parentId, 0);
  engine.rollbackRevision();
  assert.equal(engine.observe().entities[1].parentId, parent.lastSpawned);
  assert.equal(engine.installManifest().hash, movedInstallHash);
  assert.equal(engine.parent(parent.lastSpawned, child.lastSpawned).lastError, -5);
  assert.equal(engine.delete(parent.lastSpawned).lastError, -7);
  engine.parent(child.lastSpawned, 0);
  assert.equal(engine.delete(parent.lastSpawned).lastError, 0);
});

test("roughness and emissive maps have independent resource identity", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const roughness = engine.uploadTexture({ width: 1, height: 1, pixels: [255, 64, 255, 255] });
  const emissive = engine.uploadTexture({ width: 1, height: 1, pixels: [255, 128, 0, 255] });
  const spawned = engine.spawn({ shape: "cube" });
  engine.roughnessTexture(spawned.lastSpawned, roughness.id);
  engine.emissiveTexture(spawned.lastSpawned, emissive.id);
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.equal(state.entities[0].roughnessTextureId, roughness.id);
  assert.equal(state.entities[0].emissiveTextureId, emissive.id);
  assert.equal(plan.draws[0].roughnessTextureId, roughness.id);
  assert.equal(plan.draws[0].emissiveTextureId, emissive.id);
  assert.equal(manifest.textures.length, 2);
  const boundHash = state.stateHash;
  assert.equal(engine.roughnessTexture(spawned.lastSpawned, 99).lastError, -4);
  assert.equal(engine.emissiveTexture(spawned.lastSpawned, 99).lastError, -4);
  assert.equal(engine.observe().stateHash, boundHash);
  engine.beginRevision();
  engine.roughnessTexture(spawned.lastSpawned, 0);
  engine.emissiveTexture(spawned.lastSpawned, 0);
  assert.equal(engine.observeActive().entities[0].roughnessTextureId, 0);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  const other = create_agent_field(bytes);
  const altered = other.uploadTexture({ width: 1, height: 1, pixels: [255, 192, 255, 255] });
  const otherEntity = other.spawn({ shape: "cube" });
  other.roughnessTexture(otherEntity.lastSpawned, altered.id);
  assert.notEqual(engine.installManifest().hash, other.installManifest().hash);
});

test("metallic maps have independent resource identity and split groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const metallic = engine.uploadTexture({ width: 1, height: 1, pixels: [0, 0, 255, 255] });
  const first = engine.spawn({ shape: "cube" });
  engine.spawn({ shape: "cube" });
  engine.metallicTexture(first.lastSpawned, metallic.id);
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.equal(state.entities[0].metallicTextureId, metallic.id);
  assert.equal(plan.draws[0].metallicTextureId, metallic.id);
  assert.equal(manifest.textures.length, 1);
  assert.equal(manifest.textures[0].id, metallic.id);
  assert.equal(build_instance_groups(plan).length, 2);
  const boundHash = state.stateHash;
  assert.equal(engine.metallicTexture(first.lastSpawned, 99).lastError, -4);
  assert.equal(engine.observe().stateHash, boundHash);
  engine.beginRevision();
  engine.metallicTexture(first.lastSpawned, 0);
  assert.equal(engine.observeActive().entities[0].metallicTextureId, 0);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  const other = create_agent_field(bytes);
  const altered = other.uploadTexture({ width: 1, height: 1, pixels: [0, 0, 128, 255] });
  const otherEntity = other.spawn({ shape: "cube" });
  other.metallicTexture(otherEntity.lastSpawned, altered.id);
  assert.notEqual(engine.installManifest().hash, other.installManifest().hash);
});

test("opacity is bounded material state and splits transparent groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "cube" });
  engine.spawn({ shape: "cube" });
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  const applied = engine.opacity(first.lastSpawned, 0.5);
  assert.equal(applied.lastError, 0);
  assert.equal(applied.entities[0].opacity, 0.5);
  const state = engine.observe();
  const plan = engine.renderPlan();
  assert.equal(state.entities[0].opacity, 0.5);
  assert.equal(plan.draws[0].opacity, 0.5);
  assert.equal(build_instance_groups(plan).length, 2);
  const boundHash = state.stateHash;
  assert.equal(engine.opacity(first.lastSpawned, 1.5).lastError, -5);
  assert.equal(engine.opacity(first.lastSpawned, -0.1).lastError, -5);
  assert.equal(engine.opacity(99, 0.5).lastError, -4);
  assert.equal(engine.observe().stateHash, boundHash);
  engine.beginRevision();
  engine.opacity(first.lastSpawned, 0.25);
  assert.equal(engine.observeActive().entities[0].opacity, 0.25);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  engine.opacity(first.lastSpawned, 1);
  assert.equal(engine.observe().entities[0].opacity, 1);
});

test("transmission is bounded material state and splits transparent groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "cube" });
  engine.spawn({ shape: "cube" });
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  const applied = engine.transmission(first.lastSpawned, 0.25);
  assert.equal(applied.lastError, 0);
  assert.equal(applied.entities[0].transmission, 0.25);
  const plan = engine.renderPlan();
  assert.equal(plan.draws[0].transmission, 0.25);
  assert.equal(build_instance_groups(plan).length, 2);
  assert.equal(engine.transmission(first.lastSpawned, 1.2).lastError, -5);
  assert.equal(engine.transmission(first.lastSpawned, -0.2).lastError, -5);
  assert.equal(engine.transmission(99, 0.5).lastError, -4);
  const boundHash = engine.observe().stateHash;
  engine.beginRevision();
  engine.transmission(first.lastSpawned, 0.75);
  assert.equal(engine.observeActive().entities[0].transmission, 0.75);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  engine.transmission(first.lastSpawned, 0);
  assert.equal(engine.observe().entities[0].transmission, 0);
});
test("absorption is bounded material state and splits instance groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "cube" });
  engine.spawn({ shape: "cube" });
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  const before = engine.observe().stateHash;
  const applied = engine.absorption(first.lastSpawned, 0.25);
  assert.equal(applied.lastError, 0);
  assert.equal(applied.entities[0].absorption, 0.25);
  const plan = engine.renderPlan();
  assert.equal(plan.draws[0].absorption, 0.25);
  assert.equal(build_instance_groups(plan).length, 2);
  assert.notEqual(engine.observe().stateHash, before);
  assert.equal(engine.absorption(first.lastSpawned, 1.2).lastError, -5);
  assert.equal(engine.absorption(first.lastSpawned, -0.1).lastError, -5);
  assert.equal(engine.absorption(99, 0.5).lastError, -4);
  const boundHash = engine.observe().stateHash;
  engine.beginRevision();
  engine.absorption(first.lastSpawned, 0.75);
  assert.equal(engine.observeActive().entities[0].absorption, 0.75);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  engine.absorption(first.lastSpawned, 0);
  assert.equal(engine.observe().entities[0].absorption, 0);
});

test("UV transforms are bounded material state and split instance groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "cube" });
  engine.spawn({ shape: "cube" });
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  engine.uvTransform(first.lastSpawned, { scale: [0.5, 0.25], offset: [0.1, 0.2] });
  const state = engine.observe();
  const plan = engine.renderPlan();
  assert.equal(state.entities[0].uvScale.x, 0.5);
  assert.equal(state.entities[0].uvScale.y, 0.25);
  assert.ok(Math.abs(state.entities[0].uvOffset.x - 0.1) < 0.0001);
  assert.ok(Math.abs(state.entities[0].uvOffset.y - 0.2) < 0.0001);
  assert.equal(plan.draws[0].uvScale.x, 0.5);
  assert.ok(Math.abs(plan.draws[0].uvOffset.y - 0.2) < 0.0001);
  assert.equal(build_instance_groups(plan).length, 2);
  const boundHash = state.stateHash;
  assert.equal(engine.uvTransform(first.lastSpawned, { scale: [0, 1], offset: [0, 0] }).lastError, -5);
  assert.equal(engine.uvTransform(first.lastSpawned, { scale: [1, 1], offset: [17, 0] }).lastError, -5);
  assert.equal(engine.observe().stateHash, boundHash);
  engine.beginRevision();
  engine.uvTransform(first.lastSpawned, { scale: [2, 2], offset: [0, 0] });
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
});

test("static spatial commands update observable state", () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  const state = engine.observe();
  assert.equal(state.entityCount, 16);
  assert.equal(state.lastError, 0);
  assert.equal(state.resolution[0], 768);
  assert.equal(state.entities.length, 16);
  assert.equal(typeof state.stateHash, "bigint");
  assert.equal(state.stateHashHex.length, 16);
  assert.equal(engine.step, undefined);
  assert.equal(engine.velocity, undefined);
});

test("linear frame plans are deterministic across replay", () => {
  const first = create_agent_field(bytes);
  const second = create_agent_field(bytes);
  scene(first);
  scene(second);
  assert.equal(first.observe().stateHash, second.observe().stateHash);
  const firstPlan = first.renderPlan();
  const secondPlan = second.renderPlan();
  assert.deepEqual(firstPlan, secondPlan);
  assert.equal(firstPlan.draws.length, 16);
  assert.equal(firstPlan.triangles, 12 * 3 + 20 * 13);
  assert.equal(first.observe().planLength, (38 + 16 * 57) * 4);
  assert.equal(firstPlan.hashHex.length, 16);
});

test("install manifest and frame request have separate identities", () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  const manifest = engine.installManifest();
  const request = engine.renderPlan();
  assert.equal(manifest.version, 1);
  assert.equal(manifest.entityCount, 16);
  assert.equal(manifest.revision, request.revision);
  assert.equal(manifest.hash, request.installHash);
  assert.equal(manifest.hashHex, request.installHashHex);
  assert.equal(request.installation.revision, manifest.revision);
  assert.notEqual(manifest.hash, request.hash);
});

test("structured ray query complements pixel output", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const spawned = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1] });
  assert.equal(spawned.lastSpawned, 1);
  assert.equal(engine.query(384, 240).id, 1);
  const empty = create_agent_field(bytes);
  empty.reset(1);
  assert.equal(empty.query(0, 0).id, 0);
});

test("staged revisions isolate preview from published state", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [1, 1, 1] });
  const published = engine.observe();
  assert.equal(engine.beginRevision(), 0);
  engine.spawn({ shape: "orb", position: [2, 0, 0], scale: [1, 1, 1] });
  const active = engine.observeActive();
  assert.equal(active.staged, true);
  assert.equal(active.entityCount, 2);
  assert.equal(engine.observe().entityCount, 1);
  const preview = engine.renderPlan();
  assert.equal(preview.staged, true);
  assert.equal(preview.draws.length, 2);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.observe().stateHash, published.stateHash);
  assert.equal(engine.observeActive().staged, false);
});

test("committed revisions publish atomically", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe();
  const { state } = engine.transact(() => {
    engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1], rotation: [0, 0.4, 0] });
  });
  assert.equal(state.entityCount, 1);
  assert.notEqual(state.stateHash, before.stateHash);
  const plan = engine.renderPlan();
  assert.equal(plan.staged, false);
  assert.ok(Math.abs(plan.draws[0].rotation.y - 0.4) < 0.0001);
});

test("spawn returns candidate identity inside a revision", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  engine.beginRevision();
  const first = engine.spawn({ shape: "cube" });
  const second = engine.spawn({ shape: "orb" });
  assert.equal(first.lastSpawned, 1);
  assert.equal(second.lastSpawned, 2);
  assert.equal(first.staged, true);
  engine.rollbackRevision();
  assert.equal(engine.observe().entityCount, 0);
});

test("material parameters are part of spatial state and render plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const spawned = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1] });
  engine.material(spawned.lastSpawned, { metallic: 0.8, roughness: 0.2, emissive: 0.1, pattern: 2, patternScale: 2, clearcoat: 0.65 });
  const state = engine.observe();
  assert.ok(Math.abs(state.entities[0].metallic - 0.8) < 0.0001);
  assert.equal(state.entities[0].pattern, 2);
  assert.equal(state.entities[0].patternScale, 2);
  assert.ok(Math.abs(state.entities[0].clearcoat - 0.65) < 0.0001);
  const draw = engine.renderPlan().draws[0];
  assert.ok(Math.abs(draw.metallic - 0.8) < 0.0001);
  assert.ok(Math.abs(draw.roughness - 0.2) < 0.0001);
  assert.ok(Math.abs(draw.emissive - 0.1) < 0.0001);
  assert.equal(draw.pattern, 2);
  assert.equal(draw.patternScale, 2);
  assert.ok(Math.abs(draw.clearcoat - 0.65) < 0.0001);
  const beforeInvalid = engine.observe().stateHash;
  engine.material(spawned.lastSpawned, { pattern: 3, patternScale: 1 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, beforeInvalid);
  engine.material(spawned.lastSpawned, { clearcoat: 1.2 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, beforeInvalid);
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

test("environment controls are part of observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe().stateHash;
  engine.environment({ exposure: 1.25, ambientColor: 0x112233, ambientIntensity: 0.6 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.exposure - 1.25) < 0.0001);
  assert.equal(state.environment.ambientColor, "#112233");
  assert.ok(Math.abs(state.environment.ambientIntensity - 0.6) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ exposure: 0.1 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
});
test("ambient occlusion parameters flow through observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe().stateHash;
  engine.environment({ aoStrength: 0.75, aoRadius: 1.5 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.aoStrength - 0.75) < 0.0001);
  assert.ok(Math.abs(state.environment.aoRadius - 1.5) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ aoStrength: 1.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ aoRadius: 9 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
  engine.environment({});
  assert.ok(Math.abs(engine.observe().environment.aoStrength) < 0.0001);
});
test("bloom parameters flow through observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const defaults = engine.observe().environment;
  assert.ok(Math.abs(defaults.bloomStrength) < 0.0001);
  assert.ok(Math.abs(defaults.bloomThreshold - 0.75) < 0.0001);
  const before = engine.observe().stateHash;
  engine.environment({ bloomStrength: 0.8, bloomThreshold: 0.5 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.bloomStrength - 0.8) < 0.0001);
  assert.ok(Math.abs(state.environment.bloomThreshold - 0.5) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ bloomStrength: 1.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ bloomThreshold: 5 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
  engine.environment({ bloomStrength: 0 });
  const restored = engine.observe();
  assert.ok(Math.abs(restored.environment.bloomStrength) < 0.0001);
  assert.ok(Math.abs(restored.environment.bloomThreshold - 0.75) < 0.0001);
});
test("color grading parameters flow through observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const defaults = engine.observe().environment;
  assert.ok(Math.abs(defaults.gradeSaturation - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeContrast - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeVignette) < 0.0001);
  assert.ok(Math.abs(defaults.gradeLift) < 0.0001);
  assert.ok(Math.abs(defaults.gradeGamma - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeGain - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeTone) < 0.0001);
  const before = engine.observe().stateHash;
  engine.environment({ gradeSaturation: 0.25, gradeContrast: 1.5, gradeVignette: 0.5, gradeLift: -0.2, gradeGamma: 2, gradeGain: 1.4, gradeTone: 1 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.gradeSaturation - 0.25) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeContrast - 1.5) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeVignette - 0.5) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeLift + 0.2) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeGamma - 2) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeGain - 1.4) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeTone - 1) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ gradeSaturation: 2.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeContrast: -0.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeVignette: 1.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeLift: 0.75 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeLift: -0.75 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGamma: 0.1 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGamma: 5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGain: -0.1 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGain: 2.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeTone: -0.1 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeTone: 1.5 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
  engine.environment({});
  const restored = engine.observe().environment;
  assert.ok(Math.abs(restored.gradeSaturation - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeContrast - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeVignette) < 0.0001);
  assert.ok(Math.abs(restored.gradeLift) < 0.0001);
  assert.ok(Math.abs(restored.gradeGamma - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeGain - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeTone) < 0.0001);
});
test("selection identity participates in the render plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1] });
  const before = engine.renderPlan();
  assert.equal(before.selectedId, 0);
  assert.equal(engine.query(384, 240).id, 1);
  const after = engine.renderPlan();
  assert.equal(after.selectedId, 1);
  assert.notEqual(after.hash, before.hash);
});

test("ML diffusion ABI learns and denoises a static field", () => {
  const engine = create_agent_field(bytes);
  const width = 8;
  const height = 8;
  const clean = [];
  const noisy = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const value = 0.25 + 0.35 * Math.sin(x * 0.45) * Math.cos(y * 0.38);
      const noise = Math.sin((x + 1) * 12.9898 + (y + 1) * 78.233) * 0.18;
      clean.push(value);
      noisy.push(Math.max(-1, Math.min(1, value + noise)));
    }
  }
  engine.diffusionReset(5);
  const initialHash = engine.diffusionHashHex();
  const learned = engine.diffusionLearn(clean, width, height, 512, 99);
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  const mse = (a, b) => a.reduce((sum, value, index) => sum + (value - b[index]) ** 2, 0) / a.length;
  const replay = create_agent_field(bytes);
  replay.diffusionReset(5);
  const replayLearned = replay.diffusionLearn(clean, width, height, 512, 99);
  const replayDenoised = replay.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.equal(learned.code, 0);
  assert.equal(denoised.code, 0);
  assert.equal(learned.parameterHashHex.length, 16);
  assert.equal(engine.diffusionHashHex(), learned.parameterHashHex);
  assert.notEqual(initialHash, learned.parameterHashHex);
  assert.equal(replayLearned.parameterHashHex, learned.parameterHashHex);
  assert.deepEqual(replayDenoised.values, denoised.values);
  assert.ok(learned.bestLoss < learned.initialLoss);
  assert.ok(learned.bestLoss <= learned.loss);
  assert.ok(learned.finalLoss >= learned.bestLoss);
  const noisyEvaluation = engine.diffusionEvaluate(noisy, clean);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, clean);
  const invalidEvaluation = engine.diffusionEvaluate([0.5], [0.5, 0.25]);
  assert.equal(noisyEvaluation.code, 0);
  assert.equal(denoisedEvaluation.code, 0);
  assert.ok(Math.abs(noisyEvaluation.mse - mse(noisy, clean)) < 1e-6);
  assert.ok(Math.abs(denoisedEvaluation.mse - mse(denoised.values, clean)) < 1e-6);
  assert.equal(invalidEvaluation.code, -5);
  assert.equal(invalidEvaluation.mse, 1);
  assert.equal(engine.exports.diffusion_checkpoint_version(), 3);
  assert.equal(engine.exports.diffusion_parameter_count(), 727);
  const checkpoint = engine.diffusionCheckpoint();
  assert.equal(checkpoint.length, 727);
  const trainedHash = engine.diffusionHashHex();
  engine.diffusionReset(123);
  assert.equal(engine.diffusionRestore(checkpoint), 0);
  assert.equal(engine.diffusionHashHex(), trainedHash);
  const restoredDenoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.deepEqual(restoredDenoised.values, denoised.values);
  assert.equal(engine.diffusionRestore(checkpoint.slice(0, 726)), -5);
  assert.equal(engine.diffusionHashHex(), trainedHash);
  assert.ok(mse(denoised.values, clean) < mse(noisy, clean) * 0.4);
  assert.ok(learned.finalLoss < learned.initialLoss * 0.5);
  const mulberry32 = (seed) => {
    let state = seed >>> 0;
    return () => {
      state = (state + 0x6d2b79f5) >>> 0;
      let t = state;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  };
  const untrainedEngine = create_agent_field(bytes);
  untrainedEngine.diffusionReset(5);
  for (const [index, amount] of [0.15, 0.25, 0.35].entries()) {
    const random = mulberry32(100 + index);
    const field = clean.map((value) => Math.max(-1, Math.min(1, value + (random() * 2 - 1) * amount)));
    const before = mse(field, clean);
    const trainedField = engine.diffusionDenoise(field, width, height, 2, 0.7);
    const untrainedField = untrainedEngine.diffusionDenoise(field, width, height, 2, 0.7);
    const trainedRatio = mse(trainedField.values, clean) / before;
    const untrainedRatio = mse(untrainedField.values, clean) / before;
    assert.ok(trainedRatio < 0.5, `trained ratio ${trainedRatio} at ${amount}`);
    assert.ok(untrainedRatio > trainedRatio * 2, `untrained ratio ${untrainedRatio} at ${amount}`);
  }
});

test("diffusion curriculum reconstructs procedural texture and scales to 32x32", () => {
  const mse = (a, b) => a.reduce((sum, value, index) => sum + (value - b[index]) ** 2, 0) / a.length;
  const engine = create_agent_field(bytes);
  const width = 16;
  const height = 16;
  const clean = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const checker = ((Math.floor(x / 3) + Math.floor(y / 3)) % 2 === 0 ? 1 : -1) * 0.3;
      clean.push(Math.max(-1, Math.min(1, 0.25 + checker + 0.1 * Math.sin(x * 0.4) * Math.cos(y * 0.3))));
    }
  }
  engine.diffusionReset(7);
  const learned = engine.diffusionLearn(clean, width, height, 256, 55);
  assert.equal(learned.code, 0);
  assert.ok(learned.finalLoss < learned.initialLoss);
  let state = 1234;
  const noisy = clean.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.equal(denoised.code, 0);
  const textureRatio = mse(denoised.values, clean) / mse(noisy, clean);
  assert.ok(textureRatio < 0.7, `texture ratio ${textureRatio}`);

  const bigWidth = 32;
  const bigHeight = 32;
  const bigClean = [];
  for (let y = 0; y < bigHeight; y += 1) {
    for (let x = 0; x < bigWidth; x += 1) {
      bigClean.push(Math.max(-1, Math.min(1, 0.2 + Math.sin(x * 0.55) * 0.25 + Math.cos(y * 0.3) * 0.15)));
    }
  }
  const bigEngine = create_agent_field(bytes);
  bigEngine.diffusionReset(9);
  const started = Date.now();
  const bigLearned = bigEngine.diffusionLearn(bigClean, bigWidth, bigHeight, 64, 21);
  const elapsedMs = Date.now() - started;
  assert.equal(bigLearned.code, 0);
  assert.ok(bigLearned.finalLoss < bigLearned.initialLoss * 0.6, `big loss ${bigLearned.finalLoss} vs ${bigLearned.initialLoss}`);
  assert.ok(elapsedMs < 120000, `32x32 training took ${elapsedMs} ms`);
  console.log(`32x32 diffusion training: ${elapsedMs} ms, initial ${bigLearned.initialLoss}, final ${bigLearned.finalLoss}`);
});

test("ML diffusion trains on uploaded texture fields", () => {
  const width = 16;
  const height = 16;
  const pixels = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const r = x < 8 ? 168 : 88;
      const g = 64 + y * 8;
      const b = (x + y) % 2 === 0 ? 200 : 40;
      pixels.push(r, g, b, 255);
    }
  }
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const texture = engine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  assert.equal(texture.code, 0);
  const expected = [];
  for (let index = 0; index < width * height; index += 1) {
    expected.push((0.2126 * pixels[index * 4] + 0.7152 * pixels[index * 4 + 1] + 0.0722 * pixels[index * 4 + 2]) / 255);
  }
  const field = engine.diffusionTextureField(texture.id);
  assert.equal(field.length, width * height);
  let maxFieldDiff = 0;
  for (let index = 0; index < field.length; index += 1) {
    maxFieldDiff = Math.max(maxFieldDiff, Math.abs(field[index] - expected[index]));
  }
  assert.ok(maxFieldDiff < 1e-5, `field diff ${maxFieldDiff}`);
  assert.equal(engine.lastCode, 0);
  assert.equal(engine.diffusionTextureField(999).length, 0);
  assert.equal(engine.lastCode, -4);
  assert.equal(engine.diffusionLearnTexture(999, 8, 1).code, -4);

  engine.diffusionReset(11);
  const beforeHash = engine.diffusionHashHex();
  const learned = engine.diffusionLearnTexture(texture.id, 192, 33);
  assert.equal(learned.code, 0);
  assert.ok(learned.finalLoss < learned.initialLoss);
  assert.notEqual(learned.parameterHashHex, beforeHash);

  let state = 987654321;
  const noisy = field.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const noisyEvaluation = engine.diffusionEvaluate(noisy, field);
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, field);
  assert.equal(denoisedEvaluation.code, 0);
  const ratio = denoisedEvaluation.mse / noisyEvaluation.mse;
  assert.ok(ratio < 0.75, `texture denoise ratio ${ratio}`);
  console.log(`texture diffusion ratio ${ratio}, initial ${learned.initialLoss}, final ${learned.finalLoss}`);

  const replay = create_agent_field(bytes);
  replay.reset(1);
  const replayTexture = replay.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  replay.diffusionReset(11);
  const replayLearned = replay.diffusionLearnTexture(replayTexture.id, 192, 33);
  const replayDenoised = replay.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.equal(replayLearned.parameterHashHex, learned.parameterHashHex);
  assert.deepEqual(replayDenoised.values, denoised.values);

  const largePixels = new Array(64 * 65 * 4).fill(128);
  const large = engine.uploadTexture({ width: 64, height: 65, pixels: largePixels });
  assert.equal(large.code, 0);
  assert.equal(engine.diffusionTextureField(large.id).length, 0);
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.diffusionLearnTexture(large.id, 8, 1).code, -5);
});
test("ML diffusion trains on a multi-texture curriculum", () => {
  const width = 12;
  const height = 12;
  const pixelsA = [];
  const pixelsB = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      pixelsA.push(x < 6 ? 168 : 88, 48 + y * 10, (x + y) % 2 === 0 ? 200 : 40, 255);
      pixelsB.push(96 + ((x * 13 + y * 7) % 128), 64 + ((x * 5 + y * 3) % 160), y < 6 ? 40 : 200, 255);
    }
  }
  const noisyField = (field, seed) => {
    let state = seed;
    return field.map((value) => {
      state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
      return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
    });
  };
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const textureA = engine.uploadTexture({ width, height, pixels: pixelsA, wrap: 0, filter: 1 });
  const textureB = engine.uploadTexture({ width, height, pixels: pixelsB, wrap: 0, filter: 1 });
  assert.equal(textureA.code, 0);
  assert.equal(textureB.code, 0);
  const fieldA = engine.diffusionTextureField(textureA.id);
  const fieldB = engine.diffusionTextureField(textureB.id);
  assert.equal(fieldA.length, width * height);
  assert.equal(fieldB.length, width * height);

  const untrained = create_agent_field(bytes);
  untrained.reset(1);
  const noisyA = noisyField(fieldA, 424242);
  const noisyB = noisyField(fieldB, 777001);
  const untrainedRatio = (noisy, field) => {
    const evaluation = untrained.diffusionEvaluate(noisy, field);
    const denoised = untrained.diffusionDenoise(noisy, width, height, 2, 0.7);
    const projected = untrained.diffusionEvaluate(denoised.values, field);
    return projected.mse / evaluation.mse;
  };
  const untrainedRatioA = untrainedRatio(noisyA, fieldA);
  const untrainedRatioB = untrainedRatio(noisyB, fieldB);

  engine.diffusionReset(23);
  const beforeHash = engine.diffusionHashHex();
  const learned = engine.diffusionLearnTextures([textureA.id, textureB.id], 64, 41);
  assert.equal(learned.code, 0);
  assert.equal(engine.lastCode, 0);
  assert.ok(learned.finalLoss < learned.initialLoss, `set loss ${learned.initialLoss} -> ${learned.finalLoss}`);
  assert.notEqual(learned.parameterHashHex, beforeHash);

  const trainedRatio = (noisy, field) => {
    const evaluation = engine.diffusionEvaluate(noisy, field);
    const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
    const projected = engine.diffusionEvaluate(denoised.values, field);
    return { ratio: projected.mse / evaluation.mse, denoised };
  };
  const trainedA = trainedRatio(noisyA, fieldA);
  const trainedB = trainedRatio(noisyB, fieldB);
  assert.ok(trainedA.ratio < 0.8 && trainedB.ratio < 0.8, `set ratios ${trainedA.ratio}/${trainedB.ratio}`);
  assert.ok(trainedA.ratio < untrainedRatioA * 0.75, `A ${trainedA.ratio} vs ${untrainedRatioA}`);
  assert.ok(trainedB.ratio < untrainedRatioB * 0.75, `B ${trainedB.ratio} vs ${untrainedRatioB}`);
  console.log(`multi-texture ratios A ${untrainedRatioA}->${trainedA.ratio}, B ${untrainedRatioB}->${trainedB.ratio}, loss ${learned.initialLoss}->${learned.finalLoss}`);

  assert.equal(engine.diffusionLearnTextures([], 8, 1).code, -5);
  assert.equal(engine.lastCode, -5);
  const oversized = new Array(9).fill(textureA.id);
  assert.equal(engine.diffusionLearnTextures(oversized, 8, 1).code, -5);
  assert.equal(engine.diffusionLearnTextures([textureA.id, 999], 8, 1).code, -4);
  assert.equal(engine.lastCode, -4);
  assert.equal(engine.diffusionHashHex(), learned.parameterHashHex);

  const replay = create_agent_field(bytes);
  replay.reset(1);
  const replayA = replay.uploadTexture({ width, height, pixels: pixelsA, wrap: 0, filter: 1 });
  const replayB = replay.uploadTexture({ width, height, pixels: pixelsB, wrap: 0, filter: 1 });
  replay.diffusionReset(23);
  const replayLearned = replay.diffusionLearnTextures([replayA.id, replayB.id], 64, 41);
  assert.equal(replayLearned.parameterHashHex, learned.parameterHashHex);
  const replayDenoised = replay.diffusionDenoise(noisyA, width, height, 2, 0.7);
  assert.deepEqual(replayDenoised.values, trainedA.denoised.values);
});
test("ML diffusion trains on a 64x64 field benchmark", () => {
  const width = 64;
  const height = 64;
  const pixels = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const r = Math.max(0, Math.min(255, Math.round(128 + 90 * Math.sin(Math.hypot(x - 32, y - 32) * 0.35))));
      const g = 64 + x * 2;
      const b = Math.max(0, Math.min(255, Math.round(128 + 100 * Math.cos(x * 0.3 + y * 0.2))));
      pixels.push(r, g, b, 255);
    }
  }
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const texture = engine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  assert.equal(texture.code, 0);
  const field = engine.diffusionTextureField(texture.id);
  assert.equal(field.length, width * height);
  assert.equal(engine.lastCode, 0);
  engine.diffusionReset(31);
  const learned = engine.diffusionLearnTexture(texture.id, 8, 77);
  assert.equal(learned.code, 0);
  assert.ok(learned.finalLoss < learned.initialLoss * 0.85, `64x64 loss ${learned.initialLoss} -> ${learned.finalLoss}`);

  let state = 246813579;
  const noisy = field.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const noisyEvaluation = engine.diffusionEvaluate(noisy, field);
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, field);
  const ratio = denoisedEvaluation.mse / noisyEvaluation.mse;
  assert.ok(ratio < 0.85, `64x64 denoise ratio ${ratio}`);
  console.log(`64x64 benchmark loss ${learned.initialLoss} -> ${learned.finalLoss}, denoise ratio ${ratio}`);
});
test("ML diffusion trains on material texture channels", () => {
  const width = 8;
  const height = 8;
  const pixels = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      pixels.push(x * 32, 32 + y * 28, (x + y) % 2 === 0 ? 0 : 255, 255);
    }
  }
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const texture = engine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  assert.equal(texture.code, 0);
  const greenField = engine.diffusionTextureField(texture.id, 2);
  assert.equal(greenField.length, width * height);
  let maxGreenDiff = 0;
  for (let index = 0; index < greenField.length; index += 1) {
    maxGreenDiff = Math.max(maxGreenDiff, Math.abs(greenField[index] - pixels[index * 4 + 1] / 255));
  }
  assert.ok(maxGreenDiff < 1e-6, `green field diff ${maxGreenDiff}`);
  const blueField = engine.diffusionTextureField(texture.id, 3);
  let maxBlueDiff = 0;
  for (let index = 0; index < blueField.length; index += 1) {
    maxBlueDiff = Math.max(maxBlueDiff, Math.abs(blueField[index] - pixels[index * 4 + 2] / 255));
  }
  assert.ok(maxBlueDiff < 1e-6, `blue field diff ${maxBlueDiff}`);
  const alphaField = engine.diffusionTextureField(texture.id, 4);
  assert.ok(alphaField.every((value) => value === 1));
  const defaultField = engine.diffusionTextureField(texture.id);
  const luminanceField = engine.diffusionTextureField(texture.id, 0);
  assert.deepEqual(defaultField, luminanceField);
  assert.equal(engine.diffusionTextureField(texture.id, 5).length, 0);
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.diffusionTextureField(texture.id, -1).length, 0);
  assert.equal(engine.diffusionLearnTexture(texture.id, 8, 1, 5).code, -5);

  engine.diffusionReset(5);
  const beforeHash = engine.diffusionHashHex();
  const greenLearned = engine.diffusionLearnTexture(texture.id, 96, 7, 2);
  assert.equal(greenLearned.code, 0);
  assert.ok(greenLearned.finalLoss < greenLearned.initialLoss);
  assert.notEqual(greenLearned.parameterHashHex, beforeHash);

  let state = 135792468;
  const noisyGreen = greenField.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const noisyEvaluation = engine.diffusionEvaluate(noisyGreen, greenField);
  const denoised = engine.diffusionDenoise(noisyGreen, width, height, 2, 0.7);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, greenField);
  const ratio = denoisedEvaluation.mse / noisyEvaluation.mse;
  assert.ok(ratio < 0.75, `green channel denoise ratio ${ratio}`);

  const blueEngine = create_agent_field(bytes);
  blueEngine.reset(1);
  const blueTexture = blueEngine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  blueEngine.diffusionReset(9);
  const blueLearned = blueEngine.diffusionLearnTexture(blueTexture.id, 48, 13, 3);
  assert.equal(blueLearned.code, 0);
  assert.ok(blueLearned.finalLoss < blueLearned.initialLoss);
  console.log(`channel diffusion green ratio ${ratio}, green loss ${greenLearned.initialLoss} -> ${greenLearned.finalLoss}, blue loss ${blueLearned.initialLoss} -> ${blueLearned.finalLoss}`);

  const replay = create_agent_field(bytes);
  replay.reset(1);
  const replayTexture = replay.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  replay.diffusionReset(5);
  const replayLearned = replay.diffusionLearnTexture(replayTexture.id, 96, 7, 2);
  assert.equal(replayLearned.parameterHashHex, greenLearned.parameterHashHex);
});
test("failed staged commands can be rolled back", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe();
  engine.beginRevision();
  engine.move(99, [0, 0, 0]);
  assert.equal(engine.lastCode, -4);
  assert.equal(engine.observeActive().stateHash, before.stateHash);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, before.stateHash);
});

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
test("MoonBit bridge accepts object vectors and rolls back thrown transactions", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const spawned = engine.spawn({ shape: "cube", position: { x: 0, y: 0, z: 0 } });
  engine.move(spawned.lastSpawned, { x: 1, y: 2, z: 3 });
  engine.scale(spawned.lastSpawned, { x: 2, y: 2, z: 2 });
  engine.rotate(spawned.lastSpawned, { x: 0.1, y: 0.2, z: 0.3 });
  engine.camera({ x: 8, y: 6, z: 10 }, { x: 1, y: 2, z: 3 });
  engine.light({ x: -4, y: 8, z: 5 }, 0xfff1d6);
  const state = engine.observe();
  assert.equal(state.entities[0].position.x, 1);
  assert.equal(state.entities[0].position.y, 2);
  assert.equal(state.entities[0].position.z, 3);
  assert.equal(state.entities[0].scale.x, 2);
  assert.ok(Math.abs(state.entities[0].rotation.y - 0.2) < 0.0001);
  assert.throws(() => engine.transact(() => {
    engine.move(spawned.lastSpawned, { x: 9, y: 9, z: 9 });
    throw new Error("abort candidate");
  }), /abort candidate/);
  assert.equal(engine.observeActive().staged, false);
  assert.equal(engine.observe().entities[0].position.x, 1);
});

