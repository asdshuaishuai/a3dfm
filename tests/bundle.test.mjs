// A scene as it stands, written out and read back. What says a loaded scene is the one
// that was modelled is what identifies a scene: the state and install hashes, the three
// canonical digests, the plan at a tick, and every mesh and texture by its content hash.
import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { headless_build_scene, headless_export_scene } from "../_build/js/release/build/demo/src/src.js";
import { bytes, sameBytes, sameText } from "./helpers.mjs";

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

test("a bundle is judged by the world and the install, so it imports into an engine at another frame size", () => {
  const baker = create_agent_field(bytes);
  const exported = headless_export_scene(baker, "solar");
  assert.equal(exported.code, 0, "export");
  const before = identity(baker, [0]);
  // a visitor's engine: its canvas is not the baker's 768x480
  const visitor = create_agent_field(bytes);
  visitor.frameSize(792, 488);
  const imported = visitor.importBundle(exported.bytes);
  assert.equal(imported.code, 0, "import at another frame size");
  // the scene is the modelled one
  const after = visitor.observe();
  assert.equal(after.stateHashHex, before.state, "the state hash");
  assert.equal(visitor.installManifest().hashHex, before.installHash, "the install hash");
  const digest = visitor.canonicalDigest();
  assert.equal(digest.worldSha256, before.world, "the world's digest");
  assert.equal(digest.installSha256, before.install, "the install's digest");
  // the plan is laid out for the visitor's frame, so its digest is the frame's own
  assert.equal(after.frameWidth, 792);
  assert.equal(after.frameHeight, 488);
  assert.notEqual(digest.planSha256, before.plan, "the plan's digest is the frame's");
  assert.match(visitor.renderAt(0).hashHex, /^[0-9a-f]{16}$/);
});

test("the world's or the install's digest is required at any frame size; the plan's is the baker's record", () => {
  const baker = create_agent_field(bytes);
  const exported = headless_export_scene(baker, "blackhole");
  const whole = exported.bytes;
  // the last 96 bytes are the three digests: the world's, the install's, the plan's
  const digests = whole.byteLength - 96;
  for (const frame of [[768, 480], [792, 488]]) {
    const visitor = create_agent_field(bytes);
    visitor.frameSize(frame[0], frame[1]);
    visitor.spawn({ shape: "cube", position: [0, 0, 0], scale: [0.5, 0.5, 0.5] });
    const kept = visitor.observe().stateHashHex;
    const withDigest = (at, value) => {
      const copy = whole.slice();
      new DataView(copy.buffer).setUint32(digests + at, value, true);
      return copy;
    };
    for (const at of [0, 40]) {
      const result = visitor.importBundle(withDigest(at, 0xDEADBEEF));
      assert.ok(result.code < 0, `${frame}: the digest at ${at} is not reproduced: code`);
      assert.equal(visitor.observe().stateHashHex, kept, `${frame}: the digest at ${at}: the scene stays`);
    }
    // the plan's digest says what frame the bundle was baked in; it is not what the scene is judged by
    assert.equal(visitor.importBundle(withDigest(80, 0xDEADBEEF)).code, 0, `${frame}: the plan's digest is a record`);
  }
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
