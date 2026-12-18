// What every device guarantees, read off the shader sources. The verification machine
// reports thirty-two WebGL2 texture units and its WebGPU device is never asked for a
// limit above the defaults, so neither gate can see a program over the portable floor:
// a driver that keeps to it (D3D11, Metal, most of Android) refuses such a program at
// link or pipeline creation, on a visitor's device. These counts need no browser.
import assert from "node:assert/strict";
import { readdir, readFile } from "node:fs/promises";
import { test } from "node:test";
import { wgsl_shaders } from "../_build/js/release/build/packages/runtime/runtime.js";

const renderer = new URL("../packages/runtime/renderer/", import.meta.url);

async function shaderConstants(pattern) {
  const shaders = {};
  for (const name of (await readdir(renderer)).filter((file) => pattern.test(file)).sort()) {
    const source = await readFile(new URL(name, renderer), "utf8");
    for (const match of source.matchAll(/const ([A-Z_0-9]+) : String =\n((?:  #\|.*\n)+)/g)) {
      shaders[match[1]] = match[2].split("\n").filter((line) => line.startsWith("  #|")).map((line) => line.slice(4)).join("\n");
    }
    // a program joined where it is declared, out of the constants above: one text again
    for (const match of source.matchAll(/const ([A-Z_0-9]+) : String =((?:\s*[A-Z_0-9]+\s*\+)+\s*[A-Z_0-9]+)\s*\n/g)) {
      shaders[match[1]] = match[2].split("+").map((name) => {
        const part = shaders[name.trim()];
        assert.notEqual(part, undefined, `${match[1]} joins ${name.trim()}, which is not a shader constant of this set`);
        return part;
      }).join("\n");
    }
  }
  return shaders;
}

// the lines a preprocessor keeps: the ifdef chains the shaders use, nested, nothing else
function evaluate(source, defines) {
  const kept = [];
  const stack = [];
  for (const line of source.split("\n")) {
    const directive = /^#(ifdef|ifndef|else|endif)\b\s*(\w*)/.exec(line);
    if (directive) {
      if (directive[1] === "ifdef") stack.push(defines.has(directive[2]));
      else if (directive[1] === "ifndef") stack.push(!defines.has(directive[2]));
      else if (directive[1] === "else") stack[stack.length - 1] = !stack[stack.length - 1];
      else stack.pop();
      continue;
    }
    if (stack.every((active) => active)) kept.push(line);
  }
  assert.equal(stack.length, 0, "an #if is left open");
  return kept.join("\n");
}

const GLSL_SAMPLER = /uniform\s+(?:lowp\s+|mediump\s+|highp\s+)?(?:u?[iub]?sampler\w*)\s+(\w+)\s*;/g;
function glslSamplers(source) {
  return [...source.matchAll(GLSL_SAMPLER)].map((match) => match[1]);
}

const WEBGL2_FRAGMENT_UNITS = 16;
const WEBGPU_DEFAULT = { textures: 16, samplers: 16, storage: 8 };

const glsl = await shaderConstants(/^webgl2_.*\.mbt$/);
const mainProgram = (refractive, height, defines) =>
  [glsl.FRAGMENT_HEAD, height ? glsl.HEIGHT_SEARCH_SOURCE : "", glsl.FRAGMENT_SOURCE, refractive ? glsl.REFRACTION_SOURCE : "", glsl.FRAGMENT_TAIL]
    .filter((part) => part.length > 0)
    .join("\n")
    .replace(/^#version[^\n]*\n/, (line) => line);

const OPTIONAL = ["HEIGHT_MAP", "AO_MAP", "SCREEN_OCCLUSION", "FIELD_SHADOW", "SKY_TABLE", "LAMP_SHADOWS", "LIGHT_RAMP", "SCREEN_SCENE"];
const EVERYTHING = new Set([...OPTIONAL, "REFRACTION", "SCENE_INDIRECT", "SHELL", "SPECULAR_AA", "CUTOUT"]);

test("every WebGL2 fragment shader holds at most sixteen texture units ungated", async () => {
  for (const [name, source] of Object.entries(glsl)) {
    if (!/void main\(\)/.test(source) || /^VERTEX|^SKIN|^.*_HEAD$|^.*FUNCTIONS$|^.*PROBE$|^HEIGHT_SEARCH|^REFRACTION/.test(name)) continue;
    const samplers = glslSamplers(evaluate(source, new Set()));
    assert.ok(samplers.length <= WEBGL2_FRAGMENT_UNITS, `${name} declares ${samplers.length} ungated samplers: ${samplers.join(", ")}`);
    const units = new Set(samplers).size;
    assert.equal(units, samplers.length, `${name} declares a sampler twice`);
  }
  const lean = glslSamplers(evaluate(mainProgram(false, false, new Set()), new Set()));
  assert.ok(lean.length <= WEBGL2_FRAGMENT_UNITS, `the lean main program reads ${lean.length} units: ${lean.join(", ")}`);
  const withHeight = glslSamplers(evaluate(mainProgram(false, true, new Set()), new Set()));
  assert.ok(withHeight.length <= WEBGL2_FRAGMENT_UNITS, `the lean main program with the height search reads ${withHeight.length} units`);
});

test("the main WebGL2 program with every map on fits sixteen units by the declared drops alone", async () => {
  const resources = await readFile(new URL("webgl2_resources.mbt", renderer), "utf8");
  // the define each optional map is behind, and the order they are given up in
  const gates = new Map([...resources.matchAll(/\(key & (MAIN_\w+)\) != 0 \{\s*defines = defines \+ "#define (\w+)\\n"/g)].map((match) => [match[1], match[2]]));
  const drops = [...resources.matchAll(/\((MAIN_\w+), "\w+"\)/g)].map((match) => match[1]);
  assert.equal(gates.size, OPTIONAL.length, "every optional map is gated");
  for (const bit of gates.keys()) assert.ok(drops.includes(bit), `${bit} is gated but never given up`);

  const program = (defines) => {
    const samplers = glslSamplers(evaluate(mainProgram(true, defines.has("HEIGHT_MAP"), defines), defines));
    return new Set(samplers);
  };
  const everything = program(EVERYTHING);
  const keptAlways = program(new Set(["REFRACTION", "SCENE_INDIRECT"]));
  const droppable = [...everything].filter((name) => !keptAlways.has(name));
  assert.ok(
    keptAlways.size <= WEBGL2_FRAGMENT_UNITS,
    `the refractive main program keeps ${keptAlways.size} units after every drop: ${[...keptAlways].join(", ")}`,
  );
  // each gate really takes its map out, and only maps the drops cover
  for (const [bit, define] of gates) {
    const rest = new Set([...EVERYTHING].filter((name) => name !== define));
    const removed = [...everything].filter((name) => !program(rest).has(name));
    assert.ok(removed.length >= 1, `${define} gates no sampler (${bit})`);
    assert.ok(removed.every((name) => droppable.includes(name)), `${define} gates ${removed.join(", ")}, which the drops do not cover`);
  }
  // the lean program, and every single optional map added to it alone
  const base = glslSamplers(evaluate(mainProgram(false, false, new Set()), new Set())).length;
  for (const define of OPTIONAL) {
    const samplers = glslSamplers(evaluate(mainProgram(false, define === "HEIGHT_MAP", new Set([define])), new Set([define])));
    assert.ok(samplers.length <= base + 2, `${define} adds more than two units`);
  }
});

test("every WGSL group stays within the default limits of WebGPU", async () => {
  // the modules as the renderer creates them: four are built from parts now, so a line of
  // source is not where their bindings are read any more
  const wgsl = wgsl_shaders();
  let counted = 0;
  for (const [name, source] of Object.entries(wgsl)) {
    const perGroup = new Map();
    for (const match of source.matchAll(/@group\((\d+)\)\s*@binding\(\d+\)\s+var(\w*)\s+(\w+)\s*:\s*([^;]+);/g)) {
      const [, group, space, , type] = match;
      const counts = perGroup.get(group) ?? { textures: 0, samplers: 0, storage: 0 };
      if (/^texture_\w+/.test(type.trim()) && space !== "storage") counts.textures += 1;
      else if (/^sampler/.test(type.trim())) counts.samplers += 1;
      if (space === "storage" && !/texture_/.test(type.trim())) counts.storage += 1;
      perGroup.set(group, counts);
    }
    for (const [group, counts] of perGroup) {
      counted += 1;
      assert.ok(counts.textures <= WEBGPU_DEFAULT.textures, `${name} group ${group} samples ${counts.textures} textures`);
      assert.ok(counts.samplers <= WEBGPU_DEFAULT.samplers, `${name} group ${group} holds ${counts.samplers} samplers`);
      assert.ok(counts.storage <= WEBGPU_DEFAULT.storage, `${name} group ${group} reads ${counts.storage} storage buffers`);
    }
  }
  assert.ok(counted > 10, "no binding groups were counted");
});
