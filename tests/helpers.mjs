import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { readdir, readFile } from "node:fs/promises";
import { abi_constants, shader_core } from "../_build/js/release/build/packages/runtime/runtime.js";
import { engineBytes } from "../scripts/dev/engine.mjs";

// the engine under test: the wasm-gc build, or the one ENGINE_TARGET names
export const bytes = await engineBytes();

// One MCP server over its stdio pipes, with a small client: requests are answered in order,
// every stdout line must be a JSON-RPC message. The server is whatever command is given, so
// the one a package carries is driven the way the checkout's is
export function mcpClient(command, args, options = {}) {
  const child = spawn(command, args, { stdio: ["pipe", "pipe", "pipe"], ...options });
  const client = { child, stderr: "", seq: 0, pending: new Map(), lines: [] };
  let buffer = "";
  child.stderr.on("data", (chunk) => { client.stderr += chunk; });
  child.stdin.on("error", () => { /* the server is gone already */ });
  child.stdout.on("data", (chunk) => {
    buffer += chunk;
    let cut;
    while ((cut = buffer.indexOf("\n")) >= 0) {
      const line = buffer.slice(0, cut);
      buffer = buffer.slice(cut + 1);
      client.lines.push(line);
      const message = JSON.parse(line);
      if (client.pending.has(message.id)) {
        client.pending.get(message.id)(message);
        client.pending.delete(message.id);
      }
    }
  });
  client.send = (method, params) => {
    const id = ++client.seq;
    const answer = new Promise((resolve) => client.pending.set(id, resolve));
    child.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", id, method, ...(params === undefined ? {} : { params }) })}\n`);
    return answer;
  };
  // a line that is not a request is written as it is; it is answered with id null
  client.raw = (line) => child.stdin.write(`${line}\n`);
  client.notify = (method, params) => child.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", method, params })}\n`);
  client.close = () => new Promise((resolve) => {
    if (child.exitCode !== null) { resolve(child.exitCode); return; }
    child.on("exit", resolve);
    child.stdin.end();
  });
  return client;
}

export const MCP_VERSION_KEY = "io.modelcontextprotocol/protocolVersion";
// a modern request's `_meta`: the revision it is served by, and who asks
export const MCP_MODERN = { _meta: { [MCP_VERSION_KEY]: "2026-07-28", "io.modelcontextprotocol/clientInfo": { name: "test", version: "0" }, "io.modelcontextprotocol/clientCapabilities": {} } };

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

// The WebGL2 renderer's shader texts, read off its source as the renderer will hold them:
// a constant that is a literal of `#|` lines (a comment line may stand inside the literal
// without the mark); and a name joined where it is declared out of the texts before it, out
// of a newline written as a literal, and out of the lighting core by its call
// (`core_glsl([...])`), whose text the built runtime emits from the one source. Nothing is
// compiled and no browser is needed: what a program will be handed, as text, by the name it
// has in the source
function closed(text) {
  let depth = 0;
  for (const mark of text) {
    if (mark === "(" || mark === "[") depth += 1;
    if (mark === ")" || mark === "]") depth -= 1;
  }
  return depth === 0 && !/\+\s*$/.test(text);
}

export async function glslShaderConstants(pattern = /^webgl2_.*\.mbt$/) {
  const core = shader_core();
  const renderer = new URL("../packages/runtime/renderer/", import.meta.url);
  const shaders = {};
  const joined = [];
  for (const file of (await readdir(renderer)).filter((name) => pattern.test(name)).sort()) {
    const lines = (await readFile(new URL(file, renderer), "utf8")).split("\n");
    for (let index = 0; index < lines.length; index += 1) {
      const literal = /^(?:const|let) ([A-Za-z_0-9]+) : String =$/.exec(lines[index]);
      if (literal) {
        const text = [];
        for (index += 1; lines[index]?.startsWith("  #|") || /^\/\//.test(lines[index] ?? ""); index += 1) {
          if (lines[index].startsWith("  #|")) text.push(lines[index].slice(4));
        }
        index -= 1;
        shaders[literal[1]] = text.join("\n");
        continue;
      }
      const expression = /^(?:const|let) ([A-Za-z_0-9]+) : String = (.+)$/.exec(lines[index]);
      if (!expression) continue;
      // the expression runs on until its brackets close and no `+` waits for what follows
      let text = expression[2];
      while (!closed(text)) text += "\n" + lines[++index];
      joined.push({ name: expression[1], text, file });
    }
  }
  const value = (text, name) => text.split("+").map((term) => {
    term = term.trim();
    if (!term) return "";
    // the core's text by its call: the names as the source writes them, on as many lines
    const call = /^core_glsl\(\s*(\[[^\]]*\])\s*\)$/s.exec(term);
    if (call) return JSON.parse(call[1].replace(/,\s*]/g, "]")).map((held) => core.glsl[held]).join("\n");
    if (/^".*"$/.test(term)) return JSON.parse(term);
    const part = shaders[term];
    assert.notEqual(part, undefined, `${name} joins ${term}, which is not a shader text of this set`);
    return part;
  }).join("");
  // a name may stand before the text it joins, so what cannot be read now is read later
  for (let left = joined.length; left > 0;) {
    const before = left;
    for (const item of joined) {
      if (shaders[item.name] !== undefined) continue;
      try {
        shaders[item.name] = value(item.text, item.name);
        left -= 1;
      } catch (error) {
        if (!(error instanceof assert.AssertionError)) throw error;
      }
    }
    assert.ok(left < before, `${joined.filter((item) => shaders[item.name] === undefined).map((item) => item.file + ": " + item.name).join(", ")}: joined out of nothing this set holds`);
  }
  return shaders;
}
