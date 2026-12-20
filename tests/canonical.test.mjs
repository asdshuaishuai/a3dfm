import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { ABI, bytes } from "./helpers.mjs";

const fresh = () => create_agent_field(bytes);
const HEX = /^[0-9a-f]{64}$/;
const matte = { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
const quiet = { exposure: 1, ambientColor: 0xffffff, ambientIntensity: 1, aoStrength: 0, aoRadius: 0.5, bloomStrength: 0, bloomThreshold: 0.8, gradeSaturation: 1, gradeContrast: 1, gradeVignette: 0, gradeLift: 0, gradeGamma: 1, gradeGain: 1, gradeTone: 1, skyStrength: 0, shadowSoftness: 0, ssrStrength: 0, ambientModel: "hemisphere", lampShadows: 0, skyBackground: 0, haze: 0, hazeDistance: 10, starField: 0 };

// an orb, a mesh with a texture in every slot and a floor: something for every command to touch
function base(engine) {
  engine.reset(17);
  engine.camera([6, 5, 8], [0, 0.5, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
  engine.environment(quiet);
  const floor = engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [6, 0.25, 6], color: 0x26344a }).lastSpawned;
  const orb = engine.spawn({ shape: "orb", position: [1, 1, 0] }).lastSpawned;
  const mesh = engine.buildMesh({ kind: "box" });
  const body = engine.spawnMesh({ meshId: mesh.id, position: [-1.5, 1, 0] }).lastSpawned;
  const texture = engine.uploadTexture({ width: 4, height: 4, pixels: new Uint8Array(64).fill(200), wrap: 1, filter: 1 }).id;
  engine.texture(body, texture);
  return { floor, orb, mesh, body, texture };
}

function read(engine) {
  const digest = engine.canonicalDigest();
  return { ...digest, stateHash: engine.observe().stateHashHex };
}

// two worlds built by the same number of commands that differ in one thing
// must have different world digests, and the state hash must agree with that.
// `inert` is a value that reaches the world but not the state hash: a knob of
// a feature that is switched off
function apart(name, run, inert = false) {
  const build = (variant) => {
    const engine = fresh();
    const ids = base(engine);
    const code = run(engine, ids, variant);
    assert.equal(code, 0, `${name}: lastError ${code}`);
    return read(engine);
  };
  const one = build(true);
  const two = build(false);
  for (const digest of [one, two]) {
    assert.match(digest.worldSha256, HEX);
    assert.match(digest.installSha256, HEX);
    assert.match(digest.planSha256, HEX);
    assert.deepEqual([digest.version, digest.protocol, digest.code, digest.staged], [1, ABI.protocolVersion, 0, false]);
  }
  assert.notEqual(one.worldSha256, two.worldSha256, `${name}: the world digest of two worlds that differ in it`);
  assert.equal(one.stateHash !== two.stateHash, !inert, `${name}: the state hash`);
}

// the same pair, for something that changes nothing either digest covers
function alike(name, run) {
  const build = () => {
    const engine = fresh();
    const ids = base(engine);
    const code = run(engine, ids);
    assert.equal(code, 0, `${name}: lastError ${code}`);
    return read(engine);
  };
  const one = build();
  const two = build();
  assert.deepEqual([one.worldSha256, one.installSha256, one.planSha256, one.stateHash], [two.worldSha256, two.installSha256, two.planSha256, two.stateHash], name);
}

test("the canonical digests are a function of the commands, in one engine or another", () => {
  const first = fresh();
  first.camera([4, 3, 6], [0, 0, 0]);
  first.spawn({ shape: "orb", position: [1, 1, 0] });
  const digest = first.canonicalDigest();
  for (const key of ["worldSha256", "installSha256", "planSha256"]) assert.match(digest[key], HEX);
  assert.deepEqual([digest.version, digest.protocol, digest.staged, digest.tick, digest.sequence, digest.code], [1, ABI.protocolVersion, false, 0, 2, 0]);
  const repeated = first.canonicalDigest();
  assert.deepEqual([repeated.worldSha256, repeated.installSha256, repeated.planSha256], [digest.worldSha256, digest.installSha256, digest.planSha256], "reading it again is the same digest");
  const second = fresh();
  second.camera([4, 3, 6], [0, 0, 0]);
  second.spawn({ shape: "orb", position: [1, 1, 0] });
  assert.equal(second.canonicalDigest().worldSha256, digest.worldSha256);
  // the three digests are three different things
  assert.notEqual(digest.worldSha256, digest.installSha256);
  assert.notEqual(digest.planSha256, digest.installSha256);
  // a scene rebuilt after a reset keeps its digests while its resources keep
  // their ids: a procedural texture answers a repeated spec with the same one
  const engine = fresh();
  const build = (seed) => {
    engine.reset(seed);
    engine.spawn({ shape: "orb" });
    engine.texture(1, engine.uploadProceduralTexture({ kind: "wood", width: 4, height: 4, seed: 1 }).id);
  };
  build(17);
  const rebuilt = read(engine);
  build(23);
  build(17);
  const again = read(engine);
  assert.deepEqual([again.worldSha256, again.installSha256, again.planSha256], [rebuilt.worldSha256, rebuilt.installSha256, rebuilt.planSha256]);
});

test("two worlds that differ in one command of the entity table have different world digests", () => {
  const slot = (method) => (engine, ids, variant) => engine[method](ids.body, variant ? ids.texture : 0).lastError;
  const commands = [
    ["spawn", (engine, ids, variant) => engine.spawn({ shape: variant ? "orb" : "cube", position: [3, 1, 3] }).lastError],
    ["delete", (engine, ids, variant) => engine.delete(variant ? ids.orb : ids.body).lastError],
    ["move", (engine, ids, variant) => engine.move(ids.orb, variant ? [1, 2, 0] : [1, 1.5, 0]).lastError],
    ["scale", (engine, ids, variant) => engine.scale(ids.orb, variant ? [1, 1, 1] : [0.75, 1, 1]).lastError],
    ["rotate", (engine, ids, variant) => engine.rotate(ids.orb, variant ? [0, 0.5, 0] : [0, 0, 0]).lastError],
    ["color", (engine, ids, variant) => engine.color(ids.orb, variant ? 0xff0000 : 0x00ff00).lastError],
    ...["metallic", "roughness", "emissive", "pattern", "patternScale", "clearcoat"].map((key) => [`material.${key}`, (engine, ids, variant) => engine.material(ids.orb, { ...matte, [key]: variant ? { metallic: 0.5, roughness: 0.2, emissive: 0.4, pattern: 2, patternScale: 2, clearcoat: 0.5 }[key] : matte[key] }).lastError]),
    ["opacity", (engine, ids, variant) => engine.opacity(ids.orb, variant ? 0.5 : 1).lastError],
    ["transmission", (engine, ids, variant) => engine.transmission(ids.orb, variant ? 0.5 : 0).lastError],
    ["specular", (engine, ids, variant) => engine.specular(ids.orb, variant ? 0.5 : 1).lastError],
    ["lineWidth", (engine, ids, variant) => engine.lineWidth(ids.orb, variant ? 4 : 1).lastError],
    ["opacityMode", (engine, ids, variant) => engine.opacityMode(ids.orb, variant ? "cutout" : "auto").lastError],
    ["absorption", (engine, ids, variant) => engine.absorption(ids.orb, variant ? 0.5 : 0).lastError],
    ["parent", (engine, ids, variant) => engine.parent(ids.orb, variant ? ids.floor : 0).lastError],
    ["uvTransform", (engine, ids, variant) => engine.uvTransform(ids.body, { scale: { x: variant ? 2 : 1, y: 1 }, offset: { x: variant ? 0.25 : 0, y: 0 } }).lastError],
    ["texture", slot("texture")],
    ["normalTexture", slot("normalTexture")],
    ["roughnessTexture", slot("roughnessTexture")],
    ["emissiveTexture", slot("emissiveTexture")],
    ["metallicTexture", slot("metallicTexture")],
    ["aoTexture", slot("aoTexture")],
    ["heightTexture", slot("heightTexture")],
    ["heightScale", (engine, ids, variant) => engine.heightScale(ids.body, variant ? 0.2 : 0).lastError],
    ["shell", (engine, ids, variant) => engine.shell(ids.orb, variant ? { edge: 1, rim: 2 } : { edge: 0, rim: 0 }).lastError],
  ];
  for (const [name, run] of commands) apart(name, run);
  // a label is display, not state: it reaches neither digest
  alike("label", (engine, ids) => engine.label(ids.orb, "one").lastError);
  // a refused command changes nothing, not even the sequence
  const before = fresh();
  base(before);
  const refused = read(before);
  assert.equal(before.move(99, [0, 0, 0]).lastError, -4);
  assert.equal(read(before).stateHash, refused.stateHash);
});

test("two worlds that differ in one command of the world have different world digests", () => {
  const commands = [
    ["camera", (engine, ids, variant) => engine.camera(variant ? [6, 5, 8] : [6, 4, 8], [0, 0.5, 0]).lastError],
    ["light", (engine, ids, variant) => engine.light(variant ? [-4, 8, 5] : [-4, 7, 5], 0xfff1d6).lastError],
    ["lightColor", (engine, ids, variant) => engine.light([-4, 8, 5], variant ? 0xfff1d6 : 0xd6e8ff).lastError],
    ...["exposure", "ambientColor", "ambientIntensity", "aoStrength", "aoRadius", "bloomStrength", "bloomThreshold", "gradeSaturation", "gradeContrast", "gradeVignette", "gradeLift", "gradeGamma", "gradeGain", "gradeTone", "skyStrength", "shadowSoftness", "ssrStrength", "skyBackground", "haze", "starField"].map((key) => [`environment.${key}`, (engine, ids, variant) => engine.environment({ ...quiet, [key]: variant ? { exposure: 1.5, ambientColor: 0xffe0c0, ambientIntensity: 0.5, aoStrength: 1, aoRadius: 0.25, bloomStrength: 0.5, bloomThreshold: 0.5, gradeSaturation: 1.2, gradeContrast: 1.1, gradeVignette: 0.3, gradeLift: 0.05, gradeGamma: 0.9, gradeGain: 1.1, gradeTone: 0.5, skyStrength: 0.5, shadowSoftness: 0.5, ssrStrength: 0.5, skyBackground: 0.5, haze: 0.3, hazeDistance: 4, starField: 0.5 }[key] : quiet[key] }).lastError]),
    ["environment.ambientModel", (engine, ids, variant) => engine.environment({ ...quiet, ambientModel: variant ? "sky" : "hemisphere" }).lastError],
    ["environment.lampShadows", (engine, ids, variant) => engine.environment({ ...quiet, lampShadows: variant ? 1 : 0 }).lastError],
    ["environment.autoExposure", (engine, ids, variant) => engine.environment({ ...quiet, autoExposure: variant ? 0.5 : 0 }).lastError],
    ["environment.hazeOn", (engine, ids, variant) => engine.environment({ ...quiet, haze: 0.3, hazeDistance: variant ? 4 : 8 }).lastError],
    // the distance of a haze that is off reaches the world, as authored, and no behaviour
    ["environment.hazeDistance", (engine, ids, variant) => engine.environment({ ...quiet, hazeDistance: variant ? 4 : 10 }).lastError, "inert"],
  ];
  for (const [name, run, inert] of commands) apart(name, run, inert === "inert");
});

// v0.1 pinned that the camera focal reaches the plan hash and not the state
// hash; the receipt's world digest covers it whatever the state hash does
test("the camera focal names a world and a frame, but not the state hash", () => {
  const build = (focal) => {
    const engine = fresh();
    base(engine);
    assert.equal(engine.cameraFocal([6, 5, 8], [0, 0.5, 0], focal).lastError, 0);
    return read(engine);
  };
  const tuned = build(1.5);
  const wide = build(1.35);
  assert.notEqual(tuned.worldSha256, wide.worldSha256);
  assert.equal(tuned.stateHash, wide.stateHash);
  assert.notEqual(tuned.planSha256, wide.planSha256);
});

test("two worlds that differ in one field of a track, an emitter, a collider, a lamp, a field or a structure have different world digests", () => {
  const keys = { id: 1, target: 0, property: "position", kind: "keys", length: 60, keys: [[0, 0, 1, 0], [60, 1, 1, 0]] };
  // every property a track can drive, with keys inside its own range
  const trackKeys = {
    position: [[0, 1, 1, 0], [60, 2, 1, 0]],
    scale: [[0, 1, 1, 1], [60, 2, 1, 1]],
    rotation: [[0, 0, 0, 0], [60, 1, 0, 0]],
    opacity: [[0, 1, 0, 0], [60, 0.5, 0, 0]],
    emissive: [[0, 0, 0, 0], [60, 0.5, 0, 0]],
    uvOffset: [[0, 0, 0, 0], [60, 0.5, 0, 0]],
    roughness: [[0, 0.5, 0, 0], [60, 0.25, 0, 0]],
    metallic: [[0, 0, 0, 0], [60, 0.5, 0, 0]],
    transmission: [[0, 0, 0, 0], [60, 0.5, 0, 0]],
    clearcoat: [[0, 0, 0, 0], [60, 0.5, 0, 0]],
    color: [[0, 1, 1, 1], [60, 1, 0, 0]],
  };
  const track = (extra) => (engine, ids, variant) => engine.track({ ...keys, target: ids.orb, ...extra(variant) }).lastError;
  const orbit = { id: 2, target: 0, property: "position", kind: "orbit", length: 240, centre: [0, 1, 0], radii: [2, 2], period: 240, phase: 0, yaw: 0 };
  const spring = { id: 3, target: 0, property: "rotation", kind: "spring", length: 120, from: [0, 0, 0], to: [0, 1, 0], omega: 16, damping: 0.5 };
  const noise = { id: 4, target: 0, property: "position", kind: "noise", length: 240, base: [0, 0, 0], amplitude: [1, 0.5, 0.25], frequency: 1, octaves: 2, seed: 7 };
  const withTarget = (spec, change) => (engine, ids, variant) => engine.track({ ...spec, target: ids.orb, ...change(variant) }).lastError;
  const spray = { target: 0, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 };
  const box = { centre: [0, 1, 0], halfExtent: [2, 2, 2] };
  const field = { target: 0, resolution: 8, iterations: 4, diffusivity: 0.5, extinction: 1, emission: 1, operator: "isotropic", anisotropy: 0, lightSteps: 0, edgeFade: 0, ...box };
  const cloud = { target: 0, source: "noise", octaves: 2, frequency: 1, seed: 1, coverage: 0.5, detail: 0.2, warp: 0.2, baseFeather: 0.1, density: 1, scatterOctaves: 1, powder: 0, ambientGradient: 0, resolution: 8, iterations: 4, diffusivity: 0.5, ...box };
  const matter = { target: 0, inner: 3, outer: 9, temperature: 5500, brightness: 1, timeScale: 1, loop: 0, turbulence: 1 };
  const commands = [
    ["track.id", (engine, ids, variant) => engine.track({ ...keys, id: variant ? 2 : 1, target: ids.orb }).lastError],
    ["track.target", (engine, ids, variant) => engine.track({ ...keys, target: variant ? ids.orb : ids.body }).lastError],
    ...["position", "scale", "rotation", "opacity", "emissive", "uvOffset", "roughness", "metallic", "transmission", "clearcoat", "color"].map((property) => [`track.property.${property}`, (engine, ids, variant) => engine.track({ ...keys, target: variant ? ids.orb : ids.body, property, keys: trackKeys[property] }).lastError]),
    ["track.kind", (engine, ids, variant) => engine.track(variant ? { ...keys, target: ids.orb } : { ...orbit, target: ids.orb }).lastError],
    ["track.keys", track((variant) => ({ keys: variant ? [[0, 0, 1, 0], [60, 1, 1, 0]] : [[0, 0, 1, 0], [60, 2, 1, 0]] }))],
    ["track.keyCount", track((variant) => ({ keys: variant ? [[0, 0, 1, 0], [60, 1, 1, 0]] : [[0, 0, 1, 0]] }))],
    ["track.mode", track((variant) => ({ mode: variant ? "loop" : "clamp" }))],
    ["track.interp", track((variant) => ({ interp: variant ? "smooth" : "linear" }))],
    ["track.start", track((variant) => ({ start: variant ? 10 : 0 }))],
    ["track.length", track((variant) => ({ length: variant ? 120 : 60 }))],
    ["track.offset", track((variant) => ({ offset: variant ? 30 : 0 }))],
    ["track.relative", track((variant) => ({ relative: variant }))],
    ["track.angles", (engine, ids, variant) => engine.track({ ...keys, target: ids.orb, property: "rotation", angles: variant, keys: [[0, 0, 0, 0], [60, 1, 0, 0]] }).lastError],
    ["track.wrap", track((variant) => ({ wrap: variant ? [0, 0, 3] : [0, 0, 0] }))],
    ...["centre", "radii", "period", "phase", "yaw"].map((key) => [`track.orbit.${key}`, withTarget(orbit, (variant) => ({ [key]: variant ? { centre: [0, 2, 0], radii: [3, 2], period: 480, phase: 60, yaw: 1 }[key] : orbit[key] }))]),
    ...["from", "to", "omega", "damping"].map((key) => [`track.spring.${key}`, withTarget(spring, (variant) => ({ [key]: variant ? { from: [0, 0, 0.5], to: [0, 2, 0], omega: 8, damping: 1 }[key] : spring[key] }))]),
    ...["base", "amplitude", "frequency", "octaves", "seed"].map((key) => [`track.noise.${key}`, withTarget(noise, (variant) => ({ [key]: variant ? { base: [0, 1, 0], amplitude: [2, 0.5, 0.25], frequency: 2, octaves: 3, seed: 8 }[key] : noise[key] }))]),
    ["track.camera", (engine, ids, variant) => engine.track({ ...keys, target: 0, property: "cameraPosition", keys: variant ? [[0, 6, 5, 8], [60, 6, 5, 8]] : [[0, 6, 5, 8], [60, 7, 5, 8]] }).lastError],
    ["track.lampIntensity", (engine, ids, variant) => { engine.lamp({ target: ids.orb, color: 0xffffff, intensity: 1 }); return engine.track({ ...keys, target: ids.orb, property: "lampIntensity", keys: variant ? [[0, 0, 0, 0], [60, 2, 0, 0]] : [[0, 0, 0, 0], [60, 3, 0, 0]] }).lastError; }],
    ...["count", "speed", "spread", "tilt", "gravity", "life", "period", "seed", "floor", "trail", "burst", "stretch", "phase"].map((key) => [`emitter.${key}`, (engine, ids, variant) => engine.emitter({ ...spray, target: ids.orb, [key]: variant ? { count: 16, speed: 2, spread: 0.4, tilt: 0.2, gravity: 2, life: 60, period: 120, seed: 2, floor: 0, trail: 2, burst: 4, stretch: 1, phase: 10 }[key] : spray[key] }).lastError]),
    ["emitter.collide", (engine, ids, variant) => engine.emitter({ ...spray, target: ids.orb, collide: variant }).lastError],
    ...["restitution", "friction", "drag", "settleSpeed"].map((key) => [`emitter.${key}`, (engine, ids, variant) => engine.emitter({ ...spray, target: ids.orb, collide: true, [key]: variant ? { restitution: 0.5, friction: 0.5, drag: 1, settleSpeed: 0.125 }[key] : { restitution: 0.25, friction: 0.25, drag: 0, settleSpeed: 0.0625 }[key] }).lastError]),
    ["collider.kind", (engine, ids, variant) => engine.collider({ target: ids.floor, kind: variant ? "box" : "sphere", isStatic: false }).lastError],
    ["collider.isStatic", (engine, ids, variant) => engine.collider({ target: ids.floor, kind: "box", isStatic: variant }).lastError],
    ["collider.target", (engine, ids, variant) => engine.collider({ target: variant ? ids.floor : ids.orb, kind: "box", isStatic: true }).lastError],
    ["lamp.color", (engine, ids, variant) => engine.lamp({ target: ids.orb, color: variant ? 0xffffff : 0xff0000, intensity: 1 }).lastError],
    ["lamp.intensity", (engine, ids, variant) => engine.lamp({ target: ids.orb, color: 0xffffff, intensity: variant ? 2 : 1 }).lastError],
    ...["resolution", "iterations", "diffusivity", "extinction", "emission", "anisotropy", "lightSteps", "edgeFade", "normalShading", "rim", "receiveShadow", "castShadow"].map((key) => [`scatter.${key}`, (engine, ids, variant) => { const emitted = engine.emitter({ ...spray, target: ids.orb }); return engine.scatter({ ...field, target: ids.orb, [key]: variant ? { resolution: 16, iterations: 8, diffusivity: 1, extinction: 2, emission: 2, anisotropy: 0.5, lightSteps: 4, edgeFade: 0.4, normalShading: 0.5, rim: 0.5, receiveShadow: 0.5, castShadow: 0.5 }[key] : field[key] }).lastError + emitted.lastError; }]),
    ["scatter.centre", (engine, ids, variant) => { const emitted = engine.emitter({ ...spray, target: ids.orb }); return engine.scatter({ ...field, target: ids.orb, centre: variant ? [0, 1, 0] : [0, 2, 0] }).lastError + emitted.lastError; }],
    ["scatter.halfExtent", (engine, ids, variant) => { const emitted = engine.emitter({ ...spray, target: ids.orb }); return engine.scatter({ ...field, target: ids.orb, halfExtent: variant ? [2, 2, 2] : [3, 2, 2] }).lastError + emitted.lastError; }],
    ["scatter.operator", (engine, ids, variant) => { const emitted = engine.emitter({ ...spray, target: ids.orb }); return engine.scatter({ ...field, target: ids.orb, operator: variant ? "advect" : "isotropic" }).lastError + emitted.lastError; }],
    ["scatter.target", (engine, ids, variant) => { engine.emitter({ ...spray, target: ids.orb }); engine.emitter({ ...spray, target: ids.body }); return engine.scatter({ ...field, target: variant ? ids.orb : ids.body }).lastError; }],
    ...["octaves", "frequency", "seed", "coverage", "detail", "warp", "baseFeather", "density", "scatterOctaves", "powder", "ambientGradient"].map((key) => [`scatter.noise.${key}`, (engine, ids, variant) => engine.scatter({ ...cloud, target: ids.body, [key]: variant ? { octaves: 3, frequency: 2, seed: 2, coverage: 0.7, detail: 0.4, warp: 0.4, baseFeather: 0.2, density: 2, scatterOctaves: 2, powder: 0.5, ambientGradient: 0.5 }[key] : cloud[key] }).lastError]),
    ["spaceTime.radius", (engine, ids, variant) => engine.spaceTime({ target: ids.orb, radius: variant ? 0.5 : 0.25 }).lastError],
    ["spaceTime.extent", (engine, ids, variant) => engine.spaceTime({ target: ids.orb, radius: 0.5, extent: variant ? 8 : 16 }).lastError],
    ["spaceTime.target", (engine, ids, variant) => engine.spaceTime({ target: variant ? ids.orb : ids.body, radius: 0.5 }).lastError],
    ...["inner", "outer", "temperature", "brightness", "timeScale", "loop", "turbulence"].map((key) => [`celestial.${key}`, (engine, ids, variant) => { engine.spaceTime({ target: ids.orb, radius: 0.5 }); return engine.celestial({ ...matter, target: ids.orb, [key]: variant ? { inner: 4, outer: 12, temperature: 6000, brightness: 2, timeScale: 2, loop: 240, turbulence: 0.5 }[key] : matter[key] }).lastError; }]),
    ["clearTrack", (engine, ids, variant) => { engine.track({ ...keys, target: ids.orb }); return (variant ? engine.clearTrack(1) : engine.track({ ...keys, id: 2, target: ids.body })).lastError; }],
    ["clearEmitter", (engine, ids, variant) => { engine.emitter({ ...spray, target: ids.orb }); return (variant ? engine.clearEmitter(ids.orb) : engine.emitter({ ...spray, target: ids.body })).lastError; }],
    ["clearLamp", (engine, ids, variant) => { engine.lamp({ target: ids.orb, color: 0xffffff, intensity: 1 }); return (variant ? engine.clearLamp(ids.orb) : engine.lamp({ target: ids.body, color: 0xffffff, intensity: 1 })).lastError; }],
    ["clearCollider", (engine, ids, variant) => { engine.collider({ target: ids.floor, kind: "box", isStatic: true }); return engine.collider({ target: ids.floor, kind: variant ? "none" : "box", isStatic: false }).lastError; }],
    ["clearScatter", (engine, ids, variant) => { engine.emitter({ ...spray, target: ids.orb }); engine.scatter({ ...field, target: ids.orb }); engine.emitter({ ...spray, target: ids.body }); return (variant ? engine.clearScatter(ids.orb) : engine.scatter({ ...field, target: ids.body })).lastError; }],
    ["clearSpaceTime", (engine, ids, variant) => { engine.spaceTime({ target: ids.orb, radius: 0.5 }); return (variant ? engine.clearSpaceTime(ids.orb) : engine.spaceTime({ target: ids.body, radius: 0.5 })).lastError; }],
    ["clearCelestial", (engine, ids, variant) => { engine.spaceTime({ target: ids.orb, radius: 0.5 }); engine.celestial({ ...matter, target: ids.orb }); return (variant ? engine.clearCelestial(ids.orb) : engine.spaceTime({ target: ids.orb, radius: 0.75 })).lastError; }],
  ];
  for (const [name, run] of commands) apart(name, run);
});

test("what a resource holds reaches the install digest, and the world digest only through its id", () => {
  const per = (mesh, fill) => Array.from({ length: mesh.vertexCount }, () => fill).flat();
  const variants = [
    ["updateMesh", (engine, ids, variant) => { const vertices = engine.installManifest().meshes.find((mesh) => mesh.id === ids.mesh.id).vertices.map((value, index) => (variant && index === 0 ? value + 0.5 : value)); return engine.updateMesh(ids.mesh.id, vertices); }],
    ["vertexColours", (engine, ids, variant) => engine.vertexColours(ids.mesh.id, per(ids.mesh, variant ? [1, 0, 0] : [0, 1, 0])).lastError],
    ["bake", (engine, ids, variant) => engine.bakeMesh(ids.mesh.id, variant ? { curvature: true } : { thickness: true }).lastError],
    ["skin", (engine, ids, variant) => { const bone = engine.spawn({ shape: "orb", scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned; engine.opacityMode(bone, "hidden"); return engine.skin(ids.mesh.id, { bones: [bone], indices: per(ids.mesh, [0, 0, 0, 0]), weights: per(ids.mesh, variant ? [1, 0, 0, 0] : [0.5, 0.5, 0, 0]) }).lastError; }],
    ["texture bytes", (engine, ids, variant) => { const texture = engine.uploadTexture({ width: 4, height: 4, pixels: new Uint8Array(64).fill(variant ? 200 : 201), wrap: 1, filter: 1 }); return engine.texture(ids.body, texture.id).lastError; }],
    ["texture filter", (engine, ids, variant) => { const texture = engine.uploadTexture({ width: 4, height: 4, pixels: new Uint8Array(64).fill(200), wrap: 1, filter: variant ? 1 : 0 }); return engine.texture(ids.body, texture.id).lastError; }],
  ];
  for (const [name, run] of variants) {
    const build = (variant) => {
      const engine = fresh();
      const ids = base(engine);
      assert.equal(run(engine, ids, variant) ?? 0, 0, name);
      return read(engine);
    };
    const one = build(true);
    const two = build(false);
    assert.notEqual(one.installSha256, two.installSha256, `${name}: the install digest`);
    assert.equal(one.worldSha256, two.worldSha256, `${name}: the world digest`);
    assert.equal(one.stateHash, two.stateHash, `${name}: the state hash`);
  }
  // a resource nothing draws is not installed: it reaches no digest
  const engine = fresh();
  const ids = base(engine);
  const before = read(engine);
  engine.uploadMesh(new Array(24).fill(0), [0, 1, 2]);
  engine.uploadTexture({ width: 4, height: 4, pixels: new Uint8Array(64).fill(9), wrap: 1, filter: 1 });
  const after = read(engine);
  assert.deepEqual([after.worldSha256, after.installSha256, after.planSha256], [before.worldSha256, before.installSha256, before.planSha256]);
  // the same content in the same ids is the same install, whatever made it
  const twin = fresh();
  base(twin);
  assert.equal(read(twin).installSha256, before.installSha256);
});

test("the plan digest is the frame's: the tick moves it and nothing else, and so does the frame size", () => {
  const engine = fresh();
  const ids = base(engine);
  engine.track({ id: 1, target: ids.orb, property: "position", kind: "keys", length: 60, keys: [[0, 1, 1, 0], [60, 2, 1, 0]] });
  const first = read(engine);
  engine.renderAt(30);
  const middle = read(engine);
  assert.equal(middle.tick, 30);
  assert.notEqual(middle.planSha256, first.planSha256);
  assert.deepEqual([middle.worldSha256, middle.installSha256], [first.worldSha256, first.installSha256]);
  engine.renderAt(0);
  assert.equal(read(engine).planSha256, first.planSha256, "the same tick gives the plan back");
  // frameSize is a command, so it spends a sequence: two engines told the same
  // commands apart from the frame size differ in the plan alone
  const sized = (width, height) => {
    const other = fresh();
    base(other);
    other.track({ id: 1, target: ids.orb, property: "position", kind: "keys", length: 60, keys: [[0, 1, 1, 0], [60, 2, 1, 0]] });
    other.frameSize(width, height);
    return read(other);
  };
  const wide = sized(768, 480);
  const narrow = sized(320, 240);
  assert.deepEqual([wide.worldSha256, wide.installSha256], [narrow.worldSha256, narrow.installSha256]);
  assert.notEqual(wide.planSha256, narrow.planSha256);
});

test("inside a revision the digests describe the candidate, and a rollback brings the published ones back", () => {
  const engine = fresh();
  const ids = base(engine);
  const published = read(engine);
  assert.equal(engine.beginRevision(), 0);
  engine.move(ids.orb, [2, 2, 0]);
  const staged = read(engine);
  assert.equal(staged.staged, true);
  assert.notEqual(staged.worldSha256, published.worldSha256);
  assert.equal(engine.rollbackRevision(), 0);
  assert.deepEqual([read(engine).worldSha256, read(engine).installSha256], [published.worldSha256, published.installSha256]);
  // a batch that carries its receipt
  const quiet = engine.patchScene({ ops: [{ method: "move", args: [ids.orb, [3, 1, 0]] }] });
  assert.equal(quiet.canonical, null, "no receipt unless it is asked for");
  const batch = engine.patchScene({ ops: [{ method: "move", args: [ids.orb, [2, 3, 0]] }], canonical: true });
  assert.equal(batch.code, 0);
  assert.deepEqual(batch.diagnostics, [], "canonical is a known key");
  const now = engine.canonicalDigest();
  assert.deepEqual([batch.canonical.staged, batch.canonical.tick, batch.canonical.sequence, batch.canonical.worldSha256, batch.canonical.installSha256, batch.canonical.planSha256], [false, now.tick, now.sequence, now.worldSha256, now.installSha256, now.planSha256]);
  assert.notEqual(batch.canonical.worldSha256, published.worldSha256);
  // a refused batch leaves no receipt, and the one before still reads the same
  const refused = engine.patchScene({ ops: [{ method: "move", args: [99, [0, 0, 0]] }], canonical: true });
  assert.deepEqual([refused.code, refused.canonical], [-4, null]);
  assert.deepEqual([read(engine).worldSha256, read(engine).installSha256, read(engine).planSha256], [now.worldSha256, now.installSha256, now.planSha256]);
});

test("what a receipt costs: a plan evaluation and a pass over the installed bytes", () => {
  const engine = fresh();
  // a digest reads the scene and changes nothing, so each cost is the quickest of three:
  // on a loaded machine a reading can be held up for a time slice
  const digest = () => Math.min(engine.canonicalDigest().ms, engine.canonicalDigest().ms, engine.canonicalDigest().ms);
  base(engine);
  const small = digest();
  assert.ok(small > 0 && small < 500, `a small scene took ${small} ms`);
  const tile = new Uint8Array(512 * 512 * 4).fill(9);
  const texture = engine.uploadTexture({ width: 512, height: 512, pixels: tile, wrap: 1, filter: 1 });
  for (let index = 0; index < 8; index += 1) {
    const id = engine.spawn({ shape: "cube", position: [index - 4, 1, 3] }).lastSpawned;
    engine.texture(id, texture.id);
  }
  const shared = digest();
  // one texture however many entities wear it: a megabyte is read once
  assert.ok(shared < 400, `one megabyte of texture took ${shared} ms`);
  let worn = read(engine).installSha256;
  for (let index = 1; index < 8; index += 1) {
    const other = engine.uploadTexture({ width: 512, height: 512, pixels: new Uint8Array(512 * 512 * 4).fill(index), wrap: 1, filter: 1 });
    engine.normalTexture(index + 1, other.id);
    // every texture worn is in the digest: each one moves it. That is what says the eight
    // are read, and it is read, not timed — the ratio of two times is the ratio of two
    // stalls (at a load of thirty-five one megabyte read 36 ms in all three of its tries
    // and eight read 72 ms)
    const now = read(engine).installSha256;
    assert.notEqual(now, worn, `the ${index}th texture, worn, left the install digest where it was`);
    worn = now;
  }
  const eight = digest();
  // eight megabytes of texture read once each: about ten milliseconds a megabyte in Node
  assert.ok(eight < 8000, `eight megabytes of texture took ${eight} ms`);
});

test("a plan the engine cannot render in one call is a receipt with the plan's code, and the diagnostics say why", () => {
  const engine = fresh();
  const floor = engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [6, 0.25, 6] }).lastSpawned;
  const nozzle = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.2, 0.2, 0.2] }).lastSpawned;
  assert.equal(engine.collider({ target: floor, kind: "box", isStatic: true }).lastError, 0);
  assert.equal(engine.emitter({ target: nozzle, count: 4, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, collide: true }).lastError, 0);
  let reached = 0;
  while (reached < 3700) reached = engine.warmSimulation(3700, 1000).reachedTick;
  assert.equal(engine.renderAt(3700).tick, 3700);
  const whole = engine.canonicalDigest();
  assert.deepEqual([whole.code, whole.tick], [0, 3700]);
  // the ops are accepted; the plan at this tick now needs more steps than one call may take
  const batch = engine.patchScene({ ops: [{ method: "move", args: [floor, [0.5, -0.5, 0]] }], canonical: true });
  assert.equal(batch.code, 0);
  assert.equal(batch.canonical.code, -8);
  assert.deepEqual(batch.diagnostics.map((item) => [item.code, item.severity, item.command]), [["AF206", "error", "canonicalDigest"]]);
  assert.notEqual(batch.canonical.worldSha256, whole.worldSha256);
  const refused = engine.canonicalDigest();
  assert.equal(refused.code, -8);
  assert.deepEqual([refused.worldSha256, refused.installSha256, refused.planSha256], [batch.canonical.worldSha256, batch.canonical.installSha256, batch.canonical.planSha256]);
  assert.equal(engine.lastCode, -8);
  // what the diagnostic says: warming the simulation in chunks brings the plan back
  assert.equal(engine.warmSimulation(3700, 2000).code, 0);
  const warmed = engine.canonicalDigest();
  assert.deepEqual([warmed.code, engine.lastCode], [0, 0]);
  assert.equal(warmed.worldSha256, refused.worldSha256);
  assert.notEqual(warmed.planSha256, refused.planSha256);
});

test("a lamp that was cleared leaves no word behind: the canonical digests read the scene and not its history", () => {
  // the lamp words of the install and plan headers used to be written only for the lamps a frame had, so a scene
  // that had shown a lamp kept its words after the lamp was cleared and the digests depended on what came before
  const cleared = fresh();
  cleared.reset(5);
  const orb = cleared.spawn({ shape: "orb", position: [0, 1, 0] }).lastSpawned;
  assert.equal(cleared.lamp({ target: orb, color: 0xffeedd, intensity: 2 }).lastError, 0);
  assert.equal(cleared.renderAt(0).lamps.length, 1);
  assert.equal(cleared.clearLamp(orb).lastError, 0);
  const never = fresh();
  never.reset(5);
  never.spawn({ shape: "orb", position: [0, 1, 0] }).lastSpawned;
  // the same count of commands, two of which changed nothing
  never.ping();
  never.ping();
  const { ms: _, ...after } = cleared.canonicalDigest();
  const { ms: __, ...without } = never.canonicalDigest();
  assert.deepEqual(after, without);
  assert.notEqual(cleared.observe().stateHashHex, fresh().reset(5).stateHashHex);
});
