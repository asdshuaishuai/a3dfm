import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { readFile } from "node:fs/promises";
import { bytes } from "./helpers.mjs";

test("lamps are entity components whose evaluated position reaches the frame plan", () => {
  const build = (engine) => {
    engine.reset(23);
    const bulb = engine.spawn({ shape: "orb", position: [1, 2, 3], scale: [0.1, 0.1, 0.1], color: 0xFFFFFF });
    return bulb.lastSpawned;
  };
  const engine = create_agent_field(bytes);
  const twin = create_agent_field(bytes);
  const bulb = build(engine);
  const plain = engine.observe().stateHashHex;
  assert.equal(engine.observe().lampCount, 0);
  assert.equal(engine.lamp({ target: 99 }).lastError, -4);
  assert.equal(engine.track({ id: 3, target: bulb, property: "lampIntensity", kind: "keys", length: 60, keys: [[0, 0.9, 0, 0], [60, 2.7, 0, 0]] }).lastError, -5);
  assert.equal(engine.lamp({ target: bulb, color: 0x1FFFFFF }).lastError, -5);
  assert.equal(engine.lamp({ target: bulb, intensity: 9 }).lastError, -5);
  assert.equal(engine.observe().lampCount, 0);
  assert.equal(engine.observe().stateHashHex, plain);
  assert.equal(engine.lamp({ target: bulb, color: 0xFFD9A8, intensity: 1.5 }).lastError, 0);
  assert.equal(engine.observe().lampCount, 1);
  assert.notEqual(engine.observe().stateHashHex, plain);
  assert.equal(engine.delete(bulb).lastError, -7);
  const lamps = engine.renderPlan().lamps;
  assert.equal(lamps.length, 1);
  assert.equal(lamps[0].id, bulb);
  assert.equal(lamps[0].color.toUpperCase(), "#FFD9A8");
  assert.ok(Math.abs(lamps[0].intensity - 1.5) < 0.0001);
  assert.deepEqual([lamps[0].position.x, lamps[0].position.y, lamps[0].position.z], [1, 2, 3]);
  assert.equal(engine.installManifest().lamps.length, 1);
  // a track moves the lamp like any entity, and the plan follows the evaluated tick
  engine.track({ id: 1, target: bulb, property: "position", kind: "keys", mode: "clamp", length: 60, keys: [[0, 1, 2, 3], [60, 4, 5, 6]] });
  engine.renderAt(30);
  const midway = engine.renderPlan().lamps[0].position;
  assert.ok(Math.abs(midway.x - 2.5) < 0.0001 && Math.abs(midway.z - 4.5) < 0.0001, `midway ${JSON.stringify(midway)}`);
  const twinBulb = build(twin);
  twin.lamp({ target: twinBulb, color: 0xFFD9A8, intensity: 1.5 });
  twin.track({ id: 1, target: twinBulb, property: "position", kind: "keys", mode: "clamp", length: 60, keys: [[0, 1, 2, 3], [60, 4, 5, 6]] });
  twin.renderAt(30);
  assert.equal(twin.renderPlan().hashHex, engine.renderPlan().hashHex);
  // lamp intensity is a trackable property once the lamp exists
  assert.equal(engine.track({ id: 3, target: bulb, property: "lampIntensity", kind: "keys", length: 60, keys: [[0, 0.9, 0, 0], [60, 2.7, 0, 0]] }).lastError, 0);
  assert.equal(engine.track({ id: 4, target: bulb, property: "lampIntensity", kind: "keys", length: 60, keys: [[0, 9, 0, 0], [60, 1, 0, 0]] }).lastError, -5);
  engine.renderAt(30);
  assert.ok(Math.abs(engine.renderPlan().lamps[0].intensity - 1.8) < 0.0001, `intensity ${engine.renderPlan().lamps[0].intensity}`);
  assert.equal(engine.sampleTracks(30).find((sample) => sample.id === 3).property, "lampIntensity");
  engine.clearTrack(3);
  assert.equal(engine.clearLamp(bulb).lastError, 0);
  assert.equal(engine.renderPlan().lamps.length, 0);
  assert.equal(engine.clearLamp(bulb).lastError, -4);
  assert.equal(engine.delete(bulb).lastError, -7);
  engine.clearTrack(1);
  assert.equal(engine.delete(bulb).lastError, 0);
});

test("both shader sets carry the same soft-shadow disk and fetch each tap by texel index", async () => {
  const sources = {};
  for (const file of ["webgl2_shaders.mbt", "webgpu_shaders.mbt"]) {
    sources[file] = await readFile(new URL(`../packages/runtime/renderer/${file}`, import.meta.url), "utf8");
  }
  // the table holds Vogel's spiral: xy is the tap on it, z its radius, w the radius squared
  const disk = (source) => {
    const table = source.slice(source.indexOf("shadowDisk"), source.indexOf(");", source.indexOf("shadowDisk")));
    return [...table.matchAll(/vec4f?\(\s*([-\d.]+)f?,\s*([-\d.]+)f?,\s*([-\d.]+)f?,\s*([-\d.]+)f?\)/g)].map((match) => match.slice(1, 5).map(Number));
  };
  const points = disk(sources["webgl2_shaders.mbt"]);
  assert.deepEqual(points, disk(sources["webgpu_shaders.mbt"]));
  assert.equal(points.length, 16);
  points.forEach(([x, y, radius, squared], index) => {
    assert.ok(Math.abs(Math.hypot(x, y) - radius) < 1e-6, `tap ${index} lies off its radius`);
    assert.ok(Math.abs(radius * radius - squared) < 1e-6, `tap ${index} radius squared`);
    assert.ok(Math.abs(radius - Math.sqrt((index + 0.5) / 16)) < 1e-8, `tap ${index} radius`);
    if (index > 0) {
      let turn = Math.atan2(y, x) - Math.atan2(points[index - 1][1], points[index - 1][0]);
      if (turn < 0) turn += Math.PI * 2;
      assert.ok(Math.abs(turn - 2.3999632) < 1e-5, `tap ${index} turns ${turn} from its neighbour`);
    }
  });
  const bodies = Object.values(sources).map((source) => {
    const start = Math.max(source.indexOf("float softShadow("), source.indexOf("fn softShadow("));
    return source.slice(start, source.indexOf("shadowFactor(", start));
  });
  for (const [file, source] of Object.entries(sources)) {
    // the box's texel and depth range are read off the shadow matrix itself, so
    // nothing the shaders use can disagree with the box the frame fitted
    // once where it is defined, once in the soft path and once for the bias
    assert.equal(source.split("shadowMeasures()").length - 1, 3, `${file} measures the box where it is used`);
    assert.ok(source.includes("uLightVP[0][0], uLightVP[1][0], uLightVP[2][0]") || source.includes("uniforms.lightVP[0].x, uniforms.lightVP[1].x, uniforms.lightVP[2].x"), `${file} reads the texel off the matrix's first row`);
    assert.ok(source.includes("uLightVP[0][2], uLightVP[1][2], uLightVP[2][2]") || source.includes("uniforms.lightVP[0].z, uniforms.lightVP[1].z, uniforms.lightVP[2].z"), `${file} reads the depth range off the third row`);
    // and no constant of the box that never fitted anything is left in the shaders
    for (const fixed of ["39.9", "42.6666667", "0.0002069", "0.0000275", "* 0.0234", "1.203008"]) {
      assert.equal(source.includes(fixed), false, `${file} still carries ${fixed}`);
    }
    // the receiver's slope across the map is taken on the light's own axes, not
    // on the matrix's rows (which carry 2 / the box's width), and in the box's texel
    assert.ok(source.includes("rowRight / max(length(rowRight), 0.000001)"), `${file} takes the light's right axis as a unit vector`);
    assert.ok(source.includes("rowUp / max(length(rowUp), 0.000001)"), `${file} takes the light's up axis as a unit vector`);
    assert.equal(source.split("box.x * 1024.0 / (6.0 * box.y)").length - 1, 1, `${file} scales the slope by the box`);
  }
  for (const body of bodies) {
    // one divide by facing per fragment, not one per tap, and no snap left to undo the fetch by index
    assert.equal(body.split("box.x * box.x / (box.y * facing)").length - 1, 1);
    assert.equal(body.split("1023.9999").length - 1, 2);
    assert.equal(body.includes("snapShadowTexel"), false);
    assert.equal(body.includes("tapAllowance"), false);
  }
  assert.equal(bodies[0].split("texelFetch(uShadowMap").length - 1, 2);
  assert.equal(bodies[1].split("textureLoad(shadowMap").length - 1, 2);
});
