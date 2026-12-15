// A texture baked from a field program: that it is a resource like any texture, that a bad
// program is refused with a diagnostic and makes nothing, and — the point of it — that the
// engine's noise, cell and hash nodes are the page's own helpers bit for bit, which is what
// lets a page move its texel loops into the engine without moving a pixel. The page's `Float`
// is rounded at every step on JavaScript, so the references here round at every step too
import test from "node:test";
import assert from "node:assert/strict";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, textureContentHash } from "./helpers.mjs";
import { readFileSync } from "node:fs";

const f = Math.fround;
const toInt = (value) => (value >= 0 ? Math.floor(value) : Math.ceil(value)) | 0;
const bits = (value) => new Int32Array(new Float32Array([value]).buffer)[0];

// the page's integer hash (demo/src/organic.mbt o_hash), as the JavaScript backend runs it
function oHash(across, along, seed) {
  let mixed = ((Math.imul(across, 374761393) | 0) + (Math.imul(along, 668265263) | 0) | 0) + (Math.imul(seed, 2135248149) | 0) | 0;
  mixed = Math.imul(mixed ^ mixed >> 13, 1274126177) | 0;
  mixed = mixed ^ mixed >> 16;
  return f(f(mixed & 16777215) / f(16777216));
}

const oCell = (at, cells) => { const rest = at % cells; return rest < 0 ? rest + cells : rest; };

// demo/src/organic.mbt o_noise
function oNoise(u, v, cells, seed) {
  const x = f(u * f(cells));
  const y = f(v * f(cells));
  const column = toInt(Math.floor(x));
  const row = toInt(Math.floor(y));
  const restX = f(x - Math.floor(x));
  const restY = f(y - Math.floor(y));
  const easeX = f(f(restX * restX) * f(f(3) - f(f(2) * restX)));
  const easeY = f(f(restY * restY) * f(f(3) - f(f(2) * restY)));
  const here = oCell(column, cells);
  const next = oCell(column + 1, cells);
  const low = oCell(row, cells);
  const high = oCell(row + 1, cells);
  const near = f(oHash(here, low, seed) + f(f(oHash(next, low, seed) - oHash(here, low, seed)) * easeX));
  const far = f(oHash(here, high, seed) + f(f(oHash(next, high, seed) - oHash(here, high, seed)) * easeX));
  return f(near + f(f(far - near) * easeY));
}

// demo/src/scene_11_pelican.mbt pel_hash and demo/src/shape_common.mbt s_value_noise
function pelHash(i, j, seed) {
  let h = (Math.imul(i, 374761393) + Math.imul(j, 668265263) + Math.imul(seed, 1442695041)) >>> 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0;
  h = (h ^ (h >>> 16)) >>> 0;
  return f(f((h & 0x7FFFFF) | 0) / f(8388608));
}

function sSmooth(t) {
  const c = f(t) < 0 ? 0 : f(t) > 1 ? 1 : t;
  return f(f(c * c) * f(f(3) - f(f(2) * c)));
}

function sValueNoise(u, v, cells, seed) {
  const x = f(u * f(cells));
  const y = f(v * f(cells));
  const i = toInt(Math.floor(x));
  const j = toInt(Math.floor(y));
  const fx = sSmooth(f(x - f(i)));
  const fy = sSmooth(f(y - f(j)));
  const wrap = (k) => ((k % cells + cells) % cells) | 0;
  const a = pelHash(wrap(i), wrap(j), seed);
  const b = pelHash(wrap(i + 1), wrap(j), seed);
  const c = pelHash(wrap(i), wrap(j + 1), seed);
  const d = pelHash(wrap(i + 1), wrap(j + 1), seed);
  return f(f(f(a + f(f(b - a) * fx)) + f(f(c - a) * fy)) + f(f(f(f(f(a - b) - c) + d) * fx) * fy));
}

// demo/src/scene_common.mbt s_sin and demo/src/scene_13_city_tex.mbt city_hash, city_tiled_noise
const sSin = (x) => f(Math.sin(x));

function cityHash(a, b, c) {
  const value = f(f(sSin(f(f(f(a * f(12.9898)) + f(b * f(78.233))) + f(c * f(37.719))))) * f(43758.5453));
  return f(value - Math.floor(value));
}

function cityTiledNoise(u, v, cells, seed) {
  const x = f(u * cells);
  const y = f(v * cells);
  const gx = Math.floor(x);
  const gy = Math.floor(y);
  const fx = sSmooth(f(x - gx));
  const fy = sSmooth(f(y - gy));
  const wrap = (at) => { const rest = f(at % cells); return f(rest < 0 ? f(rest + cells) : rest); };
  const corner = (a, b) => cityHash(wrap(a), wrap(b), seed);
  const a = corner(gx, gy);
  const b = corner(f(gx + 1), gy);
  const c = corner(gx, f(gy + 1));
  const d = corner(f(gx + 1), f(gy + 1));
  const near = f(a + f(f(b - a) * fx));
  const far = f(c + f(f(d - c) * fx));
  return f(near + f(f(far - near) * fy));
}

// demo/src/organic.mbt o_fbm
function oFbm(u, v, cells, seed, octaves) {
  let sum = 0;
  let weight = 0;
  let reach = toInt(cells);
  const base = toInt(seed);
  let amplitude = 1;
  for (let octave = 0; octave < octaves; octave += 1) {
    sum = f(sum + f(oNoise(u, v, reach, (base + Math.imul(octave, 17)) | 0) * amplitude));
    weight = f(weight + amplitude);
    reach = Math.imul(reach, 2) | 0;
    amplitude = f(amplitude * f(0.5));
  }
  return f(sum / weight);
}

// demo/src/organic.mbt o_plate, its first channel
function oPlateFirst(u, v, across, along, seed) {
  const wide = f(across);
  const deep = f(along);
  const x = f(u * wide);
  const y = f(v * deep);
  const column = Math.floor(x);
  const row = Math.floor(y);
  let best = 9;
  let second = 9;
  for (let dj = -1; dj <= 1; dj += 1) {
    for (let di = -1; di <= 1; di += 1) {
      const cx = f(column + f(di));
      const cy = f(row + f(dj));
      const wx = f(f(f(cx % wide) + wide) % wide);
      const wy = f(f(f(cy % deep) + deep) % deep);
      const grain = toInt(seed);
      const px = f(cx + oHash(toInt(wx), toInt(wy), grain));
      const py = f(cy + oHash(toInt(wx), toInt(wy), (grain + 1) | 0));
      const dx = f(x - px);
      const dy = f(y - py);
      const d = f(Math.sqrt(f(f(dx * dx) + f(dy * dy))));
      if (d < best) { second = best; best = d; } else if (d < second) { second = d; }
    }
  }
  return best;
}

const byteOf = (value) => { const cut = value < 0 ? 0 : value > 1 ? 1 : value; return Math.floor(f(f(cut * 255) + f(0.5))) & 255; };

// red is a node, green a node, blue and alpha constant
const noiseProgram = (op, first) => [op.U, op.V, ...first, op.CONST, bits(0), op.CONST, bits(0), op.CONST, bits(1)];

test("the opcodes are listed by name, and a flat program is a texture of one colour", () => {
  const engine = create_agent_field(bytes);
  const op = engine.fieldOpcodes();
  assert.equal(op.CONST, 1);
  assert.equal(op.NOISE, 60);
  assert.equal(op.FBM, 63);
  assert.equal(op.HASH_WRAP, 0);
  assert.equal(op.HASH_UNSIGNED, 1);
  assert.equal(op.HASH_SINE, 2);
  assert.equal(op.BLEND_ROWS, 0);
  assert.equal(op.BLEND_TERMS, 1);
  const flat = engine.bakeTexture({ width: 4, height: 2, program: [op.CONST, bits(0.25), op.CONST, bits(0.5), op.CONST, bits(1), op.CONST, bits(1)] });
  assert.equal(flat.code, 0);
  assert.equal(flat.width, 4);
  assert.equal(flat.height, 2);
  assert.equal(flat.diagnostics.length, 0);
  assert.equal(engine.textureCount(), 1);
  assert.equal(flat.hashHex, textureContentHash(4, 2, 1, 1, Uint8Array.from({ length: 32 }, (_, index) => [64, 128, 255, 255][index % 4])));
  // the same program is the same bytes, and a new resource each time like any upload
  const again = engine.bakeTexture({ width: 4, height: 2, program: [op.CONST, bits(0.25), op.CONST, bits(0.5), op.CONST, bits(1), op.CONST, bits(1)] });
  assert.equal(again.id, flat.id + 1);
  assert.equal(again.hashHex, flat.hashHex);
});

test("the engine's noise is the page's noise, texel by texel and bit for bit", () => {
  const engine = create_agent_field(bytes);
  const op = engine.fieldOpcodes();
  const width = 13;
  const height = 7;
  const cases = [
    // [opcode line, the page's function of (u, v)]
    [[op.NOISE, 0, 1, bits(6), bits(29), op.HASH_WRAP, op.BLEND_ROWS], (u, v) => oNoise(u, v, 6, 29)],
    [[op.NOISE, 0, 1, bits(16), bits(3), op.HASH_UNSIGNED, op.BLEND_TERMS], (u, v) => sValueNoise(u, v, 16, 3)],
    [[op.NOISE, 0, 1, bits(7), bits(41), op.HASH_SINE, op.BLEND_ROWS], (u, v) => cityTiledNoise(u, v, f(7), f(41))],
    [[op.NOISE, 0, 1, bits(1), bits(5), op.HASH_WRAP, op.BLEND_ROWS], (u, v) => oNoise(u, v, 1, 5)],
    [[op.FBM, 0, 1, bits(6), bits(11), 4, op.HASH_WRAP, op.BLEND_ROWS], (u, v) => oFbm(u, v, f(6), f(11), 4)],
    [[op.FBM, 0, 1, bits(3), bits(2.5), 2, op.HASH_UNSIGNED, op.BLEND_TERMS], (u, v) => { let sum = 0, weight = 0, reach = 3, amplitude = 1; for (let octave = 0; octave < 2; octave += 1) { sum = f(sum + f(sValueNoise(u, v, reach, (2 + Math.imul(octave, 17)) | 0) * amplitude)); weight = f(weight + amplitude); reach = Math.imul(reach, 2) | 0; amplitude = f(amplitude * f(0.5)); } return f(sum / weight); }],
    [[op.PLATE, 0, 1, 9, 5, bits(3), 0], (u, v) => oPlateFirst(u, v, 9, 5, f(3))],
  ];
  for (const [line, reference] of cases) {
    const baked = engine.bakeTexture({ width, height, program: noiseProgram(op, line) });
    assert.equal(baked.code, 0, JSON.stringify(baked.diagnostics));
    const expected = new Uint8Array(width * height * 4);
    for (let along = 0; along < height; along += 1) {
      for (let across = 0; across < width; across += 1) {
        const u = f(f(f(across) + f(0.5)) / f(width));
        const v = f(f(f(along) + f(0.5)) / f(height));
        const at = (along * width + across) * 4;
        expected[at] = byteOf(reference(u, v));
        expected[at + 3] = 255;
      }
    }
    assert.equal(baked.hashHex, textureContentHash(width, height, 1, 1, expected), `the program ${line[0]} over ${line.slice(3).join("/")} is not the page's own`);
  }
});

test("a program that is not a program is refused with a diagnostic and makes nothing", () => {
  const engine = create_agent_field(bytes);
  const op = engine.fieldOpcodes();
  const good = [op.CONST, bits(0), op.CONST, bits(0), op.CONST, bits(0), op.CONST, bits(1)];
  const before = engine.textureCount();
  const refused = (config, code) => {
    const out = engine.bakeTexture(config);
    assert.equal(out.code, code, JSON.stringify(config));
    assert.equal(out.id, 0);
    assert.ok(out.diagnostics.length > 0, JSON.stringify(out));
    return out;
  };
  refused({ program: good }, -5); // no size
  refused({ width: 4, height: 2 }, -1); // no program
  refused({ width: 4, height: 2, program: "words" }, -1);
  refused({ width: 4, height: 2, program: [] }, -1);
  refused({ width: 4, height: 2, program: [99, 0, 0, 0, 0, 0, 0, 0] }, -1); // no such opcode
  refused({ width: 4, height: 2, program: [op.ADD, 3, 0, op.CONST, 0, op.CONST, 0, op.CONST, 0] }, -1); // a node named before it is
  refused({ width: 4, height: 2, program: [op.U, op.V, op.NOISE, 0, 1, bits(0.5), bits(1), 0, 0, op.CONST, 0, op.CONST, 0, op.CONST, 0] }, -5); // a lattice under one cell
  refused({ width: 4, height: 2, program: [op.U, op.V, op.NOISE, 0, 1, bits(4), bits(1), 7, 0, op.CONST, 0, op.CONST, 0, op.CONST, 0] }, -5); // no such hash
  refused({ width: 0, height: 2, program: good }, -5);
  refused({ width: 4097, height: 2, program: good }, -5);
  refused({ width: 4.5, height: 2, program: good }, -5);
  assert.equal(engine.textureCount(), before);
  // the last error is the command's own
  assert.equal(engine.lastCode, -5);
});

test("a baked texture binds to an entity like any texture and is in the plan", () => {
  const engine = create_agent_field(bytes);
  const op = engine.fieldOpcodes();
  const mesh = engine.buildMesh({ kind: "box" });
  const baked = engine.bakeTexture({ width: 8, height: 8, program: [op.U, op.V, op.NOISE, 0, 1, bits(4), bits(7), op.HASH_WRAP, op.BLEND_ROWS, op.CONST, bits(1), op.CONST, bits(1), op.CONST, bits(1)] });
  const spawn = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0] });
  const entity = spawn.lastSpawned;
  engine.texture(entity, baked.id);
  assert.equal(engine.lastCode, 0);
  const manifest = engine.installManifest();
  const texture = manifest.textures.find((item) => item.id === baked.id);
  assert.ok(texture, "the bound texture reaches the manifest");
  assert.equal(texture.hashHex, baked.hashHex);
  assert.equal(manifest.hashHex.length, 16);
  const first = manifest.hashHex;
  engine.texture(entity, 0);
  assert.notEqual(engine.installManifest().hashHex, first);
});

test("inside a transaction a refused bake rolls the batch back", () => {
  const engine = create_agent_field(bytes);
  const op = engine.fieldOpcodes();
  const good = [op.CONST, bits(0.5), op.CONST, bits(0.5), op.CONST, bits(0.5), op.CONST, bits(1)];
  const before = engine.installManifest().hashHex;
  assert.throws(() => engine.transact(() => {
    engine.bakeTexture({ width: 2, height: 2, program: good });
    engine.bakeTexture({ width: 2, height: 2, program: [op.CONST, bits(0.5)] });
  }));
  assert.equal(engine.installManifest().hashHex, before);
  assert.equal(engine.textureCount(), 0);
  // and a good one inside a transaction is there once
  engine.transact(() => engine.bakeTexture({ width: 2, height: 2, program: good }));
  assert.equal(engine.textureCount(), 1);
});

test("the reference's opcode table is the engine's own", () => {
  const engine = create_agent_field(bytes);
  const opcodes = engine.fieldOpcodes();
  const reference = readFileSync(new URL("../llms.txt", import.meta.url), "utf8");
  const section = reference.slice(reference.indexOf("## Field opcodes"));
  const listed = Object.fromEntries([...section.slice(0, section.indexOf("- a criterion") > 0 ? section.indexOf("- a criterion") : undefined).matchAll(/^- ([A-Z_0-9]+) = (\d+)$/gm)].map((match) => [match[1], Number(match[2])]));
  assert.deepEqual(listed, opcodes);
  for (const name of ["CONST", "U", "NOISE", "FBM", "PLATE", "SINHASH"]) assert.ok(section.includes(`- ${name} `) || section.includes(`- ${name},`) || section.includes(`, ${name} `), name);
});
