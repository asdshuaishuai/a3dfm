import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field, build_instance_groups, record_keys } from "../_build/js/release/build/packages/runtime/runtime.js";
import { ABI, bytes } from "./helpers.mjs";

// An entity that stands still is not written again frame after frame: the
// wasm host keeps each still entity's record where the frame before laid it
// out, together with what the record added to the plan hash, and folds it from
// there. The cache is a speed-up and nothing else: switched off, every record
// is written whole, and the plan is the same word for word. What makes an
// entity still: no command reached any entity, no texture went up or down, the
// frame is laid out from the same origin, no track points at it or at anything
// it hangs from, and it draws the same mesh it drew.

const HEADER = ABI.requestHeaderWords;
const RECORD = ABI.planRecordWords;
const unit = [1, 1, 1];

// the plan the wasm host last wrote, as its bytes and how many records it kept
const frame = (engine) => {
  assert.equal(engine.exports.render(), 0);
  const words = new Int32Array(engine.exports.memory.buffer, engine.exports.plan_address(), engine.exports.plan_length() / 4).slice();
  return { words, kept: engine.exports.frame_kept() };
};
// the plan the wasm host last wrote, read where it lies
const current = (engine) => {
  const words = new Int32Array(engine.exports.memory.buffer, engine.exports.plan_address(), engine.exports.plan_length() / 4).slice();
  return { words, kept: engine.exports.frame_kept() };
};
const drawn = (words) => {
  const count = words[19];
  const records = new Map();
  for (let index = 0; index < count; index += 1) {
    const at = HEADER + index * RECORD;
    records.set(words[at], words.slice(at, at + RECORD));
  }
  return records;
};
const same = (a, b) => {
  assert.equal(a.length, b.length);
  for (let index = 0; index < a.length; index += 1) assert.equal(a[index], b[index], `word ${index}`);
};
// the same frame with every record written whole
const whole = (engine) => {
  engine.exports.frame_cache(0);
  const plain = frame(engine).words;
  engine.exports.frame_cache(1);
  return plain;
};
const stage = (engine) => {
  engine.reset(31);
  const ids = [];
  for (let index = 0; index < 8; index += 1) {
    const angle = (index * Math.PI * 2) / 8;
    ids.push(engine.spawn({ shape: "orb", position: [Math.cos(angle) * 3, 1, Math.sin(angle) * 3], scale: [0.5, 0.5, 0.5], color: 0x55ddff + index }).lastSpawned);
  }
  assert.equal(engine.camera([8, 6, 10], [0, 0.5, 0]).lastError, 0);
  assert.equal(engine.light([-4, 8, 5], 0xfff1d6).lastError, 0);
  return ids;
};

test("a still scene keeps every record: the first frame writes them, the next folds them from where they lie", () => {
  const engine = create_agent_field(bytes);
  stage(engine);
  engine.renderAt(0);
  assert.equal(engine.exports.frame_kept(), 0);
  const first = current(engine);
  const second = frame(engine);
  assert.equal(second.kept, 8);
  same(second.words, first.words);
  // and the frame a tick later is the same frame: nothing moves
  engine.renderAt(600);
  const later = frame(engine);
  assert.equal(later.kept, 8);
  same(drawn(later.words), drawn(first.words));
});

test("an entity a track points at is written every frame, and it alone: every other record is the one the frame before wrote", () => {
  const engine = create_agent_field(bytes);
  const ids = stage(engine);
  assert.equal(engine.track({ id: 1, target: ids[2], property: "position", kind: "keys", keys: [[0, 3, 1, 0], [60, 3, 4, 0]], length: 60 }).lastError, 0);
  engine.renderAt(0);
  const first = frame(engine);
  engine.renderAt(30);
  const middle = frame(engine);
  assert.equal(middle.kept, 7);
  const before = drawn(first.words);
  const after = drawn(middle.words);
  for (const id of ids) {
    if (id === ids[2]) assert.notDeepEqual(after.get(id), before.get(id));
    else assert.deepEqual(after.get(id), before.get(id));
  }
  // the positions of the still ones are in the frame's words, and so are their keys
  for (const id of ids) {
    if (id !== ids[2]) assert.deepEqual(after.get(id).slice(0, RECORD), before.get(id).slice(0, RECORD));
  }
  same(middle.words, whole(engine));
});

test("a command that touches no entity keeps every record and changes the head alone; one that does writes them all", () => {
  const engine = create_agent_field(bytes);
  stage(engine);
  engine.renderAt(0);
  const before = frame(engine);
  // the camera, the light, the environment and the frame's size touch the head alone
  assert.equal(engine.camera([7, 5, 11], [0, 0.5, 0]).lastError, 0);
  let after = frame(engine);
  assert.equal(after.kept, 8);
  assert.deepEqual(drawn(after.words), drawn(before.words));
  assert.equal(engine.light([-6, 9, 4], 0xffe8c8).lastError, 0);
  assert.equal(engine.environment({ exposure: 1.25, ambientIntensity: 0.5 }).lastError, 0);
  assert.equal(engine.frameSize(640, 400).lastError, 0);
  after = frame(engine);
  assert.equal(after.kept, 8);
  same(after.words, whole(engine));
  // one entity moved: every record is written again, and from then on kept
  assert.equal(engine.move(engine.observe().entities[0].id, [0, 1, 0]).lastError, 0);
  after = frame(engine);
  assert.equal(after.kept, 0);
  assert.equal(frame(engine).kept, 8);
  same(frame(engine).words, whole(engine));
});

test("a record follows its entity in and out of the picture, and the others slide around it", () => {
  const engine = create_agent_field(bytes);
  engine.reset(23);
  for (let index = 0; index < 6; index += 1) {
    engine.spawn({ shape: "cube", position: [-3 + index * 1.2, 0.5, 0], scale: [0.4, 0.4, 0.4], color: 0x80c0ff });
  }
  // one that leaves: it starts in the picture and ends behind the camera, out of the shadow box
  assert.equal(engine.camera([0, 0, 6], [0, 0, 0]).lastError, 0);
  assert.equal(engine.light([-4, 8, 5], 0xfff1d6).lastError, 0);
  const wanderer = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.3, 0.3, 0.3], color: 0xff6f91 }).lastSpawned;
  assert.equal(engine.track({ id: 1, target: wanderer, property: "position", kind: "keys", keys: [[0, 0, 2, 0], [60, 12, 0, 9.5]], length: 60, mode: "pingpong" }).lastError, 0);
  let left = false;
  let drawnSeen = false;
  for (const tick of [0, 1, 2, 20, 40, 59, 60, 61, 62, 90, 119, 120, 121, 150]) {
    engine.renderAt(tick);
    const cached = frame(engine);
    same(cached.words, whole(engine));
    const plan = engine.renderPlan();
    const shown = plan.draws.some((draw) => draw.id === wanderer);
    left ||= plan.culled.some((draw) => draw.id === wanderer);
    drawnSeen ||= shown;
    // every still entity the frame draws is kept, through the shifts its neighbour's leaving causes
    assert.equal(cached.kept, plan.draws.length - (shown ? 1 : 0));
  }
  assert.ok(left && drawnSeen);
});

test("a revision's frame is dropped with it: after a rollback the frame is the one from before, word for word", () => {
  const engine = create_agent_field(bytes);
  const ids = stage(engine);
  engine.renderAt(0);
  frame(engine);
  const published = frame(engine).words;
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.move(ids[0], [0, 5, 0]).lastError, 0);
  assert.equal(engine.color(ids[1], 0xff0000).lastError, 0);
  let stagedFrame = frame(engine);
  assert.equal(stagedFrame.kept, 0);
  same(stagedFrame.words, whole(engine));
  assert.equal(engine.rollbackRevision(), 0);
  let after = frame(engine);
  assert.equal(after.kept, 0);
  same(after.words, published);
  // and then kept again
  assert.equal(frame(engine).kept, 8);
  // a published revision is the world now: its frame stays as it was
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.move(ids[0], [0, 5, 0]).lastError, 0);
  const stagedWords = frame(engine).words;
  assert.equal(engine.commitRevision().lastError, 0);
  after = frame(engine);
  // the head says the revision is published now; the records are the revision's own
  assert.equal(after.words[8], 0);
  assert.deepEqual(drawn(after.words), drawn(stagedWords));
  same(after.words, whole(engine));
});

test("an entity whose mesh is pushed through updateMesh is written again, and it alone; a baked or coloured one too", () => {
  const engine = create_agent_field(bytes);
  engine.reset(37);
  // a sheet of two triangles, eight floats a vertex, that lifts its middle in the middle
  const sheet = (height) => [
    -1, 0, -1, 0, 1, 0, 0, 0,
    1, 0, -1, 0, 1, 0, 1, 0,
    0, height, 0, 0, 1, 0, 0.5, 0.5,
    -1, 0, 1, 0, 1, 0, 0, 1,
    1, 0, 1, 0, 1, 0, 1, 1,
  ].flat();
  const mesh = engine.uploadMesh(sheet(0), [0, 1, 2, 2, 1, 4, 2, 4, 3, 2, 3, 0]);
  assert.equal(mesh.code, 0);
  const stills = [];
  for (let index = 0; index < 4; index += 1) {
    stills.push(engine.spawn({ shape: "orb", position: [-3 + index * 2, 1, 0], scale: [0.5, 0.5, 0.5], color: 0x55ddff }).lastSpawned);
  }
  const surface = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], scale: [2, 2, 2], color: 0x80c0ff }).lastSpawned;
  assert.equal(engine.camera([0, 5, 9], [0, 0, 0]).lastError, 0);
  engine.renderAt(0);
  frame(engine);
  let before = frame(engine);
  assert.equal(before.kept, 5);
  // the surface rises: its record is written again, the four orbs are kept
  assert.equal(engine.updateMesh(mesh.id, sheet(0.5)), 0);
  let after = frame(engine);
  assert.equal(after.kept, 4);
  same(after.words, whole(engine));
  // a record carries the mesh's id and not its content, so the words of the
  // surface's record are the same: what the mesh now is reaches the plan hash
  assert.notDeepEqual(after.words.slice(22, 24), before.words.slice(22, 24));
  for (const id of [...stills, surface]) assert.deepEqual(drawn(after.words).get(id), drawn(before.words).get(id));
  // the same mesh again, moved once more: kept from then on
  assert.equal(engine.updateMesh(mesh.id, sheet(0.75)), 0);
  assert.equal(frame(engine).kept, 4);
  assert.equal(frame(engine).kept, 5);
  // what a revision does to the mesh is told apart the same way
  assert.equal(engine.vertexColours(mesh.id, Array.from({ length: 5 }, () => [1, 0.5, 0.2]).flat()).lastError, 0);
  assert.equal(frame(engine).kept, 4);
  assert.equal(engine.bakeMesh(mesh.id, { curvature: true }).lastError, 0);
  assert.equal(frame(engine).kept, 4);
  assert.equal(frame(engine).kept, 5);
  same(frame(engine).words, whole(engine));
});

test("a frame laid out from another origin writes every record again, and keeps them from then on", () => {
  const engine = create_agent_field(bytes);
  engine.reset(29);
  // a scene four hundred units out, where the render origin follows the camera
  const at = (x, y, z) => [400 + x, y, 400 + z];
  for (let index = 0; index < 8; index += 1) {
    const angle = (index * Math.PI * 2) / 8;
    engine.spawn({ shape: "orb", position: at(Math.cos(angle) * 3, 1, Math.sin(angle) * 3), scale: [0.5, 0.5, 0.5], color: 0x55ddff });
  }
  assert.equal(engine.camera(at(8, 6, 10), at(0, 0.5, 0)).lastError, 0);
  assert.equal(engine.light(at(-4, 8, 5), 0xfff1d6).lastError, 0);
  engine.renderAt(0);
  let plan = engine.renderPlan();
  assert.equal(plan.entityCount, 8);
  assert.deepEqual([plan.origin.x, plan.origin.y, plan.origin.z], [408, 6, 410]);
  assert.equal(frame(engine).kept, 8);
  // the origin is the camera snapped to the unit grid: a camera that stays inside its cell lays the frame out the same way
  assert.equal(engine.camera(at(0.25, 5.6, 0.4), at(0, 0.5, 0)).lastError, 0);
  plan = engine.renderPlan();
  assert.deepEqual([plan.origin.x, plan.origin.y, plan.origin.z], [400, 6, 400]);
  assert.equal(engine.exports.frame_kept(), 0);
  assert.equal(frame(engine).kept, 8);
  // and one that crosses into the next cell does not
  assert.equal(engine.camera(at(1.25, 5.6, 0.4), at(0, 0.5, 0)).lastError, 0);
  plan = engine.renderPlan();
  assert.deepEqual([plan.origin.x, plan.origin.y, plan.origin.z], [401, 6, 400]);
  assert.equal(engine.exports.frame_kept(), 0);
  same(frame(engine).words, whole(engine));
  assert.equal(frame(engine).kept, 8);
});

test("the keys a plan's record carries are the bridge's own spelling of them, and the groups are built from those words", () => {
  const engine = create_agent_field(bytes);
  engine.reset(41);
  const texture = engine.uploadTexture({ width: 2, height: 2, pixels: [200, 120, 60, 255, 60, 120, 200, 255, 120, 200, 60, 255, 20, 20, 20, 255] });
  const normal = engine.uploadProceduralTexture({ kind: "woodNormal", width: 16, height: 16, seed: 3 });
  const mesh = engine.buildMesh({ kind: "sphere" });
  const plain = engine.spawn({ shape: "cube", position: [-2, 1, 0], scale: [0.5, 0.8, 0.5], rotation: [0.3, 0.5, 0], color: 0xffa94d }).lastSpawned;
  const twin = engine.spawn({ shape: "cube", position: [2, 1, 0], scale: [0.5, 0.8, 0.5], rotation: [0.3, 0.5, 0], color: 0xffa94d }).lastSpawned;
  const textured = engine.spawn({ shape: "orb", position: [0, 1, 2], color: 0xffffff }).lastSpawned;
  assert.equal(engine.texture(textured, texture.id).lastError, 0);
  assert.equal(engine.normalTexture(textured, normal.id).lastError, 0);
  assert.equal(engine.uvTransform(textured, { scale: { x: 2, y: 0.5 }, offset: { x: 0.25, y: 0.75 } }).lastError, 0);
  const smooth = engine.spawnMesh({ meshId: mesh.id, position: [0, 1, -2], scale: [0.6, 0.6, 0.6], color: 0x9cf27d }).lastSpawned;
  assert.equal(engine.material(smooth, { roughness: 0.2, metallic: 0.8, clearcoat: 0.5 }).lastError, 0);
  assert.equal(engine.camera([0, 4, 9], [0, 1, 0]).lastError, 0);
  for (const tick of [0, 1]) {
    const plan = engine.renderAt(tick);
    const words = new Int32Array(plan.words.buffer, plan.words.byteOffset, plan.words.length);
    assert.equal(words.length, HEADER + 4 * RECORD);
    for (let index = 0; index < 4; index += 1) {
      const base = HEADER + index * RECORD;
      const expected = Array.from(record_keys(plan.words, base), Number);
      assert.deepEqual(Array.from(words.slice(base + ABI.entityWords, base + RECORD)), expected, `record ${index}`);
      const draw = plan.draws[index];
      assert.deepEqual([draw.groupKeyLo, draw.groupKeyHi, draw.matrixHashLo, draw.matrixHashHi], expected);
    }
    // the two cubes shade alike and share a group; each of the others is on its own
    const groups = build_instance_groups(plan);
    assert.equal(groups.length, 3);
    const shared = groups.find((group) => group.count === 2);
    assert.deepEqual(shared.draws.map((draw) => draw.id).sort(), [plain, twin].sort());
    const keys = new Set(groups.map((group) => group.key));
    assert.equal(keys.size, 3);
  }
});

test("emitters and lamps stand still like anything else; a skinned mesh is written every frame", () => {
  const engine = create_agent_field(bytes);
  engine.reset(43);
  const bone = engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.2, 0.2, 0.2], color: 0xffffff }).lastSpawned;
  const skinned = engine.buildMesh({ kind: "box", width: 2, height: 0.2, depth: 0.2 });
  assert.equal(engine.skin(skinned.id, { bones: [bone], indices: new Array(skinned.vertexCount * 4).fill(0), weights: Array.from({ length: skinned.vertexCount * 4 }, (_, index) => (index % 4 === 0 ? 1 : 0)) }).lastError, 0);
  assert.equal(engine.spawnMesh({ meshId: skinned.id, position: [0, 1, 0], color: 0xffa94d }).lastError, 0);
  const holder = engine.spawn({ shape: "orb", position: [2, 3, 0], scale: [0.1, 0.1, 0.1], color: 0xffffcc }).lastSpawned;
  assert.equal(engine.lamp({ target: holder, color: 0xffe0b0, intensity: 2 }).lastError, 0);
  const nozzle = engine.spawn({ shape: "orb", position: [-2, 1, 0], scale: [0.2, 0.2, 0.2], color: 0x8080ff }).lastSpawned;
  assert.equal(engine.emitter({ target: nozzle, count: 24, speed: 2, spread: 0.3, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 5, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 }).lastError, 0);
  assert.equal(engine.camera([0, 4, 9], [0, 1, 0]).lastError, 0);
  engine.renderAt(0);
  frame(engine);
  for (const tick of [10, 25, 40]) {
    engine.renderAt(tick);
    const cached = frame(engine);
    // the bone, the lamp holder and the nozzle are kept; the skinned draw is written
    assert.equal(cached.kept, 3);
    same(cached.words, whole(engine));
    assert.ok(engine.renderPlan().draws.find((draw) => draw.id === nozzle).particleCount > 0);
  }
});

// The evidence that the cache changes nothing: a seeded log of commands, run
// on two engines at once, one with the cache and one with every record written
// whole. After every command and every change of tick the plan's words are
// compared, and so is what the bridge makes of them on the path the page takes
test("the same log of commands gives the same plan with the cache on and with every record written whole, step after step", () => {
  let state = 0x51ed270b;
  const random = () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let value = state;
    value = Math.imul(value ^ (value >>> 15), value | 1);
    value ^= value + Math.imul(value ^ (value >>> 7), value | 61);
    return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
  };
  const pick = (list) => list[Math.floor(random() * list.length)];
  const between = (low, high) => low + random() * (high - low);
  const place = (span) => [between(-span, span), between(-span, span), between(-span, span)];
  const cached = create_agent_field(bytes);
  const plain = create_agent_field(bytes);
  plain.exports.frame_cache(0);
  const engines = [cached, plain];
  const ids = [];
  const meshes = [];
  const skinned = [];
  const textures = [];
  const tracks = new Set();
  const emitters = new Set();
  const fields = new Set();
  const lamps = new Set();
  const applied = {};
  const refused = {};
  let tick = 0;
  let staged = false;
  let carrier = 0;
  let matter = false;
  let kept = 0;
  let keptFrames = 0;
  let frames = 0;
  const both = (name, run) => {
    // the random choices a command makes are made once: both engines run it
    // from the same state of the generator
    const saved = state;
    const results = engines.map((engine) => {
      state = saved;
      return run(engine);
    });
    state = saved;
    applied[name] = (applied[name] ?? 0) + 1;
    const code = results.reduce((worst, result) => {
      const value = result && typeof result === "object" ? (result.lastError ?? result.code ?? 0) : result;
      return Math.min(worst, Number(value) || 0);
    }, 0);
    if (code < 0) refused[name] = (refused[name] ?? 0) + 1;
    return results[0];
  };
  const any = () => pick(ids);
  const shape = (engine) => {
    const plan = engine.renderPlan();
    return [
      plan.hashHex,
      plan.draws.map((draw) => `${draw.id}:${draw.groupKeyLo}:${draw.groupKeyHi}:${draw.matrixHashLo}:${draw.matrixHashHi}`).join("|"),
      plan.culled.map((draw) => `${draw.id}:${draw.position.x},${draw.position.y},${draw.position.z}`).join("|"),
      build_instance_groups(plan).map((group) => `${group.key}:${group.count}:${group.snapshotHash}`).sort().join("|"),
      plan.triangles,
      JSON.stringify(plan.shadowBox),
    ].join("#");
  };
  const check = (label) => {
    const words = engines.map((engine) => {
      assert.equal(engine.exports.render(), 0, label);
      return new Int32Array(engine.exports.memory.buffer, engine.exports.plan_address(), engine.exports.plan_length() / 4).slice();
    });
    assert.equal(words[0].length, words[1].length, label);
    for (let index = 0; index < words[0].length; index += 1) {
      assert.equal(words[0][index], words[1][index], `${label}: word ${index}`);
    }
    assert.equal(shape(cached), shape(plain), label);
    assert.equal(plain.exports.frame_kept(), 0, label);
    frames += 1;
    if (cached.exports.frame_kept() > 0) keptFrames += 1;
    kept += cached.exports.frame_kept();
  };
  const seek = (next) => {
    tick = Math.max(0, next);
    both("renderAt", (engine) => engine.renderAt(tick));
  };
  const still = (result, id) => {
    if (result.lastError === 0) ids.push(id);
  };
  const freeTrack = () => {
    for (let id = 1; id <= 64; id += 1) if (!tracks.has(id)) return id;
    return 0;
  };
  const spawn = () => {
    const position = place(10);
    const scale = [between(0.2, 1.5), between(0.2, 1.5), between(0.2, 1.5)];
    const rotation = [between(-1, 1), between(-1, 1), between(-1, 1)];
    const color = Math.floor(random() * 0xffffff);
    const parent = ids.length > 0 && random() < 0.25 ? any() : 0;
    const hidden = random() < 0.06;
    const result = both("spawn", (engine) => engine.spawn({ shape: pick(["cube", "orb", "torus", "cylinder"]), position, scale, rotation, color }));
    still(result, result.lastSpawned);
    if (result.lastError !== 0) return;
    if (parent) both("parent", (engine) => engine.parent(result.lastSpawned, parent));
    if (hidden) both("opacityMode", (engine) => engine.opacityMode(result.lastSpawned, "hidden"));
  };
  const show = (mesh, scale) => {
    const result = both("spawnMesh", (engine) => engine.spawnMesh({ meshId: mesh.id, position: place(8), scale, color: Math.floor(random() * 0xffffff) }));
    still(result, result.lastSpawned);
    if (result.lastError === 0 && textures.length > 0 && random() < 0.5) {
      const texture = pick(textures);
      both("texture", (engine) => engine.texture(result.lastSpawned, texture));
      both("normalTexture", (engine) => engine.normalTexture(result.lastSpawned, texture));
    }
  };
  const keys = (property) => ({
    position: () => [[0, ...place(3)], [60, ...place(3)]],
    rotation: () => [[0, ...place(1)], [60, ...place(1)]],
    scale: () => [[0, 1, 1, 1], [60, between(0.5, 2), between(0.5, 2), between(0.5, 2)]],
    opacity: () => [[0, 1, 0, 0], [60, 0.3, 0, 0]],
    emissive: () => [[0, 0.1, 0, 0], [60, 0.9, 0, 0]],
    roughness: () => [[0, 0.1, 0, 0], [60, 0.9, 0, 0]],
    uvOffset: () => [[0, 0, 0, 0], [60, random(), random(), 0]],
    color: () => [[0, 1, 0.5, 0.2], [60, 0.2, 0.5, 1]],
    cameraTarget: () => [[0, 0, 0, 0], [60, between(-2, 2), 0, between(-2, 2)]],
    cameraPosition: () => [[0, between(-6, 6), between(1, 7), between(4, 10)], [60, between(-6, 6), between(1, 7), between(-4, 4)]],
    lightPosition: () => [[0, between(-6, 6), between(4, 9), between(2, 8)], [60, between(-6, 6), between(4, 9), between(-8, -2)]],
  })[property]();
  const track = () => {
    const id = freeTrack();
    if (!id || ids.length === 0) return;
    const world = random() < 0.2;
    const kind = pick(["keys", "keys", "orbit", "spring", "noise"]);
    const length = pick([60, 120, 240]);
    const mode = pick(["clamp", "loop", "pingpong"]);
    const vectors = ["position", "rotation", "scale", "uvOffset"];
    const base = (property) => (property === "scale" ? [1, 1, 1] : [0, 0, 0]);
    let spec;
    if (world) {
      const property = pick(["cameraPosition", "cameraTarget", "lightPosition"]);
      spec = kind === "orbit" && property === "cameraPosition"
        ? { id, target: 0, property, kind, centre: [0, 1, 0], radii: [between(3, 9), between(3, 9)], period: length, phase: Math.floor(random() * length), mode }
        : { id, target: 0, property, kind: "keys", keys: keys(property), length, mode };
    } else {
      const target = any();
      const property = pick(["position", "position", "position", "rotation", "scale", "opacity", "emissive", "uvOffset", "roughness", "color"]);
      if (kind === "orbit" && property === "position") {
        spec = { id, target, property, kind, centre: [0, 1, 0], radii: [between(1, 5), between(1, 5)], period: length, phase: Math.floor(random() * length), mode };
      } else if (kind === "spring" && vectors.includes(property)) {
        spec = { id, target, property, kind, from: base(property), to: property === "scale" ? [between(0.5, 2), 1, 1] : place(2), omega: between(0.5, 4), damping: between(0.2, 2), length, mode };
      } else if (kind === "noise" && vectors.includes(property)) {
        spec = { id, target, property, kind, base: base(property), amplitude: property === "scale" ? [0.3, 0, 0] : [between(0.1, 1.5), between(0.1, 1.5), between(0.1, 1.5)], frequency: between(0.05, 1), octaves: 1 + Math.floor(random() * 3), seed: Math.floor(random() * 1000), length, mode };
      } else {
        spec = { id, target, property, kind: "keys", keys: keys(property), length, mode };
        if ((property === "position" || property === "rotation") && random() < 0.25) spec.relative = true;
      }
    }
    if (both("track", (engine) => engine.track(spec)).lastError === 0) tracks.add(id);
  };
  const upload = (vertices, indices, scale) => {
    const mesh = both("uploadMesh", (engine) => engine.uploadMesh(vertices, indices));
    if (mesh.code === 0) {
      meshes.push({ id: mesh.id, count: vertices.length / 8 });
      show({ id: mesh.id }, scale);
    }
  };
  const sheet = (height) => [-1, 0, -1, 0, 1, 0, 0, 0, 1, 0, -1, 0, 1, 0, 1, 0, 0, height, 0, 0, 1, 0, 0.5, 0.5, -1, 0, 1, 0, 1, 0, 0, 1, 1, 0, 1, 0, 1, 0, 1, 1];
  const build = () => {
    const kind = pick(["box", "sphere", "cylinder", "torus", "grid", "tube"]);
    const spec = { kind };
    if (kind === "grid") {
      spec.columns = 9;
      spec.rows = 9;
    }
    if (kind === "tube") spec.path = [[0, 0, 0], [0.5, 0.3, 0], [1, 0, 0.4]];
    const mesh = both("buildMesh", (engine) => engine.buildMesh(spec));
    if (mesh.code === 0) {
      meshes.push({ id: mesh.id, count: mesh.vertexCount });
      show(mesh, [between(0.3, 1.2), between(0.3, 1.2), between(0.3, 1.2)]);
    }
  };
  const texture = () => {
    const procedural = random() < 0.5;
    const result = both("texture", (engine) => (procedural
      ? engine.uploadProceduralTexture({ kind: random() < 0.5 ? "wood" : "woodNormal", width: 16, height: 16, seed: Math.floor(random() * 50) })
      : engine.uploadTexture({ width: 4, height: 4, pixels: Array.from({ length: 64 }, () => Math.floor(random() * 256)) })));
    if (result.code === 0 && result.id) textures.push(result.id);
  };
  const reset = (value) => {
    both("reset", (engine) => engine.reset(value));
    both("worldBudget", (engine) => engine.worldBudget({ entities: 1024 }));
    ids.length = 0;
    meshes.length = 0;
    skinned.length = 0;
    textures.length = 0;
    tracks.clear();
    emitters.clear();
    fields.clear();
    lamps.clear();
    carrier = 0;
    matter = false;
  };
  const take = (set) => {
    const id = pick([...set]);
    return [id, (name, run) => {
      if (both(name, run).lastError === 0) set.delete(id);
    }];
  };
  const ops = [
    [10, spawn],
    [4, () => { if (meshes.length && ids.length < 700) show(pick(meshes), [between(0.3, 1.2), between(0.3, 1.2), between(0.3, 1.2)]); }],
    [6, () => ids.length && both("move", (engine) => engine.move(any(), place(10)))],
    [2, () => ids.length && both("scale", (engine) => engine.scale(any(), [between(0.2, 2), between(0.2, 2), between(0.2, 2)]))],
    [2, () => ids.length && both("rotate", (engine) => engine.rotate(any(), [between(-3, 3), between(-3, 3), between(-3, 3)]))],
    [2, () => ids.length && both("material", (engine) => engine.material(any(), { roughness: random(), metallic: random(), transmission: random() < 0.2 ? 0.5 : 0, clearcoat: random() < 0.3 ? 0.4 : 0 }))],
    [1, () => ids.length && both("color", (engine) => engine.color(any(), Math.floor(random() * 0xffffff)))],
    [1, () => ids.length && both("uvTransform", (engine) => engine.uvTransform(any(), { scale: { x: between(0.5, 3), y: between(0.5, 3) }, offset: { x: random(), y: random() } }))],
    [8, () => {
      // a camera near the scene, and one far out, where the render origin follows it
      const far = random() < 0.2;
      const centre = far ? [between(-400, 400), between(-20, 40), between(-400, 400)] : [between(-12, 12), between(0.5, 9), between(-12, 12)];
      const target = far ? [centre[0] + between(-6, 6), centre[1] + between(-4, 1), centre[2] + between(-6, 6)] : place(4);
      both("camera", (engine) => engine.camera(centre, target));
      if (random() < 0.2) both("cameraFocal", (engine) => engine.cameraFocal(centre, target, between(0.6, 2.5)));
    }],
    [2, () => both("light", (engine) => engine.light(place(9), 0xffffff))],
    [2, () => both("environment", (engine) => engine.environment(random() < 0.5 ? { ambientIntensity: random(), exposure: between(0.5, 2) } : { shadowSoftness: random() < 0.5 ? 0 : random(), ssrStrength: random() < 0.7 ? 0 : 0.5, aoStrength: random() < 0.7 ? 0 : 0.5 }))],
    [7, track],
    [1, () => { if (tracks.size) { const [id, clear] = take(tracks); clear("clearTrack", (engine) => engine.clearTrack(id)); } }],
    [1, () => {
      if (ids.length < 20) return;
      const index = Math.floor(random() * ids.length);
      if (both("delete", (engine) => engine.delete(ids[index])).lastError === 0) ids.splice(index, 1);
    }],
    [2, () => {
      if (!ids.length) return;
      const target = any();
      if (both("emitter", (engine) => engine.emitter({ target, count: 4 + Math.floor(random() * 24), speed: between(0, 3), spread: between(0, 0.5), tilt: between(0, 0.3), gravity: between(0, 2), life: 30, period: 60, seed: Math.floor(random() * 100), floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0, collide: random() < 0.25 })).lastError === 0) emitters.add(target);
    }],
    [0.5, () => { if (emitters.size) { const [id, clear] = take(emitters); clear("clearEmitter", (engine) => engine.clearEmitter(id)); } }],
    [1, () => {
      const free = [...emitters].filter((id) => !fields.has(id));
      if (!free.length || fields.size >= 2) return;
      const target = pick(free);
      if (both("scatter", (engine) => engine.scatter({ target, resolution: 4, iterations: 0, diffusivity: 0.5 })).lastError === 0) fields.add(target);
    }],
    [0.5, () => { if (fields.size) { const [id, clear] = take(fields); clear("clearScatter", (engine) => engine.clearScatter(id)); } }],
    [1, () => { if (!ids.length) return; const target = any(); if (both("lamp", (engine) => engine.lamp({ target, color: 0xffe0b0, intensity: between(0.5, 3) })).lastError === 0) lamps.add(target); }],
    [0.5, () => { if (lamps.size) { const [id, clear] = take(lamps); clear("clearLamp", (engine) => engine.clearLamp(id)); } }],
    [2, build],
    [1, () => upload(sheet(0), [0, 1, 2, 2, 1, 4, 2, 4, 3, 2, 3, 0], [1, 1, 1])],
    // a surface pushed on every call: the sheet is uploaded for that, five vertices of eight floats
    [3, () => { const sheetMesh = meshes.find((mesh) => mesh.count === 5 && !skinned.includes(mesh.id)); if (sheetMesh) both("updateMesh", (engine) => engine.updateMesh(sheetMesh.id, sheet(Math.sin(tick * 0.05) * 0.5))); }],
    [0.7, () => meshes.length && both("bakeMesh", (engine) => engine.bakeMesh(pick(meshes).id, { curvature: true, thickness: true }))],
    [0.7, () => {
      if (!meshes.length || ids.length < 4) return;
      const mesh = pick(meshes);
      const bones = ids.slice(0, 2 + Math.floor(random() * 3));
      const words = mesh.count * 4;
      if (both("skin", (engine) => engine.skin(mesh.id, { bones, indices: new Array(words).fill(0), weights: Array.from({ length: words }, (_, index) => (index % 4 === 0 ? 1 : 0)) })).lastError === 0 && !skinned.includes(mesh.id)) skinned.push(mesh.id);
    }],
    [0.3, () => { if (skinned.length) { const index = Math.floor(random() * skinned.length); if (both("clearSkin", (engine) => engine.clearSkin(skinned[index])).lastError === 0) skinned.splice(index, 1); } }],
    [1.5, texture],
    [0.5, () => both("frameSize", (engine) => engine.frameSize(pick([320, 768, 1024]), pick([240, 480, 540])))],
    [2, () => {
      if (staged || both("beginRevision", (engine) => engine.beginRevision()) !== 0) return;
      staged = true;
      for (let index = 0; index < 1 + Math.floor(random() * 4); index += 1) run(true);
      if (random() < 0.5) {
        both("commitRevision", (engine) => engine.commitRevision());
      } else {
        both("rollbackRevision", (engine) => engine.rollbackRevision());
        ids.length = 0;
        for (const entity of cached.observe().entities) ids.push(entity.id);
      }
      staged = false;
    }],
    [0.6, () => { if (!ids.length) return; const target = any(); if (both("spaceTime", (engine) => engine.spaceTime({ target, radius: 0.5, extent: 8 })).lastError === 0) carrier = target; }],
    [0.6, () => { if (carrier && !matter && both("celestial", (engine) => engine.celestial({ target: carrier, inner: 3, outer: 9, temperature: 5500, brightness: 1, timeScale: 1, loop: 0, turbulence: 1 })).lastError === 0) matter = true; }],
    [0.3, () => { if (matter && both("clearCelestial", (engine) => engine.clearCelestial(carrier)).lastError === 0) matter = false; }],
    [0.3, () => { if (carrier && !matter && both("clearSpaceTime", (engine) => engine.clearSpaceTime(carrier)).lastError === 0) carrier = 0; }],
    [0.5, () => ids.length && both("collider", (engine) => engine.collider({ target: any(), kind: "box", isStatic: random() < 0.5 }))],
    [0.3, () => both("anchor", (engine) => engine.anchor(place(30)))],
    [0.3, () => both("worldBudget", (engine) => engine.worldBudget({ entities: pick([256, 1024, 4096]) }))],
  ];
  const total = ops.reduce((sum, op) => sum + op[0], 0);
  const run = (inner = false) => {
    let roll = random() * total;
    let op = ops[0];
    for (const candidate of ops) {
      roll -= candidate[0];
      if (roll <= 0) {
        op = candidate;
        break;
      }
    }
    op[1]();
    if (inner) return;
    if (random() < 0.7) seek(tick + pick([0, 1, 1, 2, 5, 13, 40]));
    check("after a command");
  };
  // meshes and a texture for the log to draw, upload again and skin
  const furnish = () => {
    upload(sheet(0), [0, 1, 2, 2, 1, 4, 2, 4, 3, 2, 3, 0], [2, 2, 2]);
    build();
    texture();
  };
  reset(5);
  for (let index = 0; index < 160; index += 1) spawn();
  furnish();
  both("camera", (engine) => engine.camera([9, 7, 11], [0, 1, 0]));
  both("light", (engine) => engine.light([-5, 9, 6], 0xfff1d6));
  seek(0);
  check("the opening scene");
  seek(1);
  check("the opening scene, a tick later");
  const tour = (name, run) => {
    const result = both(name, run);
    assert.equal(typeof result === "number" ? result : result.lastError, 0, name);
    seek(tick + 7);
    check(name);
  };
  // every kind of change once, in the open: what the random log below may or
  // may not come across
  const pickOf = () => pick(ids);
  const nozzle = both("spawn", (engine) => engine.spawn({ shape: "orb", position: [-2, 1, 2], scale: [0.2, 0.2, 0.2], color: 0x8080ff })).lastSpawned;
  ids.push(nozzle);
  tour("emitter", (engine) => engine.emitter({ target: nozzle, count: 24, speed: 2, spread: 0.3, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 5, floor: -16, trail: 2, burst: 0, stretch: 0, phase: 0 }));
  emitters.add(nozzle);
  tour("scatter", (engine) => engine.scatter({ target: nozzle, resolution: 4, iterations: 2, diffusivity: 0.5 }));
  fields.add(nozzle);
  const holder = pickOf();
  tour("lamp", (engine) => engine.lamp({ target: holder, color: 0xffe0b0, intensity: 2 }));
  lamps.add(holder);
  tour("collider", (engine) => engine.collider({ target: pickOf(), kind: "box", isStatic: true }));
  const [sheetMesh] = meshes.filter((mesh) => mesh.count === 5);
  const bones = ids.slice(0, 2);
  tour("skin", (engine) => engine.skin(sheetMesh.id, { bones, indices: new Array(20).fill(0), weights: Array.from({ length: 20 }, (_, index) => (index % 4 === 0 ? 1 : 0)) }));
  skinned.push(sheetMesh.id);
  tour("track", (engine) => engine.track({ id: 1, target: bones[0], property: "rotation", kind: "keys", keys: [[0, 0, 0, 0], [60, 0, 1, 0]], length: 60 }));
  tracks.add(1);
  tour("clearSkin", (engine) => engine.clearSkin(sheetMesh.id));
  skinned.length = 0;
  tour("updateMesh", (engine) => engine.updateMesh(sheetMesh.id, sheet(0.4)));
  tour("bakeMesh", (engine) => engine.bakeMesh(sheetMesh.id, { curvature: true }));
  tour("vertexColours", (engine) => engine.vertexColours(sheetMesh.id, Array.from({ length: 5 }, () => [1, 0.5, 0.2]).flat()));
  const carrierId = pickOf();
  tour("spaceTime", (engine) => engine.spaceTime({ target: carrierId, radius: 0.5, extent: 8 }));
  carrier = carrierId;
  tour("celestial", (engine) => engine.celestial({ target: carrierId, inner: 3, outer: 9, temperature: 5500, brightness: 1, timeScale: 1, loop: 0, turbulence: 1 }));
  matter = true;
  tour("anchor", (engine) => engine.anchor([2, 0, 1]));
  tour("worldBudget", (engine) => engine.worldBudget({ entities: 4096 }));
  tour("frameSize", (engine) => engine.frameSize(1024, 540));
  tour("cameraFocal", (engine) => engine.cameraFocal([9, 7, 11], [0, 1, 0], 2));
  tour("beginRevision", (engine) => engine.beginRevision());
  staged = true;
  tour("move", (engine) => engine.move(pickOf(), [0, 4, 0]));
  tour("commitRevision", (engine) => engine.commitRevision());
  staged = false;
  tour("beginRevision", (engine) => engine.beginRevision());
  staged = true;
  // one nothing hangs from: an emitter, a lamp or a track keeps its entity busy
  const victim = ids.find((id) => !emitters.has(id) && !lamps.has(id) && !bones.includes(id));
  ids.splice(ids.indexOf(victim), 1);
  tour("delete", (engine) => engine.delete(victim));
  tour("rollbackRevision", (engine) => engine.rollbackRevision());
  ids.push(...cached.observe().entities.map((entity) => entity.id).filter((id) => !ids.includes(id)));
  staged = false;
  tour("clearCelestial", (engine) => engine.clearCelestial(carrier));
  matter = false;
  tour("clearSpaceTime", (engine) => engine.clearSpaceTime(carrier));
  carrier = 0;
  tour("clearScatter", (engine) => engine.clearScatter(nozzle));
  fields.delete(nozzle);
  tour("clearEmitter", (engine) => engine.clearEmitter(nozzle));
  emitters.delete(nozzle);
  tour("clearLamp", (engine) => engine.clearLamp(holder));
  lamps.delete(holder);
  tour("clearTrack", (engine) => engine.clearTrack(1));
  tracks.delete(1);
  seek(200);
  check("two hundred ticks on");
  for (let index = 0; index < 300; index += 1) {
    run();
    if (random() < 0.04) {
      reset(50 + index);
      for (let count = 0; count < 120; count += 1) spawn();
      furnish();
      check("after a reset");
    }
  }
  // the log kept records in most frames, and what it asked was mostly accepted
  assert.ok(frames > 150 && keptFrames > frames * 0.6, `${frames} frames, ${keptFrames} keeping records`);
  assert.ok(kept / keptFrames > 30);
  for (const name of ["spawn", "spawnMesh", "move", "camera", "track"]) assert.ok(applied[name] > (refused[name] ?? 0), `${name} was never accepted: ${refused[name] ?? 0} of ${applied[name] ?? 0}`);
});
