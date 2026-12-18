import test from "node:test";
import assert from "node:assert/strict";
import { build_instance_groups,
  build_mip_chain, build_mip_chain_linear, create_agent_field,
  linear_color, linear_color_as, shadow_instance_groups } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

test("texture bytes come from a byte array or a plain array of bytes, and nothing else", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const pixels = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 120, 200, 30, 255];
  const plain = engine.uploadTexture({ width: 2, height: 2, pixels });
  const typed = engine.uploadTexture({ width: 2, height: 2, pixels: new Uint8Array(pixels) });
  const clamped = engine.uploadTexture({ width: 2, height: 2, pixels: new Uint8ClampedArray(pixels) });
  assert.equal(plain.code, 0);
  assert.deepEqual([typed.code, typed.hashHex], [0, plain.hashHex]);
  assert.deepEqual([clamped.code, clamped.hashHex], [0, plain.hashHex]);
  // the store owns its copy: filling the caller's array afterwards changes nothing
  const mutable = new Uint8Array(pixels);
  const uploaded = engine.uploadTexture({ width: 2, height: 2, pixels: mutable });
  mutable.fill(0);
  assert.equal(engine.textureHash(uploaded.id), plain.hashHex);
  for (const bad of [
    undefined, null, "0, 1", 7, {}, new Float32Array(pixels), new Float64Array(pixels), new Uint16Array(pixels), new Uint32Array(pixels),
    [255, 0, 0, 255.5, 0, 255, 0, 255, 0, 0, 255, 255, 120, 200, 30, 255],
    [255, 0, 0, -1, 0, 255, 0, 255, 0, 0, 255, 255, 120, 200, 30, 255],
    [255, 0, 0, NaN, 0, 255, 0, 255, 0, 0, 255, 255, 120, 200, 30, 255],
    [255, 0, 0, "255", 0, 255, 0, 255, 0, 0, 255, 255, 120, 200, 30, 255],
  ]) {
    assert.equal(engine.uploadTexture({ width: 2, height: 2, pixels: bad }).code, -5, String(bad));
  }
  assert.equal(engine.textureCount(), 4);
  assert.equal(engine.textureTotalBytes(), 64);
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

test("the specular level is bounded material state that leaves the default alone", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  for (const target of [plain, engine]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
  }
  assert.equal(plain.observe().entities[0].specular, 1);
  // the command runs on both engines so the sequence, which every hash includes, is the same
  assert.equal(plain.specular(1, 1).lastError, 0);
  assert.equal(engine.specular(1, 1).lastError, 0);
  assert.equal(engine.observe().stateHash, plain.observe().stateHash);
  assert.equal(engine.renderPlan().hash, plain.renderPlan().hash);
  assert.equal(engine.specular(1, 0.5).lastError, 0);
  assert.equal(engine.specular(1, 0.5).entities[0].specular, 0.5);
  assert.equal(engine.observe().entities[0].specular, 0.5);
  assert.equal(engine.installManifest().entities[0].specular, 0.5);
  assert.equal(engine.renderPlan().draws[0].specular, 0.5);
  assert.notEqual(engine.observe().stateHash, plain.observe().stateHash);
  assert.notEqual(engine.installManifest().hash, plain.installManifest().hash);
  assert.notEqual(engine.renderPlan().hash, plain.renderPlan().hash);
  assert.equal(engine.specular(1, 1.2).lastError, -5);
  assert.equal(engine.specular(1, -0.2).lastError, -5);
  assert.equal(engine.specular(99, 0.5).lastError, -4);
  assert.equal(engine.observe().entities[0].specular, 0.5);
  const bound = engine.observe().stateHash;
  engine.beginRevision();
  engine.specular(1, 0.25);
  assert.equal(engine.observeActive().entities[0].specular, 0.25);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, bound);
});

test("material scatter is bounded material state that leaves the default alone and splits instance groups", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  const base = { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
  for (const target of [plain, engine]) {
    target.reset(1);
    const first = target.spawn({ shape: "cube" }).lastSpawned;
    target.spawn({ shape: "cube" });
    target.material(first, base);
    target.material(2, base);
  }
  assert.equal(plain.observe().entities[0].scatter, 0);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  // scatter at its default on both engines: every hash stays the plain one's
  assert.equal(plain.material(1, base).lastError, 0);
  assert.equal(engine.material(1, { ...base, scatter: 0 }).lastError, 0);
  assert.equal(engine.observe().stateHash, plain.observe().stateHash);
  assert.equal(engine.installManifest().hash, plain.installManifest().hash);
  assert.equal(engine.renderPlan().hash, plain.renderPlan().hash);
  for (const bad of [-0.1, 1.5]) {
    assert.equal(engine.material(1, { ...base, scatter: bad }).lastError, -5);
    assert.equal(engine.observe().stateHash, plain.observe().stateHash);
  }
  assert.equal(engine.material(99, { ...base, scatter: 0.5 }).lastError, -4);
  const applied = engine.material(1, { ...base, scatter: 0.5 });
  assert.equal(applied.lastError, 0);
  assert.equal(applied.entities[0].scatter, 0.5);
  assert.equal(engine.observe().entities[0].scatter, 0.5);
  assert.equal(engine.installManifest().entities[0].scatter, 0.5);
  const plan = engine.renderPlan();
  assert.equal(plan.draws[0].scatter, 0.5);
  assert.equal(build_instance_groups(plan).length, 2);
  assert.notEqual(engine.observe().stateHash, plain.observe().stateHash);
  assert.notEqual(engine.installManifest().hash, plain.installManifest().hash);
  assert.notEqual(plan.hash, plain.renderPlan().hash);
  const boundHash = engine.observe().stateHash;
  engine.beginRevision();
  engine.material(1, { ...base, scatter: 1 });
  assert.equal(engine.observeActive().entities[0].scatter, 1);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, boundHash);
  // the material replaces the whole set, so a later call without scatter clears it
  assert.equal(engine.material(1, base).lastError, 0);
  assert.equal(engine.observe().entities[0].scatter, 0);
});

test("toon shading is bounded material state that leaves the default alone and splits instance groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const base = { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
  const first = engine.spawn({ shape: "cube" }).lastSpawned;
  engine.spawn({ shape: "cube" });
  assert.equal(engine.material(first, base).lastError, 0);
  assert.equal(engine.material(2, base).lastError, 0);
  assert.equal(engine.observe().entities[0].shading, 0);
  assert.equal(engine.observe().entities[0].toonSoftness, 0);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  const before = engine.observe().stateHash;
  const beforePlan = engine.renderPlan().hash;
  for (const bad of ["outline", "PBR"]) {
    assert.equal(engine.material(first, { ...base, shading: bad }).lastError, -5);
    assert.equal(engine.observe().stateHash, before);
  }
  for (const bad of [-0.1, 1.5]) {
    assert.equal(engine.material(first, { ...base, shading: "toon", toonSoftness: bad }).lastError, -5);
    assert.equal(engine.observe().stateHash, before);
  }
  const applied = engine.material(first, { ...base, shading: "toon", toonSoftness: 0.25 });
  assert.equal(applied.lastError, 0);
  assert.equal(engine.observe().entities[0].shading, 1);
  assert.equal(engine.observe().entities[0].toonSoftness, 0.25);
  assert.equal(engine.installManifest().entities[0].shading, 1);
  const plan = engine.renderPlan();
  assert.equal(plan.draws[0].shading, 1);
  assert.equal(plan.draws[0].toonSoftness, 0.25);
  assert.equal(build_instance_groups(plan).length, 2);
  assert.notEqual(engine.observe().stateHash, before);
  assert.notEqual(plan.hash, beforePlan);
  const bound = engine.observe().stateHash;
  engine.beginRevision();
  engine.material(first, { ...base, shading: "toon", toonSoftness: 0.5 });
  assert.equal(engine.observeActive().entities[0].toonSoftness, 0.5);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, bound);
  // choosing pbr clears the softness: the field only means something with toon
  assert.equal(engine.material(first, { ...base, shading: "pbr", toonSoftness: 0.5 }).lastError, 0);
  assert.equal(engine.observe().entities[0].shading, 0);
  assert.equal(engine.observe().entities[0].toonSoftness, 0);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
});

test("anisotropic specular is bounded material state that clears and splits instance groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const base = { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
  const first = engine.spawn({ shape: "orb" }).lastSpawned;
  engine.spawn({ shape: "orb" });
  assert.equal(engine.material(first, base).lastError, 0);
  assert.equal(engine.material(2, base).lastError, 0);
  assert.equal(engine.observe().entities[0].anisotropy, 0);
  assert.equal(engine.observe().entities[0].anisotropyRotation, 0);
  const before = engine.observe().stateHash;
  for (const value of [-0.1, 1.5]) {
    assert.equal(engine.material(first, { ...base, anisotropic: value }).lastError, -5);
    assert.equal(engine.observe().stateHash, before);
  }
  for (const value of [-4, 4]) {
    assert.equal(engine.material(first, { ...base, anisotropic: 0.5, anisotropicRotation: value }).lastError, -5);
    assert.equal(engine.observe().stateHash, before);
  }
  const applied = engine.material(first, { ...base, anisotropic: 0.5, anisotropicRotation: 0.25 });
  assert.equal(applied.lastError, 0);
  assert.equal(engine.observe().entities[0].anisotropy, 0.5);
  assert.equal(engine.observe().entities[0].anisotropyRotation, 0.25);
  const plan = engine.renderPlan();
  const glossy = plan.draws.find((draw) => draw.id === first);
  assert.equal(glossy.anisotropy, 0.5);
  assert.equal(glossy.anisotropyRotation, 0.25);
  assert.equal(build_instance_groups(plan).length, 2);
  assert.notEqual(engine.observe().stateHash, before);
  const bound = engine.observe().stateHash;
  engine.beginRevision();
  engine.material(first, { ...base, anisotropic: 1, anisotropicRotation: -0.5 });
  assert.equal(engine.observeActive().entities[0].anisotropy, 1);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, bound);
  // zero strength clears the rotation; the material replaces the whole set
  assert.equal(engine.material(first, { ...base, anisotropic: 0, anisotropicRotation: 0.5 }).lastError, 0);
  assert.equal(engine.observe().entities[0].anisotropy, 0);
  assert.equal(engine.observe().entities[0].anisotropyRotation, 0);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
});

test("the light ramp is a texture slot that clears and splits instance groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const texture = engine.uploadTexture({ width: 2, height: 2, pixels: new Uint8Array(16).fill(128) });
  const first = engine.spawn({ shape: "orb" }).lastSpawned;
  engine.spawn({ shape: "orb" });
  assert.equal(engine.observe().entities[0].lightRampTextureId, 0);
  assert.equal(engine.lightRamp(first, texture.id).lastError, 0);
  assert.equal(engine.observe().entities[0].lightRampTextureId, texture.id);
  assert.equal(engine.installManifest().entities[0].lightRampTextureId, texture.id);
  const plan = engine.renderPlan();
  const draw = plan.draws.find((entry) => entry.id === first);
  assert.equal(draw.lightRampTextureId, texture.id);
  assert.equal(build_instance_groups(plan).length, 2);
  const bound = engine.observe().stateHash;
  engine.beginRevision();
  engine.lightRamp(first, 0);
  assert.equal(engine.observeActive().entities[0].lightRampTextureId, 0);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, bound);
  assert.equal(engine.lightRamp(first, 0).lastError, 0);
  assert.equal(engine.observe().entities[0].lightRampTextureId, 0);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
});

test("outline is bounded material state that clears and splits instance groups", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "orb" }).lastSpawned;
  engine.spawn({ shape: "orb" });
  assert.equal(engine.observe().entities[0].outlineWidth, 0);
  assert.equal(engine.observe().entities[0].outlineColor, "#000000");
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  const before = engine.observe().stateHash;
  for (const width of [-1, 33]) {
    assert.equal(engine.outline(first, { width, color: 0xff0000 }).lastError, -5);
    assert.equal(engine.observe().stateHash, before);
  }
  assert.equal(engine.outline(first, { width: 6, color: 0x1000000 }).lastError, -5);
  assert.equal(engine.outline(99, { width: 6, color: 0xff0000 }).lastError, -4);
  const applied = engine.outline(first, { width: 6, color: 0xff0000 });
  assert.equal(applied.lastError, 0);
  assert.equal(engine.observe().entities[0].outlineWidth, 6);
  assert.equal(engine.observe().entities[0].outlineColor, "#ff0000");
  assert.equal(engine.installManifest().entities[0].outlineWidth, 6);
  const plan = engine.renderPlan();
  const outlined = plan.draws.find((draw) => draw.id === first);
  assert.equal(outlined.outlineWidth, 6);
  assert.equal(outlined.outlineColor, "#ff0000");
  assert.equal(build_instance_groups(plan).length, 2);
  assert.notEqual(engine.observe().stateHash, before);
  const bound = engine.observe().stateHash;
  engine.beginRevision();
  engine.outline(first, { width: 12, color: 0x00ff00 });
  assert.equal(engine.observeActive().entities[0].outlineWidth, 12);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, bound);
  assert.equal(engine.outline(first, { width: 0, color: 0x00ff00 }).lastError, 0);
  assert.equal(engine.observe().entities[0].outlineWidth, 0);
  assert.equal(engine.observe().entities[0].outlineColor, "#000000");
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
});

test("the opacity mode is named state that keeps opaque and cutout groups solid", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const sheet = engine.spawn({ shape: "cube", position: [0, 0, 1] }).lastSpawned;
  engine.spawn({ shape: "cube" });
  engine.opacity(sheet, 0.5);
  const of = (record) => record.find((entry) => entry.id === sheet);
  assert.equal(engine.observe().entities.find((entity) => entity.id === sheet).opacityMode, "auto");
  assert.equal(build_instance_groups(engine.renderPlan()).length, 2);
  assert.equal(engine.opacityMode(sheet, "opaque").lastError, 0);
  assert.equal(of(engine.opacityMode(sheet, "opaque").entities).opacityMode, "opaque");
  assert.equal(engine.opacityMode(sheet, "cutout").lastError, 0);
  assert.equal(of(engine.observe().entities).opacityMode, "cutout");
  assert.equal(of(engine.installManifest().entities).opacityMode, "cutout");
  assert.equal(of(engine.renderPlan().draws).opacityMode, "cutout");
  // the grouping keys on the mode, so a scene can mix them
  assert.equal(build_instance_groups(engine.renderPlan()).length, 2);
  assert.equal(engine.opacityMode(sheet, "blend").lastError, -5);
  assert.equal(engine.opacityMode(99, "cutout").lastError, -4);
  assert.equal(of(engine.observe().entities).opacityMode, "cutout");
  assert.equal(engine.opacityMode(sheet, "auto").lastError, 0);
  assert.equal(of(engine.observe().entities).opacityMode, "auto");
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
  engine.material(spawned.lastSpawned, { pattern: 4, patternScale: 1 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, beforeInvalid);
  engine.material(spawned.lastSpawned, { clearcoat: 1.2 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, beforeInvalid);
});

test("transmissive groups stay out of the shadow pass", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const water = engine.spawn({ shape: "cube", position: [0, 0, 0] });
  engine.spawn({ shape: "cube", position: [2, 0, 0] });
  engine.spawn({ shape: "cube", position: [4, 0, 0] });
  const solid = engine.renderPlan();
  assert.equal(build_instance_groups(solid).length, 1);
  assert.equal(shadow_instance_groups(solid).length, 1);
  assert.equal(shadow_instance_groups(solid)[0].count, 3);
  engine.transmission(water.lastSpawned, 0.5);
  const split = engine.renderPlan();
  assert.equal(build_instance_groups(split).length, 2);
  const casters = shadow_instance_groups(split);
  assert.equal(casters.length, 1);
  assert.equal(casters[0].count, 2);
  assert.equal(casters[0].first.transmission, 0);
  engine.opacity(water.lastSpawned, 0.5);
  engine.transmission(water.lastSpawned, 0);
  const transparent = shadow_instance_groups(engine.renderPlan());
  assert.equal(transparent.length, 2);
  assert.equal(transparent.reduce((sum, group) => sum + group.count, 0), 3);
});

test("procedural textures are deterministic, bounded and bound to installation identity", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const plank = { kind: "wood", width: 16, height: 32, seed: 3 };
  const wood = engine.uploadProceduralTexture(plank);
  assert.equal(wood.code, 0);
  assert.equal(wood.width, 16);
  assert.equal(wood.height, 32);
  assert.equal(create_agent_field(bytes).uploadProceduralTexture(plank).hashHex, wood.hashHex);
  assert.notEqual(engine.uploadProceduralTexture({ ...plank, seed: 4 }).hashHex, wood.hashHex);
  const field = [0.1, 0.2, 0.5, 0.1, 0.05, 0.01, 40, 0.6, 0.003, 8, 3];
  const uploads = [
    engine.uploadProceduralTexture({ kind: "woodNormal", width: 8, height: 16, seed: 3 }),
    engine.uploadProceduralTexture({ kind: "waterNormal", width: 16, tileUnits: 0.25, strength: 0.02, seed: 9 }),
    engine.uploadProceduralTexture({ kind: "caustics", width: 16, radius: 1, depth: 0.2, field, light: { x: -1, y: 2, z: 0.5 }, gain: 1, clamp: 1 }),
  ];
  uploads.forEach((upload) => assert.equal(upload.code, 0));
  assert.equal(engine.textureTotalBytes(), (2 * 16 * 32 + 8 * 16 + 2 * 16 * 16) * 4);
  assert.equal(engine.uploadProceduralTexture({ kind: "lava", width: 4 }).code, -2);
  assert.equal(engine.uploadProceduralTexture({ kind: "caustics", width: 8, radius: 1, depth: 0.2, field: field.slice(1) }).code, -5);
  assert.equal(engine.uploadProceduralTexture({ kind: "caustics", width: 8, radius: -1, depth: 0.2, field }).code, -5);
  assert.equal(engine.uploadProceduralTexture({ kind: "wood", width: 4096 }).code, -5);
  assert.equal(engine.ping().lastError, 0);
  const other = create_agent_field(bytes);
  const twin = other.uploadProceduralTexture(plank);
  const third = create_agent_field(bytes);
  const alt = third.uploadProceduralTexture({ ...plank, seed: 4 });
  const second = other.spawn({ shape: "cube" });
  const fourth = third.spawn({ shape: "cube" });
  other.texture(second.lastSpawned, twin.id);
  third.texture(fourth.lastSpawned, alt.id);
  assert.equal(other.observe().stateHash, third.observe().stateHash);
  assert.equal(other.installManifest().textures.length, 1);
  assert.notEqual(other.installManifest().hash, third.installManifest().hash);
  assert.notEqual(other.renderPlan().installHash, third.renderPlan().installHash);
});

test("mip chains are box filtered down to a single texel", () => {
  const pixels = new Uint8Array([
    255, 0, 0, 255, 255, 0, 0, 255, 0, 255, 0, 255, 0, 255, 0, 255,
    0, 0, 255, 255, 0, 0, 255, 255, 255, 255, 0, 255, 255, 255, 0, 255,
  ]);
  const chain = build_mip_chain(pixels, 4, 2);
  assert.deepEqual(chain.map((level) => [level.width, level.height]), [[2, 1], [1, 1]]);
  assert.deepEqual(Array.from(chain[0].pixels.slice(0, 4)), [128, 0, 128, 255]);
  assert.deepEqual(Array.from(chain[0].pixels.slice(4, 8)), [128, 255, 0, 255]);
  assert.deepEqual(Array.from(chain[1].pixels), [128, 128, 64, 255]);
  // Odd sizes halve with floor division, so the last level covers three columns.
  const odd = build_mip_chain([255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, 255], 3, 1);
  assert.deepEqual(odd.map((level) => [level.width, level.height]), [[1, 1]]);
  assert.deepEqual(Array.from(odd[0].pixels), [170, 170, 170, 255]);
  const tall = build_mip_chain(new Uint8Array(5 * 2 * 4).fill(200), 1, 5);
  assert.deepEqual(tall.map((level) => [level.width, level.height]), [[1, 2], [1, 1]]);
  assert.ok(tall.every((level) => Array.from(level.pixels).every((value) => value === 200)));
  assert.equal(build_mip_chain([1, 2, 3, 4], 1, 1).length, 0);
});

test("under the sRGB colour space a colour map's mip chain is averaged in linear light; alpha and data are averaged as they are", () => {
  const decode = (byte) => { const value = byte / 255; return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4; };
  const encode = (value) => value <= 0.0031308 ? value * 12.92 : 1.055 * value ** (1 / 2.4) - 0.055;
  // a checkerboard of black and white: every level from the first on is one tone
  const checker = new Uint8Array(64 * 64 * 4);
  for (let y = 0; y < 64; y += 1) {
    for (let x = 0; x < 64; x += 1) checker.set([255 * ((x + y) % 2), 255 * ((x + y) % 2), 255 * ((x + y) % 2), 255], (y * 64 + x) * 4);
  }
  const light = build_mip_chain_linear(checker, 64, 64);
  const bytes = build_mip_chain(checker, 64, 64);
  assert.deepEqual(light.map((level) => [level.width, level.height]), [[32, 32], [16, 16], [8, 8], [4, 4], [2, 2], [1, 1]]);
  assert.deepEqual(bytes.map((level) => [level.width, level.height]), light.map((level) => [level.width, level.height]));
  // half the light of white is the byte 188 in sRGB; the bytes themselves average to 128
  for (const level of light) assert.deepEqual(Array.from(level.pixels).slice(0, 4), [188, 188, 188, 255]);
  for (const level of bytes) assert.deepEqual(Array.from(level.pixels).slice(0, 4), [128, 128, 128, 255]);
  // two tones side by side: the mean of their light, encoded; not the mean of their bytes
  const pair = new Uint8Array([64, 64, 64, 255, 192, 192, 192, 255]);
  // rounded half up, as the chain writes a byte
  const mixed = Math.floor(encode((decode(64) + decode(192)) / 2) * 255 + 0.5);
  assert.deepEqual(Array.from(build_mip_chain_linear(pair, 2, 1)[0].pixels), [mixed, mixed, mixed, 255]);
  assert.deepEqual(Array.from(build_mip_chain(pair, 2, 1)[0].pixels), [128, 128, 128, 255]);
  // a texture that is one value is the same under either space, alpha included
  const flat = new Uint8Array(4 * 2 * 4).fill(200);
  assert.deepEqual(Array.from(build_mip_chain_linear(flat, 4, 2)[0].pixels), Array.from(build_mip_chain(flat, 4, 2)[0].pixels));
  assert.deepEqual(Array.from(build_mip_chain_linear(flat, 4, 2)[0].pixels).slice(0, 4), [200, 200, 200, 200]);
  // an odd size keeps the floor division of the chain the renderers always had
  const odd = new Uint8Array([255, 0, 0, 255, 255, 0, 0, 255, 0, 255, 0, 255]);
  // two red texels and a green one: a third of the light of white in each of the two channels
  assert.deepEqual(Array.from(build_mip_chain_linear(odd, 3, 1)[0].pixels).slice(0, 4), [Math.floor(encode(decode(255) * 2 / 3) * 255 + 0.5), Math.floor(encode(decode(255) / 3) * 255 + 0.5), 0, 255]);
});

test("a hex colour on its way to radiance follows the colour space: the two curves part in the dark", () => {
  const decode = (byte) => { const value = byte / 255; return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4; };
  const dark = linear_color_as("#080810", 1);
  assert.ok(Math.abs(dark[0] - decode(8)) < 2e-6, String(dark[0]));
  assert.ok(Math.abs(dark[2] - decode(16)) < 2e-6, String(dark[2]));
  // the default reads a pure gamma of 2.2, and the frame's own reader says the same
  const gamma = linear_color_as("#080810", 0);
  assert.ok(Math.abs(gamma[0] - (8 / 255) ** 2.2) < 1e-6, String(gamma[0]));
  assert.equal(linear_color("#080810")[0], gamma[0]);
  // the eighth level: 0.0024 of the white under sRGB, 0.0005 under the gamma
  assert.ok(dark[0] / gamma[0] > 4.9 && dark[0] / gamma[0] < 5.0);
});

test("an occlusion map and a height map bind to an entity and scale their commands", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  const grey = engine.uploadTexture({ width: 2, height: 2, pixels: [128, 128, 128, 255, 128, 128, 128, 255, 128, 128, 128, 255, 128, 128, 128, 255], wrap: 0, filter: 1 });
  const orb = engine.spawn({ shape: "orb" }).lastSpawned;
  const plain = engine.observe().stateHashHex;
  const of = (observation) => observation.entities.find((entity) => entity.id === orb);
  assert.deepEqual([of(engine.observe()).aoTextureId, of(engine.observe()).heightTextureId, of(engine.observe()).heightScale], [0, 0, 0]);
  assert.equal(engine.aoTexture(orb, grey.id).lastError, 0);
  assert.equal(of(engine.observe()).aoTextureId, grey.id);
  assert.equal(engine.heightTexture(orb, grey.id).lastError, 0);
  assert.equal(of(engine.observe()).heightTextureId, grey.id);
  assert.equal(engine.heightScale(orb, 0.25).lastError, 0);
  assert.equal(of(engine.observe()).heightScale, 0.25);
  assert.notEqual(engine.observe().stateHashHex, plain);
  // the plan carries them, and the bound texture joins the installation
  const plan = engine.renderPlan();
  const draw = plan.draws.find((entity) => entity.id === orb);
  assert.deepEqual([draw.aoTextureId, draw.heightTextureId, draw.heightScale], [grey.id, grey.id, 0.25]);
  assert.ok(engine.installManifest().textures.some((texture) => texture.id === grey.id));
  // ranges and unknown ids
  assert.equal(engine.heightScale(orb, 1.5).lastError, -5);
  assert.equal(engine.heightScale(orb, -1).lastError, -5);
  assert.equal(of(engine.observe()).heightScale, 0.25);
  assert.equal(engine.aoTexture(orb, 99).lastError, -4);
  assert.equal(engine.heightTexture(orb, -1).lastError, -5);
  assert.equal(engine.aoTexture(orb, 0).lastError, 0);
  assert.equal(of(engine.observe()).aoTextureId, 0);
  // 0 unbinds and the scale returns to identity (the state hash also counts commands, so it cannot go back)
  engine.heightTexture(orb, 0);
  engine.heightScale(orb, 0);
  assert.deepEqual([of(engine.observe()).heightTextureId, of(engine.observe()).heightScale], [0, 0]);
  // the same command sequence on another engine gives the same state (the hash counts commands)
  const build = () => {
    const fresh = create_agent_field(bytes);
    fresh.reset(5);
    const map = fresh.uploadTexture({ width: 2, height: 2, pixels: [128, 128, 128, 255, 128, 128, 128, 255, 128, 128, 128, 255, 128, 128, 128, 255], wrap: 0, filter: 1 });
    const target = fresh.spawn({ shape: "orb" }).lastSpawned;
    fresh.aoTexture(target, map.id);
    fresh.heightTexture(target, map.id);
    fresh.heightScale(target, 0.25);
    return fresh;
  };
  assert.equal(build().observe().stateHashHex, build().observe().stateHashHex);
});

test("shell exponents flow through observation, plan, instance groups, staging and diagnostics", () => {
  const engine = create_agent_field(bytes);
  engine.reset(12);
  const first = engine.spawn({ shape: "orb", position: [-1.5, 0, 0] }).lastSpawned;
  const second = engine.spawn({ shape: "orb", position: [1.5, 0, 0] }).lastSpawned;
  const of = (obs, id) => obs.entities.find((entry) => entry.id === id);
  assert.deepEqual([of(engine.observe(), first).shellEdge, of(engine.observe(), first).shellRim], [0, 0]);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  // out-of-range values fail atomically with AF202
  const before = engine.observe().stateHashHex;
  const bad = engine.shell(first, { edge: 9, rim: 0 });
  assert.equal(bad.lastError, -5);
  assert.ok(bad.diagnostics.some((item) => item.code === "AF202" && item.param === "edge"));
  assert.equal(engine.observe().stateHashHex, before);
  assert.equal(engine.shell(99, { edge: 1, rim: 1 }).lastError, -4);
  // setting non-zero splits the instance group and reaches the plan
  const set = engine.shell(first, { edge: 1.5, rim: 2.0 });
  assert.equal(set.lastError, 0);
  assert.deepEqual([of(set, first).shellEdge, of(set, first).shellRim], [1.5, 2.0]);
  const plan = engine.renderPlan();
  const draw = plan.draws.find((entry) => entry.id === first);
  assert.deepEqual([draw.shellEdge, draw.shellRim], [1.5, 2.0]);
  assert.equal(build_instance_groups(plan).length, 2);
  // staging and rollback preserve the published values
  engine.beginRevision();
  assert.equal(engine.shell(first, { edge: 0, rim: 0 }).lastError, 0);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
  engine.rollbackRevision();
  assert.deepEqual([of(engine.observe(), first).shellEdge, of(engine.observe(), first).shellRim], [1.5, 2.0]);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 2);
  // clearing back to (0, 0) merges the group again
  assert.equal(engine.shell(first, { edge: 0, rim: 0 }).lastError, 0);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
});

test("the index of refraction is bounded material state that leaves the default alone and splits instance groups", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  for (const target of [plain, engine]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
    target.spawn({ shape: "cube" });
  }
  assert.equal(plain.observe().entities[0].ior, 1.5);
  // setting the default on both engines changes no hash
  assert.equal(plain.ior(1, 1.5).lastError, 0);
  assert.equal(engine.ior(1, 1.5).lastError, 0);
  assert.equal(engine.observe().stateHash, plain.observe().stateHash);
  assert.equal(engine.renderPlan().hash, plain.renderPlan().hash);
  assert.equal(engine.ior(1, 1.25).lastError, 0);
  assert.equal(engine.ior(1, 1.25).entities[0].ior, 1.25);
  assert.equal(engine.observe().entities[0].ior, 1.25);
  assert.equal(engine.installManifest().entities[0].ior, 1.25);
  assert.equal(engine.renderPlan().draws[0].ior, 1.25);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 2);
  assert.notEqual(engine.observe().stateHash, plain.observe().stateHash);
  assert.notEqual(engine.installManifest().hash, plain.installManifest().hash);
  assert.notEqual(engine.renderPlan().hash, plain.renderPlan().hash);
  assert.equal(engine.ior(1, 0.9).lastError, -5);
  assert.equal(engine.ior(1, 2.6).lastError, -5);
  assert.equal(engine.ior(99, 1.25).lastError, -4);
  assert.equal(engine.observe().entities[0].ior, 1.25);
  const bound = engine.observe().stateHash;
  engine.beginRevision();
  engine.ior(1, 2.5);
  assert.equal(engine.observeActive().entities[0].ior, 2.5);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHash, bound);
  engine.ior(1, 1.5);
  assert.equal(engine.observe().entities[0].ior, 1.5);
  assert.equal(build_instance_groups(engine.renderPlan()).length, 1);
});
