import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { ABI, bytes, near } from "./helpers.mjs";

const linear = (colour, shift) => (((colour >> shift) & 255) / 255) ** 2.2;
const normalise = (vector) => {
  const length = Math.hypot(...vector);
  return vector.map((value) => value / length);
};
const cross = (a, b) => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];
const smooth = (low, high, value) => {
  const t = Math.min(Math.max((value - low) / (high - low), 0), 1);
  return t * t * (3 - 2 * t);
};

// the analytic sky both shaders evaluate for one direction
const skyRadiance = (direction, sky) => {
  const upper = sky.ambient.map((value) => value * (0.6 + 0.8 * smooth(-0.15, 0.65, direction[1])));
  const ground = sky.ambient.map((value) => value * 0.32);
  const hemisphere = upper.map((value, k) => (ground[k] + (value - ground[k]) * smooth(-0.35, 0.05, direction[1])) * sky.intensity);
  if (sky.dome === 0) {
    return hemisphere;
  }
  const lift = Math.pow(smooth(0, 1, direction[1]), 0.55);
  const blend = smooth(-0.06, 0.05, direction[1]);
  const facing = direction.reduce((sum, value, k) => sum + value * sky.toward[k], 0);
  const sunglow = Math.pow(Math.max(facing, 0), 160);
  const bounce = [0.5, 0.4, 0.32];
  const zenith = [0.55, 0.72, 1];
  const physical = sky.ambient.map((value, k) => {
    const horizon = value * 1.25;
    const low = value * bounce[k];
    return low + (horizon + (value * zenith[k] - horizon) * lift - low) * blend;
  });
  return hemisphere.map((value, k) => value + ((physical[k] + sky.light[k] * sunglow * 2.5) * sky.intensity - value) * sky.dome);
};

// the cosine-weighted mean of the sky over the hemisphere around a normal, on a
// stratified grid with another count and exact trigonometry
const irradiance = (normal, sky) => {
  const reference = Math.abs(normal[1]) > 0.9 ? [0, 0, 1] : [1, 0, 0];
  const tangent = normalise(cross(reference, normal));
  const bitangent = cross(normal, tangent);
  const rings = 48;
  const turns = 24;
  const sum = [0, 0, 0];
  for (let ring = 0; ring < rings; ring += 1) {
    const cosine = Math.sqrt((ring + 0.5) / rings);
    const sine = Math.sqrt(1 - cosine * cosine);
    for (let turn = 0; turn < turns; turn += 1) {
      const angle = (2 * Math.PI * (turn + 0.5)) / turns;
      const direction = normal.map((value, k) => (tangent[k] * Math.cos(angle) + bitangent[k] * Math.sin(angle)) * sine + value * cosine);
      const radiance = skyRadiance(direction, sky);
      for (let k = 0; k < 3; k += 1) {
        sum[k] += radiance[k];
      }
    }
  }
  return sum.map((value) => value / (rings * turns));
};

// the table's layout is the contract with both shaders: rows climb with the
// normal's height, columns turn around it starting opposite the light, and the
// last column repeats the first so the seam interpolates
const SKY_COLUMNS = 17;
const SKY_ROWS = 32;
// the frame texture is an atlas: the sky's table in its first columns, the BRDF's split-sum
// table (a row per view cosine, a column per sqrt(alpha), each as sixteen bits) in the last
// thirty-two
const TABLE_BRDF_COLUMN = 32;
const ATLAS_WIDTH = 64;
const atlasByte = (table, row, column, channel) => table.pixels[(row * ATLAS_WIDTH + column) * 4 + channel];
const skyByte = (table, row, column, channel) => atlasByte(table, row, column, channel);
const brdfHalf = (table) => {
  const out = [];
  for (let row = 0; row < 32; row += 1) for (let column = 0; column < 32; column += 1) for (let channel = 0; channel < 4; channel += 1) out.push(atlasByte(table, row, TABLE_BRDF_COLUMN + column, channel));
  return out;
};
// the frozen table as its MoonBit source holds it
const brdfTableBytes = () => {
  const source = readFileSync(new URL("../packages/core/assets/brdf_table.mbt", import.meta.url), "utf8");
  const body = /let table : Array\[Int32\] = \[([\s\S]*?)\n\]/.exec(source)[1];
  return body.split(",").map((text) => text.trim()).filter((text) => text.length > 0).map(Number);
};
const skyValue = (plan, row, column) => [0, 1, 2].map((channel) => (skyByte(plan.skyTable, row, column, channel) / 255) * plan.skyScale);
const skyNormal = (row, column, toward) => {
  const height = -1 + (2 * (row + 0.5)) / SKY_ROWS;
  const ring = Math.sqrt(1 - height * height);
  const [x, , z] = normalise([toward[0], 0, toward[2]]);
  const angle = -Math.PI + (2 * Math.PI * column) / (SKY_COLUMNS - 1);
  return [ring * (x * Math.cos(angle) - z * Math.sin(angle)), height, ring * (x * Math.sin(angle) + z * Math.cos(angle))];
};

test("environment controls are part of observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe().stateHash;
  engine.environment({ exposure: 1.25, ambientColor: 0x112233, ambientIntensity: 0.6 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.exposure - 1.25) < 0.0001);
  assert.equal(state.environment.ambientColor, "#112233");
  assert.ok(Math.abs(state.environment.ambientIntensity - 0.6) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ exposure: 0.1 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
});

test("ambient occlusion parameters flow through observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const before = engine.observe().stateHash;
  engine.environment({ aoStrength: 0.75, aoRadius: 1.5 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.aoStrength - 0.75) < 0.0001);
  assert.ok(Math.abs(state.environment.aoRadius - 1.5) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ aoStrength: 1.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ aoRadius: 9 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
  engine.environment({});
  assert.ok(Math.abs(engine.observe().environment.aoStrength) < 0.0001);
});

test("bloom parameters flow through observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const defaults = engine.observe().environment;
  assert.ok(Math.abs(defaults.bloomStrength) < 0.0001);
  assert.ok(Math.abs(defaults.bloomThreshold - 0.75) < 0.0001);
  const before = engine.observe().stateHash;
  engine.environment({ bloomStrength: 0.8, bloomThreshold: 0.5 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.bloomStrength - 0.8) < 0.0001);
  assert.ok(Math.abs(state.environment.bloomThreshold - 0.5) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ bloomStrength: 1.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ bloomThreshold: 5 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
  engine.environment({ bloomStrength: 0 });
  const restored = engine.observe();
  assert.ok(Math.abs(restored.environment.bloomStrength) < 0.0001);
  assert.ok(Math.abs(restored.environment.bloomThreshold - 0.75) < 0.0001);
});

test("color grading parameters flow through observation, installation and plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const defaults = engine.observe().environment;
  assert.ok(Math.abs(defaults.gradeSaturation - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeContrast - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeVignette) < 0.0001);
  assert.ok(Math.abs(defaults.gradeLift) < 0.0001);
  assert.ok(Math.abs(defaults.gradeGamma - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeGain - 1) < 0.0001);
  assert.ok(Math.abs(defaults.gradeTone) < 0.0001);
  const before = engine.observe().stateHash;
  engine.environment({ gradeSaturation: 0.25, gradeContrast: 1.5, gradeVignette: 0.5, gradeLift: -0.2, gradeGamma: 2, gradeGain: 1.4, gradeTone: 1 });
  const state = engine.observe();
  const manifest = engine.installManifest();
  const plan = engine.renderPlan();
  assert.ok(Math.abs(state.environment.gradeSaturation - 0.25) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeContrast - 1.5) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeVignette - 0.5) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeLift + 0.2) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeGamma - 2) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeGain - 1.4) < 0.0001);
  assert.ok(Math.abs(state.environment.gradeTone - 1) < 0.0001);
  assert.deepEqual(manifest.environment, state.environment);
  assert.deepEqual(plan.environment, state.environment);
  assert.notEqual(state.stateHash, before);
  const validHash = state.stateHash;
  engine.environment({ gradeSaturation: 2.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeContrast: -0.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeVignette: 1.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeLift: 0.75 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeLift: -0.75 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGamma: 0.1 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGamma: 5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGain: -0.1 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeGain: 2.5 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeTone: -0.1 });
  assert.equal(engine.lastCode, -5);
  engine.environment({ gradeTone: 1.5 });
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.observe().stateHash, validHash);
  engine.environment({});
  const restored = engine.observe().environment;
  assert.ok(Math.abs(restored.gradeSaturation - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeContrast - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeVignette) < 0.0001);
  assert.ok(Math.abs(restored.gradeLift) < 0.0001);
  assert.ok(Math.abs(restored.gradeGamma - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeGain - 1) < 0.0001);
  assert.ok(Math.abs(restored.gradeTone) < 0.0001);
});

test("sky strength is gated environment state that leaves default hashes alone", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  const twin = create_agent_field(bytes);
  for (const target of [plain, engine, twin]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
    target.cameraFocal([6, 4, 8], [0, 0, 0], 3.361);
  }
  // the sequence is part of every hash, so the control engine runs the same command count
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(twin.environment({}).lastError, 0);
  assert.equal(engine.environment({ skyStrength: 0 }).lastError, 0);
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  assert.equal(engine.environment({ skyStrength: 1.5 }).lastError, -5);
  assert.equal(engine.environment({ skyStrength: -0.1 }).lastError, -5);
  assert.equal(engine.observe().environment.skyStrength, 0);
  assert.equal(engine.environment({ skyStrength: 0.6, aoStrength: 0.4, bloomStrength: 0.2 }).lastError, 0);
  const observation = engine.observe();
  assert.ok(Math.abs(observation.environment.skyStrength - 0.6) < 0.0001);
  assert.notEqual(observation.stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.ok(Math.abs(engine.installManifest().environment.skyStrength - 0.6) < 0.0001);
  const plan = engine.renderPlan();
  assert.ok(Math.abs(plan.environment.skyStrength - 0.6) < 0.0001);
  assert.notEqual(plan.hashHex, plain.renderPlan().hashHex);
  assert.equal(engine.environment({ skyStrength: 1 }).lastError, 0);
  assert.equal(engine.renderPlan().environment.skyStrength, 1);
  twin.environment({ skyStrength: 0.6, aoStrength: 0.4, bloomStrength: 0.2 });
  assert.equal(twin.renderPlan().hashHex, plan.hashHex);
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  engine.environment({ skyStrength: 0.2 });
  assert.ok(Math.abs(engine.observeActive().environment.skyStrength - 0.2) < 0.0001);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHashHex, before);
});

test("screen-space reflection strength is gated environment state like the other effects", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  const twin = create_agent_field(bytes);
  for (const target of [plain, engine, twin]) {
    target.reset(3);
    target.spawn({ shape: "cube" });
    target.cameraFocal([6, 4, 8], [0, 0, 0], 3.361);
  }
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(twin.environment({}).lastError, 0);
  assert.equal(engine.environment({ ssrStrength: 0 }).lastError, 0);
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  assert.equal(engine.environment({ ssrStrength: 1.5 }).lastError, -5);
  assert.equal(engine.environment({ ssrStrength: -0.1 }).lastError, -5);
  assert.equal(engine.observe().environment.ssrStrength, 0);
  assert.equal(engine.environment({ ssrStrength: 0.8 }).lastError, 0);
  const observation = engine.observe();
  assert.ok(Math.abs(observation.environment.ssrStrength - 0.8) < 0.0001);
  assert.notEqual(observation.stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.ok(Math.abs(engine.installManifest().environment.ssrStrength - 0.8) < 0.0001);
  const plan = engine.renderPlan();
  assert.ok(Math.abs(plan.environment.ssrStrength - 0.8) < 0.0001);
  assert.notEqual(plan.hashHex, plain.renderPlan().hashHex);
  assert.equal(observation.planLength, (ABI.requestHeaderWords + ABI.planRecordWords) * 4);
  twin.environment({ ssrStrength: 0.8 });
  assert.equal(twin.renderPlan().hashHex, plan.hashHex);
});

test("shadow softness is gated environment state that leaves default hashes alone", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  const twin = create_agent_field(bytes);
  for (const target of [plain, engine, twin]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
    target.cameraFocal([6, 4, 8], [0, 0, 0], 3.361);
  }
  // the sequence is part of every hash, so the control engine runs the same command count
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(twin.environment({}).lastError, 0);
  assert.equal(engine.environment({ shadowSoftness: 0 }).lastError, 0);
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  assert.equal(engine.environment({ shadowSoftness: 1.5 }).lastError, -5);
  assert.equal(engine.environment({ shadowSoftness: -0.1 }).lastError, -5);
  assert.equal(engine.observe().environment.shadowSoftness, 0);
  assert.equal(engine.environment({ shadowSoftness: 0.6 }).lastError, 0);
  const observation = engine.observe();
  assert.ok(Math.abs(observation.environment.shadowSoftness - 0.6) < 0.0001);
  assert.notEqual(observation.stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.ok(Math.abs(engine.installManifest().environment.shadowSoftness - 0.6) < 0.0001);
  const plan = engine.renderPlan();
  assert.ok(Math.abs(plan.environment.shadowSoftness - 0.6) < 0.0001);
  assert.notEqual(plan.hashHex, plain.renderPlan().hashHex);
  // the plan header grew by one word for the parameter
  assert.equal(observation.planLength, (ABI.requestHeaderWords + ABI.planRecordWords) * 4);
  twin.environment({ shadowSoftness: 0.6 });
  assert.equal(twin.renderPlan().hashHex, plan.hashHex);
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  engine.environment({ shadowSoftness: 0.2 });
  assert.ok(Math.abs(engine.observeActive().environment.shadowSoftness - 0.2) < 0.0001);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHashHex, before);
});

test("the ambient model is gated environment state that leaves default hashes alone", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  const twin = create_agent_field(bytes);
  for (const target of [plain, engine, twin]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
    target.cameraFocal([6, 4, 8], [0, 0, 0], 3.361);
  }
  // the sequence is part of every hash, so the control engine runs the same command count
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(plain.observe().environment.ambientModel, "hemisphere");
  assert.equal(twin.environment({}).lastError, 0);
  assert.equal(engine.environment({ ambientModel: "hemisphere" }).lastError, 0);
  assert.equal(engine.observe().environment.ambientModel, "hemisphere");
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.installManifest().environment.ambientModel, "hemisphere");
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  // the hemisphere model is what the shaders already evaluate, so it ships no table
  assert.equal(engine.renderPlan().skyTable, null);
  assert.equal(engine.renderPlan().frameTextures.length, 0);
  assert.equal(engine.environment({ ambientModel: "dome" }).lastError, -5);
  assert.equal(engine.environment({ ambientModel: 1 }).lastError, -5);
  assert.equal(engine.observe().environment.ambientModel, "hemisphere");
  assert.equal(engine.environment({ ambientModel: "sky" }).lastError, 0);
  const observation = engine.observe();
  assert.equal(observation.environment.ambientModel, "sky");
  assert.notEqual(observation.stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().environment.ambientModel, "sky");
  assert.notEqual(engine.installManifest().hashHex, plain.installManifest().hashHex);
  const plan = engine.renderPlan();
  assert.equal(plan.environment.ambientModel, "sky");
  assert.notEqual(plan.hashHex, plain.renderPlan().hashHex);
  // the plan header grew by one word for the parameter
  assert.equal(observation.planLength, (ABI.requestHeaderWords + ABI.planRecordWords) * 4);
  assert.deepEqual([plan.skyTable.key, plan.skyTable.width, plan.skyTable.height, plan.skyTable.depth, plan.skyTable.format], ["sky-irradiance", ATLAS_WIDTH, SKY_ROWS, 1, "rgba8"]);
  assert.equal(plan.skyTable.pixels.length, ATLAS_WIDTH * SKY_ROWS * 4);
  assert.deepEqual(plan.frameTextures.map((entry) => entry.key), ["sky-irradiance"]);
  assert.ok(plan.skyScale > 0);
  // the table is stored relative to its peak, which travels beside it
  assert.equal(Math.max(...plan.skyTable.pixels), 255);
  twin.environment({ ambientModel: "sky" });
  assert.equal(twin.renderPlan().hashHex, plan.hashHex);
  assert.deepEqual([...twin.renderPlan().skyTable.pixels], [...plan.skyTable.pixels]);
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  engine.environment({ ambientModel: "hemisphere" });
  assert.equal(engine.observeActive().environment.ambientModel, "hemisphere");
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHashHex, before);
});

test("the star field is the sky's own: validated, hashed only when on, and reaching observe and the plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(93);
  engine.spawn({ shape: "cube", position: [0, 0, 0] });
  const plain = engine.observe();
  const plainPlan = engine.renderPlan();
  assert.equal(plain.environment.starField, 0);
  for (const bad of [{ starField: 1.5 }, { starField: -0.1 }]) {
    assert.equal(engine.environment(bad).lastError, -5, JSON.stringify(bad));
  }
  assert.equal(engine.observe().stateHash, plain.stateHash);
  assert.equal(engine.renderPlan().hashHex, plainPlan.hashHex);
  assert.equal(engine.environment({ starField: 0.6 }).lastError, 0);
  assert.ok(near(engine.observe().environment.starField, 0.6), "observe");
  assert.ok(near(engine.renderPlan().environment.starField, 0.6), "plan");
  assert.ok(near(engine.installManifest().environment.starField, 0.6), "manifest");
  assert.notEqual(engine.observe().stateHashHex, plain.stateHashHex);
  assert.notEqual(engine.renderPlan().installHashHex, plainPlan.installHashHex);
  assert.notEqual(engine.renderPlan().hashHex, plainPlan.hashHex);
  // a star field alone, with no lit sky behind it, is a night sky: it calls for the background pass
  assert.equal(engine.renderPlan().environment.skyBackground, 0);
  const twin = create_agent_field(bytes);
  twin.reset(93);
  twin.spawn({ shape: "cube", position: [0, 0, 0] });
  twin.environment({ starField: 0.6 });
  assert.equal(twin.renderPlan().hashHex, engine.renderPlan().hashHex);
  engine.environment({ starField: 0 });
  // the command count is part of the state hash, so the comparison is against a world that ran as many
  const off = create_agent_field(bytes);
  off.reset(93);
  off.spawn({ shape: "cube", position: [0, 0, 0] });
  off.environment({ starField: 0.6 });
  off.environment({ starField: 0 });
  assert.equal(engine.observe().stateHash, off.observe().stateHash);
  assert.equal(engine.environment({ starField: 1 }).lastError, 0);
});

test("the sky irradiance table is the cosine-weighted integral of the analytic sky for every normal it indexes", () => {
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const position = [-5, 9, 3];
  const light = 0xFFE0B0;
  const ambient = 0xC0D8FF;
  engine.light(position, light);
  for (const [dome, tolerance] of [[0, 0.06], [1, 0.1]]) {
    assert.equal(engine.environment({ ambientModel: "sky", ambientColor: ambient, ambientIntensity: 0.8, skyStrength: dome }).lastError, 0);
    const plan = engine.renderPlan();
    const sky = {
      ambient: [16, 8, 0].map((shift) => linear(ambient, shift)),
      intensity: 0.8,
      light: [16, 8, 0].map((shift) => linear(light, shift)),
      toward: normalise(position),
      dome,
    };
    let worst = 0;
    let where = "";
    for (let row = 0; row < SKY_ROWS; row += 1) {
      for (let column = 0; column < SKY_COLUMNS; column += 1) {
        const want = irradiance(skyNormal(row, column, sky.toward), sky);
        const got = skyValue(plan, row, column);
        for (let channel = 0; channel < 3; channel += 1) {
          const error = Math.abs(got[channel] - want[channel]) / Math.max(want[channel], 0.05);
          if (error > worst) {
            worst = error;
            where = `row ${row} column ${column} channel ${channel}: ${got[channel].toFixed(4)} against ${want[channel].toFixed(4)}`;
          }
        }
      }
      // the last column repeats the first
      for (let channel = 0; channel < 3; channel += 1) {
        assert.equal(skyByte(plan.skyTable, row, SKY_COLUMNS - 1, channel), skyByte(plan.skyTable, row, 0, channel));
      }
      if (dome === 0) {
        // without the dome the sky is the same in every azimuth
        for (let column = 1; column < SKY_COLUMNS - 1; column += 1) {
          for (let channel = 0; channel < 3; channel += 1) {
            assert.ok(Math.abs(skyByte(plan.skyTable, row, column, channel) - skyByte(plan.skyTable, row, 0, channel)) <= 1, `row ${row} column ${column} channel ${channel} differs from column 0`);
          }
        }
        // and rises with the normal's height
        if (row > 0) {
          for (let channel = 0; channel < 3; channel += 1) {
            assert.ok(skyByte(plan.skyTable, row, 0, channel) >= skyByte(plan.skyTable, row - 1, 0, channel) - 1, `row ${row} channel ${channel} is darker than the row below`);
          }
        }
      } else if (row > 0) {
        // with the dome the side that faces the light receives at least what the far side does
        for (let channel = 0; channel < 3; channel += 1) {
          assert.ok(skyByte(plan.skyTable, row, 8, channel) >= skyByte(plan.skyTable, row, 0, channel) - 1, `row ${row} channel ${channel}: facing the light ${skyByte(plan.skyTable, row, 8, channel)} against ${skyByte(plan.skyTable, row, 0, channel)} away`);
        }
      }
    }
    assert.ok(worst < tolerance, `skyStrength ${dome}: worst relative error ${worst.toFixed(4)} at ${where}`);
  }
});

test("lamp shadows are gated environment state that leaves default hashes alone", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  const twin = create_agent_field(bytes);
  for (const target of [plain, engine, twin]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
    const holder = target.spawn({ shape: "orb", position: [0, 1.2, 0], scale: [0.05, 0.05, 0.05] }).lastSpawned;
    target.lamp({ target: holder, color: 0xffffff, intensity: 1 });
    target.cameraFocal([6, 4, 8], [0, 0, 0], 3.361);
  }
  // the sequence is part of every hash, so the control engine runs the same command count
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(plain.observe().environment.lampShadows, 0);
  assert.equal(twin.environment({}).lastError, 0);
  assert.equal(engine.environment({ lampShadows: 0 }).lastError, 0);
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  // the plan header grew by one word for the parameter
  assert.equal(engine.observe().planLength, (ABI.requestHeaderWords + 2 * ABI.planRecordWords) * 4);
  assert.equal(engine.environment({ lampShadows: 1.5 }).lastError, -5);
  assert.equal(engine.environment({ lampShadows: -0.1 }).lastError, -5);
  assert.equal(engine.observe().environment.lampShadows, 0);
  assert.equal(engine.environment({ lampShadows: 0.75 }).lastError, 0);
  const observation = engine.observe();
  assert.equal(observation.environment.lampShadows, 0.75);
  assert.notEqual(observation.stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.installManifest().environment.lampShadows, 0.75);
  const plan = engine.renderPlan();
  assert.equal(plan.environment.lampShadows, 0.75);
  assert.notEqual(plan.hashHex, plain.renderPlan().hashHex);
  twin.environment({ lampShadows: 0.75 });
  assert.equal(twin.renderPlan().hashHex, plan.hashHex);
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  engine.environment({ lampShadows: 0.5 });
  assert.equal(engine.observeActive().environment.lampShadows, 0.5);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHashHex, before);
});

test("additive opacityMode, scatter edgeFade, lightColor/ambientColor tracks, and skyBackground are validated and gated", () => {
  const engine = create_agent_field(bytes);
  engine.reset(88);
  const orb = engine.spawn({ shape: "orb", position: [0, 0, 0] }).lastSpawned;
  const plainHash = engine.observe().stateHash;
  assert.equal(engine.opacityMode(orb, "additive").lastError, 0);
  assert.equal(engine.observe().entities[0].opacityMode, "additive");
  assert.equal(engine.renderPlan().draws[0].opacityMode, "additive");
  assert.equal(engine.opacityMode(orb, "auto").lastError, 0);
  assert.equal(engine.environment({ skyBackground: 0 }).lastError, 0);
  assert.equal(engine.environment({ skyBackground: 1.5 }).lastError, -5);
  assert.equal(engine.environment({ skyBackground: 0.75 }).lastError, 0);
  assert.equal(engine.observe().environment.skyBackground, 0.75);
  assert.equal(engine.renderPlan().environment.skyBackground, 0.75);
  engine.emitter({ target: orb, count: 16, speed: 1, gravity: 0, life: 60, period: 60 });
  assert.equal(engine.scatter({ target: orb, resolution: 8, iterations: 2, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [1, 1, 1], edgeFade: 1.5 }).lastError, -5);
  assert.equal(engine.scatter({ target: orb, resolution: 8, iterations: 2, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [1, 1, 1], edgeFade: 0.25 }).lastError, 0);
  assert.equal(engine.renderPlan().scatters[0].edgeFade, 0.25);
  assert.equal(engine.track({ id: 1, target: 0, property: "lightColor", kind: "keys", length: 60, keys: [[0, 1, 0.5, 0.25], [60, 0.5, 0.75, 1]] }).lastError, 0);
  assert.equal(engine.track({ id: 2, target: 0, property: "ambientColor", kind: "keys", length: 60, keys: [[0, 0.25, 0.25, 0.5], [60, 0.5, 0.75, 1]] }).lastError, 0);
  const at0 = engine.renderAt(0);
  const at60 = engine.renderAt(60);
  assert.notEqual(at0.light.color, at60.light.color);
  assert.notEqual(at0.environment.ambientColor, at60.environment.ambientColor);
  assert.notEqual(at0.snapshotHashHex, at60.snapshotHashHex);
  assert.ok(plainHash !== 0n);
});

test("autoExposure is gated environment state that leaves default hashes alone", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  for (const target of [plain, engine]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
  }
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(engine.environment({ autoExposure: 0 }).lastError, 0);
  assert.equal(engine.observe().environment.autoExposure, 0);
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  const bad = engine.environment({ autoExposure: 1.5 });
  assert.equal(bad.lastError, -5);
  assert.ok(bad.diagnostics.some((entry) => entry.code === "AF202" && entry.param === "autoExposure"));
  assert.equal(engine.environment({ autoExposure: -0.25 }).lastError, -5);
  assert.equal(engine.observe().environment.autoExposure, 0);
  assert.equal(engine.environment({ autoExposure: 0.75 }).lastError, 0);
  assert.equal(engine.observe().environment.autoExposure, 0.75);
  assert.equal(engine.installManifest().environment.autoExposure, 0.75);
  assert.equal(engine.renderPlan().environment.autoExposure, 0.75);
  assert.notEqual(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  assert.equal(engine.environment({ autoExposure: 0.25 }).lastError, 0);
  assert.equal(engine.observeActive().environment.autoExposure, 0.25);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHashHex, before);
});

test("aerial perspective haze is validated, hashed only when on, and reaches observe and the plan", () => {
  const engine = create_agent_field(bytes);
  engine.reset(89);
  engine.spawn({ shape: "cube", position: [0, 0, 0] });
  const plain = engine.observe();
  const plainPlan = engine.renderPlan();
  assert.equal(plain.environment.haze, 0);
  assert.equal(plain.environment.hazeDistance, 10);
  for (const bad of [{ haze: 1.5 }, { haze: -0.1 }, { haze: 0.5, hazeDistance: 0.2 }, { haze: 0.5, hazeDistance: 65 }]) {
    assert.equal(engine.environment(bad).lastError, -5, JSON.stringify(bad));
  }
  assert.equal(engine.observe().stateHash, plain.stateHash);
  assert.equal(engine.renderPlan().hashHex, plainPlan.hashHex);
  assert.equal(engine.environment({ haze: 0.5, hazeDistance: 12 }).lastError, 0);
  assert.equal(engine.observe().environment.haze, 0.5);
  assert.equal(engine.observe().environment.hazeDistance, 12);
  assert.equal(engine.renderPlan().environment.haze, 0.5);
  assert.equal(engine.renderPlan().environment.hazeDistance, 12);
  assert.equal(engine.installManifest().environment.haze, 0.5);
  assert.notEqual(engine.observe().stateHashHex, plain.stateHashHex);
  assert.notEqual(engine.renderPlan().installHashHex, plainPlan.installHashHex);
  assert.notEqual(engine.renderPlan().hashHex, plainPlan.hashHex);
  const twin = create_agent_field(bytes);
  twin.reset(89);
  twin.spawn({ shape: "cube", position: [0, 0, 0] });
  twin.environment({ haze: 0.5, hazeDistance: 12 });
  assert.equal(twin.renderPlan().hashHex, engine.renderPlan().hashHex);
  assert.equal(engine.environment({ haze: 0 }).lastError, 0);
  const off = create_agent_field(bytes);
  off.reset(89);
  off.spawn({ shape: "cube", position: [0, 0, 0] });
  off.environment({ haze: 0.5, hazeDistance: 12 });
  off.environment({ haze: 0 });
  assert.equal(engine.observe().stateHash, off.observe().stateHash);
  assert.equal(engine.renderPlan().installHashHex, off.installManifest().hashHex);
  assert.equal(engine.environment({ haze: 1, hazeDistance: 0.25 }).lastError, 0);
  assert.equal(engine.environment({ haze: 1, hazeDistance: 64 }).lastError, 0);
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  engine.environment({ haze: 0.25 });
  assert.equal(engine.observeActive().environment.haze, 0.25);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHashHex, before);
});

test("the lens is gated environment state: a shut aperture leaves every hash alone and focus rides with it", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  for (const target of [plain, engine]) {
    target.reset(91);
    target.spawn({ shape: "cube", position: [0, 0, 0] });
  }
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(plain.observe().environment.aperture, 0);
  assert.equal(plain.observe().environment.focus, 1);
  const plainPlan = plain.renderPlan();
  // focus alone is not state: with the aperture shut nothing is blurred
  assert.equal(engine.environment({ focus: 4 }).lastError, 0);
  assert.equal(engine.observe().environment.focus, 4);
  assert.equal(engine.renderPlan().environment.focus, 4);
  assert.equal(engine.installManifest().environment.focus, 4);
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plainPlan.hashHex);
  assert.equal(engine.environment({ aperture: 1.5 }).lastError, -5);
  assert.equal(engine.environment({ aperture: -0.1 }).lastError, -5);
  assert.equal(engine.environment({ aperture: 0.25, focus: 0.1 }).lastError, -5);
  assert.equal(engine.environment({ aperture: 0.25, focus: 300 }).lastError, -5);
  assert.equal(engine.observe().environment.aperture, 0);
  assert.equal(engine.environment({ aperture: 0.25, focus: 4 }).lastError, 0);
  assert.equal(engine.observe().environment.aperture, 0.25);
  assert.equal(engine.renderPlan().environment.aperture, 0.25);
  assert.equal(engine.renderPlan().environment.focus, 4);
  assert.notEqual(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.renderPlan().installHashHex, plainPlan.installHashHex);
  assert.notEqual(engine.renderPlan().hashHex, plainPlan.hashHex);
  // the focus is part of the gated pair: another focus is another state
  const other = create_agent_field(bytes);
  other.reset(91);
  other.spawn({ shape: "cube", position: [0, 0, 0] });
  other.environment({ aperture: 0.25, focus: 5 });
  assert.notEqual(other.renderPlan().hashHex, engine.renderPlan().hashHex);
  // and shutting the aperture gives back the default hashes whatever the focus says
  // (the command count is part of the sequence, so the control runs as many commands)
  const control = create_agent_field(bytes);
  control.reset(91);
  control.spawn({ shape: "cube", position: [0, 0, 0] });
  for (let step = 0; step < 3; step += 1) assert.equal(control.environment({}).lastError, 0);
  assert.equal(engine.environment({ aperture: 0, focus: 7 }).lastError, 0);
  assert.equal(engine.observe().environment.focus, 7);
  assert.equal(engine.observe().stateHashHex, control.observe().stateHashHex);
  assert.equal(engine.renderPlan().installHashHex, control.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, control.renderPlan().hashHex);
  assert.equal(engine.environment({ aperture: 1, focus: 0.25 }).lastError, 0);
  assert.equal(engine.environment({ aperture: 1, focus: 200 }).lastError, 0);
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  engine.environment({ aperture: 0.5, focus: 2 });
  assert.equal(engine.observeActive().environment.aperture, 0.5);
  engine.rollbackRevision();
  assert.equal(engine.observe().stateHashHex, before);
});

test("colourSpace is scene state: the default leaves every hash alone, srgb joins the state, install and plan hashes, and the wood is encoded by it", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  for (const target of [plain, engine]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
  }
  // the twin is asked the same number of times, with the default
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(engine.environment({ colourSpace: "gamma22" }).lastError, 0);
  assert.equal(engine.observe().environment.colourSpace, "gamma22");
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  const bad = engine.environment({ colourSpace: "linear" });
  assert.equal(bad.lastError, -5);
  assert.ok(bad.diagnostics.some((entry) => entry.code === "AF202" && entry.param === "colourSpace"));
  assert.equal(engine.environment({ colourSpace: 1 }).lastError, -5);
  assert.equal(engine.observe().environment.colourSpace, "gamma22");
  // srgb is in every hash and in the observation, the manifest and the plan
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(engine.environment({ colourSpace: "srgb" }).lastError, 0);
  assert.equal(engine.observe().environment.colourSpace, "srgb");
  assert.equal(engine.installManifest().environment.colourSpace, "srgb");
  assert.equal(engine.renderPlan().environment.colourSpace, "srgb");
  assert.notEqual(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.notEqual(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  assert.notEqual(engine.canonicalDigest().worldSha256, plain.canonicalDigest().worldSha256);
  // and out of every hash again
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(engine.environment({ colourSpace: "gamma22" }).lastError, 0);
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  // a staged revision holds it, and a rollback drops it
  const before = engine.observe().stateHashHex;
  engine.beginRevision();
  assert.equal(engine.environment({ colourSpace: "srgb" }).lastError, 0);
  assert.equal(engine.observeActive().environment.colourSpace, "srgb");
  engine.rollbackRevision();
  assert.equal(engine.observe().environment.colourSpace, "gamma22");
  assert.equal(engine.observe().stateHashHex, before);
  // the procedural wood is encoded by the colour space at the time of the call: another
  // texture under srgb, and the same spec still answers with the texture of its own space
  const spec = { kind: "wood", width: 16, height: 16, seed: 3 };
  const gammaWood = engine.uploadProceduralTexture(spec);
  assert.equal(gammaWood.code, 0);
  assert.equal(engine.environment({ colourSpace: "srgb" }).lastError, 0);
  const srgbWood = engine.uploadProceduralTexture(spec);
  assert.equal(srgbWood.code, 0);
  assert.notEqual(srgbWood.id, gammaWood.id);
  assert.notEqual(srgbWood.hashHex, gammaWood.hashHex);
  assert.equal(engine.uploadProceduralTexture(spec).id, srgbWood.id);
  assert.equal(engine.environment({ colourSpace: "gamma22" }).lastError, 0);
  assert.equal(engine.uploadProceduralTexture(spec).id, gammaWood.id);
  // a data map is one texture whatever the space
  const data = { kind: "woodNormal", width: 16, height: 16, seed: 3 };
  const normal = engine.uploadProceduralTexture(data).id;
  assert.equal(engine.environment({ colourSpace: "srgb" }).lastError, 0);
  assert.equal(engine.uploadProceduralTexture(data).id, normal);
});

test("brdfModel is scene state: legacy leaves every hash alone, energy joins the state and plan hashes and brings the frozen split-sum table beside the sky's", () => {
  const plain = create_agent_field(bytes);
  const engine = create_agent_field(bytes);
  for (const target of [plain, engine]) {
    target.reset(1);
    target.spawn({ shape: "cube" });
  }
  // the twin is asked the same number of times, with the default
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(engine.environment({ brdfModel: "legacy" }).lastError, 0);
  assert.equal(engine.observe().environment.brdfModel, "legacy");
  assert.equal(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  assert.equal(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  // no table rides with the hemisphere's ambient light and the legacy model
  assert.equal(engine.renderPlan().skyTable, null);
  const bad = engine.environment({ brdfModel: "physical" });
  assert.equal(bad.lastError, -5);
  assert.ok(bad.diagnostics.some((entry) => entry.code === "AF202" && entry.param === "brdfModel"));
  assert.equal(engine.observe().environment.brdfModel, "legacy");
  // energy is in the state and the plan, and named in the installation, which holds nothing it changes
  assert.equal(plain.environment({}).lastError, 0);
  assert.equal(engine.environment({ brdfModel: "energy" }).lastError, 0);
  assert.equal(engine.observe().environment.brdfModel, "energy");
  assert.equal(engine.installManifest().environment.brdfModel, "energy");
  assert.equal(engine.renderPlan().environment.brdfModel, "energy");
  assert.notEqual(engine.observe().stateHashHex, plain.observe().stateHashHex);
  assert.notEqual(engine.renderPlan().hashHex, plain.renderPlan().hashHex);
  assert.equal(engine.installManifest().hashHex, plain.installManifest().hashHex);
  const plan = engine.renderPlan();
  assert.deepEqual([plan.skyTable.key, plan.skyTable.width, plan.skyTable.height], ["sky-irradiance", ATLAS_WIDTH, SKY_ROWS]);
  assert.deepEqual(plan.frameTextures.map((entry) => entry.key), ["sky-irradiance"]);
  // the BRDF's half is the frozen table, byte for byte
  const frozen = brdfTableBytes();
  assert.equal(frozen.length, 32 * 32 * 4);
  assert.deepEqual(brdfHalf(plan.skyTable), frozen);
  // the horizon row reflects everything, and so does the mirror column seen along the normal
  assert.deepEqual(brdfHalf(plan.skyTable).slice(0, 4), [255, 255, 0, 0]);
  assert.deepEqual(brdfHalf(plan.skyTable).slice((31 * 32) * 4, (31 * 32) * 4 + 4), [255, 255, 0, 0]);
  // the sky's half holds nothing under the hemisphere, which the shader works out itself
  for (let row = 0; row < SKY_ROWS; row += 1) {
    for (let column = 0; column < SKY_COLUMNS; column += 1) {
      for (let channel = 0; channel < 4; channel += 1) assert.equal(atlasByte(plan.skyTable, row, column, channel), channel === 3 ? 255 : 0);
    }
  }
  assert.equal(plan.skyScale, 1);
  // the same plan again is the same texture: the atlas was composed once
  assert.equal(engine.renderPlan().skyTable, plan.skyTable);
  // and the frozen table is the one the integration that wrote it finds again
  assert.match(execFileSync(process.execPath, [new URL("../scripts/check/math/bsdf-table.mjs", import.meta.url).pathname, "--probe"], { encoding: "utf8" }), /the frozen table is the one this integration writes/);
  // with the sky's model too, the sky keeps its columns and the table stays where it is
  engine.environment({ brdfModel: "energy", ambientModel: "sky" });
  const both = engine.renderPlan();
  assert.equal(both.environment.ambientModel, "sky");
  assert.equal(both.skyScale > 0, true);
  const skyHalf = both.skyTable.pixels.filter((value, index) => index % (ATLAS_WIDTH * 4) < SKY_COLUMNS * 4);
  assert.equal(Math.max(...skyHalf), 255);
  assert.ok(skyHalf.some((value, index) => index % 4 !== 3 && value > 0));
  assert.deepEqual(brdfHalf(both.skyTable), frozen);
  // a constant ambient light is the third model, and an unknown name is refused with its parameter named
  engine.environment({ brdfModel: "energy", ambientModel: "constant" });
  assert.equal(engine.renderPlan().environment.ambientModel, "constant");
  assert.equal(engine.installManifest().environment.ambientModel, "constant");
  const wrong = engine.environment({ ambientModel: "uniform" });
  assert.equal(wrong.lastError, -5);
  assert.ok(wrong.diagnostics.some((entry) => entry.code === "AF202" && entry.param === "ambientModel"));
  assert.equal(engine.observe().environment.ambientModel, "constant");
});

test("the atlas is composed again for a scene that comes back after reset: the same sky reads the bytes it read before, and another sky is never served them", () => {
  const engine = create_agent_field(bytes);
  const scene = (ambientColor) => {
    engine.reset(1);
    // the default scene carries no table at all
    assert.equal(engine.renderPlan().skyTable, null);
    engine.spawn({ shape: "cube" });
    assert.equal(engine.environment({ brdfModel: "energy", ambientModel: "sky", ambientColor }).lastError, 0);
    return engine.renderPlan();
  };
  const first = scene(0x8090b0);
  const firstBytes = first.skyTable.pixels.slice();
  const second = scene(0xb08090);
  assert.notDeepEqual(second.skyTable.pixels, firstBytes);
  assert.deepEqual(brdfHalf(second.skyTable), brdfHalf(first.skyTable));
  const again = scene(0x8090b0);
  assert.deepEqual(again.skyTable.pixels, firstBytes);
  assert.equal(again.skyScale, first.skyScale);
});
