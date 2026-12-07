import test from "node:test";
import assert from "node:assert/strict";
import { build_instance_groups,
  build_render_graph, create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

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
  assert.equal(first.version, 2);
  assert.deepEqual(first.passes.map((pass) => pass.kind), ["shadow", "color"]);
  assert.equal(first.passes.reduce((sum, pass) => sum + pass.drawCount, 0), 32);
  assert.notEqual(first.hashHex, build_render_graph({ ...plan, selectedId: 16 }).hashHex);
});

test("a shadow pass per lamp joins the graph only while lamp shadows are on", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const first = engine.spawn({ shape: "orb", position: [1, 1.2, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
  const second = engine.spawn({ shape: "orb", position: [-1, 1.2, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
  engine.lamp({ target: first, color: 0xffffff, intensity: 1 });
  engine.lamp({ target: second, color: 0xffc080, intensity: 0.5 });
  const off = build_render_graph(engine.renderPlan());
  assert.deepEqual(off.passes.map((pass) => pass.kind), ["shadow", "color"]);
  engine.environment({ lampShadows: 1 });
  const on = build_render_graph(engine.renderPlan());
  assert.deepEqual(on.passes.map((pass) => pass.name), ["shadow", "lampShadow0", "lampShadow1", "color"]);
  assert.deepEqual(on.passes.filter((pass) => pass.kind === "lampShadow").map((pass) => pass.lamp), [0, 1]);
  for (const pass of on.passes.filter((entry) => entry.kind === "lampShadow")) {
    assert.deepEqual([pass.drawCount, pass.sampleCount, pass.loadOp, pass.storeOp, pass.attachments], [on.drawCount, 1, "clear", "store", "depth"]);
  }
  assert.notEqual(on.hashHex, off.hashHex);
  // a scene without lamps gains nothing from the switch
  engine.clearLamp(first);
  engine.clearLamp(second);
  assert.deepEqual(build_render_graph(engine.renderPlan()).passes.map((pass) => pass.kind), ["shadow", "color"]);
});

test("a field's own shadow pass joins the graph only while a field casts", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const source = engine.spawn({ shape: "orb", position: [0, 1.2, 0], scale: [0.02, 0.02, 0.02] }).lastSpawned;
  engine.emitter({ target: source, count: 16, speed: 0, spread: 0, tilt: Math.PI, gravity: 0, life: 40, period: 40, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
  const field = { target: source, resolution: 16, iterations: 4, diffusivity: 1, centre: [0, 1.2, 0], halfExtent: [1.5, 1.5, 1.5], extinction: 3, emission: 1 };
  const plain = build_render_graph(engine.renderPlan());
  assert.deepEqual(plain.passes.map((pass) => pass.kind), ["shadow", "color"]);
  assert.equal(engine.scatter(field).lastError, 0);
  // a field that casts nothing leaves the graph as it was
  assert.deepEqual(build_render_graph(engine.renderPlan()).passes.map((pass) => pass.kind), ["shadow", "color"]);
  assert.equal(engine.scatter({ ...field, castShadow: 1 }).lastError, 0);
  const on = build_render_graph(engine.renderPlan());
  assert.deepEqual(on.passes.map((pass) => pass.name), ["shadow", "fieldShadow", "color"]);
  const pass = on.passes[1];
  assert.deepEqual([pass.kind, pass.drawCount, pass.sampleCount, pass.loadOp, pass.storeOp, pass.attachments], ["fieldShadow", 1, 1, "clear", "store", "color"]);
  assert.notEqual(on.hashHex, plain.hashHex);
  // the knob back at 0 takes the pass away again
  assert.equal(engine.scatter({ ...field, castShadow: 0 }).lastError, 0);
  assert.deepEqual(build_render_graph(engine.renderPlan()).passes.map((pass) => pass.kind), ["shadow", "color"]);
});

test("a scene probe pass joins the graph only where a structure stands and the scene has something to show behind it", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  // the carrier is a pose: hidden, it is no draw, so a structure on its own probes nothing
  const body = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
  assert.equal(engine.opacityMode(body, "hidden").lastError, 0);
  assert.deepEqual(build_render_graph(engine.renderPlan()).passes.map((pass) => pass.kind), ["shadow", "color"]);
  assert.equal(engine.spaceTime({ target: body, radius: 0.5 }).lastError, 0);
  const bare = build_render_graph(engine.renderPlan());
  assert.deepEqual(bare.passes.map((pass) => pass.kind), ["shadow", "color"]);
  const rod = engine.spawn({ shape: "cube", position: [0, 0, -6], scale: [0.09, 2.4, 0.09] }).lastSpawned;
  engine.material(rod, { emissive: 2.5 });
  const probed = build_render_graph(engine.renderPlan());
  assert.deepEqual(probed.passes.map((pass) => pass.name), ["shadow", "probe", "color"]);
  // six faces of the one draw, one sample, its own colour and depth
  const pass = probed.passes[1];
  assert.deepEqual([pass.kind, pass.drawCount, pass.sampleCount, pass.loadOp, pass.storeOp, pass.attachments], ["probe", 6, 1, "clear", "store", "color+depth"]);
  assert.notEqual(probed.hashHex, bare.hashHex);
  // a scene without the structure keeps the graph it had
  assert.equal(engine.clearSpaceTime(body).lastError, 0);
  assert.deepEqual(build_render_graph(engine.renderPlan()).passes.map((pass) => pass.kind), ["shadow", "color"]);
});

test("instance groups track per-group snapshot hashes so static groups stay untouched", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const moving = engine.spawn({ shape: "cube", position: [-1, 0, 0], color: 0xff4040 }).lastSpawned;
  engine.spawn({ shape: "orb", position: [1, 0, 0], color: 0x4080ff });
  const tracked = engine.track({
    id: 1,
    target: moving,
    property: "position",
    kind: "keys",
    length: 60,
    keys: [[0, -1, 0, 0], [60, 1, 0, 0]],
  });
  assert.equal(tracked.lastError, 0);
  const at0 = build_instance_groups(engine.renderAt(0));
  const at30 = build_instance_groups(engine.renderAt(30));
  const hashOf = (groups, shape) => groups.find((group) => group.first.shape === shape).snapshotHash;
  assert.notEqual(hashOf(at0, 0), hashOf(at30, 0));
  assert.equal(hashOf(at0, 1), hashOf(at30, 1));
});

test("two draws share a group exactly when every word that decides how they are shaded is equal", () => {
  // the key is mixed by the wasm host while it writes a record (record_key: the same two 32-bit words the
  // bridge mixes for an observation's record, plan_group_key) and carried in the plan's own words: this list,
  // which varies each field through a command, is what says the words it mixes are the ones that matter
  const matte = { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
  const upload = (engine) => engine.uploadTexture({ width: 4, height: 4, pixels: new Uint8Array(64).fill(200), wrap: 1, filter: 1 }).id;
  const twins = (engine) => {
    engine.reset(1);
    return [engine.spawn({ shape: "cube", position: [-1, 0, 0] }).lastSpawned, engine.spawn({ shape: "cube", position: [1, 0, 0] }).lastSpawned];
  };
  const code = (result) => (typeof result === "number" ? result : (result.lastError ?? result.code ?? 0));
  const build = (vary) => {
    const engine = create_agent_field(bytes);
    const [a, b] = twins(engine);
    assert.ok(code(vary(engine, a, b)) >= 0, "the variation itself was refused");
    return build_instance_groups(engine.renderPlan());
  };
  const same = build(() => 0);
  assert.deepEqual([same.length, same[0].count], [1, 2]);
  const counts = (groups) => [groups.length, ...groups.map((group) => group.count)];
  const apart = [
    ["colour", (e, a, b) => e.color(b, 0xff0000)],
    ["metallic", (e, a, b) => e.material(b, { ...matte, metallic: 0.25 })],
    ["roughness", (e, a, b) => e.material(b, { ...matte, roughness: 0.75 })],
    ["emissive", (e, a, b) => e.material(b, { ...matte, emissive: 0.5 })],
    ["pattern", (e, a, b) => e.material(b, { ...matte, pattern: 1 })],
    ["pattern scale", (e, a, b) => e.material(b, { ...matte, patternScale: 2 })],
    ["clearcoat", (e, a, b) => e.material(b, { ...matte, clearcoat: 0.5 })],
    ["material scatter", (e, a, b) => e.material(b, { ...matte, scatter: 0.5 })],
    ["opacity", (e, a, b) => e.opacity(b, 0.5)],
    ["transmission", (e, a, b) => e.transmission(b, 0.5)],
    ["absorption", (e, a, b) => e.absorption(b, 0.5)],
    ["specular", (e, a, b) => e.specular(b, 0.5)],
    ["opacity mode", (e, a, b) => e.opacityMode(b, "cutout")],
    ["height scale", (e, a, b) => e.heightScale(b, 0.2)],
    ["uv scale", (e, a, b) => e.uvTransform(b, { scale: [2, 1], offset: [0, 0] })],
    ["uv offset", (e, a, b) => e.uvTransform(b, { scale: [1, 1], offset: [0.25, 0] })],
    ["colour texture", (e, a, b) => e.texture(b, upload(e))],
    ["normal texture", (e, a, b) => e.normalTexture(b, upload(e))],
    ["roughness texture", (e, a, b) => e.roughnessTexture(b, upload(e))],
    ["emissive texture", (e, a, b) => e.emissiveTexture(b, upload(e))],
    ["metallic texture", (e, a, b) => e.metallicTexture(b, upload(e))],
    ["occlusion texture", (e, a, b) => e.aoTexture(b, upload(e))],
    ["height texture", (e, a, b) => e.heightTexture(b, upload(e))],
  ];
  for (const [name, vary] of apart) assert.deepEqual(counts(build(vary)), [2, 1, 1], name);
  // the shape, the mesh and a palette run of one's own
  const shapes = create_agent_field(bytes);
  shapes.spawn({ shape: "cube", position: [-1, 0, 0] });
  shapes.spawn({ shape: "orb", position: [1, 0, 0] });
  assert.deepEqual(counts(build_instance_groups(shapes.renderPlan())), [2, 1, 1]);
  const meshes = create_agent_field(bytes);
  const box = meshes.buildMesh({ kind: "box" });
  const sphere = meshes.buildMesh({ kind: "sphere" });
  meshes.spawnMesh({ meshId: box.id, position: [-2, 0, 0] });
  meshes.spawnMesh({ meshId: box.id, position: [-1, 0, 0] });
  meshes.spawnMesh({ meshId: sphere.id, position: [1, 0, 0] });
  assert.deepEqual(counts(build_instance_groups(meshes.renderPlan())), [2, 2, 1]);
  const skinned = create_agent_field(bytes);
  skinned.reset(5);
  const bone = skinned.spawn({ shape: "orb", position: [3, 0, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
  skinned.opacityMode(bone, "hidden");
  const sheet = skinned.buildMesh({ kind: "box" });
  skinned.spawnMesh({ meshId: sheet.id, position: [-1, 0, 0] });
  skinned.spawnMesh({ meshId: sheet.id, position: [1, 0, 0] });
  assert.deepEqual(counts(build_instance_groups(skinned.renderPlan())), [1, 2]);
  const perVertex = (fill) => Array.from({ length: sheet.vertexCount }, () => fill).flat();
  assert.equal(skinned.skin(sheet.id, { bones: [bone], indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]) }).lastError, 0);
  // every skinned draw owns its palette run
  assert.deepEqual(counts(build_instance_groups(skinned.renderPlan())), [2, 1, 1]);
  // the selected draw stands alone
  const plain = create_agent_field(bytes);
  const [a] = twins(plain);
  const plan = plain.renderPlan();
  assert.equal(build_instance_groups({ ...plan, selectedId: 0 }).length, 1);
  assert.deepEqual(counts(build_instance_groups({ ...plan, selectedId: a })), [2, 1, 1]);
});

test("a group is named by sixteen hex digits that stay while what it draws stays, and are the same in another engine", () => {
  const scene = () => {
    const engine = create_agent_field(bytes);
    engine.reset(1);
    const moving = engine.spawn({ shape: "cube", position: [-1, 0, 0], color: 0xff4040 }).lastSpawned;
    engine.spawn({ shape: "orb", position: [1, 0, 0], color: 0x4080ff });
    engine.track({ id: 1, target: moving, property: "position", kind: "keys", length: 60, keys: [[0, -1, 0, 0], [60, 1, 0, 0]] });
    return engine;
  };
  const engine = scene();
  const at0 = build_instance_groups(engine.renderAt(0));
  const at30 = build_instance_groups(engine.renderAt(30));
  for (const group of at0) assert.match(group.key, /^[0-9a-f]{16}$/);
  assert.equal(new Set(at0.map((group) => group.key)).size, at0.length);
  assert.deepEqual(at30.map((group) => group.key), at0.map((group) => group.key));
  // and the names come from the scene: another engine with the same scene names them the same
  const other = scene();
  assert.deepEqual(build_instance_groups(other.renderAt(0)).map((group) => [group.key, group.snapshotHash]), at0.map((group) => [group.key, group.snapshotHash]));
});

test("a plan reaches the renderer as words: its objects are made when they are read, agree with the words and stay this frame's", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const moving = engine.spawn({ shape: "cube", position: [-1, 0, 0], color: 0xff4040 }).lastSpawned;
  const orb = engine.spawn({ shape: "orb", position: [1, 0, 0], color: 0x4080ff }).lastSpawned;
  // behind the camera: in the plan, not drawn
  engine.spawn({ shape: "orb", position: [0, 0, 30], color: 0x4080ff });
  assert.equal(engine.emitter({ target: orb, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1 }).lastError, 0);
  assert.equal(engine.track({ id: 1, target: moving, property: "position", kind: "keys", length: 60, keys: [[0, -1, 0, 0], [60, 1, 0, 0]] }).lastError, 0);
  const plan = engine.renderAt(0);
  // the words are a copy of the plan's region, the floats the same bytes, and a tool's keys never list them
  assert.ok(plan.words instanceof Int32Array);
  assert.equal(plan.words[0] >>> 0, 0x31524641);
  assert.equal(plan.floats.buffer, plan.words.buffer);
  assert.deepEqual([plan.entityCount, plan.culledCount], [2, 1]);
  const keys = Object.keys(plan);
  for (const hidden of ["words", "floats", "particleCounts", "particles", "materialise", "groups", "drawsReady", "culledReady"]) assert.ok(!keys.includes(hidden), hidden);
  // the objects are made when they are first read, and kept
  const draws = plan.draws;
  assert.equal(plan.draws, draws);
  assert.deepEqual(draws.map((draw) => [draw.id, draw.position.x, draw.particleCount]), [[moving, -1, 0], [orb, 1, 8]]);
  assert.equal(plan.culled[0].id, 3);
  // a group reads the words and names what the objects name: keys, counts, matrices, particles
  const shape = (groups) => groups.map((group) => [group.key, group.count, group.snapshotHash, group.first.id, group.draws.map((draw) => draw.id)]);
  assert.deepEqual(shape(build_instance_groups(engine.renderAt(0))), shape(build_instance_groups({ ...engine.renderAt(0) })));
  // a plan is its frame's: once the scene moved on, the old plan still shows the frame it was made for
  assert.equal(engine.move(orb, [1, 2, 0]).lastError, 0);
  engine.renderAt(30);
  assert.deepEqual(plan.draws.map((draw) => [draw.id, draw.position.x, draw.position.y]), [[moving, -1, 0], [orb, 1, 0]]);
  assert.deepEqual(engine.renderAt(30).draws.map((draw) => [draw.id, draw.position.y]), [[moving, 0], [orb, 2]]);
});
