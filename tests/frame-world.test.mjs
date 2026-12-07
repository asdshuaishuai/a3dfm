import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

// The world a frame evaluates on is kept from the frame before. Before every
// frame it is put back from the authored world where a tick can write (the
// scalars, and the entity, the lamp and the field of every slot a track names),
// and whole when an entity may have changed, when the tracks changed or when it
// is another world. It is a speed-up and nothing else: switched off
// (`world_cache`), every frame copies the world afresh as it always did, and
// the plan, the particles and the fields are the same byte for byte.

// what the last frame wrote: the plan, the particles and the fields, and how
// the frame came by its world (2 a new copy, 1 the kept one put back whole, 0
// the kept one put back where a tick can write)
const frame = (engine) => {
  assert.equal(engine.exports.render(), 0);
  const memory = engine.exports.memory.buffer;
  return {
    plan: new Int32Array(memory, engine.exports.plan_address(), engine.exports.plan_length() / 4).slice(),
    particles: new Uint8Array(memory, engine.exports.particles_address(), engine.exports.particles_length()).slice(),
    fields: new Uint8Array(memory, engine.exports.scatter_address(), engine.exports.scatter_length()).slice(),
    restored: engine.exports.world_restored(),
  };
};
const same = (a, b, label, what) => {
  assert.equal(a.length, b.length, `${label}: ${what} of ${a.length} against ${b.length}`);
  let first = -1;
  for (let index = 0; index < a.length; index += 1) {
    if (a[index] !== b[index]) {
      first = index;
      break;
    }
  }
  assert.equal(first, -1, `${label}: ${what} differ at ${first}: ${a[first]} against ${b[first]}`);
};
const pair = () => {
  const kept = create_agent_field(bytes);
  const plain = create_agent_field(bytes);
  plain.exports.world_cache(0);
  return [kept, plain];
};
const stage = (engine, seed) => {
  engine.reset(seed);
  const ids = [];
  for (let index = 0; index < 10; index += 1) {
    const angle = (index * Math.PI * 2) / 10;
    ids.push(engine.spawn({ shape: index % 2 ? "orb" : "cube", position: [Math.cos(angle) * 3, 0.5 + (index % 3) * 0.5, Math.sin(angle) * 3], scale: [0.4, 0.4, 0.4], rotation: [0, angle, 0], color: 0x55ddff + index }).lastSpawned);
  }
  assert.equal(engine.parent(ids[1], ids[0]).lastError, 0);
  assert.equal(engine.camera([8, 6, 10], [0, 0.5, 0]).lastError, 0);
  assert.equal(engine.light([-4, 8, 5], 0xfff1d6).lastError, 0);
  return ids;
};
const sheet = (height) => [-1, 0, -1, 0, 1, 0, 0, 0, 1, 0, -1, 0, 1, 0, 1, 0, 0, height, 0, 0, 1, 0, 0.5, 0.5, -1, 0, 1, 0, 1, 0, 0, 1, 1, 0, 1, 0, 1, 0, 1, 1];

test("a still scene's frames are evaluated on the world the frame before evaluated on: the first frame copies it, the next put back only where a tick can write", () => {
  const [kept, plain] = pair();
  stage(kept, 71);
  stage(plain, 71);
  let a = frame(kept);
  let b = frame(plain);
  same(a.plan, b.plan, "the first frame", "the plan");
  assert.equal(a.restored, 1);
  assert.equal(b.restored, 2);
  for (const tick of [1, 2, 3, 60]) {
    kept.renderAt(tick);
    plain.renderAt(tick);
    a = frame(kept);
    b = frame(plain);
    same(a.plan, b.plan, `tick ${tick}`, "the plan");
    assert.equal(a.restored, 0);
  }
  // what touches no entity: the kept world is put back where a tick can write
  assert.equal(kept.camera([7, 5, 9], [0, 1, 0]).lastError, 0);
  assert.equal(plain.camera([7, 5, 9], [0, 1, 0]).lastError, 0);
  a = frame(kept);
  b = frame(plain);
  same(a.plan, b.plan, "after a camera", "the plan");
  assert.equal(a.restored, 0);
  for (const command of [
    (engine) => engine.light([-3, 7, 4], 0xffe8c8),
    (engine) => engine.environment({ ambientIntensity: 0.8, haze: 0.2, hazeDistance: 8 }),
    (engine) => engine.frameSize(640, 400),
    (engine) => engine.cameraFocal([7, 5, 9], [0, 1, 0], 1.4),
    (engine) => engine.ping(),
  ]) {
    assert.equal(command(kept).lastError, 0);
    assert.equal(command(plain).lastError, 0);
    a = frame(kept);
    b = frame(plain);
    same(a.plan, b.plan, "after a command that touches no entity", "the plan");
    assert.equal(a.restored, 0);
  }
  // the anchor is counted with the entities, as it is for the frame cache
  assert.equal(kept.anchor([1, 0, 1]).lastError, 0);
  assert.equal(plain.anchor([1, 0, 1]).lastError, 0);
  a = frame(kept);
  b = frame(plain);
  same(a.plan, b.plan, "after an anchor", "the plan");
  assert.equal(a.restored, 1);
  // an entity: whole, then where a tick can write again
  assert.equal(kept.move(3, [0, 3, 0]).lastError, 0);
  assert.equal(plain.move(3, [0, 3, 0]).lastError, 0);
  a = frame(kept);
  b = frame(plain);
  same(a.plan, b.plan, "after a move", "the plan");
  assert.equal(a.restored, 1);
  a = frame(kept);
  assert.equal(a.restored, 0);
  // a track is an entity change: the first frame after it is put back whole
  // (renderAt asks for it), and the frames under it only where a tick writes,
  // though a tick may move what it names
  assert.equal(kept.track({ id: 1, target: 4, property: "position", kind: "keys", keys: [[0, 2, 0.5, 0], [30, 2, 2.5, 0]], length: 30 }).lastError, 0);
  assert.equal(plain.track({ id: 1, target: 4, property: "position", kind: "keys", keys: [[0, 2, 0.5, 0], [30, 2, 2.5, 0]], length: 30 }).lastError, 0);
  for (const [tick, restored] of [[5, 1], [6, 0], [7, 0], [40, 0]]) {
    kept.renderAt(tick);
    plain.renderAt(tick);
    assert.equal(kept.exports.world_restored(), restored, `tick ${tick}, the frame renderAt asked for`);
    a = frame(kept);
    b = frame(plain);
    same(a.plan, b.plan, `tick ${tick} under a track`, "the plan");
    assert.equal(a.restored, 0);
  }
  // a mesh pushed through updateMesh is no entity change
  const mesh = kept.uploadMesh(sheet(0), [0, 1, 2, 2, 1, 4, 2, 4, 3, 2, 3, 0]);
  assert.equal(plain.uploadMesh(sheet(0), [0, 1, 2, 2, 1, 4, 2, 4, 3, 2, 3, 0]).code, 0);
  assert.equal(kept.spawnMesh({ meshId: mesh.id, position: [0, 0, 3], scale: [2, 2, 2], color: 0x80c0ff }).lastError, 0);
  assert.equal(plain.spawnMesh({ meshId: mesh.id, position: [0, 0, 3], scale: [2, 2, 2], color: 0x80c0ff }).lastError, 0);
  a = frame(kept);
  b = frame(plain);
  same(a.plan, b.plan, "a mesh", "the plan");
  assert.equal(a.restored, 1);
  assert.equal(kept.updateMesh(mesh.id, sheet(0.6)), 0);
  assert.equal(plain.updateMesh(mesh.id, sheet(0.6)), 0);
  a = frame(kept);
  b = frame(plain);
  same(a.plan, b.plan, "the mesh pushed", "the plan");
  assert.equal(a.restored, 0);
});

test("a revision is another world on its way in and on either way out, and so are a reset and another budget", () => {
  const [kept, plain] = pair();
  const ids = stage(kept, 72);
  stage(plain, 72);
  let a;
  let b;
  const look = (label, restored) => {
    a = frame(kept);
    b = frame(plain);
    same(a.plan, b.plan, label, "the plan");
    same(a.particles, b.particles, label, "the particles");
    assert.equal(a.restored, restored, label);
    assert.equal(b.restored, 2, label);
  };
  look("the first frame", 1);
  look("the next", 0);
  assert.equal(kept.beginRevision(), 0);
  assert.equal(plain.beginRevision(), 0);
  look("a revision begun", 1);
  assert.equal(kept.move(ids[2], [0, 2, 2]).lastError, 0);
  assert.equal(plain.move(ids[2], [0, 2, 2]).lastError, 0);
  look("a move inside it", 1);
  look("the next frame inside it", 0);
  assert.equal(kept.rollbackRevision(), 0);
  assert.equal(plain.rollbackRevision(), 0);
  look("the revision dropped", 1);
  look("the next", 0);
  // the frame is the one from before the revision, word for word
  assert.equal(kept.beginRevision(), 0);
  assert.equal(plain.beginRevision(), 0);
  assert.equal(kept.move(ids[2], [1, 2, 1]).lastError, 0);
  assert.equal(plain.move(ids[2], [1, 2, 1]).lastError, 0);
  look("another revision", 1);
  assert.equal(kept.commitRevision().lastError, 0);
  assert.equal(plain.commitRevision().lastError, 0);
  look("it is published", 1);
  look("the next", 0);
  stage(kept, 73);
  stage(plain, 73);
  look("reset to the same scene", 1);
  look("the next", 0);
  assert.equal(kept.worldBudget({ entities: 256 }).lastError, 0);
  assert.equal(plain.worldBudget({ entities: 256 }).lastError, 0);
  look("another budget", 1);
  look("the next", 0);
  kept.reset(74);
  plain.reset(74);
  look("an empty world", 1);
  look("still empty", 0);
});

test("a reset drops the tracks of a world that holds no entity: it counts as an entity change", () => {
  const [kept, plain] = pair();
  for (const engine of [kept, plain]) {
    engine.reset(77);
    assert.equal(engine.track({ id: 1, target: 0, property: "cameraPosition", kind: "orbit", centre: [0, 1, 0], radii: [9, 9], period: 400, phase: 0, length: 400, mode: "loop" }).lastError, 0);
  }
  const home = create_agent_field(bytes);
  home.reset(78);
  // where the camera is words 9 to 14 of the plan: its place and what it looks at
  const camera = (words) => words.slice(9, 15);
  const rest = camera(frame(home).plan);
  kept.renderAt(40);
  plain.renderAt(40);
  let a = frame(kept);
  let b = frame(plain);
  same(a.plan, b.plan, "the camera on its orbit", "the plan");
  assert.notDeepEqual(camera(a.plan), rest);
  kept.reset(78);
  plain.reset(78);
  a = frame(kept);
  b = frame(plain);
  same(a.plan, b.plan, "after the reset", "the plan");
  assert.equal(a.restored, 1);
  // the camera is where the world starts, not where the orbit had it
  assert.deepEqual(camera(a.plan), rest);
  kept.renderAt(90);
  plain.renderAt(90);
  a = frame(kept);
  b = frame(plain);
  same(a.plan, b.plan, "a tick later", "the plan");
  assert.deepEqual(camera(a.plan), rest);
});

test("particles fly from the pose the emitter was launched in, the same on the kept world as on a copy: closed form and stateful", () => {
  const [kept, plain] = pair();
  const rigs = [kept, plain].map((engine) => {
    engine.reset(75);
    const floor = engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [6, 0.25, 6], color: 0x808080 }).lastSpawned;
    const nozzle = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.1, 0.1, 0.1], color: 0xffffff }).lastSpawned;
    const spray = engine.spawn({ shape: "orb", position: [3, 2, 0], scale: [0.1, 0.1, 0.1], color: 0xffffff }).lastSpawned;
    // a paddle the particles land on, on a relative track: a moving collider
    // hands its own velocity to a bounce, and that velocity is the step's
    // position less the step before's, read on two worlds that must each be
    // the authored one plus their own tick
    const paddle = engine.spawn({ shape: "cube", position: [0.4, 0.3, 0], scale: [0.8, 0.1, 0.8], color: 0xc0c0c0 }).lastSpawned;
    assert.equal(engine.collider({ target: floor, kind: "box", isStatic: true }).lastError, 0);
    assert.equal(engine.collider({ target: paddle, kind: "box", isStatic: false }).lastError, 0);
    assert.equal(engine.track({ id: 7, target: paddle, property: "position", kind: "keys", keys: [[0, 0.4, 0, 0], [45, -0.8, 0.25, 0], [90, 0.4, 0, 0]], length: 90, relative: true, mode: "loop" }).lastError, 0);
    assert.equal(engine.emitter({ target: nozzle, count: 48, speed: 1, spread: 0.4, tilt: 0.1, gravity: 1, life: 150, period: 150, seed: 7, floor: -2, collide: true, restitution: 0.4 }).lastError, 0);
    assert.equal(engine.emitter({ target: spray, count: 32, speed: 3, spread: 0.2, tilt: 0, gravity: 2, life: 40, period: 40, seed: 3, floor: -16, trail: 1, stretch: 0.5 }).lastError, 0);
    // the nozzles turn and travel: where a particle was launched from is the
    // authored pose plus the tracks at its birth tick. The colliding nozzle
    // has relative tracks too, which add to the authored pose every tick they
    // are read: a world they were read on twice would launch from elsewhere
    assert.equal(engine.track({ id: 5, target: nozzle, property: "rotation", kind: "keys", keys: [[0, 0, 0.2, 0], [60, 0, 0.7, 0]], length: 60, relative: true }).lastError, 0);
    assert.equal(engine.track({ id: 6, target: nozzle, property: "position", kind: "keys", keys: [[0, 0.3, 0, 0], [60, -0.3, 0.2, 0]], length: 60, relative: true }).lastError, 0);
    assert.equal(engine.track({ id: 2, target: nozzle, property: "rotation", kind: "keys", keys: [[0, 0, 0, 0], [90, 0, 3, 0.5]], length: 90, mode: "pingpong" }).lastError, 0);
    assert.equal(engine.track({ id: 3, target: spray, property: "position", kind: "keys", keys: [[0, 3, 2, 0], [60, 3, 2, 0]], length: 60, relative: true }).lastError, 0);
    assert.equal(engine.track({ id: 4, target: 0, property: "cameraPosition", kind: "orbit", centre: [0, 1, 0], radii: [9, 9], period: 400, phase: 0, length: 400, mode: "loop" }).lastError, 0);
    assert.equal(engine.camera([8, 5, 8], [0, 1, 0]).lastError, 0);
    return { nozzle, spray, floor, paddle };
  });
  assert.deepEqual(rigs[0], rigs[1]);
  // every frame but the first puts the world back only where a tick can
  // write: no command comes between them, though tracks, the simulation and
  // the camera all move
  for (let step = 0; step < 220; step += 1) {
    const tick = (step * 17) % 700;
    kept.renderAt(tick);
    plain.renderAt(tick);
    // renderAt asks for the frame: the first is the copy, every later one is
    // the kept world put back where a tick can write
    assert.equal(kept.exports.world_restored(), step === 0 ? 1 : 0, `tick ${tick}`);
    const a = frame(kept);
    const b = frame(plain);
    same(a.plan, b.plan, `tick ${tick}`, "the plan");
    same(a.particles, b.particles, `tick ${tick}`, "the particles");
    assert.equal(a.restored, 0, `tick ${tick}`);
    assert.equal(b.restored, 2, `tick ${tick}`);
  }
  // warming is the same run, and the frames after it are the same
  const warm = [kept, plain].map((engine) => engine.warmSimulation(1500, 400));
  assert.equal(warm[0].code, 0);
  assert.equal(warm[0].reachedTick, warm[1].reachedTick);
  assert.equal(warm[0].steps, warm[1].steps);
  for (let round = 0; round < 4; round += 1) {
    const next = [kept, plain].map((engine) => engine.warmSimulation(1500, 400));
    assert.equal(next[0].reachedTick, next[1].reachedTick);
    assert.equal(next[0].digestHex, next[1].digestHex);
    assert.equal(next[0].checkpoints, next[1].checkpoints);
  }
  for (const tick of [1500, 1499, 900, 1500, 0, 700]) {
    kept.renderAt(tick);
    plain.renderAt(tick);
    const a = frame(kept);
    const b = frame(plain);
    same(a.plan, b.plan, `tick ${tick} after warming`, "the plan");
    same(a.particles, b.particles, `tick ${tick} after warming`, "the particles");
  }
  // a collider moved while particles sleep on it: an entity change, and the
  // frame after it is put back whole (renderAt asks for that one)
  assert.equal(kept.move(rigs[0].floor, [0.5, -0.5, 0]).lastError, 0);
  assert.equal(plain.move(rigs[1].floor, [0.5, -0.5, 0]).lastError, 0);
  kept.renderAt(1500);
  plain.renderAt(1500);
  assert.equal(kept.exports.world_restored(), 1);
  const a = frame(kept);
  const b = frame(plain);
  same(a.plan, b.plan, "the floor moved", "the plan");
  same(a.particles, b.particles, "the floor moved", "the particles");
  assert.equal(a.restored, 0);
});

test("the stateful simulation's digests are what they were before its steps kept their worlds, by every path the ticks are reached", () => {
  // the first three digests were read off the build that copied the world
  // twice a step; the fourth off this one, by five paths that agree
  const rig = (count, paddle) => {
    const engine = create_agent_field(bytes);
    engine.reset(3);
    const must = (result) => assert.equal(result.lastError, 0, JSON.stringify(result.diagnostics));
    if (!paddle) {
      const floor = engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [6, 0.25, 6] }).lastSpawned;
      const ball = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.1, 0.1, 0.1], opacity: 0 }).lastSpawned;
      must(engine.collider({ target: floor, kind: "box", isStatic: true }));
      must(engine.emitter({ target: ball, count, speed: 0.5, spread: 0.2, tilt: 0.1, gravity: 1, life: 100000, period: 100000, seed: 1, floor: -1, collide: true }));
      must(engine.track({ id: 64, target: ball, property: "position", kind: "keys", mode: "loop", length: 240, keys: [[0, -2, 2, 0], [120, 2, 2.5, 0], [240, -2, 2, 0]] }));
    } else {
      // a nozzle that travels and turns (on a relative track) over a paddle
      // on a relative track: both are read on the two worlds a step keeps
      const floor = engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [8, 1, 8], color: 0x808080 }).lastSpawned;
      const board = engine.spawn({ shape: "cube", position: [0.4, 0.3, 0], scale: [0.8, 0.1, 0.8], color: 0xc0c0c0 }).lastSpawned;
      const nozzle = engine.spawn({ shape: "orb", position: [0, 4, 0], scale: [0.125, 0.125, 0.125], color: 0xffffff }).lastSpawned;
      must(engine.collider({ target: floor, kind: "box", isStatic: true }));
      must(engine.collider({ target: board, kind: "box", isStatic: false }));
      must(engine.emitter({ target: nozzle, count: 64, speed: 2, spread: 0.5, tilt: 0, gravity: 0.5, life: 60, period: 120, seed: 5, floor: -16, collide: true }));
      must(engine.track({ id: 1, target: nozzle, property: "position", kind: "keys", keys: [[0, -4, 0, 0], [240, 4, 0, 0]], length: 240 }));
      must(engine.track({ id: 2, target: nozzle, property: "rotation", kind: "keys", keys: [[0, 0.125, 0, 0], [240, 0.333333, 0, 0]], length: 240, relative: true }));
      must(engine.track({ id: 3, target: board, property: "position", kind: "keys", keys: [[0, 0.4, 0, 0], [45, -0.8, 0.25, 0], [90, 0.4, 0, 0]], length: 90, relative: true, mode: "loop" }));
    }
    return engine;
  };
  const at = (engine, tick) => { engine.renderAt(tick); return engine.observe().simDigestHex; };
  // five ways of reaching a tick: one call, calls that leave the head where it
  // is and pick it up again, one step a call, six steps a call, and from
  // beyond it after a seek back
  const paths = [
    (engine, tick) => engine.warmSimulation(tick, 3600).digestHex,
    (engine, tick) => { engine.warmSimulation(Math.floor(tick / 9), 3600); engine.warmSimulation(Math.floor(tick / 3), 3600); return engine.warmSimulation(tick, 3600).digestHex; },
    (engine, tick) => { for (let step = 1; step <= tick; step += 1) engine.warmSimulation(step, 1); return engine.warmSimulation(tick, 1).digestHex; },
    (engine, tick) => { for (let step = 6; step <= tick; step += 6) engine.warmSimulation(step, 6); return engine.warmSimulation(tick, 6).digestHex; },
    (engine, tick) => { engine.warmSimulation(tick + 200, 3600); at(engine, tick + 200); return at(engine, tick); },
  ];
  // the first three were read off the build that copied the world twice a
  // step; the paddle's four off this one, and they are the ones that see a
  // step read a moving collider anywhere but on the authored world at its tick
  const pins = [
    [1, false, 3600, "666e3ab1f08514df"],
    [64, false, 3600, "acfc86f72cf294eb"],
    [256, false, 3600, "60ff6aa3f2b5a2a5"],
    [1, true, 51, "e0a16bbf88bb597b"],
    [1, true, 300, "ecf67bab16d15dc7"],
    [1, true, 1200, "c9ac5d8544cb7369"],
    [1, true, 3600, "9819cf9c14876109"],
  ];
  for (const [count, paddle, tick, digest] of pins) {
    for (const [index, run] of paths.entries()) {
      assert.equal(run(rig(count, paddle), tick), digest, `${count} particles${paddle ? " with a paddle" : ""} at ${tick}, path ${index}`);
    }
  }
});

test("the readouts are copies as they always were, and say the same next to a kept world: the evaluated readout, a sampled field, the rules", () => {
  const [kept, plain] = pair();
  const rigs = [kept, plain].map((engine) => {
    engine.reset(76);
    const nozzle = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.1, 0.1, 0.1], color: 0xffffff }).lastSpawned;
    assert.equal(engine.emitter({ target: nozzle, count: 64, speed: 1, spread: 0.3, tilt: 0, gravity: 0.4, life: 90, period: 90, seed: 11, floor: -16 }).lastError, 0);
    assert.equal(engine.scatter({ target: nozzle, resolution: 4, iterations: 2, diffusivity: 0.5 }).lastError, 0);
    assert.equal(engine.track({ id: 1, target: nozzle, property: "position", kind: "orbit", centre: [0, 2, 0], radii: [2, 1], period: 120, phase: 0, length: 120, mode: "loop" }).lastError, 0);
    assert.equal(engine.track({ id: 2, target: nozzle, property: "scatterIterations", kind: "keys", keys: [[0, 2, 0, 0], [60, 16, 0, 0]], length: 60 }).lastError, 0);
    return nozzle;
  });
  for (const tick of [0, 3, 30, 31, 90, 7, 120, 121]) {
    kept.renderAt(tick);
    plain.renderAt(tick);
    const a = frame(kept);
    const b = frame(plain);
    same(a.plan, b.plan, `tick ${tick}`, "the plan");
    same(a.particles, b.particles, `tick ${tick}`, "the particles");
    same(a.fields, b.fields, `tick ${tick}`, "the fields");
    const sampled = [kept, plain].map((engine) => engine.sampleScatter(tick));
    assert.equal(sampled[0].length, 1);
    assert.equal(sampled[0][0].hashHex, sampled[1][0].hashHex);
    assert.equal(sampled[0][0].iterations, sampled[1][0].iterations);
    assert.deepEqual([...sampled[0][0].data], [...sampled[1][0].data]);
    assert.equal(kept.checkPhysics().length, plain.checkPhysics().length);
    // a frame after a readout is the frame the readout's tick did not touch
    const again = frame(kept);
    assert.equal(again.restored, 0);
    same(again.plan, a.plan, `tick ${tick} again`, "the plan");
  }
  kept.exports.observe_evaluated(45);
  const readout = kept.exports.evaluated_length();
  plain.exports.observe_evaluated(45);
  same(new Int32Array(kept.exports.memory.buffer, kept.exports.observe_address(), readout / 4), new Int32Array(plain.exports.memory.buffer, plain.exports.observe_address(), readout / 4), "the evaluated readout", "its words");
});

test("the same log of commands gives the same plan, particles and fields with the world kept and copied afresh, step after step", () => {
  let state = 0x2f6e2b1d;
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
  const [kept, plain] = pair();
  const engines = [kept, plain];
  const ids = [];
  const meshes = [];
  const textures = [];
  const tracks = new Set();
  const emitters = new Set();
  const colliding = new Set();
  const fields = new Set();
  const lamps = new Set();
  const applied = {};
  const refused = {};
  let tick = 0;
  let staged = false;
  let frames = 0;
  let lightFrames = 0;
  let wholeFrames = 0;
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
  const written = (engine) => {
    const memory = engine.exports.memory.buffer;
    return [
      new Int32Array(memory, engine.exports.plan_address(), engine.exports.plan_length() / 4).slice(),
      new Uint8Array(memory, engine.exports.particles_address(), engine.exports.particles_length()).slice(),
      new Uint8Array(memory, engine.exports.scatter_address(), engine.exports.scatter_length()).slice(),
    ];
  };
  // what the frame last asked for wrote, read where it lies, and then the
  // frame the same tick asks for again without a command
  const check = (label) => {
    let [a, b] = engines.map(written);
    same(a[0], b[0], label, "the plan");
    same(a[1], b[1], label, "the particles");
    same(a[2], b[2], label, "the fields");
    const restored = kept.exports.world_restored();
    assert.equal(plain.exports.world_restored(), 2, label);
    for (const engine of engines) assert.equal(engine.exports.render(), 0, label);
    [a, b] = engines.map(written);
    same(a[0], b[0], `${label}, the frame again`, "the plan");
    same(a[1], b[1], `${label}, the frame again`, "the particles");
    same(a[2], b[2], `${label}, the frame again`, "the fields");
    assert.equal(kept.exports.world_restored(), 0, `${label}: a frame that follows a frame is put back where a tick can write`);
    frames += 1;
    return restored;
  };
  const seek = (next) => {
    tick = Math.max(0, next);
    both("renderAt", (engine) => engine.exports.render_at(tick));
  };
  const still = (result, id) => {
    if (result.lastError === 0) ids.push(id);
  };
  const freeTrack = () => {
    for (let id = 1; id <= 64; id += 1) if (!tracks.has(id)) return id;
    return 0;
  };
  const spawn = () => {
    const result = both("spawn", (engine) => engine.spawn({
      shape: pick(["cube", "orb", "torus", "cylinder"]),
      position: place(6),
      scale: [between(0.2, 1.2), between(0.2, 1.2), between(0.2, 1.2)],
      rotation: [between(-1, 1), between(-1, 1), between(-1, 1)],
      color: Math.floor(random() * 0xffffff),
    }));
    still(result, result.lastSpawned);
    if (result.lastError !== 0) return;
    if (ids.length > 1 && random() < 0.25) both("parent", (engine) => engine.parent(result.lastSpawned, any()));
  };
  const show = (mesh, scale) => {
    const result = both("spawnMesh", (engine) => engine.spawnMesh({ meshId: mesh.id, position: place(6), scale, color: Math.floor(random() * 0xffffff) }));
    still(result, result.lastSpawned);
  };
  const keys = (property) => ({
    position: () => [[0, ...place(3)], [60, ...place(3)]],
    rotation: () => [[0, ...place(1)], [60, ...place(1)]],
    scale: () => [[0, 1, 1, 1], [60, between(0.5, 2), between(0.5, 2), between(0.5, 2)]],
    opacity: () => [[0, 1, 0, 0], [60, 0.3, 0, 0]],
    emissive: () => [[0, 0.1, 0, 0], [60, 0.9, 0, 0]],
    roughness: () => [[0, 0.1, 0, 0], [60, 0.9, 0, 0]],
    metallic: () => [[0, 0, 0, 0], [60, 0.8, 0, 0]],
    transmission: () => [[0, 0, 0, 0], [60, 0.6, 0, 0]],
    uvOffset: () => [[0, 0, 0, 0], [60, random(), random(), 0]],
    color: () => [[0, 1, 0.5, 0.2], [60, 0.2, 0.5, 1]],
    lampIntensity: () => [[0, 0.5, 0, 0], [60, 3, 0, 0]],
    scatterIterations: () => [[0, 0, 0, 0], [60, 12, 0, 0]],
    scatterDiffusivity: () => [[0, 0.1, 0, 0], [60, 0.9, 0, 0]],
    cameraTarget: () => [[0, 0, 0, 0], [60, between(-2, 2), 0, between(-2, 2)]],
    cameraPosition: () => [[0, between(-6, 6), between(1, 7), between(4, 10)], [60, between(-6, 6), between(1, 7), between(-4, 4)]],
    lightPosition: () => [[0, between(-6, 6), between(4, 9), between(2, 8)], [60, between(-6, 6), between(4, 9), between(-8, -2)]],
    lightColor: () => [[0, 1, 0.9, 0.8], [60, 0.6, 0.7, 1]],
    ambientColor: () => [[0, 1, 1, 1], [60, 0.7, 0.8, 1]],
  })[property]();
  const track = () => {
    const id = freeTrack();
    if (!id || ids.length === 0) return;
    const length = pick([60, 120, 240]);
    const mode = pick(["clamp", "loop", "pingpong"]);
    const vectors = ["position", "rotation", "scale", "uvOffset"];
    let spec;
    if (random() < 0.25) {
      const property = pick(["cameraPosition", "cameraTarget", "lightPosition", "lightColor", "ambientColor"]);
      spec = { id, target: 0, property, kind: "keys", keys: keys(property), length, mode };
    } else if (lamps.size && random() < 0.15) {
      spec = { id, target: pick([...lamps]), property: "lampIntensity", kind: "keys", keys: keys("lampIntensity"), length, mode };
    } else if (fields.size && random() < 0.25) {
      const property = pick(["scatterIterations", "scatterDiffusivity"]);
      spec = { id, target: pick([...fields]), property, kind: "keys", keys: keys(property), length, mode };
    } else {
      const target = any();
      const kind = pick(["keys", "keys", "orbit", "spring", "noise"]);
      const property = pick(["position", "position", "position", "rotation", "scale", "opacity", "emissive", "uvOffset", "roughness", "color"]);
      const base = (name) => (name === "scale" ? [1, 1, 1] : [0, 0, 0]);
      if (kind === "orbit" && property === "position") {
        spec = { id, target, property, kind, centre: [0, 1, 0], radii: [between(1, 5), between(1, 5)], period: length, phase: Math.floor(random() * length), mode };
      } else if (kind === "spring" && vectors.includes(property)) {
        spec = { id, target, property, kind, from: base(property), to: property === "scale" ? [between(0.5, 2), 1, 1] : place(2), omega: between(0.5, 4), damping: between(0.2, 2), length, mode };
      } else if (kind === "noise" && vectors.includes(property)) {
        spec = { id, target, property, kind, base: base(property), amplitude: property === "scale" ? [0.3, 0, 0] : [between(0.1, 1.5), between(0.1, 1.5), between(0.1, 1.5)], frequency: between(0.05, 1), octaves: 1 + Math.floor(random() * 3), seed: Math.floor(random() * 1000), length, mode };
      } else {
        spec = { id, target, property, kind: "keys", keys: keys(property), length, mode };
        if (random() < 0.3) spec.relative = true;
      }
    }
    // a relative track adds to what is there: every frame after it has to
    // start from the authored value again, the lamp's and the field's too
    spec.relative = spec.relative ?? random() < 0.3;
    if (both("track", (engine) => engine.track(spec)).lastError === 0) tracks.add(id);
  };
  const reset = (value) => {
    both("reset", (engine) => engine.reset(value));
    both("worldBudget", (engine) => engine.worldBudget({ entities: 256 }));
    ids.length = 0;
    meshes.length = 0;
    textures.length = 0;
    tracks.clear();
    emitters.clear();
    colliding.clear();
    fields.clear();
    lamps.clear();
  };
  const take = (set) => {
    const id = pick([...set]);
    return [id, (name, run) => {
      if (both(name, run).lastError === 0) set.delete(id);
    }];
  };
  const ops = [
    [10, spawn],
    [3, () => { if (meshes.length && ids.length < 90) show(pick(meshes), [between(0.3, 1.2), between(0.3, 1.2), between(0.3, 1.2)]); }],
    [6, () => ids.length && both("move", (engine) => engine.move(any(), place(6)))],
    [2, () => ids.length && both("scale", (engine) => engine.scale(any(), [between(0.2, 2), between(0.2, 2), between(0.2, 2)]))],
    [2, () => ids.length && both("rotate", (engine) => engine.rotate(any(), [between(-3, 3), between(-3, 3), between(-3, 3)]))],
    [2, () => ids.length && both("material", (engine) => engine.material(any(), { roughness: random(), metallic: random(), transmission: random() < 0.2 ? 0.5 : 0, clearcoat: random() < 0.3 ? 0.4 : 0 }))],
    [1, () => ids.length && both("color", (engine) => engine.color(any(), Math.floor(random() * 0xffffff)))],
    [7, () => both("camera", (engine) => engine.camera([between(-12, 12), between(0.5, 9), between(-12, 12)], place(4)))],
    [2, () => both("light", (engine) => engine.light(place(9), 0xffffff))],
    [2, () => both("environment", (engine) => engine.environment(random() < 0.5 ? { ambientIntensity: random(), exposure: between(0.5, 2) } : { shadowSoftness: random() < 0.5 ? 0 : random(), ssrStrength: random() < 0.7 ? 0 : 0.5, aoStrength: random() < 0.7 ? 0 : 0.5 }))],
    [8, track],
    [1, () => { if (tracks.size) { const [id, clear] = take(tracks); clear("clearTrack", (engine) => engine.clearTrack(id)); } }],
    [1, () => {
      if (ids.length < 12) return;
      const index = Math.floor(random() * ids.length);
      if (both("delete", (engine) => engine.delete(ids[index])).lastError === 0) ids.splice(index, 1);
    }],
    [4, () => {
      if (!ids.length) return;
      const target = any();
      const collide = random() < 0.4;
      if (both("emitter", (engine) => engine.emitter({ target, count: 4 + Math.floor(random() * 24), speed: between(0, 3), spread: between(0, 0.5), tilt: between(0, 0.3), gravity: between(0, 2), life: 30, period: 60, seed: Math.floor(random() * 100), floor: -16, trail: random() < 0.3 ? 1 : 0, burst: 0, stretch: random() < 0.3 ? 0.5 : 0, phase: 0, collide, restitution: between(0, 1), friction: between(0, 1) })).lastError === 0) {
        emitters.add(target);
        if (collide) colliding.add(target);
      }
    }],
    [0.5, () => { if (emitters.size) { const [id, clear] = take(emitters); clear("clearEmitter", (engine) => engine.clearEmitter(id)); colliding.delete(id); } }],
    [1.5, () => {
      const free = [...emitters].filter((id) => !fields.has(id));
      if (!free.length || fields.size >= 2) return;
      const target = pick(free);
      if (both("scatter", (engine) => engine.scatter({ target, resolution: 4, iterations: Math.floor(between(0, 8)), diffusivity: between(0.1, 0.9) })).lastError === 0) fields.add(target);
    }],
    [0.5, () => { if (fields.size) { const [id, clear] = take(fields); clear("clearScatter", (engine) => engine.clearScatter(id)); } }],
    [1.5, () => { if (!ids.length) return; const target = any(); if (both("lamp", (engine) => engine.lamp({ target, color: 0xffe0b0, intensity: between(0.5, 3) })).lastError === 0) lamps.add(target); }],
    [0.5, () => { if (lamps.size) { const [id, clear] = take(lamps); clear("clearLamp", (engine) => engine.clearLamp(id)); } }],
    [1.5, () => {
      const kind = pick(["box", "sphere", "cylinder", "torus"]);
      const mesh = both("buildMesh", (engine) => engine.buildMesh({ kind }));
      if (mesh.code === 0) meshes.push({ id: mesh.id });
    }],
    [1, () => {
      const mesh = both("uploadMesh", (engine) => engine.uploadMesh(sheet(0), [0, 1, 2, 2, 1, 4, 2, 4, 3, 2, 3, 0]));
      if (mesh.code === 0) meshes.push({ id: mesh.id, sheet: true });
    }],
    [2, () => { const plane = meshes.find((mesh) => mesh.sheet); if (plane) both("updateMesh", (engine) => engine.updateMesh(plane.id, sheet(Math.sin(tick * 0.05) * 0.5))); }],
    [1, () => {
      const result = both("texture", (engine) => engine.uploadTexture({ width: 4, height: 4, pixels: Array.from({ length: 64 }, () => Math.floor(random() * 256)) }));
      if (result.code === 0 && result.id) textures.push(result.id);
    }],
    [0.5, () => both("frameSize", (engine) => engine.frameSize(pick([320, 768]), pick([240, 480])))],
    [2, () => {
      if (staged || both("beginRevision", (engine) => engine.beginRevision()) !== 0) return;
      staged = true;
      for (let index = 0; index < 1 + Math.floor(random() * 3); index += 1) track();
      if (random() < 0.5) {
        both("commitRevision", (engine) => engine.commitRevision());
      } else {
        both("rollbackRevision", (engine) => engine.rollbackRevision());
      }
      staged = false;
    }],
    [1.5, () => ids.length && both("collider", (engine) => engine.collider({ target: any(), kind: "box", isStatic: random() < 0.5 }))],
    [0.5, () => both("anchor", (engine) => engine.anchor(place(4)))],
    [1, () => {
      // warming a stateful scene is the same run on both
      if (!colliding.size) return;
      both("warmSimulation", (engine) => engine.warmSimulation(Math.min(3000, tick + 200 + Math.floor(random() * 400)), 700));
    }],
    [0.5, () => { if (ids.length) both("checkPhysics", (engine) => engine.checkPhysics()); }],
  ];
  const total = ops.reduce((sum, op) => sum + op[0], 0);
  const run = () => {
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
    // forward, and sometimes back; a stateful scene cannot jump further than
    // one call's budget. The same tick again is asked for too
    const back = random() < 0.2;
    const step = pick([0, 0, 1, 1, 2, 5, 13, 40]);
    seek(back ? tick - step : tick + step);
    // after a command the frame is put back whole or where a tick can write,
    // by whether the command could have reached an entity
    const after = check("after a command");
    assert.ok(after === 0 || after === 1, `${after}`);
    wholeFrames += after;
    // a frame that follows without a command, and at times a third
    if (random() < 0.6) {
      seek(tick + 1);
      assert.equal(check("a frame after a frame"), 0);
      lightFrames += 1;
      if (random() < 0.3) {
        seek(tick + 3);
        assert.equal(check("a third frame"), 0);
      }
    }
  };
  reset(81);
  for (let index = 0; index < 40; index += 1) spawn();
  both("camera", (engine) => engine.camera([9, 7, 11], [0, 1, 0]));
  seek(0);
  assert.equal(check("the opening scene"), 1);
  seek(1);
  assert.equal(check("a tick later"), 0);
  for (let index = 0; index < 900; index += 1) {
    run();
    if (random() < 0.03) {
      reset(90 + index);
      for (let count = 0; count < 30; count += 1) spawn();
      seek(0);
      assert.equal(check("after a reset"), 1);
    }
  }
  // the log kept its world through most frames, restored it whole after the
  // commands that touch one, and what it asked was mostly accepted
  assert.ok(frames > 900, `${frames} frames`);
  assert.ok(lightFrames > 400, `${lightFrames} frames that follow a frame`);
  assert.ok(wholeFrames > 100, `${wholeFrames} frames after a command that reached an entity`);
  for (const name of ["spawn", "move", "camera", "track", "emitter", "collider", "lamp", "updateMesh"]) assert.ok(applied[name] > (refused[name] ?? 0), `${name} was never accepted: ${refused[name] ?? 0} of ${applied[name] ?? 0}`);
});
