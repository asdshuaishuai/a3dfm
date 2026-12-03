import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

test("ML diffusion ABI learns and denoises a static field", () => {
  const engine = create_agent_field(bytes);
  const width = 8;
  const height = 8;
  const clean = [];
  const noisy = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const value = 0.25 + 0.35 * Math.sin(x * 0.45) * Math.cos(y * 0.38);
      const noise = Math.sin((x + 1) * 12.9898 + (y + 1) * 78.233) * 0.18;
      clean.push(value);
      noisy.push(Math.max(-1, Math.min(1, value + noise)));
    }
  }
  engine.diffusionReset(5);
  const initialHash = engine.diffusionHashHex();
  const learned = engine.diffusionLearn(clean, width, height, 512, 99);
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  const mse = (a, b) => a.reduce((sum, value, index) => sum + (value - b[index]) ** 2, 0) / a.length;
  const replay = create_agent_field(bytes);
  replay.diffusionReset(5);
  const replayLearned = replay.diffusionLearn(clean, width, height, 512, 99);
  const replayDenoised = replay.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.equal(learned.code, 0);
  assert.equal(denoised.code, 0);
  assert.equal(learned.parameterHashHex.length, 16);
  assert.equal(engine.diffusionHashHex(), learned.parameterHashHex);
  assert.notEqual(initialHash, learned.parameterHashHex);
  assert.equal(replayLearned.parameterHashHex, learned.parameterHashHex);
  assert.deepEqual(replayDenoised.values, denoised.values);
  assert.ok(learned.bestLoss < learned.initialLoss);
  assert.ok(learned.bestLoss <= learned.loss);
  assert.ok(learned.finalLoss >= learned.bestLoss);
  const noisyEvaluation = engine.diffusionEvaluate(noisy, clean);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, clean);
  const invalidEvaluation = engine.diffusionEvaluate([0.5], [0.5, 0.25]);
  assert.equal(noisyEvaluation.code, 0);
  assert.equal(denoisedEvaluation.code, 0);
  assert.ok(Math.abs(noisyEvaluation.mse - mse(noisy, clean)) < 1e-6);
  assert.ok(Math.abs(denoisedEvaluation.mse - mse(denoised.values, clean)) < 1e-6);
  assert.equal(invalidEvaluation.code, -5);
  assert.equal(invalidEvaluation.mse, 1);
  assert.equal(engine.exports.diffusion_checkpoint_version(), 3);
  assert.equal(engine.exports.diffusion_parameter_count(), 727);
  const checkpoint = engine.diffusionCheckpoint();
  assert.equal(checkpoint.length, 727);
  const trainedHash = engine.diffusionHashHex();
  engine.diffusionReset(123);
  assert.equal(engine.diffusionRestore(checkpoint), 0);
  assert.equal(engine.diffusionHashHex(), trainedHash);
  const restoredDenoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.deepEqual(restoredDenoised.values, denoised.values);
  assert.equal(engine.diffusionRestore(checkpoint.slice(0, 726)), -5);
  assert.equal(engine.diffusionHashHex(), trainedHash);
  assert.ok(mse(denoised.values, clean) < mse(noisy, clean) * 0.4);
  assert.ok(learned.finalLoss < learned.initialLoss * 0.5);
  const mulberry32 = (seed) => {
    let state = seed >>> 0;
    return () => {
      state = (state + 0x6d2b79f5) >>> 0;
      let t = state;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  };
  const untrainedEngine = create_agent_field(bytes);
  untrainedEngine.diffusionReset(5);
  for (const [index, amount] of [0.15, 0.25, 0.35].entries()) {
    const random = mulberry32(100 + index);
    const field = clean.map((value) => Math.max(-1, Math.min(1, value + (random() * 2 - 1) * amount)));
    const before = mse(field, clean);
    const trainedField = engine.diffusionDenoise(field, width, height, 2, 0.7);
    const untrainedField = untrainedEngine.diffusionDenoise(field, width, height, 2, 0.7);
    const trainedRatio = mse(trainedField.values, clean) / before;
    const untrainedRatio = mse(untrainedField.values, clean) / before;
    assert.ok(trainedRatio < 0.5, `trained ratio ${trainedRatio} at ${amount}`);
    assert.ok(untrainedRatio > trainedRatio * 2, `untrained ratio ${untrainedRatio} at ${amount}`);
  }
});

test("diffusion curriculum reconstructs procedural texture and scales to 32x32", () => {
  const mse = (a, b) => a.reduce((sum, value, index) => sum + (value - b[index]) ** 2, 0) / a.length;
  const engine = create_agent_field(bytes);
  const width = 16;
  const height = 16;
  const clean = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const checker = ((Math.floor(x / 3) + Math.floor(y / 3)) % 2 === 0 ? 1 : -1) * 0.3;
      clean.push(Math.max(-1, Math.min(1, 0.25 + checker + 0.1 * Math.sin(x * 0.4) * Math.cos(y * 0.3))));
    }
  }
  engine.diffusionReset(7);
  const learned = engine.diffusionLearn(clean, width, height, 256, 55);
  assert.equal(learned.code, 0);
  assert.ok(learned.finalLoss < learned.initialLoss);
  let state = 1234;
  const noisy = clean.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.equal(denoised.code, 0);
  const textureRatio = mse(denoised.values, clean) / mse(noisy, clean);
  assert.ok(textureRatio < 0.7, `texture ratio ${textureRatio}`);

  const bigWidth = 32;
  const bigHeight = 32;
  const bigClean = [];
  for (let y = 0; y < bigHeight; y += 1) {
    for (let x = 0; x < bigWidth; x += 1) {
      bigClean.push(Math.max(-1, Math.min(1, 0.2 + Math.sin(x * 0.55) * 0.25 + Math.cos(y * 0.3) * 0.15)));
    }
  }
  const bigEngine = create_agent_field(bytes);
  bigEngine.diffusionReset(9);
  const started = Date.now();
  const bigLearned = bigEngine.diffusionLearn(bigClean, bigWidth, bigHeight, 64, 21);
  const elapsedMs = Date.now() - started;
  assert.equal(bigLearned.code, 0);
  assert.ok(bigLearned.finalLoss < bigLearned.initialLoss * 0.6, `big loss ${bigLearned.finalLoss} vs ${bigLearned.initialLoss}`);
  assert.ok(elapsedMs < 120000, `32x32 training took ${elapsedMs} ms`);
  console.log(`32x32 diffusion training: ${elapsedMs} ms, initial ${bigLearned.initialLoss}, final ${bigLearned.finalLoss}`);
});

test("ML diffusion trains on uploaded texture fields", () => {
  const width = 16;
  const height = 16;
  const pixels = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const r = x < 8 ? 168 : 88;
      const g = 64 + y * 8;
      const b = (x + y) % 2 === 0 ? 200 : 40;
      pixels.push(r, g, b, 255);
    }
  }
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const texture = engine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  assert.equal(texture.code, 0);
  const expected = [];
  for (let index = 0; index < width * height; index += 1) {
    expected.push((0.2126 * pixels[index * 4] + 0.7152 * pixels[index * 4 + 1] + 0.0722 * pixels[index * 4 + 2]) / 255);
  }
  const field = engine.diffusionTextureField(texture.id);
  assert.equal(field.length, width * height);
  let maxFieldDiff = 0;
  for (let index = 0; index < field.length; index += 1) {
    maxFieldDiff = Math.max(maxFieldDiff, Math.abs(field[index] - expected[index]));
  }
  assert.ok(maxFieldDiff < 1e-5, `field diff ${maxFieldDiff}`);
  assert.equal(engine.lastCode, 0);
  assert.equal(engine.diffusionTextureField(999).length, 0);
  assert.equal(engine.lastCode, -4);
  assert.equal(engine.diffusionLearnTexture(999, 8, 1).code, -4);

  engine.diffusionReset(11);
  const beforeHash = engine.diffusionHashHex();
  const learned = engine.diffusionLearnTexture(texture.id, 192, 33);
  assert.equal(learned.code, 0);
  assert.ok(learned.finalLoss < learned.initialLoss);
  assert.notEqual(learned.parameterHashHex, beforeHash);

  let state = 987654321;
  const noisy = field.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const noisyEvaluation = engine.diffusionEvaluate(noisy, field);
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, field);
  assert.equal(denoisedEvaluation.code, 0);
  const ratio = denoisedEvaluation.mse / noisyEvaluation.mse;
  assert.ok(ratio < 0.75, `texture denoise ratio ${ratio}`);
  console.log(`texture diffusion ratio ${ratio}, initial ${learned.initialLoss}, final ${learned.finalLoss}`);

  const replay = create_agent_field(bytes);
  replay.reset(1);
  const replayTexture = replay.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  replay.diffusionReset(11);
  const replayLearned = replay.diffusionLearnTexture(replayTexture.id, 192, 33);
  const replayDenoised = replay.diffusionDenoise(noisy, width, height, 2, 0.7);
  assert.equal(replayLearned.parameterHashHex, learned.parameterHashHex);
  assert.deepEqual(replayDenoised.values, denoised.values);

  const largePixels = new Array(64 * 65 * 4).fill(128);
  const large = engine.uploadTexture({ width: 64, height: 65, pixels: largePixels });
  assert.equal(large.code, 0);
  assert.equal(engine.diffusionTextureField(large.id).length, 0);
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.diffusionLearnTexture(large.id, 8, 1).code, -5);
});

test("ML diffusion trains on a multi-texture curriculum", () => {
  const width = 12;
  const height = 12;
  const pixelsA = [];
  const pixelsB = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      pixelsA.push(x < 6 ? 168 : 88, 48 + y * 10, (x + y) % 2 === 0 ? 200 : 40, 255);
      pixelsB.push(96 + ((x * 13 + y * 7) % 128), 64 + ((x * 5 + y * 3) % 160), y < 6 ? 40 : 200, 255);
    }
  }
  const noisyField = (field, seed) => {
    let state = seed;
    return field.map((value) => {
      state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
      return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
    });
  };
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const textureA = engine.uploadTexture({ width, height, pixels: pixelsA, wrap: 0, filter: 1 });
  const textureB = engine.uploadTexture({ width, height, pixels: pixelsB, wrap: 0, filter: 1 });
  assert.equal(textureA.code, 0);
  assert.equal(textureB.code, 0);
  const fieldA = engine.diffusionTextureField(textureA.id);
  const fieldB = engine.diffusionTextureField(textureB.id);
  assert.equal(fieldA.length, width * height);
  assert.equal(fieldB.length, width * height);

  const untrained = create_agent_field(bytes);
  untrained.reset(1);
  const noisyA = noisyField(fieldA, 424242);
  const noisyB = noisyField(fieldB, 777001);
  const untrainedRatio = (noisy, field) => {
    const evaluation = untrained.diffusionEvaluate(noisy, field);
    const denoised = untrained.diffusionDenoise(noisy, width, height, 2, 0.7);
    const projected = untrained.diffusionEvaluate(denoised.values, field);
    return projected.mse / evaluation.mse;
  };
  const untrainedRatioA = untrainedRatio(noisyA, fieldA);
  const untrainedRatioB = untrainedRatio(noisyB, fieldB);

  engine.diffusionReset(23);
  const beforeHash = engine.diffusionHashHex();
  const learned = engine.diffusionLearnTextures([textureA.id, textureB.id], 64, 41);
  assert.equal(learned.code, 0);
  assert.equal(engine.lastCode, 0);
  assert.ok(learned.finalLoss < learned.initialLoss, `set loss ${learned.initialLoss} -> ${learned.finalLoss}`);
  assert.notEqual(learned.parameterHashHex, beforeHash);

  const trainedRatio = (noisy, field) => {
    const evaluation = engine.diffusionEvaluate(noisy, field);
    const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
    const projected = engine.diffusionEvaluate(denoised.values, field);
    return { ratio: projected.mse / evaluation.mse, denoised };
  };
  const trainedA = trainedRatio(noisyA, fieldA);
  const trainedB = trainedRatio(noisyB, fieldB);
  assert.ok(trainedA.ratio < 0.8 && trainedB.ratio < 0.8, `set ratios ${trainedA.ratio}/${trainedB.ratio}`);
  assert.ok(trainedA.ratio < untrainedRatioA * 0.75, `A ${trainedA.ratio} vs ${untrainedRatioA}`);
  assert.ok(trainedB.ratio < untrainedRatioB * 0.75, `B ${trainedB.ratio} vs ${untrainedRatioB}`);
  console.log(`multi-texture ratios A ${untrainedRatioA}->${trainedA.ratio}, B ${untrainedRatioB}->${trainedB.ratio}, loss ${learned.initialLoss}->${learned.finalLoss}`);

  assert.equal(engine.diffusionLearnTextures([], 8, 1).code, -5);
  assert.equal(engine.lastCode, -5);
  const oversized = new Array(9).fill(textureA.id);
  assert.equal(engine.diffusionLearnTextures(oversized, 8, 1).code, -5);
  assert.equal(engine.diffusionLearnTextures([textureA.id, 999], 8, 1).code, -4);
  assert.equal(engine.lastCode, -4);
  assert.equal(engine.diffusionHashHex(), learned.parameterHashHex);

  const replay = create_agent_field(bytes);
  replay.reset(1);
  const replayA = replay.uploadTexture({ width, height, pixels: pixelsA, wrap: 0, filter: 1 });
  const replayB = replay.uploadTexture({ width, height, pixels: pixelsB, wrap: 0, filter: 1 });
  replay.diffusionReset(23);
  const replayLearned = replay.diffusionLearnTextures([replayA.id, replayB.id], 64, 41);
  assert.equal(replayLearned.parameterHashHex, learned.parameterHashHex);
  const replayDenoised = replay.diffusionDenoise(noisyA, width, height, 2, 0.7);
  assert.deepEqual(replayDenoised.values, trainedA.denoised.values);
});

test("ML diffusion trains on a 64x64 field benchmark", () => {
  const width = 64;
  const height = 64;
  const pixels = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const r = Math.max(0, Math.min(255, Math.round(128 + 90 * Math.sin(Math.hypot(x - 32, y - 32) * 0.35))));
      const g = 64 + x * 2;
      const b = Math.max(0, Math.min(255, Math.round(128 + 100 * Math.cos(x * 0.3 + y * 0.2))));
      pixels.push(r, g, b, 255);
    }
  }
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const texture = engine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  assert.equal(texture.code, 0);
  const field = engine.diffusionTextureField(texture.id);
  assert.equal(field.length, width * height);
  assert.equal(engine.lastCode, 0);
  engine.diffusionReset(31);
  const learned = engine.diffusionLearnTexture(texture.id, 8, 77);
  assert.equal(learned.code, 0);
  assert.ok(learned.finalLoss < learned.initialLoss * 0.85, `64x64 loss ${learned.initialLoss} -> ${learned.finalLoss}`);

  let state = 246813579;
  const noisy = field.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const noisyEvaluation = engine.diffusionEvaluate(noisy, field);
  const denoised = engine.diffusionDenoise(noisy, width, height, 2, 0.7);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, field);
  const ratio = denoisedEvaluation.mse / noisyEvaluation.mse;
  assert.ok(ratio < 0.85, `64x64 denoise ratio ${ratio}`);
  console.log(`64x64 benchmark loss ${learned.initialLoss} -> ${learned.finalLoss}, denoise ratio ${ratio}`);
});

test("ML diffusion trains on material texture channels", () => {
  const width = 8;
  const height = 8;
  const pixels = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      pixels.push(x * 32, 32 + y * 28, (x + y) % 2 === 0 ? 0 : 255, 255);
    }
  }
  const engine = create_agent_field(bytes);
  engine.reset(1);
  const texture = engine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  assert.equal(texture.code, 0);
  const greenField = engine.diffusionTextureField(texture.id, 2);
  assert.equal(greenField.length, width * height);
  let maxGreenDiff = 0;
  for (let index = 0; index < greenField.length; index += 1) {
    maxGreenDiff = Math.max(maxGreenDiff, Math.abs(greenField[index] - pixels[index * 4 + 1] / 255));
  }
  assert.ok(maxGreenDiff < 1e-6, `green field diff ${maxGreenDiff}`);
  const blueField = engine.diffusionTextureField(texture.id, 3);
  let maxBlueDiff = 0;
  for (let index = 0; index < blueField.length; index += 1) {
    maxBlueDiff = Math.max(maxBlueDiff, Math.abs(blueField[index] - pixels[index * 4 + 2] / 255));
  }
  assert.ok(maxBlueDiff < 1e-6, `blue field diff ${maxBlueDiff}`);
  const alphaField = engine.diffusionTextureField(texture.id, 4);
  assert.ok(alphaField.every((value) => value === 1));
  const defaultField = engine.diffusionTextureField(texture.id);
  const luminanceField = engine.diffusionTextureField(texture.id, 0);
  assert.deepEqual(defaultField, luminanceField);
  assert.equal(engine.diffusionTextureField(texture.id, 5).length, 0);
  assert.equal(engine.lastCode, -5);
  assert.equal(engine.diffusionTextureField(texture.id, -1).length, 0);
  assert.equal(engine.diffusionLearnTexture(texture.id, 8, 1, 5).code, -5);

  engine.diffusionReset(5);
  const beforeHash = engine.diffusionHashHex();
  const greenLearned = engine.diffusionLearnTexture(texture.id, 96, 7, 2);
  assert.equal(greenLearned.code, 0);
  assert.ok(greenLearned.finalLoss < greenLearned.initialLoss);
  assert.notEqual(greenLearned.parameterHashHex, beforeHash);

  let state = 135792468;
  const noisyGreen = greenField.map((value) => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return Math.max(-1, Math.min(1, value + ((state / 4294967296) * 2 - 1) * 0.2));
  });
  const noisyEvaluation = engine.diffusionEvaluate(noisyGreen, greenField);
  const denoised = engine.diffusionDenoise(noisyGreen, width, height, 2, 0.7);
  const denoisedEvaluation = engine.diffusionEvaluate(denoised.values, greenField);
  const ratio = denoisedEvaluation.mse / noisyEvaluation.mse;
  assert.ok(ratio < 0.75, `green channel denoise ratio ${ratio}`);

  const blueEngine = create_agent_field(bytes);
  blueEngine.reset(1);
  const blueTexture = blueEngine.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  blueEngine.diffusionReset(9);
  const blueLearned = blueEngine.diffusionLearnTexture(blueTexture.id, 48, 13, 3);
  assert.equal(blueLearned.code, 0);
  assert.ok(blueLearned.finalLoss < blueLearned.initialLoss);
  console.log(`channel diffusion green ratio ${ratio}, green loss ${greenLearned.initialLoss} -> ${greenLearned.finalLoss}, blue loss ${blueLearned.initialLoss} -> ${blueLearned.finalLoss}`);

  const replay = create_agent_field(bytes);
  replay.reset(1);
  const replayTexture = replay.uploadTexture({ width, height, pixels, wrap: 0, filter: 1 });
  replay.diffusionReset(5);
  const replayLearned = replay.diffusionLearnTexture(replayTexture.id, 96, 7, 2);
  assert.equal(replayLearned.parameterHashHex, greenLearned.parameterHashHex);
});
