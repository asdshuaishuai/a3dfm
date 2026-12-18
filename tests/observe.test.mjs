import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { mkdtempSync, writeFileSync } from "node:fs";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, near, scene } from "./helpers.mjs";

const size = (text) => Buffer.byteLength(text, "utf8");
// the engine keeps state in Q16.16: a number is round(v * 65536) / 65536 before it has four decimals
const q4 = (value) => (Math.round(value * 65536) / 65536).toFixed(4);
const vector = (values) => `[${values.map(q4).join(", ")}]`;
const entityLines = (observation) => observation.text.split("\n").filter((line) => /^(?:~ |\+ |- )?e\d+\b/.test(line));
const reference = () => {
  const engine = create_agent_field(bytes);
  scene(engine);
  engine.renderAt(0);
  return engine;
};

test("an unchanged state observes byte-identical twice within 120 bytes", () => {
  const engine = reference();
  const first = engine.observeText();
  assert.match(first.text, /^ok seq=\d+ rev=\d+ tick=0 entities=16 state=[0-9a-f]{16}\ne1 shape=cube /);
  assert.equal(first.text.includes("unchanged:"), false);
  const again = engine.observeText();
  assert.equal(engine.observeText().text, again.text);
  assert.ok(size(again.text) <= 120, `${size(again.text)} bytes: ${again.text}`);
  assert.deepEqual(again.text.split("\n").slice(1), ["unchanged: 16 entities and world"]);
  assert.equal(again.unchanged, 16);
  assert.deepEqual([again.added, again.removed, again.changed], [[], [], []]);
  assert.equal(again.stateHashHex, engine.observe().stateHashHex);
  assert.ok(again.text.includes(`state=${again.stateHashHex}`));
  // observing changes nothing: the plan it evaluated is the one a renderer was last handed, so nothing is stale
  assert.equal(again.planStale, false);
  assert.equal(again.lastError, 0);
  assert.equal(engine.lastCode, 0);
});

test("moving one entity adds exactly one line and stays within 600 bytes", () => {
  const engine = reference();
  engine.observeText();
  assert.equal(engine.move(3, [1, 0.5, -2]).lastError, 0);
  const moved = engine.observeText();
  assert.deepEqual(entityLines(moved), ["~ e3 position=[1.0000, 0.5000, -2.0000]"]);
  assert.deepEqual(moved.changed.map((entry) => [entry.id, entry.label, entry.fields]), [[3, "", ["position"]]]);
  assert.equal(moved.unchanged, 15);
  assert.match(moved.text, /\nunchanged: 15 entities and world\nsync: plan=r\d+@t0 stale$/);
  assert.ok(size(moved.text) <= 600, `${size(moved.text)} bytes`);
  assert.equal(engine.material(4, { roughness: 0.2, metallic: 1 }).lastError, 0);
  assert.deepEqual(entityLines(engine.observeText()), ["~ e4 metallic=1.0000 roughness=0.2000"]);
  assert.equal(engine.scale(5, [1, 2, 1]).lastError, 0);
  assert.deepEqual(entityLines(engine.observeText()), ["~ e5 scale=[1.0000, 2.0000, 1.0000]"]);
  // the full object still carries the whole entity
  const entity = engine.observe().entities.find((item) => item.id === 5);
  assert.deepEqual([entity.scale.x, entity.scale.y, entity.scale.z], [1, 2, 1]);
});

test("a failed command prints only its error and diagnostics and keeps the baseline", () => {
  const engine = reference();
  engine.observeText();
  const state = engine.observe().stateHashHex;
  const failed = engine.move(99, [0, 1, 0]);
  assert.equal(failed.lastError, -4);
  const observation = engine.observeText();
  assert.equal(
    observation.text,
    "error move (code -4)\n  AF204 move: there is no entity or resource with that id (ids come from lastSpawned, buildMesh or reset)",
  );
  assert.equal(observation.lastError, -4);
  assert.equal(observation.error, failed.diagnostics[0].message);
  assert.deepEqual(observation.diagnostics, failed.diagnostics);
  assert.equal(engine.observe().stateHashHex, state);
  // saying it again says the same thing
  assert.equal(engine.observeText().text, observation.text);
  // a change made before the failure is not lost: the next good observation reports it
  assert.equal(engine.spawn({ shape: "orb", position: [3, 1, 3] }).lastError, 0);
  assert.equal(engine.move(99, [0, 0, 0]).lastError, -4);
  assert.match(engine.observeText().text, /^error move \(code -4\)/);
  assert.equal(engine.spawn({ shape: "orb", position: [-3, 1, 3] }).lastError, 0);
  const recovered = engine.observeText();
  assert.ok(recovered.text.startsWith("ok "), recovered.text);
  assert.equal(recovered.added.length, 2);
  assert.deepEqual(recovered.changed, []);
  assert.equal(recovered.lastError, 0);
  // an unknown shape is rejected with a suggestion, and only that
  const shape = engine.spawn({ shape: "orbb" });
  assert.equal(shape.lastError, -2);
  assert.equal(
    engine.observeText().text,
    "error spawn (code -2)\n  AF101 spawn.shape: shape must be one of cube, orb, torus, cylinder; got orbb; did you mean orb?",
  );
});

test("a transaction that fails reports the command inside it", () => {
  const engine = reference();
  engine.observeText();
  const state = engine.observe().stateHashHex;
  assert.throws(() => {
    engine.transact(() => {
      engine.spawn({ shape: "orb" });
      engine.move(99, [0, 1, 0]);
    });
  }, /no entity or resource/);
  assert.equal(engine.observe().stateHashHex, state);
  const rolled = engine.observeText();
  assert.equal(rolled.text.split("\n")[0], "error move (code -4)");
  assert.match(rolled.text.split("\n")[1], /^  AF204 move: /);
  assert.throws(() => {
    engine.transact(() => {
      throw new Error("page assert");
    });
  }, /page assert/);
  assert.equal(engine.observeText().text, "error transact: the transaction threw (code -1)");
  // a successful command closes the failure
  assert.equal(engine.move(1, [0, -0.5, 0]).lastError, 0);
  assert.match(engine.observeText().text, /^ok /);
});

test("every value in a compact listing is the full observation's value at four decimals", () => {
  const engine = create_agent_field(bytes);
  engine.reset(5);
  const rich = engine.spawn({
    shape: "torus",
    position: [0.12345, -0.33333, 3.14159],
    scale: [1.5, 0.25, 2],
    rotation: [0.5, -1.25, 3],
    color: 0x0a1b2c,
  }).lastSpawned;
  engine.material(rich, { metallic: 0.7, roughness: 0.123456, emissive: 0.5, pattern: 1, patternScale: 2.5, clearcoat: 0.3, scatter: 0.4 });
  engine.opacity(rich, 0.75);
  engine.transmission(rich, 0.2);
  engine.absorption(rich, 0.6);
  engine.specular(rich, 0.5);
  engine.opacityMode(rich, "cutout");
  engine.heightScale(rich, 0.125);
  const sheet = engine.spawn({ shape: "cube", position: [-2, 1, 0], scale: [1, 1, 0.1] }).lastSpawned;
  engine.track({ id: 1, target: sheet, property: "uvOffset", kind: "keys", length: 60, keys: [[0, 0, 0, 0], [60, 0.25, -0.125, 0]] });
  engine.cameraFocal([4, 3.25, 6], [0, 0.5, 0], 2);
  engine.light([3, 8, -5], 0xffe0b0);
  engine.environment({ exposure: 1.5, ambientColor: 0x8090a0, aoStrength: 0.4, haze: 0.2, hazeDistance: 4, ambientModel: "sky", colourSpace: "srgb" });
  engine.renderAt(60);
  const text = engine.observeText({ all: true }).text;
  assert.ok(
    text.includes(
      `e${rich} shape=torus position=${vector([0.12345, -0.33333, 3.14159])} scale=${vector([1.5, 0.25, 2])} rotation=${vector([0.5, -1.25, 3])} color=#0a1b2c` +
        ` metallic=0.7000 roughness=${q4(0.123456)} emissive=0.5000 pattern=1 patternScale=2.5000 clearcoat=0.3000 opacity=0.7500 transmission=0.2000 absorption=0.6000 specular=0.5000 opacityMode=cutout heightScale=0.1250 scatter=0.4000`,
    ),
    text,
  );
  // every printed number is the full object's number at the same precision
  const full = engine.observe();
  const draws = engine.renderPlan().draws;
  const shapes = ["cube", "orb", "torus", "cylinder", "mesh"];
  let printed = 0;
  for (const entityLine of entityLines({ text })) {
    const id = Number(/e(\d+)\b/.exec(entityLine)[1]);
    const entity = full.entities.find((item) => item.id === id);
    const draw = draws.find((item) => item.id === id);
    for (const [, key, raw] of entityLine.matchAll(/(\w+)=(\[[^\]]*\]|#\w+|\S+)/g)) {
      printed += 1;
      if (raw.startsWith("[")) {
        const source = draw[key];
        const values = key.startsWith("uv") ? [source.x, source.y] : [source.x, source.y, source.z];
        assert.deepEqual(raw.slice(1, -1).split(", ").map(Number), values.map((value) => Number(q4(value))), `${key}`);
      } else if (key === "shape") {
        assert.equal(shapes.indexOf(raw), entity.shape);
      } else if (key === "color") {
        assert.equal(raw, entity.color);
      } else if (key === "opacityMode") {
        assert.equal(raw, entity.opacityMode);
      } else if (["pattern", "parentId", "meshId"].includes(key) || key.endsWith("TextureId")) {
        assert.equal(Number(raw), entity[key], key);
      } else {
        assert.equal(Number(raw), Number(q4(entity[key])), `${id}.${key}`);
      }
    }
  }
  assert.ok(printed >= 23, `${printed} values`);
  assert.ok(text.includes(`e${sheet} shape=cube position=${vector([-2, 1, 0])} scale=${vector([1, 1, 0.1])} color=#ffffff uvOffset=[0.2500, -0.1250]`), text);
  assert.ok(text.includes(`camera position=${vector([4, 3.25, 6])} target=${vector([0, 0.5, 0])} focal=${q4(2)}`), text);
  assert.ok(text.includes(`light position=${vector([3, 8, -5])} color=#ffe0b0`), text);
  assert.equal(text.split("\n").find((line) => line.startsWith("environment ")), "environment exposure=1.5000 ambientColor=#8090a0 aoStrength=0.4000 ambientModel=sky haze=0.2000 hazeDistance=4.0000 colourSpace=srgb");
  assert.ok(text.endsWith("\ntracks=1"), text);
});

test("a first observation leaves the defaults out", () => {
  const engine = create_agent_field(bytes);
  engine.reset(2);
  engine.spawn({ shape: "cube" });
  const lines = engine.observeText().text.split("\n");
  assert.deepEqual(lines.slice(1), [
    "e1 shape=cube position=[0.0000, 0.0000, 0.0000] scale=[1.0000, 1.0000, 1.0000] color=#ffffff",
    `camera position=${vector([6, 4, 8])} target=${vector([0, 0, 0])} focal=1.3500`,
    `light position=${vector([-4, 8, 5])} color=#fff1d6`,
  ]);
});

test("the compact observation reports the pose the tracks evaluate at the tick", () => {
  const engine = create_agent_field(bytes);
  engine.reset(3);
  const orb = engine.spawn({ shape: "orb", position: [2, 1, 0] }).lastSpawned;
  engine.track({ id: 1, target: orb, property: "position", kind: "orbit", centre: [0, 1, 0], radii: [2, 2], period: 240, length: 240 });
  engine.renderAt(0);
  engine.observeText();
  engine.renderAt(60);
  const stepped = engine.observeText();
  assert.deepEqual(entityLines(stepped), [`~ e${orb} position=[0.0000, 1.0000, 2.0000]`]);
  assert.match(stepped.text.split("\n")[0], /tick=60 /);
  assert.equal(stepped.tick, 60);
  const draw = engine.renderPlan().draws.find((entry) => entry.id === orb);
  assert.ok(near(draw.position.x, 0, 0.0001) && near(draw.position.z, 2));
  // the authored pose is untouched, which is why the observation reads the frame plan
  assert.ok(near(engine.observe().entities.find((entity) => entity.id === orb).position.x, 2));
  // a hidden entity is still an entity, and it says so
  engine.opacityMode(orb, "hidden");
  assert.deepEqual(entityLines(engine.observeText()), [`~ e${orb} opacityMode=hidden`]);
  engine.opacityMode(orb, "auto");
  assert.deepEqual(entityLines(engine.observeText()), [`~ e${orb} opacityMode=auto`]);
});

test("labels, lamps, removals and reset are reported", () => {
  const engine = create_agent_field(bytes);
  engine.reset(6);
  const bulb = engine.spawn({ shape: "orb", position: [1, 2, 0] }).lastSpawned;
  engine.observeText();
  engine.label(bulb, "bulb");
  const named = engine.observeText();
  assert.deepEqual(entityLines(named), ['~ e1 "bulb" label= "bulb"']);
  assert.deepEqual(named.changed.map((entry) => [entry.id, entry.label, entry.fields]), [[bulb, "bulb", ["label"]]]);
  assert.equal(engine.lamp({ target: bulb, color: 0xffccaa, intensity: 1.5 }).lastError, 0);
  assert.deepEqual(engine.observeText().text.split("\n").slice(1), [
    "lamps=1",
    "+ lamp e1 color=#ffccaa intensity=1.5000 position=[1.0000, 2.0000, 0.0000]",
    "unchanged: 1 entity",
  ]);
  assert.equal(engine.lamp({ target: bulb, color: 0xff0000, intensity: 1.5 }).lastError, 0);
  assert.match(engine.observeText().text, /\nlamp e1 color=#ff0000 intensity=1\.5000 position=\[/);
  // a lamp's pose is its holder's, so moving the holder is one line
  assert.equal(engine.move(bulb, [2, 2, 0]).lastError, 0);
  assert.deepEqual(entityLines(engine.observeText()), ['~ e1 "bulb" position=[2.0000, 2.0000, 0.0000]']);
  assert.equal(engine.clearLamp(bulb).lastError, 0);
  assert.deepEqual(engine.observeText().text.split("\n").slice(1), ["lamps=0", "- lamp e1", "unchanged: 1 entity"]);
  assert.equal(engine.delete(bulb).lastError, 0);
  const gone = engine.observeText();
  assert.deepEqual(entityLines(gone), ['- e1 "bulb"']);
  assert.deepEqual(gone.removed, [bulb]);
  scene(engine);
  const rebuilt = engine.observeText();
  assert.equal(rebuilt.added.length, 16);
  assert.equal(entityLines(rebuilt).length, 16);
  assert.ok(entityLines(rebuilt).every((line) => line.startsWith("+ e")));
  engine.reset(1);
  assert.equal(engine.observeText().removed.length, 16);
  // the full listing ignores the baseline and still moves it
  const all = engine.observeText({ all: true });
  assert.equal(all.text.startsWith("ok "), true);
  assert.deepEqual([all.added, all.changed, all.removed, all.unchanged], [[], [], [], 0]);
  assert.deepEqual(all.diagnostics, []);
});

test("a staged revision is observed as staged, and a rollback as the reverse change", () => {
  const engine = reference();
  engine.observeText();
  assert.equal(engine.beginRevision(), 0);
  assert.equal(engine.move(1, [0, -0.5, 0]).lastError, 0);
  const staged = engine.observeText();
  assert.match(staged.text.split("\n")[0], / staged state=[0-9a-f]{16}$/);
  assert.equal(staged.staged, true);
  assert.equal(staged.revision, 2 * staged.sequence + 1);
  assert.deepEqual(entityLines(staged), ["~ e1 position=[0.0000, -0.5000, 0.0000]"]);
  assert.equal(engine.rollbackRevision(), 0);
  const rolled = engine.observeText();
  assert.equal(rolled.staged, false);
  assert.deepEqual(entityLines(rolled), ["~ e1 position=[0.0000, -0.7500, 0.0000]"]);
});

test("the sync line appears when the frame plan or the still is older than the revision", () => {
  const engine = create_agent_field(bytes);
  let stills = 0;
  engine.setRenderer({
    ensureInstallation: () => ({ id: "stub", revision: 0, hash: "0000000000000000", capacity: 1 }),
    renderStill: () => { stills += 1; },
  });
  scene(engine);
  // nothing was ever handed to a renderer, so nothing can be stale
  assert.equal(engine.observeText().text.includes("sync:"), false);
  engine.renderAt(0);
  assert.equal(engine.observeText().text.includes("sync:"), false);
  assert.equal(engine.move(16, [2, 1.8, -2]).lastError, 0);
  const moved = engine.observeText();
  assert.match(moved.text, /\nsync: plan=r\d+@t0 stale$/);
  assert.equal(moved.planStale, true);
  assert.equal(moved.stillStale, false);
  assert.equal(moved.planTick, 0);
  engine.renderPlan();
  assert.equal(engine.observeText().text.includes("sync:"), false);
  engine.still({ tick: 0, samples: 1 });
  assert.equal(stills, 1);
  assert.equal(engine.observeText().text.includes("sync:"), false);
  assert.equal(engine.move(16, [2, 1.8, -1]).lastError, 0);
  const aged = engine.observeText();
  assert.match(aged.text, /\nsync: plan=r\d+@t0 stale still=r\d+@t0 stale$/);
  assert.equal(aged.stillStale, true);
  // rendering the still's tick again is not enough: the revision moved
  engine.renderPlan();
  assert.match(engine.observeText().text, /\nsync: still=r\d+@t0 stale$/);
});

test("observeText is in the schema and explains an unknown key like any command", () => {
  const engine = create_agent_field(bytes);
  const entry = engine.apiSchema().find((item) => item.name === "observeText");
  assert.deepEqual(entry.params.map((param) => param.name), ["all"]);
  const warned = engine.observeText({ aal: true });
  assert.deepEqual(warned.diagnostics.map((item) => [item.code, item.param]), [["AF201", "aal"]]);
  assert.equal(warned.text.split("\n")[1], "warn AF201 observeText.aal: unknown key aal; it is ignored; did you mean all?");
  // the warning of the last command rides on the observation that follows it
  const track = engine.track({ id: 1, target: 0, property: "cameraPosition", kind: "noise", length: 60, base: [0, 0, 5], amplitude: [0.5, 0, 0], frequency: 2, octaves: 1, seed: 1, phasee: 0 });
  assert.equal(track.lastError, 0);
  assert.deepEqual(track.diagnostics.map((item) => [item.code, item.param]), [["AF201", "phasee"]]);
  const after = engine.observeText();
  assert.equal(after.text.split("\n")[1], "warn AF201 track.phasee: unknown key phasee; it is ignored; did you mean phase?");
  assert.deepEqual(after.diagnostics, track.diagnostics);
});

test("the agent tools observe a scene and step a session compactly", () => {
  const spawn = (...args) => spawnSync(process.execPath, ["scripts/agent/agent.mjs", ...args], { encoding: "utf8" });
  const folder = mkdtempSync(join(tmpdir(), "a3dfm-observe-"));
  const sceneFile = join(folder, "scene.mjs");
  writeFileSync(sceneFile, 'export default (engine) => {\n  engine.reset(4);\n  engine.spawn({ shape: "orb", position: [0, 0.5, 0] });\n  engine.camera([3, 2, 4], [0, 0.5, 0]);\n};\n');
  const expected = [
    `e1 shape=orb position=${vector([0, 0.5, 0])} scale=${vector([1, 1, 1])} color=#ffffff`,
    `camera position=${vector([3, 2, 4])} target=${vector([0, 0.5, 0])} focal=1.3500`,
    `light position=${vector([-4, 8, 5])} color=#fff1d6`,
  ];
  const listed = spawn("observe", sceneFile);
  assert.equal(listed.status, 0, listed.stderr);
  const lines = listed.stdout.trimEnd().split("\n");
  assert.match(lines[0], /^ok seq=3 rev=6 tick=0 entities=1 state=[0-9a-f]{16}$/);
  assert.deepEqual(lines.slice(1), expected);
  const session = join(folder, "ep.json");
  const reset = spawn("gym", "reset", sceneFile, "--session", session, "--compact");
  assert.equal(reset.status, 0, reset.stderr);
  assert.equal(reset.stdout, listed.stdout);
  const step = spawn("gym", "step", "--session", session, "--ticks", "0", "--actions", JSON.stringify([{ method: "move", args: [1, [1, 0.5, 0]] }, { method: "material", args: [1, { roughness: 0.2 }] }]), "--compact");
  assert.equal(step.status, 0, step.stderr);
  const hash = /state=([0-9a-f]{16})/.exec(step.stdout)[1];
  assert.equal(step.stdout, `ok seq=5 rev=10 tick=0 entities=1 state=${hash}\n~ e1 position=${vector([1, 0.5, 0])} roughness=0.2000\nunchanged: world\n`);
  const same = spawn("gym", "step", "--session", session, "--ticks", "0", "--compact");
  assert.equal(same.status, 0, same.stderr);
  assert.equal(same.stdout, `ok seq=5 rev=10 tick=0 entities=1 state=${hash}\nunchanged: 1 entity and world\n`);
  const failed = spawn("gym", "step", "--session", session, "--ticks", "0", "--actions", JSON.stringify([{ method: "move", args: [99, [0, 1, 0]] }]), "--compact");
  assert.equal(failed.status, 1);
  assert.equal(failed.stdout.split("\n")[0], "error move (code -4)");
  const json = spawn("observe", sceneFile, "--json");
  assert.equal(json.status, 0, json.stderr);
  const report = JSON.parse(json.stdout);
  assert.equal(report.text, listed.stdout.trimEnd());
  assert.equal(report.sequence, 3);
  assert.deepEqual([report.added, report.changed, report.planStale], [[], [], false]);
});

// Ids only grow. The observation used to keep a record per id in a table of 64, so a world that had spawned and
// deleted sixty-four entities never spoke of any entity after them.
test("an entity whose id is past the entity table is still observed: ids only grow", () => {
  const engine = create_agent_field(bytes);
  engine.reset(31);
  for (let index = 0; index < 64; index += 1) {
    const id = engine.spawn({ shape: "orb", position: [0, index - 32, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
    engine.delete(id);
  }
  const late = engine.spawn({ shape: "cube", position: [1, 0, 0], scale: [0.5, 0.5, 0.5], color: 0xff0000 }).lastSpawned;
  assert.ok(late > 64, `id ${late}`);
  const first = engine.observeText();
  assert.deepEqual(entityLines(first), [`e${late} shape=cube position=[1.0000, 0.0000, 0.0000] scale=[0.5000, 0.5000, 0.5000] color=#ff0000`], first.text);
  engine.move(late, [2, 0, 0]);
  const moved = engine.observeText();
  assert.deepEqual(entityLines(moved), [`~ e${late} position=[2.0000, 0.0000, 0.0000]`], moved.text);
  assert.deepEqual(moved.changed.map((entry) => entry.id), [late]);
  // two entities met in a different order than their ids: records follow ids, not the order of the plan
  const earlier = engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.2, 0.2, 0.2] }).lastSpawned;
  const both = engine.observeText();
  assert.deepEqual(entityLines(both), [`+ e${earlier} shape=orb position=[0.0000, 1.0000, 0.0000] scale=[0.2000, 0.2000, 0.2000] color=#ffffff`], both.text);
  engine.move(late, [3, 0, 0]);
  engine.move(earlier, [0, 2, 0]);
  const two = engine.observeText();
  assert.deepEqual(two.changed.map((entry) => entry.id), [late, earlier], two.text);
  engine.delete(late);
  const gone = engine.observeText();
  assert.deepEqual(entityLines(gone), [`- e${late}`], gone.text);
  assert.deepEqual(gone.removed, [late]);
});
