import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

// The install a frame is planned against is a function of authored state alone, so the wasm host keeps it from one
// frame to the next while nothing that feeds it changed. A kept install is worth having only if every change is
// noticed: the same script of steps run twice, once with a frame, an observation and a manifest read after every
// step and once without any of them, must end in the same digests, the same manifest and the same plan.

const fresh = () => create_agent_field(bytes);
const matte = { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
const triangle = [0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1];
const code = (result) => (typeof result === "number" ? result : (result.lastError ?? result.code ?? 0));
// a 64-bit hash is a BigInt in the observation: it prints as its digits
const show = (value) => JSON.stringify(value, (_, held) => (typeof held === "bigint" ? held.toString() : held));

const script = [
  ["reset", (e) => e.reset(17)],
  ["camera", (e) => e.camera([6, 5, 8], [0, 0.5, 0])],
  ["light", (e) => e.light([-4, 8, 5], 0xfff1d6)],
  ["environment", (e) => e.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 1, bloomStrength: 0 })],
  ["floor", (e, c) => { const made = e.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [6, 0.25, 6], color: 0x26344a }); c.floor = made.lastSpawned; return made; }],
  ["orb", (e, c) => { const made = e.spawn({ shape: "orb", position: [1, 1, 0] }); c.orb = made.lastSpawned; return made; }],
  ["move", (e, c) => e.move(c.orb, [1.5, 1, 0])],
  ["scale", (e, c) => e.scale(c.orb, [0.5, 0.5, 0.5])],
  ["rotate", (e, c) => e.rotate(c.orb, [0, 0.6, 0])],
  ["color", (e, c) => e.color(c.orb, 0xff4060)],
  ["material", (e, c) => e.material(c.orb, matte)],
  ["opacityMode", (e, c) => e.opacityMode(c.orb, "cutout")],
  ["buildMesh", (e, c) => { const built = e.buildMesh({ kind: "box" }); c.box = built; return built; }],
  ["spawnMesh", (e, c) => { const made = e.spawnMesh({ meshId: c.box.id, position: [-1.5, 1, 0] }); c.body = made.lastSpawned; return made; }],
  ["parent", (e, c) => e.parent(c.orb, c.body)],
  ["label", (e, c) => e.label(c.body, "box")],
  ["anchor", (e) => e.anchor([0, 0, 0])],
  ["uploadTexture", (e, c) => { const uploaded = e.uploadTexture({ width: 4, height: 4, pixels: new Uint8Array(64).fill(200), wrap: 1, filter: 1 }); c.texture = uploaded.id; return uploaded; }],
  ["texture", (e, c) => e.texture(c.body, c.texture)],
  ["uploadMesh", (e, c) => { const uploaded = e.uploadMesh(triangle, [0, 1, 2]); c.sheet = uploaded.id; return uploaded; }],
  ["spawn the sheet", (e, c) => { const made = e.spawnMesh({ meshId: c.sheet, position: [0, 2, -2] }); c.sheetBody = made.lastSpawned; return made; }],
  // a mesh changes with no command in sight: the stores count it themselves
  ["updateMesh", (e, c) => e.updateMesh(c.sheet, triangle.map((value, index) => (index === 1 ? value + 0.5 : value)))],
  ["vertexColours", (e, c) => e.vertexColours(c.sheet, [1, 0, 0, 0, 1, 0, 0, 0, 1])],
  ["skin", (e, c) => {
    const perVertex = (fill) => Array.from({ length: c.box.vertexCount }, () => fill).flat();
    return e.skin(c.box.id, { bones: [c.orb], indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]) });
  }],
  ["clearSkin", (e, c) => e.clearSkin(c.box.id)],
  ["bakeMesh", (e, c) => e.bakeMesh(c.box.id, { curvature: true })],
  ["lamp", (e, c) => e.lamp({ target: c.orb, color: 0xffffff, intensity: 1 })],
  ["track", (e, c) => e.track({ id: 1, target: c.orb, property: "position", kind: "keys", length: 60, keys: [[0, 1.5, 1, 0], [60, 2, 1, 0]] })],
  ["emitter", (e, c) => e.emitter({ target: c.orb, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 })],
  ["collider", (e, c) => e.collider({ target: c.floor, kind: "box", isStatic: true })],
  ["worldBudget", (e) => e.worldBudget({ entities: 300 })],
  // a revision that is thrown away, then another at the very same sequence: what was kept for the first must not answer for the second
  ["begin", (e) => e.beginRevision()],
  ["an orb in the revision", (e) => e.spawn({ shape: "orb", position: [3, 1, 0] })],
  ["rollback", (e) => e.rollbackRevision()],
  ["begin again", (e) => e.beginRevision()],
  ["a cube where the orb was", (e) => e.spawn({ shape: "cube", position: [-3, 1, 0], scale: [0.3, 0.3, 0.3] })],
  ["commit", (e) => e.commitRevision()],
  ["release the sheet's texture slot by deleting it", (e, c) => e.delete(c.sheetBody)],
  ["releaseMesh", (e, c) => e.releaseMesh(c.sheet)],
  ["texture off the body", (e, c) => e.texture(c.body, 0)],
  ["releaseTexture", (e, c) => e.releaseTexture(c.texture)],
  // the sequence starts again from zero: another world on the same counts
  ["reset again", (e) => e.reset(17)],
  ["camera again", (e) => e.camera([6, 5, 8], [0, 0.5, 0])],
  ["a torus where the floor was", (e, c) => { const made = e.spawn({ shape: "torus", position: [0, 0, 0] }); c.torus = made.lastSpawned; return made; }],
  ["light again", (e) => e.light([4, 8, -5], 0xd6e8ff)],
  ["ping", (e) => e.ping()],
];

function run(kept) {
  const engine = fresh();
  const ctx = {};
  for (const [name, step] of script) {
    const result = step(engine, ctx);
    if (result === undefined) throw new Error(`step ${name} returned nothing`);
    assert.ok(code(result) >= 0, `${name}: ${JSON.stringify(typeof result === "object" ? result.diagnostics : result)}`);
    if (kept) {
      engine.renderPlan();
      engine.observe();
      engine.installManifest();
    }
  }
  const plan = engine.renderAt(30);
  // how long a digest took to compute is not part of it
  const { ms, ...digest } = engine.canonicalDigest();
  return {
    digest,
    manifest: show(engine.installManifest()),
    observed: show(engine.observe()),
    plan: [plan.hashHex, show([...plan.draws, ...plan.culled])].join("|"),
    text: engine.observeText().text,
  };
}

test("the install kept from frame to frame follows every change of what is authored", () => {
  const kept = run(true);
  const unkept = run(false);
  assert.deepEqual(kept, unkept);
  // and reading it again changes nothing: a kept install is reused as it is
  const again = run(true);
  assert.deepEqual(again, kept);
  for (const digest of [kept.digest.worldSha256, kept.digest.installSha256, kept.digest.planSha256]) assert.match(digest, /^[0-9a-f]{64}$/);
});
