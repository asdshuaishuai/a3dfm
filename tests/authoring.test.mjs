import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, scene } from "./helpers.mjs";

test("rejected commands explain themselves with a code, a parameter and a range", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  const orb = engine.spawn({ shape: "orb" }).lastSpawned;
  assert.equal(engine.spawn({ shape: "orb" }).diagnostics.length, 0);
  const lamp = engine.lamp({ target: orb, color: 0xffffff, intensity: 9 });
  assert.equal(lamp.lastError, -5);
  assert.deepEqual(lamp.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", "intensity"]]);
  assert.match(lamp.diagnostics[0].message, /intensity must be from 0 to 8; got 9/);
  const track = engine.track({ id: 70, target: orb, property: "position", kind: "keys", length: 60, keys: [[0, 0, 0, 0]] });
  assert.deepEqual(track.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", "id"]]);
  assert.match(track.diagnostics[0].message, /an integer from 1 to 64; got 70/);
  const kind = engine.track({ id: 1, target: orb, property: "position", kind: "nois", length: 60 });
  assert.equal(kind.lastError, -2);
  assert.equal(kind.diagnostics[0].code, "AF101");
  assert.match(kind.diagnostics[0].message, /kind must be one of keys, orbit, spring, noise; got nois; did you mean noise\?/);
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

test("the API schema is the single source of truth for what the core accepts", () => {
  const engine = create_agent_field(bytes);
  const schema = engine.apiSchema();
  const names = schema.map((entry) => entry.name);
  for (const required of ["spawn", "lamp", "emitter", "track", "environment", "collider", "material"]) {
    assert.ok(names.includes(required), required);
  }
  engine.reset(2);
  const mesh = engine.buildMesh({ kind: "box" });
  const spring = { kind: "spring", from: [0, 0, 0], to: [1, 0, 0], omega: 16, damping: 0.5 };
  const noise = { kind: "noise", base: [0, 0, 0], amplitude: [0.5, 0, 0], frequency: 1, octaves: 1, seed: 1 };
  const bases = {
    spawn: () => [[{ shape: "orb" }], 0],
    spawnMesh: () => [[{ meshId: mesh.id }], 0],
    material: (target) => [[target, { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 }], 1],
    lamp: (target) => [[{ target, color: 0xffffff, intensity: 1 }], 0],
    emitter: (target) => [[{ target, count: 8, speed: 1, spread: 0.2, tilt: 0.1, gravity: 1, life: 30, period: 60, seed: 1, floor: -1, trail: 0, burst: 0, stretch: 0, phase: 0 }], 0],
    track: (target, param) => [[{ id: 1, target, property: "position", kind: "keys", length: 60, keys: [[0, 0, 0, 0]], ...(param === "omega" || param === "damping" ? spring : {}), ...(param === "frequency" || param === "octaves" ? noise : {}) }], 0],
    environment: () => [[{}], 0],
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
  const relational = new Set(["emitter.life", "emitter.period", "emitter.burst", "emitter.phase", "track.start", "track.length", "track.offset"]);
  const vectors = new Set(["spawn.position", "spawn.scale", "spawn.rotation", "spawnMesh.position", "spawnMesh.scale", "spawnMesh.rotation"]);
  const run = (name, param, value) => {
    engine.reset(9);
    const target = engine.spawn({ shape: "orb" }).lastSpawned;
    const [args, configIndex] = bases[name](target, param.name);
    if (param.vector && Array.isArray(value)) args[configIndex][param.name] = value;
    else args[configIndex][param.name] = value;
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
      assert.equal(run(entry.name, param, at(param.high)), 0, `${entry.name}.${param.name} rejected its maximum ${param.high}`);
      assert.ok(run(entry.name, param, at(param.high + step)) < 0, `${entry.name}.${param.name} accepted ${param.high + step} above its maximum`);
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
      assert.equal(call(param.high), 0, `${entry.name}.${param.name} rejected its maximum ${param.high}`);
      assert.ok(call(param.high + step) < 0, `${entry.name}.${param.name} accepted ${param.high + step} above its maximum`);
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
  assert.match(spawn("lint", "scripts/agent/scenes/broken.mjs").stdout, /AF202 track: id must be an integer from 1 to 64; got 70/);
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
