import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, sameText } from "./helpers.mjs";

// The double-precision functions a host answers with a library of its own. On a JS engine, or a
// native build, whatever they build a hash from is the host's as well: a second libm differs in
// the last bit on a few arguments in a hundred. The engine evaluates them itself
// (packages/core/fixed/softmath.mbt, a port of fdlibm, which is also what the wasm module
// carries) through the d functions that moon.pkg picks per target, and nothing that joins a
// hash calls the host's directly.

const root = new URL("..", import.meta.url).pathname;
const doubles = /@math\.(sin|cos|tan|exp|asin|acos|atan2|atan|ln|log2|log10|ln_1p|expm1|cbrt|pow|sinh|cosh|tanh|asinh|acosh|atanh)\(/g;
const methods = /(?<![\w@]\.)\b\w+\.(sin|cos|tan|exp|asin|acos|atan2|atan|ln|cbrt|pow|sinh|cosh|tanh|asinh|acosh|atanh)\(/g;

function sources(directory, into = []) {
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const path = join(directory, entry.name);
    if (entry.isDirectory()) sources(path, into);
    else if (entry.name.endsWith(".mbt")) into.push(path);
  }
  return into;
}

test("no engine source asks the host for a double-precision sine, cosine, tangent, exponent or arc function", () => {
  const offenders = [];
  for (const area of ["core", "wasm", "runtime"]) {
    for (const path of sources(join(root, "packages", area))) {
      // the seam on wasm is the module's own function; tests may hold the port against @math's
      if (/_tests?\.mbt$/.test(path) || path.endsWith("softmath_module.mbt")) continue;
      const text = readFileSync(path, "utf8");
      for (const pattern of [doubles, methods]) {
        for (const match of text.matchAll(pattern)) {
          if (match[0].startsWith("@math.")) continue;
          offenders.push(`${path.slice(root.length)}: ${match[0]}`);
        }
      }
    }
  }
  assert.deepEqual(offenders, [], "use dsin, dcos, dtan, dexp, datan2, datan, dasin or dacos from @fixed (as @core in the runtime)");
});

test("the seam is the module's function on wasm and the engine's port everywhere else, and both name the same eight", () => {
  const pkg = readFileSync(join(root, "packages/core/fixed/moon.pkg"), "utf8");
  assert.match(pkg, /"softmath_module\.mbt": \[ "wasm", "wasm-gc" \]/);
  assert.match(pkg, /"softmath_ported\.mbt": \[ "not", "wasm", "wasm-gc" \]/);
  assert.match(pkg, /"softmath_tests_module\.mbt": \[ "wasm", "wasm-gc" \]/);
  const names = (file) => [...readFileSync(join(root, "packages/core/fixed", file), "utf8").matchAll(/^pub fn (d\w+)\(/gm)].map((match) => match[1]).sort();
  const expected = ["dacos", "dasin", "datan", "datan2", "dcos", "dexp", "dsin", "dtan"];
  assert.deepEqual(names("softmath_module.mbt"), expected);
  assert.deepEqual(names("softmath_ported.mbt"), expected);
  const ported = readFileSync(join(root, "packages/core/fixed/softmath_ported.mbt"), "utf8");
  const module_ = readFileSync(join(root, "packages/core/fixed/softmath_module.mbt"), "utf8");
  assert.equal(doubles.test(ported), false, "the ported seam must not reach @math's doubles");
  for (const name of expected) {
    const signature = `^pub fn ${name}\\([^)]*\\)\\s*->\\s*Double\\s*\\{\\n\\s+`;
    assert.match(ported, new RegExp(`${signature}soft_${name.slice(1)}\\(`, "m"));
    assert.match(module_, new RegExp(`${signature}@math\\.${name.slice(1)}\\(`, "m"));
  }
  // the port is what the wasm sweep holds to the module's
  const sweep = readFileSync(join(root, "packages/core/fixed/softmath_tests_module.mbt"), "utf8");
  for (const name of expected) {
    assert.ok(sweep.includes(`${name}(`) && sweep.includes(`soft_${name.slice(1)}(`), `${name} is swept against the port`);
  }
});

test("a host whose Math disagrees with fdlibm cannot move a content hash", () => {
  const build = () => {
    const engine = create_agent_field(bytes);
    engine.reset(11);
    const out = {};
    // the four procedural textures, generated in the runtime's own code
    const field = [0.1, 0.2, 0.5, 0.1, 0.05, 0.01, 40, 0.6, 0.003, 8, 3];
    const textures = {
      wood: { kind: "wood", width: 16, height: 16, seed: 5 },
      woodNormal: { kind: "woodNormal", width: 16, height: 16, seed: 3 },
      waterNormal: { kind: "waterNormal", width: 16, tileUnits: 0.25, strength: 0.02, seed: 9 },
      caustics: { kind: "caustics", width: 16, radius: 1, depth: 0.2, field, light: { x: -1, y: 2, z: 0.5 }, gain: 1, clamp: 1 },
    };
    for (const [kind, spec] of Object.entries(textures)) {
      const uploaded = engine.uploadProceduralTexture(spec);
      assert.equal(uploaded.code, 0, kind);
      out[kind] = uploaded.hashHex;
    }
    const box = engine.buildMesh({ kind: "box" });
    const plane = engine.buildMesh({ kind: "plane", width: 2, depth: 2, segmentsX: 4, segmentsZ: 4 });
    const ball = engine.buildMesh({ kind: "sphere" });
    engine.spawnMesh({ meshId: box.id });
    const unwrapped = engine.unwrap({ meshId: box.id, margin: 0.01, iterations: 96, angle: 30 });
    assert.equal(unwrapped.code, 0);
    out.unwrap = [unwrapped.meshId, unwrapped.hashHex].join(":");
    const sculpted = engine.sculpt({ meshId: plane.id, brush: "raise", centre: [0, 0, 0], radius: 0.6, strength: 0.5 });
    assert.equal(sculpted.code, 0);
    out.sculpt = sculpted.hashHex;
    const divided = engine.subdivide({ meshId: ball.id, levels: 1 });
    assert.equal(divided.code, 0);
    out.subdivide = divided.hashHex;
    const strand = engine.strand({ spine: [[0, 0, 0], [0.2, 0.5, 0.1], [0, 1, 0.3], [-0.1, 1.5, 0.2]], radius: 0.05, taper: 0.3, sides: 8, twist: 2 });
    assert.equal(strand.code, 0);
    out.strand = strand.hashHex;
    const drape = engine.drape({ width: 2, depth: 2, segmentsX: 12, segmentsZ: 8, folds: 5, amplitude: 0.4, sag: 1 });
    assert.equal(drape.code, 0);
    out.drape = drape.hashHex;
    const painted = engine.paint({ meshId: box.id, channel: "color", resolution: 16, iterations: 4, diffusivity: 1, edge: 0.0625, seeds: [{ u: 0.5, v: 0.1, color: 0xff0000 }, { u: 0.5, v: 0.9, color: 0x0000ff }] });
    assert.equal(painted.code, 0);
    out.paint = painted.hashHex;
    const manifest = engine.installManifest();
    out.install = manifest.hashHex ?? manifest.installHashHex;
    out.state = engine.observe().stateHashHex;
    for (const [name, value] of Object.entries(out)) assert.equal(typeof value, "string", name);
    return out;
  };
  const honest = build();
  const poisoned = ["sin", "cos", "tan", "exp", "atan2", "atan", "asin", "acos", "pow", "log", "cbrt"];
  const saved = Object.fromEntries(poisoned.map((name) => [name, Math[name]]));
  let dishonest;
  try {
    // every host function off by everything: a NaN wherever the host is still asked
    for (const name of poisoned) Math[name] = () => NaN;
    assert.ok(Number.isNaN(Math.sin(1)), "the poison is live");
    dishonest = build();
  } finally {
    Object.assign(Math, saved);
  }
  assert.equal(dishonest.install.split("").every((character) => character !== "N"), true);
  assert.equal(sameText(dishonest, honest), "");
});
