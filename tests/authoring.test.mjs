import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, scene } from "./helpers.mjs";
import { REPAIRS, SCENES, TOPICS } from "../scripts/agent/lib.mjs";

test("rejected commands explain themselves with a code, a parameter and a range", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  const orb = engine.spawn({ shape: "orb" }).lastSpawned;
  assert.equal(engine.spawn({ shape: "orb" }).diagnostics.length, 0);
  const lamp = engine.lamp({ target: orb, color: 0xffffff, intensity: 9 });
  assert.equal(lamp.lastError, -5);
  assert.deepEqual(lamp.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", "intensity"]]);
  assert.match(lamp.diagnostics[0].message, /intensity must be from 0 to 8; got 9/);
  const track = engine.track({ id: 130, target: orb, property: "position", kind: "keys", length: 60, keys: [[0, 0, 0, 0]] });
  assert.deepEqual(track.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", "id"]]);
  assert.match(track.diagnostics[0].message, /an integer from 1 to 128; got 130/);
  const kind = engine.track({ id: 1, target: orb, property: "position", kind: "nois", length: 60 });
  assert.equal(kind.lastError, -2);
  assert.equal(kind.diagnostics[0].code, "AF101");
  assert.match(kind.diagnostics[0].message, /kind must be one of keys, orbit, spring, noise, oscillate, rate, pattern, periodicNoise; got nois; did you mean noise\?/);
  // an unknown key is a warning, and the command still runs with the default
  const warned = engine.track({ id: 1, target: orb, property: "position", kind: "noise", length: 60, base: [0, 0, 0], amplitude: [1, 0, 0], frecuency: 2, octaves: 1, seed: 1 });
  assert.equal(warned.lastError, -5);
  const typo = warned.diagnostics.find((entry) => entry.code === "AF201");
  assert.equal(typo.severity, "warning");
  assert.equal(typo.param, "frecuency");
  assert.match(typo.message, /did you mean frequency\?/);
  assert.ok(warned.diagnostics.some((entry) => entry.code === "AF202" && entry.param === "frequency"));
  assert.equal(engine.track({ id: 1, target: orb, property: "position", kind: "noise", length: 60, base: [0, 0, 0], amplitude: [1, 0, 0], frequency: 2, octaves: 1, seed: 1 }).diagnostics.length, 0);
  // a broken reference names the id it was given
  const missing = engine.move(99, [0, 1, 0]);
  assert.equal(missing.lastError, -4);
  assert.equal(missing.diagnostics[0].code, "AF204");
  const absent = engine.lamp({ target: 99, intensity: 1 });
  assert.match(absent.diagnostics[0].message, /target 99/);
  // an id given positionally is not in the config, so the message does not pretend to show it
  assert.match(engine.material(99, { roughness: 0.2 }).diagnostics[0].message, /^there is no entity or resource with that id \(ids come from/);
  // a camera coordinate beyond the world is refused with the same code as a coincident one
  assert.match(engine.camera([0, 4, 2_000_000_000], [0, 0, 0]).diagnostics[0].message, /both lie within -1073741824\.\.1073741824/);
  // and the positional camera commands explain themselves when called directly, not only inside a batch
  assert.deepEqual([engine.camera([0, 4, 2_000_000_000], [0, 0, 0]).diagnostics[0].code, engine.cameraFocal([0, 4, 8], [0, 0, 0], 99).diagnostics[0].code], ["AF203", "AF200"]);
  assert.match(engine.cameraFocal([0, 4, 8], [0, 0, 0], 99).diagnostics[0].message, /^a value is outside what cameraFocal accepts\. .*focal within 0\.25\.\.12\.$/);
  // a transaction reports the first failing command in words
  assert.throws(() => {
    engine.transact(() => {
      engine.spawn({ shape: "orb" });
      engine.lamp({ target: orb, intensity: 9 });
      engine.spawn({ shape: "orb" });
    });
  }, /intensity must be from 0 to 8; got 9/);
  assert.ok(engine.diagnosticCodes().every((entry) => /^AF[1-3]\d\d$/.test(entry.code)));
});

test("a value that is not a number is rejected, never read as zero or wrapped", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  const orb = engine.spawn({ shape: "orb" }).lastSpawned;
  const camera = JSON.stringify(engine.renderPlan().camera);
  let stills = 0;
  engine.setRenderer({
    ensureInstallation: () => ({ id: "stub", revision: 0, hash: "0000000000000000", capacity: 1 }),
    renderStill: () => { stills += 1; },
  });
  const rejects = (label, run, param) => {
    const before = engine.observe().stateHash;
    const result = run();
    assert.ok(result.lastError < 0, `${label} was accepted (${result.lastError})`);
    assert.equal(engine.observe().stateHash, before, `${label} changed the state`);
    if (param) assert.deepEqual(result.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", param]], label);
    return result;
  };
  // a config names the parameter that was not a number
  rejects("NaN position", () => engine.spawn({ shape: "orb", position: [NaN, 0, 0] }), "position");
  rejects("infinite rotation", () => engine.spawn({ shape: "orb", rotation: [0, Infinity, 0] }), "rotation");
  rejects("numeric string in a scale", () => engine.spawn({ shape: "orb", scale: [1, "2", 1] }), "scale");
  rejects("roughness NaN", () => engine.material(orb, { roughness: NaN }), "roughness");
  rejects("haze NaN", () => engine.environment({ haze: NaN }), "haze");
  rejects("lamp intensity NaN", () => engine.lamp({ target: orb, color: 0xffffff, intensity: NaN }), "intensity");
  rejects("emitter speed NaN", () => engine.emitter({ target: orb, count: 4, speed: NaN, life: 60 }), "speed");
  // a seed is a free integer, so nothing ranges it: it is still refused
  rejects("emitter seed NaN", () => engine.emitter({ target: orb, count: 4, speed: 1, life: 60, seed: NaN }), "seed");
  rejects("key value NaN", () => engine.track({ id: 1, target: orb, property: "position", kind: "keys", length: 60, keys: [[0, NaN, 0, 0]] }), "keys");
  // 2^32 + 5 used to wrap to tick 5
  rejects("key tick beyond an Int32", () => engine.track({ id: 2, target: orb, property: "position", kind: "keys", length: 60, keys: [[4294967301, 0, 1, 0]] }), "keys");
  rejects("structure radius NaN", () => engine.spaceTime({ target: orb, radius: NaN }), "radius");
  rejects("matter temperature NaN", () => engine.celestial({ target: orb, temperature: NaN }), "temperature");
  rejects("star field NaN", () => engine.environment({ starField: NaN }), "starField");
  rejects("collider flag NaN", () => engine.collider({ target: orb, kind: "box", isStatic: NaN }), "isStatic");
  // a positional command has no parameter to name; it is still refused
  rejects("camera NaN", () => engine.cameraFocal([0, 6, NaN], [0, 0, 0], 2.2));
  assert.equal(JSON.stringify(engine.renderPlan().camera), camera);
  rejects("camera with a short vector", () => engine.cameraFocal([0, 4], [0, 0, 0], 2.2));
  rejects("camera with a string vector", () => engine.cameraFocal("abc", [0, 0, 0], 2.2));
  rejects("light position NaN", () => engine.light([NaN, 8, 5], 0xfff1d6));
  rejects("light colour NaN", () => engine.light([0, 12, 5], NaN));
  rejects("scale NaN", () => engine.scale(orb, [2, NaN, 2]));
  rejects("scale with a short vector", () => engine.scale(orb, [2, 2]));
  rejects("rotation NaN", () => engine.rotate(orb, [NaN, 0, 0]));
  rejects("move NaN", () => engine.move(orb, [NaN, 0, 0]));
  rejects("opacity NaN", () => engine.opacity(orb, NaN));
  rejects("colour NaN", () => engine.color(orb, NaN));
  rejects("frame width NaN", () => engine.frameSize(NaN, 480));
  assert.deepEqual([engine.observe().frameWidth, engine.observe().frameHeight], [768, 480]);
  // an id that is not a number never aliases a live entity
  for (const id of [4294967301, NaN, "abc", null]) {
    assert.equal(engine.delete(id).lastError, -4, `delete(${id})`);
    assert.equal(engine.observe().entities.some((entity) => entity.id === orb), true);
  }
  assert.equal(rejects("reset seed NaN", () => engine.reset(NaN)).lastError, -5);
  assert.throws(() => engine.renderAt(NaN), /Invalid tick/);
  assert.throws(() => engine.renderAt(4294967301), /Invalid tick/);
  assert.throws(() => engine.sampleScatter(NaN), /Invalid tick/);
  // the paths that build their own buffers refuse the same values
  const meshCount = engine.meshCount();
  assert.equal(engine.buildMesh({ kind: "sphere", radius: NaN }).code, -5);
  assert.equal(engine.buildMesh({ kind: "tube", path: [[0, 0, 0], [0, 1, 0]], radius: 0.1, miter: NaN }).code, -5);
  assert.equal(engine.meshCount(), meshCount);
  const plane = engine.buildMesh({ kind: "plane" });
  assert.equal(plane.code, 0);
  assert.equal(engine.meshCount(), meshCount + 1);
  assert.deepEqual(engine.bakeMesh(plane.id, { thickness: NaN }).diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", "thickness"]]);
  assert.deepEqual(engine.bakeMesh(plane.id, { thickness: "yes" }).diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", "thickness"]]);
  assert.equal(engine.meshBake(plane.id), null);
  assert.equal(engine.bakeMesh(plane.id, { thickness: 0.5 }).lastError, 0);
  assert.notEqual(engine.meshBake(plane.id), null);
  const textures = engine.installManifest().textures.length;
  assert.equal(engine.uploadProceduralTexture({ kind: "wood", width: 32, height: 32, seed: NaN }).code, -5);
  assert.equal(engine.installManifest().textures.length, textures);
  assert.deepEqual(rejects("still aperture NaN", () => engine.still({ aperture: NaN })).diagnostics.map((entry) => entry.param), ["aperture"]);
  rejects("still focus null", () => engine.still({ focus: null }), "focus");
  rejects("still tick beyond an Int32", () => engine.still({ tick: 4294967301 }), "tick");
  assert.equal(stills, 0);
  assert.equal(engine.diffusionReset(NaN), -5);
  assert.equal(engine.diffusionLearn(new Array(16).fill(0.5), 4, 4, 1, NaN).code, -5);
  assert.equal(engine.diffusionLearn(new Array(16).fill(NaN), 4, 4, 1, 5).code, -5);
  assert.equal(engine.diffusionDenoise(new Array(16).fill(0.5), 4, 4, 1, NaN).code, -5);
  // a flag may be a boolean, and an omitted value still takes its default
  assert.equal(engine.collider({ target: orb, kind: "box", isStatic: true }).lastError, 0);
  assert.equal(engine.environment({ haze: undefined }).lastError, 0);
  assert.equal(engine.spawn({ shape: "orb", position: [0, 2, 0] }).lastError, 0);
});

test("lint reports an empty, unseen, engulfing or microscopic scene", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  assert.ok(engine.lint().findings.some((finding) => finding.code === "AF311"));
  engine.spawn({ shape: "orb", scale: [1, 1, 1] });
  engine.camera([0, 0, 5], [0, 0, 0]);
  const framed = engine.lint();
  assert.deepEqual(framed.findings, []);
  assert.equal(framed.inView, 1);
  assert.ok(framed.coverage > 0.02 && framed.coverage < 0.2, `coverage ${framed.coverage}`);
  engine.camera([0, 0, 5], [0, 0, 10]);
  assert.ok(engine.lint().findings.some((finding) => finding.code === "AF314"));
  engine.camera([0, 0.2, 0.2], [0, 0, 5]);
  assert.ok(engine.lint().findings.some((finding) => finding.code === "AF312"));
  engine.camera([0, 0, 5], [0, 0, 0]);
  engine.scale(1, [0.05, 0.05, 0.05]);
  assert.ok(engine.lint().findings.some((finding) => finding.code === "AF315"));
  engine.scale(1, [1, 1, 1]);
  engine.camera([0, 0, 0.5], [0, 0, 5]);
  const close = engine.lint();
  assert.ok(close.findings.some((finding) => finding.code === "AF316") || close.findings.some((finding) => finding.code === "AF312"));
  // one entity out of view is a warning that names it
  engine.camera([0, 0, 5], [0, 0, 0]);
  const far = engine.spawn({ shape: "orb", position: [0, 0, -15], scale: [0.1, 0.1, 0.1] }).lastSpawned;
  const side = engine.lint().findings.find((finding) => finding.code === "AF313");
  assert.ok(side === undefined || side.entities.includes(far), JSON.stringify(side));
});

test("lint readiness reports the nine rulers and warns only when asked", () => {
  const engine = create_agent_field(bytes);
  const rulers = (report) => Object.fromEntries(report.readiness.map((entry) => [entry.ruler, entry.status]));
  engine.reset(6);
  const empty = engine.lint();
  assert.equal(empty.readiness.length, 9);
  assert.equal(empty.findings.some((finding) => finding.code === "AF319"), false);
  assert.deepEqual(rulers(empty), {
    topology: "not-applicable",
    faceBudget: "not-applicable",
    uv: "not-applicable",
    pbr: "not-applicable",
    engineImport: "present",
    lod: "not-applicable",
    rigging: "not-applicable",
    editable: "present",
    physicsMetadata: "not-applicable",
  });

  const plane = engine.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 4, segmentsZ: 4 });
  const body = engine.spawnMesh({ meshId: plane.id }).lastSpawned;
  engine.camera([0, 2, 4], [0, 0, 0]);
  const open = engine.lint({ readiness: true });
  assert.equal(rulers(open).topology, "missing");
  assert.equal(rulers(open).uv, "present");
  assert.equal(rulers(open).pbr, "present");
  assert.ok(open.findings.some((finding) => finding.code === "AF319" && finding.message.includes("topology")));

  engine.delete(body);
  const legacyBox = engine.buildMesh({ kind: "box" });
  const legacyBody = engine.spawnMesh({ meshId: legacyBox.id }).lastSpawned;
  const overlapped = engine.lint({ readiness: true });
  assert.equal(rulers(overlapped).uv, "missing");
  assert.ok(overlapped.findings.some((finding) => finding.code === "AF319" && finding.message.includes("uv")));
  // the builder writes a box as 24 vertices over 8 places: its edges are uv
  // seams, not boundary edges, so the closed box passes the topology ruler
  assert.equal(rulers(overlapped).topology, "present");

  engine.delete(legacyBody);
  const atlasBox = engine.buildMesh({ kind: "box", uvLayout: "atlas" });
  engine.spawnMesh({ meshId: atlasBox.id });
  const boxed = rulers(engine.lint({ readiness: true }));
  assert.equal(boxed.uv, "present");
  assert.equal(boxed.topology, "present");

  const skinned = engine.buildMesh({ kind: "plane", width: 1, depth: 1, segmentsX: 2, segmentsZ: 2 });
  const skinnedBody = engine.spawnMesh({ meshId: skinned.id }).lastSpawned;
  const bone = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1] }).lastSpawned;
  const count = skinned.vertexCount;
  assert.equal(engine.skin(skinned.id, {
    bones: [bone],
    indices: Array.from({ length: count }, () => [0, 0, 0, 0]).flat(),
    weights: Array.from({ length: count }, () => [1, 0, 0, 0]).flat(),
  }).lastError, 0);
  const rigged = engine.lint({ readiness: true });
  assert.equal(rulers(rigged).rigging, "present");
  assert.ok(rigged.readiness.every((entry) => ["present", "missing", "not-applicable"].includes(entry.status)));
  assert.ok(skinnedBody > 0);
});

test("the API schema is the single source of truth for what the core accepts", () => {
  const engine = create_agent_field(bytes);
  const schema = engine.apiSchema();
  const names = schema.map((entry) => entry.name);
  for (const required of ["spawn", "lamp", "emitter", "track", "environment", "collider", "material", "spaceTime", "celestial", "skin", "clearSkin", "vertexColours", "parent", "delete", "color"]) {
    assert.ok(names.includes(required), required);
  }
  // every command a batch accepts is in the table: an agent cannot use what the reference does not say
  const batchMethods = ["absorption", "aoTexture", "assetBudget", "bakeMesh", "bind", "buildMesh", "camera", "cameraFocal", "celestial", "clearCelestial", "clearEmitter", "clearLamp", "clearScatter", "clearSkin", "clearSpaceTime", "clearTrack", "collider", "color", "delete", "emissiveTexture", "emitter", "environment", "heightScale", "heightTexture", "ior", "label", "lamp", "light", "material", "metallicTexture", "move", "normalTexture", "opacity", "opacityMode", "paint", "parent", "releaseMesh", "releaseTexture", "roughnessTexture", "rotate", "scale", "scatter", "skeleton", "skin", "spaceTime", "spawn", "subdivide", "strand", "drape", "spawnMesh", "specular", "texture", "track", "transmission", "uploadMesh", "uploadProceduralTexture", "uploadTexture", "uvTransform", "vertexColours", "worldBudget"];
  assert.deepEqual(batchMethods.filter((method) => !names.includes(method)), []);
  engine.reset(2);
  const mesh = engine.buildMesh({ kind: "box" });
  const spring = { kind: "spring", from: [0, 0, 0], to: [1, 0, 0], omega: 16, damping: 0.5 };
  const noise = { kind: "noise", base: [0, 0, 0], amplitude: [0.5, 0, 0], frequency: 1, octaves: 1, seed: 1 };
  const bases = {
    spawn: () => [[{ shape: "orb" }], 0],
    spawnMesh: () => [[{ meshId: mesh.id }], 0],
    color: () => [[1, 0x808080], 1],
    uploadTexture: () => [[{ width: 1, height: 1, pixels: [0, 0, 0, 255], wrap: 0, filter: 0 }], 0],
    uploadProceduralTexture: () => [[{ kind: "wood", width: 4, height: 4, seed: 1 }], 0],
    releaseMesh: () => {
      // the upper bound is the store's last slot, so the store is full when it is probed
      const triangle = [0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1];
      while (engine.meshCount() < 128) engine.uploadMesh(triangle, [0, 1, 2]);
      return [[128], 0];
    },
    releaseTexture: () => {
      while (engine.textureCount() < 64) engine.uploadTexture({ width: 1, height: 1, pixels: [0, 0, 0, 255], wrap: 0, filter: 0 });
      return [[64], 0];
    },
    material: (target) => [[target, { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 }], 1],
    ior: (target) => [[target, 1.5], 1],
    shell: (target) => [[target, { edge: 0, rim: 0 }], 1],
    lamp: (target) => [[{ target, color: 0xffffff, intensity: 1 }], 0],
    spaceTime: (target) => [[{ target, radius: 0.5 }], 0],
    celestial: (target) => {
      engine.spaceTime({ target, radius: 0.5 });
      return [[{ target, inner: 3, outer: 9, temperature: 5500, brightness: 1, timeScale: 1, loop: 0, turbulence: 1 }], 0];
    },
    emitter: (target) => [[{ target, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 }], 0],
    track: (target, param) => [[{ id: 1, target, property: "position", kind: "keys", length: 60, keys: [[0, 0, 0, 0]], ...(param === "omega" || param === "damping" ? spring : {}), ...(param === "frequency" || param === "octaves" ? noise : {}) }], 0],
    environment: () => [[{}], 0],
    worldBudget: () => [[{ entities: 64 }], 0],
    assetBudget: () => [[{ tier: "default" }], 0],
    collider: (target) => [[{ target, kind: "box", isStatic: false }], 0],
    scatter: (target, param) => {
      // the density parameters only exist for a noise-source field
      if (["octaves", "frequency", "seed", "coverage", "detail", "warp", "baseFeather", "density"].includes(param)) {
        return [[{ target, source: "noise", octaves: 3, frequency: 1, seed: 1, coverage: 0.5, detail: 0.2, warp: 0.2, baseFeather: 0.1, density: 1, centre: [0, 0, 0], halfExtent: [1, 1, 1] }], 0];
      }
      engine.emitter({ target, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 });
      return [[{ target, resolution: 8, iterations: 4, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [1, 1, 1] }], 0];
    },
  };
  // these depend on another parameter and are covered by their own tests
  const relational = new Set(["emitter.life", "emitter.period", "emitter.burst", "emitter.phase", "track.start", "track.length", "track.offset", "spaceTime.extent", "celestial.outer", "uploadTexture.width", "uploadTexture.height", "uploadProceduralTexture.width", "uploadProceduralTexture.height"]);
  const vectors = new Set(["spawn.position", "spawn.scale", "spawn.rotation", "spawnMesh.position", "spawnMesh.scale", "spawnMesh.rotation", "track.wrap", "vertexColours.colours"]);
  const run = (name, param, value) => {
    engine.reset(9);
    const target = engine.spawn({ shape: "orb" }).lastSpawned;
    const [args, configIndex] = bases[name](target, param.name);
    // a positional parameter replaces its argument; a key goes into the config
    if (args[configIndex] !== null && typeof args[configIndex] === "object") args[configIndex][param.name] = value;
    else args[configIndex] = value;
    const result = engine[name](...args);
    return result.lastError ?? result.code;
  };
  let probed = 0;
  for (const entry of schema) {
    if (!bases[entry.name]) continue;
    for (const param of entry.params) {
      if (param.choices) {
        const code = run(entry.name, param, "zzz");
        assert.ok(code < 0, `${entry.name}.${param.name} accepted zzz`);
        continue;
      }
      if (param.low === undefined || relational.has(`${entry.name}.${param.name}`)) continue;
      const step = param.whole ? 1 : Math.max(0.001, (param.high - param.low) / 2000);
      const at = (value) => (param.vector ? [value, param.openLow ? 1 : 0, param.openLow ? 1 : 0] : value);
      // a range may be open at its top: then the value just below the top is the most that goes in
      const upper = param.openHigh ? param.high - step : param.high;
      assert.equal(run(entry.name, param, at(upper)), 0, `${entry.name}.${param.name} rejected ${upper}, the most its range holds`);
      const past = param.openHigh ? param.high : param.high + step;
      assert.ok(run(entry.name, param, at(past)) < 0, `${entry.name}.${param.name} accepted ${past}, past its range`);
      if (param.openLow) {
        assert.ok(run(entry.name, param, at(param.low)) < 0, `${entry.name}.${param.name} accepted ${param.low} at its open lower bound`);
        assert.equal(run(entry.name, param, at(param.low + step)), 0, `${entry.name}.${param.name} rejected ${param.low + step} just above its lower bound`);
      } else {
        assert.equal(run(entry.name, param, at(param.low)), 0, `${entry.name}.${param.name} rejected its minimum ${param.low}`);
        assert.ok(run(entry.name, param, at(param.low - step)) < 0, `${entry.name}.${param.name} accepted ${param.low - step} below its minimum`);
      }
      probed += 1;
    }
  }
  const vectorParams = schema.flatMap((entry) => entry.params.filter((param) => param.vector).map((param) => `${entry.name}.${param.name}`));
  assert.deepEqual(new Set(vectorParams), vectors);
  // every bounded parameter of every covered command was probed, except the relational ones
  const boundedTotal = schema.filter((entry) => bases[entry.name]).flatMap((entry) => entry.params).filter((param) => !param.choices && param.low !== undefined && !relational.has(`${schema.find((e) => e.params.includes(param)).name}.${param.name}`)).length;
  assert.equal(probed, boundedTotal, `probed ${probed} of ${boundedTotal} bounded parameters`);
});

test("a fraction where the schema table says integer is refused and named: nothing cuts 8.5 down to 8", () => {
  const engine = create_agent_field(bytes);
  const schema = engine.apiSchema();
  const mesh = engine.buildMesh({ kind: "box" });
  const texture = engine.uploadTexture({ width: 2, height: 2, pixels: new Uint8Array(16).fill(255), wrap: 0, filter: 0 });
  const spring = { kind: "spring", from: [0, 0, 0], to: [1, 0, 0], omega: 16, damping: 0.5 };
  const noise = { kind: "noise", base: [0, 0, 0], amplitude: [0.5, 0, 0], frequency: 1, octaves: 1, seed: 1 };
  const orbit = { kind: "orbit", centre: [0, 0, 0], radii: [1, 1], period: 60, phase: 0 };
  const emitter = (target) => ({ target, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 });
  const density = { octaves: 3, frequency: 1, seed: 1, coverage: 0.5, detail: 0.2, warp: 0.2, baseFeather: 0.1, density: 1, centre: [0, 0, 0], halfExtent: [1, 1, 1] };
  // the commands whose integers come in a config object: a valid call per
  // command, with the kind a parameter only exists for
  const configs = {
    spawn: () => ({ shape: "orb" }),
    spawnMesh: () => ({ meshId: mesh.id }),
    worldBudget: () => ({ entities: 64 }),
    lamp: (target) => ({ target, color: 0xffffff, intensity: 1 }),
    spaceTime: (target) => ({ target, radius: 0.5 }),
    celestial: (target) => {
      engine.spaceTime({ target, radius: 0.5 });
      return { target, inner: 3, outer: 9, temperature: 5500, brightness: 1, timeScale: 1, loop: 0, turbulence: 1 };
    },
    collider: (target) => ({ target, kind: "box", isStatic: false }),
    emitter,
    track: (target, param) => ({ id: 1, target, property: "position", kind: "keys", length: 60, keys: [[0, 0, 0, 0]], ...(param === "omega" || param === "damping" ? spring : {}), ...(param === "octaves" || param === "seed" ? noise : {}), ...(param === "period" || param === "phase" ? orbit : {}) }),
    environment: () => ({}),
    scatter: (target, param) => {
      if (["octaves", "seed"].includes(param)) return { target, source: "noise", ...density };
      engine.emitter(emitter(target));
      return { target, resolution: 8, iterations: 4, diffusivity: 0.5, extinction: 1, emission: 1, centre: [0, 0, 0], halfExtent: [1, 1, 1] };
    },
    uploadTexture: () => ({ width: 2, height: 2, pixels: new Uint8Array(16).fill(255), wrap: 0, filter: 0 }),
    uploadProceduralTexture: () => ({ kind: "wood", width: 4, height: 4, seed: 1 }),
    applyScene: () => ({ ops: [], seed: 1 }),
    still: () => ({}),
    paint: () => ({ meshId: mesh.id, channel: "color", resolution: 16, iterations: 0, diffusivity: 0.5, edge: 0.25, seeds: [{ u: 0.1, v: 0.1, color: 0xff0000, roughness: 0.5, height: 0.5 }] }),
    bakeTexture: () => ({ width: 4, height: 4, program: [1, 0, 1, 0, 1, 0, 1, 1065353216] }),
    skeleton: (target) => ({ target, bones: [{ id: target, parent: 0, name: "root", part: "torso" }] }),
    bind: (target) => {
      engine.skeleton({ target, bones: [{ id: target, parent: 0, name: "root", part: "torso" }] });
      return { meshId: mesh.id, target, maxInfluences: 1, falloff: 2 };
    },
    skeletonReport: (target) => ({ target }),
    subdivide: () => ({ meshId: mesh.id, levels: 1 }),
    sculpt: () => ({ meshId: mesh.id, brush: "raise", centre: [0, 0, 0], radius: 1, strength: 0.5, falloff: 2 }),
    strand: () => ({ spine: [[0, 0, 0], [0, 1, 0]], radius: 0.1, taper: 0.5, sides: 4, twist: 0 }),
    drape: () => ({ width: 1, depth: 1, segmentsX: 2, segmentsZ: 2, folds: 1, amplitude: 0.1, sag: 0.1 }),
    unwrap: () => ({ meshId: mesh.id, margin: 0.01, iterations: 8 }),
    uvCharts: () => ({ meshId: mesh.id }),
    solveIK: (target) => {
      const second = engine.spawn({ shape: "orb", position: [1, 0, 0] }).lastSpawned;
      return { bones: [target, second], target: [1, 0, 0], iterations: 8 };
    },
    bakeIK: (target) => {
      const second = engine.spawn({ shape: "orb", position: [1, 0, 0] }).lastSpawned;
      return { bones: [target, second], windows: [{ start: 0, length: 10, target: [1, 0, 0] }], step: 1, iterations: 8 };
    },
    rsi: (target) => ({ target, metrics: [{ kind: "coverage", min: 0.02 }], mutations: [{ op: "move", rate: 0.5 }], budget: { candidates: 2 } }),
  };
  // and those that take an integer positionally: [the parameter, the
  // arguments of a valid call, the place of the fraction, the fraction where
  // it is not an entity's id]. A place that is a function writes the fraction
  // into a config object that follows the id
  const tex = texture.id;
  const perVertex = (quad) => Array.from({ length: mesh.vertexCount }, () => quad).flat();
  const bindings = ["texture", "normalTexture", "roughnessTexture", "metallicTexture", "emissiveTexture", "aoTexture", "heightTexture", "lightRamp"];
  const positional = [
    ...["move", "scale", "rotate", "parent", "delete", "label", "material", "outline", "uvTransform", "opacity", "transmission", "ior", "absorption", "heightScale", "specular", "lineWidth", "opacityMode", "color", "bakeMesh", "vertexColours", "skin", "clearSkin", "clearLamp", "clearEmitter", "clearSpaceTime", "clearCelestial", "clearScatter"].map((name) => {
      const second = {
        parent: (t, u) => [t, u],
        move: (t) => [t, [0, 1, 0]],
        scale: (t) => [t, [1, 1, 1]],
        rotate: (t) => [t, [0, 0, 0]],
        label: (t) => [t, "orb"],
        material: (t) => [t, { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 }],
        outline: (t) => [t, { width: 4, color: 0xff0000 }],
        uvTransform: (t) => [t, { scale: [1, 1], offset: [0, 0] }],
        opacity: (t) => [t, 0.5],
        transmission: (t) => [t, 0],
        ior: (t) => [t, 1.5],
        absorption: (t) => [t, 0],
        heightScale: (t) => [t, 0.1],
        specular: (t) => [t, 1],
        lineWidth: (t) => [t, 2],
        opacityMode: (t) => [t, "auto"],
        color: (t) => [t, 0x808080],
        bakeMesh: (t) => [t, { curvature: true }],
        vertexColours: (t) => [t, [1, 0, 0]],
        skin: (t) => [t, { bones: [t], indices: perVertex([0, 0, 0, 0]), weights: perVertex([1, 0, 0, 0]) }],
      }[name] ?? ((t) => [t]);
      return [`${name}.${name === "parent" ? "parentId" : name === "clearSkin" ? "id" : name.startsWith("clear") ? "target" : "id"}`, (t, u) => second(t, u)];
    }),
    ...bindings.flatMap((name) => [
      [`${name}.id`, (t) => [t, tex]],
      [`${name}.textureId`, (t) => [t, tex], 1, tex + 0.5],
    ]),
    ["color.color", (t) => [t, 0x808080], 1, 0x808080 + 0.5],
    ["light.color", () => [[-4, 8, 5], 0xfff1d6], 1, 0xfff1d6 + 0.5],
    ["material.pattern", (t) => [t, { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 }], (args) => { args[1].pattern = 0.5; }],
    ["outline.width", (t) => [t, { width: 4, color: 0xff0000 }], (args) => { args[1].width = 32.5; }],
    ["outline.color", (t) => [t, { width: 4, color: 0xff0000 }], (args) => { args[1].color = 0xff0000 + 0.5; }],
    ["shell.id", (t) => [t, { edge: 1, rim: 1 }]],
    ["bakeMesh.rays", (t) => [t, { ao: true }], (args) => { args[1].rays = 1.5; }],
    ["bakeMesh.seed", (t) => [t, { ao: true }], (args) => { args[1].seed = 0.5; }],
    ["clearTrack.id", () => [1]],
    ["releaseMesh.id", () => [mesh.id]],
    ["releaseTexture.id", () => [tex]],
    ["meshTopology.id", () => [mesh.id], 0, mesh.id + 0.5],
    ["frameSize.width", () => [768, 480], 0, 64.5],
    ["frameSize.height", () => [768, 480], 1, 64.5],
    ["warmSimulation.targetTick", () => [600, 600], 0, 0.5],
    ["warmSimulation.budgetSteps", () => [600, 600], 1, 100.5],
    ["uploadMesh.indices", () => [[0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1], [0.5, 1, 2]], 1],
    ["uploadMesh.strict", () => [[0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1], [0, 1, 2], 1], 2],
    ["diffusionReset.seed", () => [1], 0, 1.5],
    ...["width", "height", "epochs", "seed"].map((param, index) => [`diffusionLearn.${param}`, () => [[0.5], 1, 1, 1, 1], index + 1, 1.5]),
    ...["width", "height", "passes"].map((param, index) => [`diffusionDenoise.${param}`, () => [[0.5], 1, 1, 1, 0.5], index + 1, 1.5]),
    ["diffusionLearnTexture.textureId", () => [tex, 1, 1, 0], 0, tex + 0.5],
    ...["epochs", "seed", "channel"].map((param, index) => [`diffusionLearnTexture.${param}`, () => [tex, 1, 1, 0], index + 1, index === 2 ? 0.5 : 1.5]),
    ["diffusionLearnTextures.textureIds", () => [[tex], 1, 1], 0, [tex + 0.5]],
    ...["epochs", "seed"].map((param, index) => [`diffusionLearnTextures.${param}`, () => [[tex], 1, 1], index + 1, 1.5]),
    ["diffusionTextureField.textureId", () => [tex, 0], 0, tex + 0.5],
    ["diffusionTextureField.channel", () => [tex, 0], 1, 0.5],
  ];
  // a command that returns its data reports its code on the engine
  const codeOf = (result) => (typeof result === "object" && result !== null && (result.lastError !== undefined || result.code !== undefined) ? (result.lastError ?? result.code) : engine.lastCode);
  const covered = new Set(positional.map((row) => row[0]));
  const holes = [];
  // a valid value plus a half: cut down it would have been accepted silently
  const ids = { target: 0, id: 0, meshId: mesh.id, textureId: tex };
  for (const entry of schema) {
    if (!configs[entry.name]) continue;
    for (const param of entry.params) {
      const key = `${entry.name}.${param.name}`;
      if (param.choices || !param.whole || covered.has(key)) continue;
      engine.reset(9);
      const target = engine.spawn({ shape: "orb" }).lastSpawned;
      ids.target = target;
      ids.id = target;
      const config = configs[entry.name](target, param.name);
      const fraction = (ids[param.name] ?? param.low ?? 1) + 0.5;
      config[param.name] = fraction;
      covered.add(key);
      let result;
      try {
        result = engine[entry.name](config);
      } catch (error) {
        holes.push(`${key} threw on ${fraction}: ${error.message}`);
        continue;
      }
      if (!(codeOf(result) < 0)) holes.push(`${key} accepted ${fraction}`);
      else if (Array.isArray(result.diagnostics) && !result.diagnostics.some((item) => item.code === "AF202" && item.param === param.name)) holes.push(`${key} refused ${fraction} without naming it: ${JSON.stringify(result.diagnostics)}`);
    }
  }
  const whole = schema.flatMap((entry) => entry.params.filter((param) => !param.choices && param.whole).map((param) => `${entry.name}.${param.name}`));
  // every integer the table declares is probed one way or the other, so one
  // added later has to choose a way
  assert.deepEqual(whole.filter((key) => !covered.has(key)), []);
  const shown = (value) => (typeof value === "object" && value !== null ? JSON.stringify(value).slice(0, 60) : String(value));
  for (const [key, make, place = 0, fraction] of positional) {
    engine.reset(9);
    const target = engine.spawn({ shape: "orb" }).lastSpawned;
    const other = engine.spawn({ shape: "orb", position: [2, 0, 0] }).lastSpawned;
    const before = engine.observe().stateHashHex;
    const args = make(target, other);
    if (typeof place === "function") place(args);
    else args[place] = fraction ?? args[place] + 0.5;
    const call = `${key.split(".")[0]}(${args.map(shown).join(", ")})`;
    let result;
    try {
      result = engine[key.split(".")[0]](...args);
    } catch (error) {
      holes.push(`${call} threw: ${error.message}`);
      if (process.env.AGT10_STACK) console.error(error.stack, JSON.stringify(args));
      continue;
    }
    if (!(codeOf(result) < 0)) holes.push(`${call} was accepted`);
    else if (engine.observe().stateHashHex !== before) holes.push(`${call} was refused but changed the state`);
  }
  assert.deepEqual(holes, []);
});

test("the topology ruler of readiness reads a face wound against its neighbours and a triangle without area", () => {
  const engine = create_agent_field(bytes);
  const corner = (x, y, z) => [x, y, z, 0, 1, 0, 0, 0];
  const square = [corner(0, 0, 0), corner(1, 0, 0), corner(1, 0, 1), corner(0, 0, 1)].flat();
  const ruler = (report) => report.readiness.find((entry) => entry.ruler === "topology");
  engine.camera([0, 2, 4], [0, 0, 0]);
  const sound = engine.uploadMesh(square, [0, 1, 2, 0, 2, 3]);
  const soundBody = engine.spawnMesh({ meshId: sound.id }).lastSpawned;
  assert.equal(ruler(engine.lint({ readiness: true })).status, "missing");
  assert.ok(ruler(engine.lint({ readiness: true })).detail.includes("boundary edges"));
  engine.delete(soundBody);
  // one of the two triangles turned: the shared edge is run twice the same way
  const turned = engine.uploadMesh(square, [0, 1, 2, 0, 3, 2]);
  const turnedBody = engine.spawnMesh({ meshId: turned.id }).lastSpawned;
  const wound = ruler(engine.lint({ readiness: true }));
  assert.equal(wound.status, "missing");
  assert.ok(wound.detail.includes("wound against"), wound.detail);
  engine.delete(turnedBody);
  // a triangle with two corners at one place
  const collapsed = engine.uploadMesh([...corner(0, 0, 0), ...corner(1, 0, 0), ...corner(0, 1, 0), ...corner(0, 0, 0), ...corner(1, 1, 0)].flat(), [0, 1, 2, 0, 3, 4]);
  engine.spawnMesh({ meshId: collapsed.id });
  const hollow = ruler(engine.lint({ readiness: true }));
  assert.equal(hollow.status, "missing");
  assert.ok(hollow.detail.includes("two corners at one place"), hollow.detail);
});

test("an upload takes the sides the schema table declares, its pixels and nothing wider", () => {
  const engine = create_agent_field(bytes);
  const row = engine.apiSchema().find((entry) => entry.name === "uploadTexture");
  const width = row.params.find((param) => param.name === "width");
  assert.deepEqual([width.low, width.high, width.whole], [1, 1024, true]);
  assert.equal(engine.uploadTexture({ width: 1024, height: 1, pixels: new Uint8Array(1024 * 4) }).code, 0);
  assert.equal(engine.uploadTexture({ width: 1, height: 1024, pixels: new Uint8Array(1024 * 4) }).code, 0);
  assert.ok(engine.uploadTexture({ width: 1025, height: 1, pixels: new Uint8Array(1025 * 4) }).code < 0);
  assert.ok(engine.uploadTexture({ width: 0, height: 1, pixels: new Uint8Array(4) }).code < 0);
  // the byte budget is the other bound: 1024 by 1024 is 4 MiB of the 2 MiB a texture may hold
  assert.ok(engine.uploadTexture({ width: 1024, height: 1024, pixels: new Uint8Array(1024 * 1024 * 4) }).code < 0);
  assert.equal(engine.uploadTexture({ width: 1, height: 1, pixels: new Uint8Array(4), wrap: 2, filter: 1 }).code, -5);
  assert.equal(engine.uploadProceduralTexture({ kind: "wood", width: 1024, height: 1, seed: 1 }).code, 0);
  assert.ok(engine.uploadProceduralTexture({ kind: "wood", width: 1025, height: 1, seed: 1 }).code < 0);
  assert.ok(engine.uploadProceduralTexture({ kind: "parquet", width: 4, height: 4, seed: 1 }).code < 0);
});

test("the ML diffusion interfaces accept exactly the ranges the schema table declares", () => {
  const engine = create_agent_field(bytes);
  const schema = engine.apiSchema();
  const field = [0.5];
  const textureId = engine.uploadTexture({ width: 1, height: 1, pixels: [128, 64, 32, 255], wrap: 0, filter: 1 }).id;
  // positional interfaces take no config object, so the config-driven parity test
  // above cannot reach them: a 1x1 field keeps probing epochs=4096 fast
  const positional = {
    diffusionLearn: () => [field, 1, 1, 1, 1],
    diffusionDenoise: () => [field, 1, 1, 1, 0.5],
    diffusionLearnTexture: () => [textureId, 1, 1, 0],
    diffusionLearnTextures: () => [[textureId], 1, 1],
    diffusionTextureField: () => [textureId, 0],
  };
  let probed = 0;
  for (const entry of schema) {
    const build = positional[entry.name];
    if (!build) continue;
    for (const param of entry.params) {
      if (param.choices || param.low === undefined) continue;
      // a positional parameter's index in the table is its index in the argument list
      const index = entry.params.indexOf(param);
      const step = param.whole ? 1 : Math.max(0.001, (param.high - param.low) / 2000);
      const call = (value) => { const args = build(); args[index] = value; const result = engine[entry.name](...args); return Array.isArray(result) ? engine.lastCode : (result.lastError ?? result.code); };
      const upper = param.openHigh ? param.high - step : param.high;
      assert.equal(call(upper), 0, `${entry.name}.${param.name} rejected ${upper}, the most its range holds`);
      assert.ok(call(param.openHigh ? param.high : param.high + step) < 0, `${entry.name}.${param.name} accepted a value past its range`);
      if (param.openLow) {
        assert.ok(call(param.low) < 0, `${entry.name}.${param.name} accepted ${param.low} at its open lower bound`);
        assert.equal(call(param.low + step), 0, `${entry.name}.${param.name} rejected ${param.low + step} just above its lower bound`);
      } else {
        assert.equal(call(param.low), 0, `${entry.name}.${param.name} rejected its minimum ${param.low}`);
        assert.ok(call(param.low - step) < 0, `${entry.name}.${param.name} accepted ${param.low - step} below its minimum`);
      }
      probed += 1;
    }
  }
  const boundedTotal = schema.filter((entry) => positional[entry.name]).flatMap((entry) => entry.params).filter((param) => !param.choices && param.low !== undefined).length;
  assert.equal(probed, boundedTotal, `probed ${probed} of ${boundedTotal} bounded positional parameters`);
  assert.ok(probed >= 6, `only ${probed} positional parameters were probed`);
});

test("the agent tools lint, step and document the engine from the release build", () => {
  const spawn = (...args) => spawnSync(process.execPath, ["scripts/agent/agent.mjs", ...args], { encoding: "utf8" });
  const run = (...args) => {
    const result = spawn(...args);
    assert.equal(result.status, 0, result.stderr);
    return result.stdout;
  };
  // the shipped reference is what the engine describes today
  assert.equal(run("schema"), readFileSync(new URL("../llms.txt", import.meta.url), "utf8"));
  const schema = JSON.parse(run("schema", "--json"));
  assert.ok(schema.commands.length >= 15 && schema.diagnostics.length >= 15);
  // a scene full of mistakes fails with named findings
  const failed = spawn("lint", "scripts/agent/scenes/broken.mjs", "--json");
  assert.equal(failed.status, 1);
  const broken = JSON.parse(failed.stdout);
  const codes = [...broken.diagnostics.flatMap((entry) => entry.diagnostics.map((item) => item.code)), ...broken.lint.findings.map((finding) => finding.code)];
  for (const code of ["AF101", "AF201", "AF202", "AF311"]) assert.ok(codes.includes(code), `${code} missing from ${codes}`);
  assert.ok(broken.diagnostics.some((entry) => entry.diagnostics.some((item) => /did you mean color\?/.test(item.message))));
  assert.match(spawn("lint", "scripts/agent/scenes/broken.mjs").stdout, /AF202 track: id must be an integer from 1 to 128; got 130/);
  const clean = JSON.parse(run("lint", "scripts/agent/scenes/orbital.mjs", "--tick", "60", "--json"));
  assert.deepEqual(clean.failures, []);
  assert.equal(clean.lint.inView, 4);
  // the gym replays deterministically: the same steps give the same observation
  const session = mkdtempSync(join(tmpdir(), "agentfield-gym-")) + "/ep.json";
  run("gym", "reset", "scripts/agent/scenes/orbital.mjs", "--session", session, "--watch", "3");
  const first = JSON.parse(run("gym", "step", "--session", session, "--ticks", "60", "--actions", JSON.stringify([{ method: "scale", args: [3, [0.4, 0.4, 0.4]] }]), "--watch", "3"));
  const second = JSON.parse(run("gym", "step", "--session", session, "--ticks", "60", "--actions", "[]", "--watch", "3"));
  assert.equal(first.tick, 60);
  assert.ok(first.watched[0].scale.every((value) => Math.abs(value - 0.4) < 0.0001), JSON.stringify(first.watched[0].scale));
  assert.equal(second.tick, 120);
  // a zero-length step replays the same session and lands on the same tick
  const again = JSON.parse(run("gym", "step", "--session", session, "--ticks", "0", "--actions", "[]", "--watch", "3"));
  assert.equal(again.tick, second.tick);
  assert.deepEqual(again.hashes, second.hashes);
  assert.deepEqual(again.watched, second.watched);
  assert.notEqual(first.hashes.plan, second.hashes.plan);
  assert.equal(second.replayEnvelope.timeMode, "analytic");
  assert.equal(second.replayEnvelope.externalFeedDigest, null);
  // tampering with an externalFeedDigest assertion in a gym session yields AF205
  const tampered = JSON.parse(readFileSync(session, "utf8"));
  tampered.steps[tampered.steps.length - 1].expectedFeedDigest = "deadbeef00000000";
  writeFileSync(session, JSON.stringify(tampered, null, 2));
  const mismatch = spawn("gym", "step", "--session", session, "--ticks", "0", "--actions", "[]");
  assert.equal(mismatch.status, 1);
  const mismatchReport = JSON.parse(mismatch.stdout);
  assert.ok(mismatchReport.diagnostics.some((entry) => entry.diagnostics.some((item) => item.code === "AF205")));
});

test("a scene with a field that carries lints clean, and the gym steps it past what one call's budget affords", () => {
  const spawn = (...args) => spawnSync(process.execPath, ["scripts/agent/agent.mjs", ...args], { encoding: "utf8" });
  const run = (...args) => {
    const result = spawn(...args);
    assert.equal(result.status, 0, result.stderr);
    return result.stdout;
  };
  const clean = JSON.parse(run("lint", "scripts/agent/scenes/lingering.mjs", "--tick", "40", "--json"));
  assert.deepEqual(clean.failures, []);
  assert.equal(clean.lint.inView, 3);
  // the scene is state time, and 200 ticks of it weigh more than one call's
  // step budget: the tool warms them in slices and replays to the same bits
  const session = mkdtempSync(join(tmpdir(), "agentfield-gym-")) + "/ep.json";
  run("gym", "reset", "scripts/agent/scenes/lingering.mjs", "--session", session);
  const stepped = JSON.parse(run("gym", "step", "--session", session, "--ticks", "200"));
  assert.equal(stepped.tick, 200);
  assert.equal(stepped.replayEnvelope.timeMode, "stateful");
  assert.match(stepped.replayEnvelope.simDigestHex, /^[0-9a-f]{16}$/);
  const again = JSON.parse(run("gym", "step", "--session", session, "--ticks", "0"));
  assert.deepEqual(again.hashes, stepped.hashes);
  assert.equal(again.replayEnvelope.simDigestHex, stepped.replayEnvelope.simDigestHex);
  const back = JSON.parse(run("gym", "step", "--session", session, "--ticks", "-63"));
  assert.equal(back.tick, 137);
  assert.notEqual(back.hashes.plan, stepped.hashes.plan);
});

test("entity labels flow through observation, manifest and plan without affecting state hashes", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const a = engine.spawn({ shape: "cube", position: [-1, 0, 0] }).lastSpawned;
  const b = engine.spawn({ shape: "cube", position: [1, 0, 0] }).lastSpawned;
  const beforeHash = engine.observe().stateHash;
  const beforePlan = engine.renderPlan().hash;
  const ok = engine.label(a, "hero-box");
  assert.equal(ok.lastError, 0);
  assert.equal(engine.observe().stateHash, beforeHash);
  assert.equal(engine.renderPlan().hash, beforePlan);
  assert.equal(engine.observe().entities.find((entry) => entry.id === a).label, "hero-box");
  assert.equal(engine.observe().entities.find((entry) => entry.id === b).label, "");
  assert.equal(engine.installManifest().entities.find((entry) => entry.id === a).label, "hero-box");
  assert.equal(engine.renderPlan().draws.find((entry) => entry.id === a).label, "hero-box");
  assert.equal(engine.label(999, "missing").lastError, -4);
  assert.equal(engine.label(a, "x".repeat(65)).lastError, -5);
  assert.throws(() => engine.transact(() => {
    engine.label(a, "rolled-back");
    engine.label(999, "boom");
  }));
  assert.equal(engine.observe().entities.find((entry) => entry.id === a).label, "hero-box");
  engine.label(a, "");
  assert.equal(engine.observe().entities.find((entry) => entry.id === a).label, "");
  engine.label(b, "temp");
  engine.delete(b);
  engine.reset(1);
  assert.equal(engine.observe().entityCount, 0);
});

test("the reference groups every command under a topic, and its worked scenes and repairs are true", () => {
  const topics = new Set(create_agent_field(bytes).apiSchema().map((entry) => entry.topic));
  // the order the topics are shown in is the library's; which ones exist is the schema table's
  assert.deepEqual([...topics].sort(), TOPICS.map((topic) => topic.name).sort());
  assert.match(readFileSync(new URL("../llms.txt", import.meta.url), "utf8"), /^## scene: /m);
  for (const scene of SCENES) {
    const engine = create_agent_field(bytes);
    const batch = engine.applyScene({ ops: scene.ops });
    assert.equal(batch.code, 0, `${scene.title}: ${JSON.stringify(batch.diagnostics)}`);
    assert.deepEqual(batch.diagnostics.filter((item) => item.severity === "error"), []);
    for (const tick of [0, 60]) {
      engine.renderAt(tick);
      assert.deepEqual(engine.lint().findings.filter((finding) => finding.severity === "error"), [], `${scene.title} at tick ${tick}`);
    }
  }
  for (const repair of REPAIRS) {
    const engine = create_agent_field(bytes);
    assert.equal(engine.applyScene({ ops: repair.setup }).code, 0);
    const broken = engine.patchScene({ ops: [repair.broken] });
    if (repair.lint) {
      // the engine accepts it; the framing check is what notices
      assert.equal(broken.code, 0, repair.seen);
      assert.ok(engine.lint().findings.some((finding) => finding.code === repair.lint), repair.seen);
    } else if (typeof repair.code === "number") {
      assert.equal(broken.code, repair.code, repair.seen);
    } else {
      assert.ok(broken.code < 0, repair.seen);
      assert.ok(broken.diagnostics.some((item) => item.code === repair.code), `${repair.seen}: ${JSON.stringify(broken.diagnostics)}`);
    }
    const fixed = engine.patchScene({ ops: [repair.fixed, ...(repair.then ? [repair.then] : [])] });
    assert.equal(fixed.code, 0, `${repair.seen}: ${JSON.stringify(fixed.diagnostics)}`);
    if (repair.lint) assert.deepEqual(engine.lint().findings, []);
  }
});
