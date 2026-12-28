// What every device guarantees, read off the shader sources and the renderer's pass
// descriptions. The verification machine reports thirty-two WebGL2 texture units and its
// WebGPU device is never asked for a limit above the defaults, so neither gate can see a
// program over the portable floor: a driver that keeps to it (D3D11, Metal, most of
// Android) refuses such a program at link or pipeline creation, on a visitor's device.
// These counts need no browser.
import assert from "node:assert/strict";
import { readdir, readFile } from "node:fs/promises";
import { test } from "node:test";
import { wgsl_shaders } from "../_build/js/release/build/packages/runtime/runtime.js";
import { glslShaderConstants } from "./helpers.mjs";

const renderer = new URL("../packages/runtime/renderer/", import.meta.url);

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

const glsl = await glslShaderConstants();
const mainProgram = (refractive, height, defines) =>
  [glsl.FRAGMENT_HEAD, height ? glsl.HEIGHT_SEARCH_SOURCE : "", glsl.fragment_source, refractive ? glsl.REFRACTION_SOURCE : "", glsl.FRAGMENT_TAIL]
    .filter((part) => part.length > 0)
    .join("\n")
    .replace(/^#version[^\n]*\n/, (line) => line);

const OPTIONAL = ["HEIGHT_MAP", "AO_MAP", "SCREEN_OCCLUSION", "FIELD_SHADOW", "SKY_TABLE", "LAMP_SHADOWS", "LIGHT_RAMP", "SCREEN_SCENE"];
const EVERYTHING = new Set([...OPTIONAL, "REFRACTION", "SCENE_INDIRECT", "SHELL", "SPECULAR_AA", "CUTOUT"]);

test("every WebGL2 fragment shader holds at most sixteen texture units ungated", async () => {
  for (const [name, source] of Object.entries(glsl)) {
    if (!/void main\(\)/.test(source) || /^VERTEX|^SKIN|^.*_HEAD$|^.*FUNCTIONS$|^.*PROBE$|^HEIGHT_SEARCH|^REFRACTION/i.test(name)) continue;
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

// the value an object literal gives a key in the renderer's source, from the parenthesis that
// opens it to the one that closes it; a string's own parentheses are not counted
function keyedValues(source, key) {
  const values = [];
  for (let at = source.indexOf(key); at >= 0; at = source.indexOf(key, at + key.length)) {
    const open = source.indexOf("(", at + key.length);
    let depth = 0;
    let quoted = false;
    let end = open;
    for (; end < source.length; end += 1) {
      const char = source[end];
      if (char === '"') quoted = !quoted;
      else if (quoted) continue;
      else if (char === "(") depth += 1;
      else if (char === ")" && (depth -= 1) === 0) break;
    }
    values.push(source.slice(open, end + 1));
  }
  return values;
}

// the elements of the list literal a value holds at its top level, or null when the list is made
// elsewhere; a null a call inside an element takes as an argument is not an element
function listElements(value) {
  const start = value.indexOf("js_array_from([");
  if (start < 0) return null;
  const elements = [];
  let element = "";
  let depth = 1;
  let quoted = false;
  for (let at = start + "js_array_from([".length; at < value.length; at += 1) {
    const char = value[at];
    if (char === '"') { quoted = !quoted; element += char; }
    else if (quoted) element += char;
    else if (char === "(" || char === "[") { depth += 1; element += char; }
    else if (char === ")" || char === "]") {
      depth -= 1;
      if (depth === 0) break;
      element += char;
    } else if (char === "," && depth === 1) { elements.push(element.trim()); element = ""; }
    else element += char;
  }
  elements.push(element.trim());
  return elements;
}

test("no WebGPU render pass lists a null colour slot: a pass that writes depth only has no colour attachment at all", async () => {
  // The specification reads a null slot as no attachment and Dawn accepts it; WebKit reads the
  // list as a colour attachment, refuses the pipeline that has no fragment stage, and the
  // frame's whole submission is dropped — a black canvas with no error, on every gate that
  // runs Chromium only. The depth-only passes describe themselves with an empty list.
  let read = 0;
  const files = (await readdir(renderer)).filter((file) => /^webgpu.*\.mbt$/.test(file)).sort();
  assert.ok(files.length >= 2, `the WebGPU backend's files were not found: ${files.join(", ")}`);
  for (const name of files) {
    const source = await readFile(new URL(name, renderer), "utf8");
    for (const value of keyedValues(source, '"colorAttachments"')) {
      read += 1;
      const elements = listElements(value);
      if (elements === null) {
        assert.ok(value.includes("js_array_new()"), `${name} hands colorAttachments a list this test cannot read: ${value.slice(0, 80)}`);
        continue;
      }
      assert.ok(!elements.includes("js_null()"), `${name} lists a null colour slot: ${elements.join(", ").slice(0, 120)}`);
    }
  }
  assert.ok(read >= 15, `${read} colour attachment lists were read`);
});

test("a pipeline of fewer groups than the colour pipelines draws with the pass's other groups put right: the sky background clears what it does not name, the structure pass sets the empty group of its own layout", async () => {
  // The specification does not look past a pipeline layout. An older Dawn (Chrome 131) holds
  // every group that is set to the pipeline's, reads a missing one as an empty layout, and
  // refuses the frame's whole submission — five chapters with a sky background lost their
  // WebGPU frame there, on every gate that runs a newer Chromium only.
  const source = await readFile(new URL("webgpu_post.mbt", renderer), "utf8");
  const draw = (pipeline) => {
    const at = source.indexOf(`gpu_pass_set_pipeline(pass, renderer.post.${pipeline})`);
    assert.ok(at >= 0, `${pipeline} is no longer set on the opaque pass by that line`);
    const end = source.indexOf("gpu_pass_draw(pass, 3)", at);
    assert.ok(end > at, `${pipeline} does not draw a fullscreen triangle after that line`);
    return source.slice(at, end);
  };
  const sky = draw("sky_bg_pipeline");
  assert.match(sky, /clear_groups_past\(pass, renderer\.post\.empty_bind_group\)/, "the sky background draws with the groups it does not name as the colour pipelines left them");
  assert.match(sky, /gpu_pass_set_bind_group\(\s*pass,\s*0,\s*renderer\.post\.passes\[POST_PASS_SKY_BG\]\.bind_group,?\s*\)/);
  const structure = draw("space_time_pipeline");
  assert.match(structure, /gpu_pass_set_bind_group\(pass, 1, renderer\.post\.empty_bind_group\)/, "the structure pass leaves the light ramp where its layout names an empty group");
  assert.match(structure, /gpu_pass_set_bind_group\(pass, 2, renderer\.post\.probe_group\)/);
  // the clearing reaches every group the colour pipelines (two) and the structure pass (three) name
  const clear = source.slice(source.indexOf("fn clear_groups_past("));
  assert.ok(clear.length > 0 && clear.indexOf("\n}") > 0, "clear_groups_past is gone");
  assert.match(clear.slice(0, clear.indexOf("\n}")), /for index in 1\.\.<3/);
});
