import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, near } from "./helpers.mjs";

// a built mesh, a skinned entity on it and as many hidden bones as asked for
const rig = (engine, count = 1) => {
  engine.reset(5);
  const mesh = engine.buildMesh({ kind: "box" });
  const bones = [];
  for (let index = 0; index < count; index += 1) {
    const bone = engine.spawn({ shape: "orb", position: [index + 1, 0, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
    engine.opacityMode(bone, "hidden");
    bones.push(bone);
  }
  const body = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0] }).lastSpawned;
  const perVertex = (fill) => Array.from({ length: mesh.vertexCount }, () => fill).flat();
  const skin = (extra = {}) => engine.skin(mesh.id, { bones, indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]), ...extra });
  return { mesh, bones, body, perVertex, skin };
};
const manifestMesh = (engine, id) => engine.installManifest().meshes.find((mesh) => mesh.id === id);
const palette = (engine, base, count = 1) => {
  const plan = engine.renderPlan();
  assert.ok(plan.bones instanceof Float32Array, "the plan carries its palettes as floats");
  return Array.from(plan.bones.slice(16 * base, 16 * (base + count)));
};
const identity = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
// the palette is fixed point on its way through the core, so it is read with a tolerance
const nearPalette = (actual, expected, message, tolerance = 0.0001) => {
  assert.equal(actual.length, expected.length, message);
  expected.forEach((value, index) => assert.ok(near(actual[index], value, tolerance), `${message}: word ${index} reads ${actual[index]}, expected ${value}`));
};

test("a skin names bones that exist and vertices take indices and weights that are whole", () => {
  const engine = create_agent_field(bytes);
  const { mesh, bones, perVertex, skin } = rig(engine);
  assert.equal(engine.skin(99, { bones, indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]) }).lastError, -4);
  assert.equal(engine.skin(mesh.id, { bones: [77], indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]) }).lastError, -4);
  assert.equal(engine.skin(mesh.id, { bones, indices: perVertex([0, 0, 0, 1]), weights: perVertex([1, 0, 0, 0]) }).lastError, -5);
  assert.equal(engine.skin(mesh.id, { bones, indices: perVertex([0, 0, 0, 0]), weights: perVertex([0, 0, 0, 0]) }).lastError, -5);
  assert.equal(engine.skin(mesh.id, { bones, indices: perVertex([0, 0, 0, 0]), weights: perVertex([-1, 1, 0, 0]) }).lastError, -5);
  assert.equal(engine.skin(mesh.id, { bones, indices: [0, 0, 0, 0], weights: perVertex([1, 0, 0, 0]) }).lastError, -5);
  assert.equal(engine.skin(mesh.id, { bones: [], indices: [], weights: [] }).lastError, -5);
  const missing = engine.skin(mesh.id, { bones, indices: perVertex([0, 0, 0, 0]) });
  assert.equal(missing.lastError, -5);
  assert.match(missing.diagnostics[0].message, /weights is missing/);
  // the keys passed positionally instead of in one config object: refused, not thrown
  const positional = engine.skin(mesh.id, bones, perVertex([0, 0, 0, 0]), perVertex([1, 0, 0, 0]));
  assert.equal(positional.lastError, -5);
  assert.match(positional.diagnostics[0].message, /bones is missing/);
  assert.equal(engine.clearSkin(99).lastError, -4);
  assert.equal(manifestMesh(engine, mesh.id).skin, null);
  assert.equal(skin().lastError, 0);
  const stored = manifestMesh(engine, mesh.id);
  assert.deepEqual(stored.bones, bones);
  assert.equal(stored.skin.length, 2 * mesh.vertexCount);
  // a half-and-half vertex is scaled to share exactly 255: 127 and 128
  skin({ weights: perVertex([0.5, 0.5, 0, 0]) });
  assert.equal(manifestMesh(engine, mesh.id).skin[1], 127 | (128 << 8));
  skin({ weights: perVertex([0.25, 0.25, 0.25, 0.25]) });
  // four equal weights round to 64 each and the first of them carries the remainder
  assert.equal(manifestMesh(engine, mesh.id).skin[1], 63 | (64 << 8) | (64 << 16) | (64 << 24));
});

test("the palette is where each bone is against where it was authored", () => {
  const engine = create_agent_field(bytes);
  const { mesh, body, bones, skin } = rig(engine);
  const rigid = engine.renderPlan();
  assert.equal(rigid.bones, null);
  assert.ok(rigid.draws.every((draw) => draw.boneBase === -1));
  const plain = engine.observe().stateHash;
  skin();
  assert.notEqual(engine.observe().stateHash, plain, "the skin is part of the mesh, so of the state");
  nearPalette(palette(engine, 0), identity, "the bind pose is rigid");
  assert.equal(engine.renderPlan().draws.find((draw) => draw.id === body).boneBase, 0);
  assert.ok(engine.renderPlan().draws.every((draw) => draw.id === body || draw.boneBase === -1), "only the skinned draw owns a palette");
  // the bone turns a quarter about y by tick 60: a point on its axis ends a unit up z
  engine.track({ id: 1, target: bones[0], property: "rotation", kind: "keys", keys: [[0, 0, 0, 0], [60, 0, Math.PI / 2, 0]], length: 60 });
  engine.renderAt(30);
  const half = palette(engine, 0);
  // a 45 degree turn about y through (1, 0, 0): cos and sin are 0.7071
  const c = Math.SQRT1_2;
  nearPalette(half, [c, 0, -c, 0, 0, 1, 0, 0, c, 0, c, 0, 1 - c, 0, c, 1], "a half turn about y through the bone");
  engine.renderAt(60);
  nearPalette(palette(engine, 0), [0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1], "a quarter turn about y through the bone");
  // back at the authored pose the skin is rigid again
  engine.renderAt(0);
  nearPalette(palette(engine, 0), identity, "back at the authored pose");
  // the authored pose is whatever the bone is now: at rest the skin is rigid wherever it sits
  const moved = [2, 0, 0];
  engine.move(bones[0], moved);
  engine.renderAt(0);
  nearPalette(palette(engine, 0), identity, "the authored pose is whatever the bone is now");
  // and the track turns it about the axis through its new place: a unit along x ends a unit down z,
  // so two units end two down, and the axis through (2, 0, 0) lands at (2, 0, 2)
  engine.renderAt(60);
  const turned = [0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 2, 0, 2, 1];
  nearPalette(palette(engine, 0), turned, "a quarter turn about the bone's new axis");
  // moving the root carries the skin without deforming it: in the root's space nothing changed
  engine.move(body, [0, 1, 0]);
  engine.renderAt(60);
  nearPalette(palette(engine, 0), turned, "a moved root carries the skin");
});

test("every skinned draw owns a run of the palette and keeps its bones busy", () => {
  const engine = create_agent_field(bytes);
  const { mesh, bones, perVertex, skin } = rig(engine, 3);
  skin({ indices: perVertex([0, 1, 2, 0]) });
  const twin = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 2] }).lastSpawned;
  const plan = engine.renderPlan();
  const bases = plan.draws.filter((draw) => draw.meshId === mesh.id).map((draw) => draw.boneBase).sort((a, b) => a - b);
  assert.deepEqual(bases, [0, 3]);
  assert.equal(plan.bones.length, 16 * 6);
  nearPalette(Array.from(plan.bones.slice(48, 64)), identity, "the second draw's palette starts with its own first bone");
  assert.equal(engine.delete(bones[1]).lastError, -7);
  assert.equal(engine.delete(twin).lastError, 0);
  assert.equal(engine.delete(bones[1]).lastError, -7, "one live skinned draw is enough to keep the bone");
  assert.equal(engine.clearSkin(mesh.id).lastError, 0);
  assert.equal(engine.renderPlan().bones, null);
  assert.equal(engine.delete(bones[1]).lastError, 0);
  // the skin is gone from the mesh with its bones: spawning it again is refused
  skin({ bones: [bones[0]], indices: perVertex([0, 0, 0, 0]) });
  assert.equal(engine.delete(bones[0]).lastError, -7);
  engine.clearSkin(mesh.id);
  engine.delete(bones[0]);
  assert.equal(engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 2] }).lastError, 0);
  const restored = manifestMesh(engine, mesh.id);
  assert.equal(restored.skin, null);
});

test("vertex colours are one word per vertex and ride the manifest", () => {
  const engine = create_agent_field(bytes);
  const { mesh, body, perVertex } = rig(engine);
  const colours = perVertex([1, 0.5, 0.25]);
  assert.equal(engine.vertexColours(mesh.id, [1, 0, 0]).lastError, -5, "three numbers per vertex or none");
  assert.equal(engine.vertexColours(mesh.id, perVertex([1.2, 0, 0])).lastError, -5);
  assert.equal(engine.vertexColours(mesh.id, perVertex([0, -0.1, 0])).lastError, -5);
  assert.equal(engine.vertexColours(mesh.id, perVertex([0, NaN, 0])).lastError, -5);
  assert.equal(engine.vertexColours(99, colours).lastError, -4);
  assert.equal(engine.vertexColours(mesh.id, colours).lastError, 0);
  const stored = manifestMesh(engine, mesh.id);
  assert.equal(stored.colours.length, mesh.vertexCount);
  assert.equal(stored.colours[0], (255 | (128 << 8) | (64 << 16) | (255 << 24)) >>> 0);
  engine.vertexColours(mesh.id, colours);
  assert.equal(manifestMesh(engine, mesh.id).hashHex, stored.hashHex, "the same colours are the same mesh");
  assert.equal(engine.renderPlan().draws.find((draw) => draw.id === body).boneBase, -1);
  assert.equal(engine.vertexColours(mesh.id, []).lastError, 0);
  assert.equal(manifestMesh(engine, mesh.id).colours, null);
});

test("a rolled-back revision takes the skin, the colours and the bake back", () => {
  const engine = create_agent_field(bytes);
  const { mesh, perVertex, skin } = rig(engine);
  skin();
  const skinned = manifestMesh(engine, mesh.id).skin[1];
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.clearSkin(mesh.id).lastError, 0);
  assert.equal(engine.vertexColours(mesh.id, [1, 0, 0]).lastError, -5, "the count is checked before anything is written");
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(manifestMesh(engine, mesh.id).skin[1], skinned, "the rollback restored the skin");
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.bakeMesh(mesh.id, { curvature: true }).lastError, 0);
  assert.equal(manifestMesh(engine, mesh.id).bake.channels, 2);
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(manifestMesh(engine, mesh.id).bake, null, "the rollback restored the bake");
  // what a committed revision set stays
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.vertexColours(mesh.id, perVertex([1, 0, 0])).lastError, 0);
  assert.equal(engine.commitRevision().lastError, 0);
  assert.equal(manifestMesh(engine, mesh.id).colours[0], (255 | (255 << 24)) >>> 0);
  assert.equal(manifestMesh(engine, mesh.id).skin[1], skinned);
});

test("a renderer on the engine reads the same palette through the cached plan", () => {
  const engine = create_agent_field(bytes);
  engine.setRenderer({
    ensureInstallation: (manifest) => ({ id: `test-${manifest.revision}`, revision: manifest.revision, hash: manifest.hashHex, capacity: 0 }),
  });
  const { bones, skin } = rig(engine);
  skin();
  engine.track({ id: 1, target: bones[0], property: "rotation", kind: "keys", keys: [[0, 0, 0, 0], [60, 0, Math.PI / 2, 0]], length: 60 });
  // renderAt evaluates the plan and renderPlan hands back that same plan: both read what was written
  assert.equal(engine.renderAt(0).bones.length, 16);
  nearPalette(Array.from(engine.renderAt(0).bones), identity, "the installed plan at rest");
  nearPalette(palette(engine, 0), identity, "the cached plan at rest");
  const c = Math.SQRT1_2;
  engine.renderAt(30);
  nearPalette(palette(engine, 0), [c, 0, -c, 0, 0, 1, 0, 0, c, 0, c, 0, 1 - c, 0, c, 1], "the installed plan half way");
  // the palette is a view on engine memory: the next tick overwrites it, so a held plan is not a record
  const held = engine.renderAt(0).bones;
  engine.renderAt(60);
  nearPalette(Array.from(held), [0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1], "the held view follows the engine");
});

test("a rebuilt scene finds the same mesh with its colours, rigid again after the reset, and lists it once", () => {
  const engine = create_agent_field(bytes);
  const build = () => engine.buildMesh({ kind: "box", width: 2, height: 0.2, depth: 0.2 });
  const bone = () => engine.spawn({ shape: "orb", position: [0, 1, 0] }).lastSpawned;
  const dress = (mesh, target) => {
    assert.equal(engine.skin(mesh.id, { bones: [target], indices: new Array(mesh.vertexCount * 4).fill(0), weights: Array.from({ length: mesh.vertexCount * 4 }, (_, index) => (index % 4 === 0 ? 1 : 0)) }).lastError, 0);
    assert.equal(engine.vertexColours(mesh.id, Array.from({ length: mesh.vertexCount }, () => [1, 0, 0]).flat()).lastError, 0);
  };
  const listed = () => engine.installManifest().meshes.filter((mesh) => mesh.vertexCount === 24);
  let mesh = build();
  dress(mesh, bone());
  assert.equal(engine.spawnMesh({ meshId: mesh.id }).lastError, 0);
  const first = listed();
  assert.equal(first.length, 1, "one entry for the mesh");
  assert.ok(first[0].skin && first[0].colours);
  const bound = engine.meshHash(mesh.id);
  // the mesh store is content-addressed on geometry alone, so the same spec is the mesh it dressed.
  // A skin names entities, and the world a reset leaves has none: the skin goes with the world it
  // was bound to (as the tracks do), so the mesh can be drawn at once and is bound again
  engine.reset(6);
  mesh = build();
  assert.equal(mesh.id, first[0].id, "the rebuilt spec finds the dressed mesh");
  assert.notEqual(engine.meshHash(mesh.id), bound, "the skin went with the world");
  // rebuilt the way it was built, the bone comes first and has the id it had: the mesh does not
  // follow it until it is bound again
  const target = bone();
  assert.equal(target, 1);
  assert.equal(engine.spawnMesh({ meshId: mesh.id }).lastError, 0, "a rigid mesh needs no bones");
  const after = listed();
  assert.equal(after.length, 1);
  assert.equal(after[0].skin, null, "rigid again");
  assert.equal(after[0].colours.length, 24, "the colours are content and stay");
  assert.equal(engine.renderPlan().draws.find((draw) => draw.meshId === mesh.id).boneBase, -1);
  assert.equal(engine.skin(mesh.id, { bones: [target], indices: new Array(mesh.vertexCount * 4).fill(0), weights: Array.from({ length: mesh.vertexCount * 4 }, (_, index) => (index % 4 === 0 ? 1 : 0)) }).lastError, 0);
  const again = listed();
  assert.equal(again.length, 1, "still one entry after the rebuild");
  assert.equal(again[0].hashHex, first[0].hashHex, "bound again: the mesh it was the first time");
  assert.equal(again[0].skin.length, 48);
  assert.equal(again[0].colours.length, 24);
  assert.equal(engine.renderPlan().draws.find((draw) => draw.meshId === mesh.id).boneBase, 0);
});

test("a reset that is dropped with its revision gives the skins back", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  const mesh = engine.buildMesh({ kind: "box", width: 2, height: 0.2, depth: 0.2 });
  const bare = engine.meshHash(mesh.id);
  const bone = engine.spawn({ shape: "orb", position: [0, 1, 0] }).lastSpawned;
  const skin = () => engine.skin(mesh.id, { bones: [bone], indices: new Array(mesh.vertexCount * 4).fill(0), weights: Array.from({ length: mesh.vertexCount * 4 }, (_, index) => (index % 4 === 0 ? 1 : 0)) });
  assert.equal(skin().lastError, 0);
  assert.equal(engine.spawnMesh({ meshId: mesh.id }).lastError, 0);
  const bound = engine.meshHash(mesh.id);
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.reset(7).lastError, 0);
  assert.equal(engine.meshHash(mesh.id), bare, "the staged world has no bones for the skin to name");
  assert.equal(engine.rollbackRevision(), 0);
  assert.equal(engine.meshHash(mesh.id), bound, "the skin is back with the world it names");
  assert.equal(engine.installManifest().meshes.find((entry) => entry.id === mesh.id).skin.length, 48);
  // the published world's draw is skinned again, with its palette
  assert.equal(engine.renderPlan().draws.find((draw) => draw.meshId === mesh.id).boneBase, 0);
});

test("a page that kept an uploaded mesh's id draws it again after a reset, and binds it again after", () => {
  // what the pelican chapter does when it is opened a second time: the bird's mesh is kept by its
  // id, and the chapter spawns it before it has made the bones to bind it to
  const engine = create_agent_field(bytes);
  // the page's own cache: an upload is made once and its id kept
  let kept = 0;
  const bird = () => {
    engine.reset(111);
    if (!kept) {
      kept = engine.uploadMesh([0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1], [0, 1, 2]).id;
    }
    const spawned = engine.spawnMesh({ meshId: kept, position: [0, 1, 0] });
    assert.equal(spawned.lastError, 0, "the mesh is drawn before there is anything to bind it to");
    const bone = engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
    assert.equal(engine.skin(kept, { bones: [bone], indices: new Array(12).fill(0), weights: Array.from({ length: 12 }, (_, index) => (index % 4 === 0 ? 1 : 0)) }).lastError, 0);
    return { mesh: kept, bone };
  };
  const first = bird();
  const hash = engine.meshHash(first.mesh);
  const skinned = (id) => engine.renderPlan().draws.find((draw) => draw.meshId === id).boneBase;
  assert.equal(skinned(first.mesh), 0, "skinned on the first opening");
  const second = bird();
  assert.equal(second.mesh, first.mesh, "an upload the page kept is not made again");
  assert.equal(engine.meshCount(), 1);
  assert.equal(engine.meshHash(second.mesh), hash, "bound the second time as it was the first");
  assert.equal(skinned(second.mesh), 0, "skinned again on the second opening");
});

test("a skeleton declaration binds a mesh with fixed weights, and the declaration hashes by content", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  const root = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  const bone1 = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
  const bone2 = engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
  for (const bone of [bone1, bone2]) engine.opacityMode(bone, "hidden");
  const vertices = [
    0, 0, 0, 0, 0, 1, 0, 0,
    1, 0, 0, 0, 0, 1, 1, 0,
    0, 1, 0, 0, 0, 1, 0, 1,
  ];
  const mesh = engine.uploadMesh(vertices, [0, 1, 2]);
  assert.equal(mesh.code, 0);
  engine.spawnMesh({ meshId: mesh.id });
  const declaration = {
    target: root,
    bones: [
      { id: bone1, parent: 0, name: "root", part: "torso" },
      { id: bone2, parent: bone1, name: "tip", part: "head", joint: { type: "revolute", axis: [1, 0, 0], min: -0.5, max: 0.5 } },
    ],
  };
  const stateBefore = engine.observe().stateHashHex;
  assert.equal(engine.skeleton(declaration).lastError, 0);
  assert.equal(engine.observe().stateHashHex, stateBefore, "the declaration is authoring input, not world state");
  const first = engine.skeletonReport({ target: root });
  assert.equal(first.code, 0);
  assert.equal(first.bones, 2);
  assert.equal(first.roots, 1);
  assert.match(first.hashHex, /^[0-9a-f]{16}$/);
  assert.equal(first.joints.length, 1);
  assert.equal(engine.skeleton(declaration).lastError, 0);
  assert.equal(engine.skeletonReport({ target: root }).hashHex, first.hashHex);
  assert.equal(engine.bind({ meshId: mesh.id, target: root, maxInfluences: 2, falloff: 2 }).lastError, 0);
  const report = engine.skeletonReport({ target: root });
  assert.equal(report.bindings.length, 1);
  assert.ok(report.bindings[0].weightMin > 0.999 && report.bindings[0].weightMax < 1.001);
  assert.ok(report.bindings[0].maxInfluences <= 2);
  assert.equal(report.bindings[0].unweighted, 0);
  assert.deepEqual(Array.from(manifestMesh(engine, mesh.id).bones), [bone1, bone2]);
  // a duplicate name and a cycle are refused with a diagnostic
  const duplicate = engine.skeleton({
    target: root,
    bones: [
      { id: bone1, parent: 0, name: "same", part: "torso" },
      { id: bone2, parent: bone1, name: "same", part: "head" },
    ],
  });
  assert.equal(duplicate.lastError, -5);
  const cycle = engine.skeleton({
    target: root,
    bones: [
      { id: bone1, parent: bone2, name: "a", part: "torso" },
      { id: bone2, parent: bone1, name: "b", part: "head" },
    ],
  });
  assert.equal(cycle.lastError, -5);
});

test("a bind limits itself to bones by part class and refuses a name that is not one", () => {
  const engine = create_agent_field(bytes);
  engine.reset(7);
  const root = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  const bone = engine.spawn({ shape: "orb", position: [0.5, 0, -0.5], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
  engine.opacityMode(bone, "hidden");
  const mesh = engine.uploadMesh([0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1], [0, 1, 2]);
  engine.spawnMesh({ meshId: mesh.id });
  assert.equal(engine.skeleton({
    target: root,
    bones: [{ id: bone, parent: 0, name: "a", part: "upperLimb" }],
  }).lastError, 0);
  const bind = (parts) => engine.bind({ meshId: mesh.id, target: root, parts });
  assert.equal(bind(["upperLimb"]).lastError, 0);
  assert.equal(bind(undefined).lastError, 0);
  // a misspelt class used to match no bone and fail later with nothing named
  const misspelt = bind(["upperlimb"]);
  assert.equal(misspelt.lastError, -5);
  assert.equal(misspelt.diagnostics[0].param, "parts");
  assert.match(misspelt.diagnostics[0].message, /^every entry of parts is one of head, torso, upperLimb, lowerLimb, tail, wing, hand, foot, other; got upperlimb; did you mean upperLimb\?$/);
  // a junk entry beside a good one used to be ignored
  assert.equal(bind([7, "upperLimb"]).lastError, -5);
  assert.match(engine.bind({ meshId: mesh.id, target: root, parts: [7, "upperLimb"] }).diagnostics[0].message, /got 7$/);
  // the list itself, not its text
  const text = bind("upperLimb");
  assert.equal(text.lastError, -5);
  assert.match(text.diagnostics[0].message, /^parts must be a list of the bone part classes \(head, torso, upperLimb, lowerLimb, tail, wing, hand, foot, other\) or left out; got upperLimb$/);
  // a class no vertex has a bone in leaves weights that do not sum to one
  assert.equal(bind(["torso"]).lastError, -5);
});

test("B1 gating keeps weights inside each mesh component and makes small components rigid", () => {
  const engine = create_agent_field(bytes);
  engine.reset(7);
  const root = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  const boneA = engine.spawn({ shape: "orb", position: [0.5, 0, -0.5], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
  const boneB = engine.spawn({ shape: "orb", position: [2.5, 0, -0.5], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
  for (const bone of [boneA, boneB]) engine.opacityMode(bone, "hidden");
  // two disconnected triangles: I at x 0..1, II at x 2..3
  const vertices = [
    0, 0, 0, 0, 0, 1, 0, 0,
    1, 0, 0, 0, 0, 1, 1, 0,
    0, 1, 0, 0, 0, 1, 0, 1,
    2, 0, 0, 0, 0, 1, 0, 0,
    3, 0, 0, 0, 0, 1, 1, 0,
    2, 1, 0, 0, 0, 1, 0, 1,
  ];
  const mesh = engine.uploadMesh(vertices, [0, 1, 2, 3, 4, 5]);
  assert.equal(mesh.code, 0);
  engine.spawnMesh({ meshId: mesh.id });
  assert.equal(engine.skeleton({
    target: root,
    bones: [
      { id: boneA, parent: 0, name: "a", part: "torso" },
      { id: boneB, parent: 0, name: "b", part: "torso" },
    ],
  }).lastError, 0);
  const boneOf = (vertex) => {
    const words = Array.from(manifestMesh(engine, mesh.id).skin);
    const indexWord = words[vertex * 2];
    const weightWord = words[vertex * 2 + 1];
    const indices = [indexWord & 255, (indexWord >> 8) & 255, (indexWord >> 16) & 255, (indexWord >> 24) & 255];
    const weights = [weightWord & 255, (weightWord >> 8) & 255, (weightWord >> 16) & 255, (weightWord >> 24) & 255];
    return indices.filter((_, slot) => weights[slot] > 0);
  };
  // without a gate the far sheet's bone reaches every vertex of the near one
  assert.equal(engine.bind({ meshId: mesh.id, target: root, maxInfluences: 2 }).lastError, 0);
  assert.ok(boneOf(0).includes(1), "the ungated bind saw the far bone");
  // the component gate keeps each sheet on its own bone
  assert.equal(engine.bind({ meshId: mesh.id, target: root, maxInfluences: 2, gate: "components" }).lastError, 0);
  for (const vertex of [0, 1, 2]) assert.deepEqual(boneOf(vertex), [0]);
  for (const vertex of [3, 4, 5]) assert.deepEqual(boneOf(vertex), [1]);
  const report = engine.skeletonReport({ target: root }).bindings[0];
  assert.equal(report.components, 2);
  assert.equal(report.crossComponentVertices, 0);
  // a component at or under rigidVertices moves as one bone
  assert.equal(engine.bind({ meshId: mesh.id, target: root, gate: "components", rigidVertices: 3 }).lastError, 0);
  assert.equal(engine.skeletonReport({ target: root }).bindings[0].rigidComponents, 2);
  for (const vertex of [0, 1, 2]) assert.deepEqual(boneOf(vertex), [0]);
  for (const vertex of [3, 4, 5]) assert.deepEqual(boneOf(vertex), [1]);
});

test("B1 geodesic gating follows the surface, not the air, inside one component", () => {
  const rigged = (engine) => {
    engine.reset(11);
    // a hairpin: out along +x at z 0, back along -x at z 0.3, one connected tube
    const path = [];
    for (let point = 0; point <= 8; point += 1) path.push([point * 0.5, 0, 0]);
    for (let point = 8; point >= 0; point -= 1) path.push([point * 0.5, 0, 0.3]);
    const mesh = engine.buildMesh({ kind: "tube", path, radius: 0.05, segments: 8 });
    const body = engine.spawnMesh({ meshId: mesh.id }).lastSpawned;
    const boneA = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
    const boneB = engine.spawn({ shape: "orb", position: [0, 0, 0.3], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
    for (const bone of [boneA, boneB]) engine.opacityMode(bone, "hidden");
    assert.equal(engine.skeleton({
      target: body,
      bones: [
        { id: boneA, parent: 0, name: "a", part: "upperLimb" },
        { id: boneB, parent: 0, name: "b", part: "upperLimb" },
      ],
    }).lastError, 0);
    return { engine, mesh, body };
  };
  const vertexAt = (engine, mesh, x) => {
    const vertices = Array.from(manifestMesh(engine, mesh.id).vertices);
    let found = -1;
    let best = Infinity;
    for (let vertex = 0; vertex < vertices.length / 8; vertex += 1) {
      const distance = (vertices[vertex * 8] - x) ** 2 + vertices[vertex * 8 + 1] ** 2 + vertices[vertex * 8 + 2] ** 2;
      if (distance < best) {
        best = distance;
        found = vertex;
      }
    }
    return found;
  };
  const bonesAt = (engine, mesh, vertex) => {
    const words = Array.from(manifestMesh(engine, mesh.id).skin);
    const indexWord = words[vertex * 2];
    const weightWord = words[vertex * 2 + 1];
    const indices = [indexWord & 255, (indexWord >> 8) & 255, (indexWord >> 16) & 255, (indexWord >> 24) & 255];
    const weights = [weightWord & 255, (weightWord >> 8) & 255, (weightWord >> 16) & 255, (weightWord >> 24) & 255];
    return indices.filter((_, slot) => weights[slot] > 0);
  };
  const probe = (engine, mesh) => {
    const vertex = vertexAt(engine, mesh, 0.5);
    const words = Array.from(manifestMesh(engine, mesh.id).skin);
    const weightWord = words[vertex * 2 + 1];
    const weights = [weightWord & 255, (weightWord >> 8) & 255, (weightWord >> 16) & 255, (weightWord >> 24) & 255];
    return { bones: bonesAt(engine, mesh, vertex), weights };
  };

  const first = rigged(create_agent_field(bytes));
  // the two arms are 0.3 apart in space: the Euclidean bind reaches across the gap
  assert.equal(first.engine.bind({ meshId: first.mesh.id, target: first.body, maxInfluences: 2 }).lastError, 0);
  assert.deepEqual(probe(first.engine, first.mesh).bones, [0, 1]);
  // the geodesic bind walks the hairpin, so the same vertex only sees its own arm
  assert.equal(first.engine.bind({ meshId: first.mesh.id, target: first.body, maxInfluences: 2, gate: "geodesic" }).lastError, 0);
  assert.deepEqual(probe(first.engine, first.mesh).bones, [0]);
  const report = first.engine.skeletonReport({ target: first.body }).bindings[0];
  assert.equal(report.components, 1);
  assert.equal(report.crossComponentVertices, 0);
  // the same call twice is the same skin, and a second engine agrees word for word
  const words = Array.from(manifestMesh(first.engine, first.mesh.id).skin);
  assert.equal(first.engine.bind({ meshId: first.mesh.id, target: first.body, maxInfluences: 2, gate: "geodesic" }).lastError, 0);
  assert.deepEqual(Array.from(manifestMesh(first.engine, first.mesh.id).skin), words);
  const second = rigged(create_agent_field(bytes));
  assert.equal(second.engine.bind({ meshId: second.mesh.id, target: second.body, maxInfluences: 2, gate: "geodesic" }).lastError, 0);
  assert.deepEqual(Array.from(manifestMesh(second.engine, second.mesh.id).skin), words);
  assert.equal(first.engine.bind({ meshId: first.mesh.id, target: first.body, gate: "fuzzy" }).lastError, -5);
});

test("B1 probe rotation reports edge stretch and leaves rigid edges alone", () => {
  const rigged = (engine) => {
    engine.reset(13);
    const mesh = engine.buildMesh({ kind: "plane", width: 4, depth: 1, segmentsX: 8, segmentsZ: 2 });
    const body = engine.spawnMesh({ meshId: mesh.id }).lastSpawned;
    const boneA = engine.spawn({ shape: "orb", position: [-1.5, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
    const boneB = engine.spawn({ shape: "orb", position: [-0.5, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
    const boneC = engine.spawn({ shape: "orb", position: [1.5, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
    for (const bone of [boneA, boneB, boneC]) engine.opacityMode(bone, "hidden");
    assert.equal(engine.skeleton({
      target: body,
      bones: [
        { id: boneA, parent: 0, name: "a", part: "torso", joint: { type: "revolute", axis: [0, 1, 0], min: -1, max: 1 } },
        { id: boneB, parent: boneA, name: "b", part: "upperLimb" },
        { id: boneC, parent: 0, name: "c", part: "upperLimb" },
      ],
    }).lastError, 0);
    assert.equal(engine.bind({ meshId: mesh.id, target: body, maxInfluences: 2 }).lastError, 0);
    return { engine, mesh, body };
  };
  const first = rigged(create_agent_field(bytes));
  const report = () => first.engine.skeletonReport({ target: first.body }).bindings[0];
  const probe = report();
  assert.equal(probe.probeRotations, 2, "the one non-leaf joint probes both ways");
  assert.ok(probe.probeStretchP99 > 0.05, `the joint edge stretches (${probe.probeStretchP99})`);
  assert.ok(probe.probeRigidError < 1e-4, `rigid edges do not move (${probe.probeRigidError})`);
  const again = rigged(create_agent_field(bytes));
  const second = again.engine.skeletonReport({ target: again.body }).bindings[0];
  assert.equal(second.probeRotations, probe.probeRotations);
  assert.equal(second.probeStretchP99, probe.probeStretchP99);
  assert.equal(second.probeRigidError, probe.probeRigidError);
  // a skeleton with no joint has nothing to probe
  const plain = create_agent_field(bytes);
  plain.reset(3);
  const mesh = plain.buildMesh({ kind: "box" });
  const body = plain.spawnMesh({ meshId: mesh.id }).lastSpawned;
  const bone = plain.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  plain.skeleton({ target: body, bones: [{ id: bone, parent: 0, name: "root", part: "torso" }] });
  plain.bind({ meshId: mesh.id, target: body });
  const none = plain.skeletonReport({ target: body }).bindings[0];
  assert.equal(none.probeRotations, 0);
  assert.equal(none.probeStretchP99, 0);
  assert.equal(none.probeRigidError, 0);
});

test("a screw joint carries its pitch, refuses a pitch out of range, and leaves other declarations' hashes alone", () => {
  const engine = create_agent_field(bytes);
  engine.reset(6);
  const root = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  const jack = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
  const declaration = (joint) => ({
    target: root,
    bones: [
      { id: root, parent: 0, name: "root", part: "torso" },
      { id: jack, parent: root, name: "jack", part: "other", joint },
    ],
  });
  const screw = { type: "screw", axis: [0, 1, 0], min: 0, max: 6.28, pitch: 0.15 };
  assert.equal(engine.skeleton(declaration(screw)).lastError, 0);
  const report = engine.skeletonReport({ target: root });
  assert.equal(report.code, 0);
  assert.equal(report.joints.length, 1);
  assert.equal(report.joints[0].type, "screw");
  assert.deepEqual(report.joints[0].axis, [0, 1, 0]);
  near(report.joints[0].min, 0);
  near(report.joints[0].max, 6.28);
  near(report.joints[0].pitch, 0.15);
  // a pitch outside -4..4 is refused whole; the previous declaration is left standing
  const hash15 = report.hashHex;
  assert.equal(engine.skeleton(declaration({ ...screw, pitch: 5 })).lastError, -5);
  assert.equal(engine.skeleton(declaration({ ...screw, pitch: -5 })).lastError, -5);
  assert.equal(engine.skeletonReport({ target: root }).hashHex, hash15);
  // pitch is part of a screw declaration's hash
  assert.equal(engine.skeleton(declaration({ ...screw, pitch: 0.25 })).lastError, 0);
  assert.notEqual(engine.skeletonReport({ target: root }).hashHex, hash15);
  // a pitch on a non-screw joint is not read and does not reach the hash
  const continuous = { type: "continuous", axis: [0, 1, 0], pitch: 0.15 };
  assert.equal(engine.skeleton(declaration(continuous)).lastError, 0);
  const withPitch = engine.skeletonReport({ target: root }).hashHex;
  assert.equal(engine.skeleton(declaration({ type: "continuous", axis: [0, 1, 0] })).lastError, 0);
  const withoutPitch = engine.skeletonReport({ target: root }).hashHex;
  assert.equal(withPitch, withoutPitch);
  assert.equal(engine.skeletonReport({ target: root }).joints[0].pitch, undefined);
});
