import assert from "node:assert/strict";
import { abi_constants } from "../_build/js/release/build/packages/runtime/runtime.js";
import { engineBytes } from "../scripts/dev/engine.mjs";

// the engine under test: the wasm-gc build, or the one ENGINE_TARGET names
export const bytes = await engineBytes();

// Two answers are compared as the text of their JSON and two byte arrays by their
// bytes, never through an assertion's own diff: a diff of a bundle's megabytes is
// what took one Node process to 27 GiB and the machine down with it (2026-12-16).
export function sameText(left, right) {
  const a = JSON.stringify(left);
  const b = JSON.stringify(right);
  return a === b ? "" : `${a.slice(0, 400)} against ${b.slice(0, 400)}`;
}

export function sameBytes(left, right) {
  if (left.byteLength !== right.byteLength) {
    return `lengths ${left.byteLength} and ${right.byteLength}`;
  }
  for (let index = 0; index < left.byteLength; index += 1) {
    if (left[index] !== right[index]) return `first apart at byte ${index}`;
  }
  return "";
}
export const ABI = abi_constants();

export function scene(engine) {
  engine.reset(9);
  engine.spawn({ shape: "cube", position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a });
  for (let index = 0; index < 12; index += 1) {
    const angle = index * Math.PI * 2 / 12;
    engine.spawn({
      shape: "orb",
      position: [Math.cos(angle) * 3.5, 0.5, Math.sin(angle) * 3.5],
      scale: [0.5, 0.5, 0.5],
      color: 0x55ddff,
    });
  }
  engine.spawn({ shape: "cube", position: [0, 1.4, 0], scale: [1.2, 1.2, 1.2], color: 0xffa94d });
  engine.spawn({ shape: "orb", position: [-2, 1.5, 1], scale: [0.7, 0.7, 0.7], color: 0xff6f91 });
  engine.spawn({ shape: "cube", position: [2, 1.8, -1], scale: [0.65, 0.65, 0.65], color: 0x9cf27d });
  engine.camera([8, 6, 10], [0, 0.5, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
}

const HASH_MASK = (1n << 64n) - 1n;
const HASH_PRIME = 10995951162821n;
const HASH_SEED = 14694088237337031017n;
const hashScratch = new Float32Array(1);
const hashBits = new Uint32Array(hashScratch.buffer);

function hashFloat(hash, value) {
  hashScratch[0] = value;
  return ((hash ^ BigInt(hashBits[0])) * HASH_PRIME) & HASH_MASK;
}

function hashWord(hash, value) {
  return ((hash ^ BigInt(value >>> 0)) * HASH_PRIME) & HASH_MASK;
}

function hashHex(hash) {
  return hash.toString(16).padStart(16, "0");
}

// Mirrors mesh_hash in core/mesh.mbt over the stored Float32 data, so a mesh
// that arrives corrupted is caught even when its upload-time hash agrees with
// the corrupted content.
export function meshContentHash(vertices, indices) {
  let hash = hashFloat(HASH_SEED, vertices.length);
  for (const value of vertices) hash = hashFloat(hash, value);
  hash = hashFloat(hash, indices.length);
  for (const index of indices) hash = hashWord(hash, index);
  return hashHex(hash);
}

// Mirrors texture_hash in core/texture.mbt.
export function textureContentHash(width, height, wrap, filter, pixels) {
  let hash = HASH_SEED;
  for (const word of [width, height, wrap, filter]) hash = hashWord(hash, word);
  for (const pixel of pixels) hash = hashWord(hash, pixel);
  return hashHex(hash);
}

export function near(actual, expected, tolerance = 0.00001) {
  return Math.abs(actual - expected) <= tolerance;
}

export function assertBounds(bounds, expected) {
  assert.equal(bounds.length, 6);
  bounds.forEach((value, index) => assert.ok(near(value, expected[index]), `bounds[${index}] ${value} != ${expected[index]}`));
}
