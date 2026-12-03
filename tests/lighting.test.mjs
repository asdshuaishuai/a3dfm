import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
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
