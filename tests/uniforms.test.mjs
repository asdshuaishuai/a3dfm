// The uniform block every pass of a draw binds. One table lays it out (uniform_block.mbt): the
// struct of each WebGPU module is generated from the table and the writer names its offsets by
// the table's fields. A layout calculator of its own holds the three together, so that a field
// a module declares is where the writer puts it. The WebGL2 side is checked by name: every
// uniform its shaders declare is uploaded, and every upload names a declared one.
import test from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { RUNTIME } from "../scripts/agent/lib.mjs";

const runtime = await import(RUNTIME.href);
const layout = runtime.uniform_layout();
const named = runtime.uniform_named();
const shaders = runtime.wgsl_shaders();
const renderer = "packages/runtime/renderer";
const sources = readdirSync(new URL(`../${renderer}/`, import.meta.url)).filter((name) => name.endsWith(".mbt")).map((name) => readFileSync(new URL(`../${renderer}/${name}`, import.meta.url), "utf8"));

// WGSL's layout rules for a uniform buffer, in floats: what a type takes and what it aligns to
const size = (kind) => ({ f32: 1, vec2f: 2, vec3f: 3, vec4f: 4, mat3x3f: 12, mat4x4f: 16 })[kind];
const align = (kind) => ({ f32: 1, vec2f: 2 })[kind] ?? 4;
const roundUp = (value, to) => Math.ceil(value / to) * to;

// the fields of a struct as its text declares them, each where the rules put it
function laidOut(text, name) {
  const body = text.match(new RegExp(`struct ${name} \\{([^}]*)\\}`))?.[1];
  assert.ok(body, `no struct ${name}`);
  let cursor = 0;
  const fields = [];
  for (const line of body.split("\n").map((held) => held.trim()).filter((held) => held.endsWith(","))) {
    const [, field, type] = line.match(/^(\w+): (.+),$/);
    const array = type.match(/^array<vec4f, (\d+)>$/);
    const length = array ? Number(array[1]) * 4 : size(type);
    const start = roundUp(cursor, array ? 4 : align(type));
    fields.push({ name: field, type, offset: start, end: start + length, pad: field.startsWith("_") });
    cursor = start + length;
  }
  return { fields, size: cursor };
}

const tableOffset = (name) => {
  const field = layout.find((item) => item.name === name);
  assert.ok(field, `the table has no field ${name}`);
  return field.offset;
};

// every field of a struct stands where the table lays its name, and a padding field fills
// exactly the room between its neighbours: nothing overlaps and nothing is left to chance
function holdsToTable(struct) {
  let end = 0;
  for (const field of struct.fields) {
    assert.ok(field.offset >= end, `${field.name} starts at ${field.offset} before ${end}`);
    if (field.pad) assert.equal(field.offset, end, `padding ${field.name} does not start where the field before it ends`);
    else assert.equal(field.offset, tableOffset(field.name), `${field.name} is declared at ${field.offset}`);
    end = field.end;
  }
  return struct.fields.filter((field) => !field.pad).map((field) => field.name);
}

const upTo = (last) => layout.map((field) => field.name).slice(0, layout.findIndex((field) => field.name === last) + 1);

test("the table lays the block out by WGSL's rules, as a calculator of its own works them out", () => {
  let cursor = 0;
  layout.forEach((field, index) => {
    const start = roundUp(cursor, field.count ? 4 : align(field.kind));
    assert.equal(field.offset, start, `${field.name} (${field.kind}, ${field.count})`);
    cursor = start + (field.count ? field.count * 4 : size(field.kind));
  });
  // the block ends on its last field, padded to whole vec4s: the slots hold exactly that
  assert.equal(roundUp(cursor, 4), runtime.uniform_block_floats());
  assert.equal(runtime.uniform_block_floats() * 4, 912);
});

test("every WebGPU module's struct puts each field it names where the table does, and pads the rest exactly", () => {
  const main = laidOut(shaders.SHADER, "Uniforms");
  // the main module reads the BRDF model, the block's last field; the parameter one stops at the colour space
  assert.deepEqual(holdsToTable(main), upTo("brdf"));
  assert.equal(main.fields.filter((field) => field.pad).length, 0, "a struct that names every field needs no padding");
  // the line module reads the colour space too, for a line's vertex colour
  assert.deepEqual(holdsToTable(laidOut(shaders.LINE_SHADER, "Uniforms")), upTo("srgb"));
  assert.deepEqual(holdsToTable(laidOut(shaders.PARAM_SHADER, "Uniforms")), upTo("srgb"));
  // the outline's module names what it reads alone, and the rest of the block is padding to it
  const outline = laidOut(shaders.OUTLINE_SHADER, "OutlineUniforms");
  assert.deepEqual(holdsToTable(outline), ["cameraPosition", "cameraTarget", "viewport", "pattern", "jitter", "lens", "outline", "pixels"]);
  // it ends at the pixels, the last field it names; the block goes on to the colour passes' own and its vec4 of room
  assert.equal(outline.size, 224);
  assert.ok(outline.size <= runtime.uniform_block_floats());
  assert.ok(outline.fields.some((field) => field.pad && field.type === "array<vec4f, 37>"), "the thirty-seven vec4s between the pattern and the jitter are padded as one array");
});

test("the writer names the offsets by the table's fields: every field once, each at the table's offset", () => {
  assert.deepEqual(named.map(([name]) => name), layout.map((field) => field.name));
  for (const [name, offset] of named) assert.equal(offset, tableOffset(name), name);
  // and no literal offset is left in the writer: every write goes through a name
  const writer = sources.join("\n").match(/fn write_uniform\([\s\S]*?set_js_matrix\(data, WGPU_U_NORMAL_MATRIX[^\n]*\n/)[0];
  const literal = [...writer.matchAll(/(?:float_set|set_vec4|set_js_vec3|set_js_color|set_js_matrix)\(\s*data,\s*(\d+)/g)].map((match) => match[1]);
  assert.deepEqual(literal, []);
});

test("every module the renderer creates is on the list the wgsl check compiles", () => {
  // the modules built from parts: four by a function, and the reflection's by its lower-case
  // name, joined as it is from pieces with the lighting core
  const built = { "main_shader()": "SHADER", "param_shader()": "PARAM_SHADER", "line_shader()": "LINE_SHADER", "outline_shader()": "OUTLINE_SHADER", ssr_shader: "SSR_SHADER" };
  const created = new Set();
  for (const source of sources) {
    for (const match of source.matchAll(/gpu_create_shader_module\(\s*(?:device|renderer\.device),\s*([A-Za-z_]+(?:\(\))?)/g)) created.add(built[match[1]] ?? match[1]);
  }
  assert.deepEqual([...created].sort(), Object.keys(shaders).sort());
  // each is a module: it declares a stage
  for (const [name, text] of Object.entries(shaders)) assert.match(text, /@(vertex|fragment)\nfn /, name);
});

test("the WebGL2 shaders and their uploads name the same uniforms", () => {
  const constants = (source) => [...source.matchAll(/const ([A-Z_]+) : String =\n((?:  #\|.*\n)+)/g)].map((match) => match[2]).join("\n");
  const declared = new Set();
  for (const text of sources.map(constants)) for (const match of text.matchAll(/uniform\s+[\w\s]+?\s(\w+)\s*(?:\[[^\]]*\])?;/g)) declared.add(match[1]);
  const uploaded = new Set();
  // an array's elements are uploaded one by one, as `uFillPosition[0]` or `uFillPosition[\{index}]`
  for (const source of sources) for (const match of source.matchAll(/"(u[A-Za-z0-9]+)(?:\[\d+\])?(?:\\\{index\])?"/g)) uploaded.add(match[1]);
  assert.ok(declared.size > 120);
  assert.deepEqual([...declared].filter((name) => !uploaded.has(name)), [], "declared and never uploaded");
});
