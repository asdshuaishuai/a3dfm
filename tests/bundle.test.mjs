// A scene as it stands, written out and read back. What says a loaded scene is the one
// that was modelled is what identifies a scene: the state and install hashes, the three
// canonical digests, the plan at a tick, and every mesh and texture by its content hash.
import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { headless_build_scene, headless_export_scene } from "../_build/js/release/build/demo/src/src.js";
import { bytes } from "./helpers.mjs";

// Two answers are compared as the text of their JSON and two bundles by their
// bytes, never through an assertion's own diff: a diff of a bundle's megabytes is
// what took one Node process to 27 GiB and the machine down with it (2026-12-16).
function sameText(left, right) {
  const a = JSON.stringify(left);
  const b = JSON.stringify(right);
  return a === b ? "" : `${a.slice(0, 400)} against ${b.slice(0, 400)}`;
}

function sameBytes(left, right) {
  if (left.byteLength !== right.byteLength) {
    return `lengths ${left.byteLength} and ${right.byteLength}`;
  }
  for (let index = 0; index < left.byteLength; index += 1) {
    if (left[index] !== right[index]) return `first apart at byte ${index}`;
  }
  return "";
}

function identity(engine, ticks = [0, 60, 300]) {
  const digest = engine.canonicalDigest();
  const manifest = engine.installManifest();
  const observation = engine.observe();
  return {
    world: digest.worldSha256,
    install: digest.installSha256,
    plan: digest.planSha256,
    state: observation.stateHashHex,
    installHash: manifest.hashHex,
    sequence: observation.sequence,
    tick: observation.tick,
    entities: observation.entityCount,
    tracks: observation.trackCount,
    lamps: observation.lampCount,
    emitters: observation.emitterCount,
    scatter: observation.scatterCount,
    meshes: manifest.meshes.map((mesh) => `${mesh.id}:${mesh.hashHex}:${mesh.vertexCount}:${mesh.skin?.length ?? 0}:${mesh.colours?.length ?? 0}:${mesh.bake === null ? 0 : 1}`).join(","),
    textures: (manifest.textures ?? []).map((texture) => `${texture.id}:${texture.hashHex}`).join(","),
    labels: manifest.entities.map((entity) => entity.label ?? "").join("|"),
    plans: ticks.map((tick) => engine.renderAt(tick).hashHex).join(","),
  };
}

test("a chapter written to a bundle and read back into an emptied engine is the chapter it was", () => {
  // a scatter field and tracks, a skinned bird over tracks, and a space-time structure
  for (const id of ["solar", "pelican", "blackhole"]) {
    const engine = create_agent_field(bytes);
    // a fresh engine stands at tick 0, which is the tick the bundle is made at
    const exportedTick = engine.observe().tick;
    const exported = headless_export_scene(engine, id);
    assert.equal(exported.code, 0, `${id}: export`);
    assert.equal(engine.observe().tick, exportedTick, `${id}: the tick the bundle was made at`);
    assert.ok(exported.bytes instanceof Uint8Array && exported.bytes.byteLength === exported.words * 4, `${id}: bytes`);
    const before = identity(engine);
    assert.ok(before.entities > 0, `${id}: the chapter has something to carry`);
    if (id !== "blackhole") assert.ok(before.meshes.length > 0 && before.textures.length > 0, `${id}: meshes and textures to carry`);
    engine.reset(1);
    assert.equal(engine.observe().entityCount, 0);
    const imported = engine.importBundle(exported.bytes);
    assert.equal(imported.code, 0, `${id}: import`);
    assert.equal(sameText(identity(engine), before), "", `${id}: the loaded chapter`);
    // and the loaded chapter written again at the tick it was made at (a bundle
    // carries the tick, and the plan's digest with it), the same bytes
    engine.renderAt(exportedTick);
    assert.equal(sameBytes(engine.exportBundle("").bytes, exported.bytes), "", `${id}: written again`);
  }
});

test("a bundle that is cut, foreign or speaks another protocol is refused and changes nothing", () => {
  const engine = create_agent_field(bytes);
  const exported = headless_export_scene(engine, "solar");
  engine.reset(1);
  engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [0.5, 0.5, 0.5] });
  const kept = engine.observe().stateHashHex;
  const whole = exported.bytes;
  const refused = (data, why) => {
    const result = engine.importBundle(data);
    assert.ok(result.code < 0, `${why}: code`);
    assert.equal(engine.observe().stateHashHex, kept, `${why}: the scene stays`);
  };
  refused(new Uint8Array(64), "junk");
  refused(whole.subarray(0, whole.byteLength - 4000), "cut");
  refused(whole.subarray(0, 37), "not a whole number of words");
  refused(new Uint8Array(0), "empty");
  const foreign = whole.slice();
  foreign[0] ^= 1;
  refused(foreign, "another container");
  const host = new DataView(foreign.buffer).getUint32(8, true);
  const protocol = whole.slice();
  new DataView(protocol.buffer).setUint32((3 + host + 2) * 4, 0, true);
  refused(protocol, "another protocol");
  const corrupt = whole.slice();
  corrupt[corrupt.byteLength - 40] ^= 0xFF;
  refused(corrupt, "a digest it does not reproduce");
  // anything number-shaped is taken as bytes
  engine.reset(1);
  assert.equal(engine.importBundle(Array.from(whole)).code, 0, "a plain array of bytes");
});

test("no bundle is written or read while a revision is staged", () => {
  const engine = create_agent_field(bytes);
  engine.transact(() => headless_build_scene(engine, "physics"));
  engine.beginRevision();
  assert.ok(engine.exportBundle("").code < 0, "export while staged");
  assert.ok(engine.importBundle(new Uint8Array(64)).code < 0, "import while staged");
  engine.rollbackRevision();
  assert.equal(engine.exportBundle("").code, 0, "export after the rollback");
});
