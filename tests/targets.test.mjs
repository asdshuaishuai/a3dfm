// The engine is one source built twice: `wasm-gc`, the build a current browser is
// given, and `wasm`, the one that runs wherever plain WebAssembly does. Which one a
// device takes is the device's and nothing else's, so what the two give has to be the
// same: every chapter named below is modelled on both, and what each hands back —
// digests, observation, manifest, plans, the bundle — is compared whole.
import test from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { headless_export_scene } from "../_build/js/release/build/demo/src/src.js";
import { sameBytes, sameText } from "./helpers.mjs";
import { ENGINE_TARGETS, engineBytes, locateEngine } from "../plugin/lib/engine.mjs";

const builds = Object.fromEntries(await Promise.all(ENGINE_TARGETS.map(async (target) => [target, new Uint8Array(await readFile((await locateEngine()).wasm(target)))])));
const hasGc = WebAssembly.validate(builds["wasm-gc"]);
// paint with a seed off the layout (forge), the stateful simulation (physics), a
// scatter field over tracks (solar), a skinned bird over tracks (pelican), a
// space-time structure without meshes (blackhole), and the plain chapter (studio)
const chapters = ["studio", "forge", "physics", "solar", "pelican", "blackhole"];

// what the bridge hands back, as one short text: a typed array by a digest of its
// bytes, and nothing that is a time
function fingerprint(value, depth = 0) {
  const walk = (item) => {
    if (item === null || item === undefined) return String(item);
    if (ArrayBuffer.isView(item)) return `[${item.constructor.name} ${item.byteLength} ${createHash("sha256").update(new Uint8Array(item.buffer, item.byteOffset, item.byteLength)).digest("hex")}]`;
    if (typeof item === "bigint") return `${item}n`;
    if (typeof item !== "object") return JSON.stringify(item) ?? String(item);
    if (depth > 24) return "deep";
    if (Array.isArray(item)) return `[${item.map((entry) => walk(entry, depth + 1)).join(",")}]`;
    return `{${Object.entries(item).filter(([key]) => key !== "ms" && !key.endsWith("Ms")).map(([key, entry]) => `${key}:${walk(entry, depth + 1)}`).join(",")}}`;
  };
  return createHash("sha256").update(walk(value)).digest("hex");
}

function modelled(build, id) {
  const engine = create_agent_field(build);
  const exported = headless_export_scene(engine, id);
  assert.equal(exported.code, 0, `${id}: export`);
  const out = { target: engine.wasmTarget, bundle: exported.bytes, words: exported.words };
  out.digest = fingerprint(engine.canonicalDigest());
  out.observe = fingerprint(engine.observe());
  out.manifest = fingerprint(engine.installManifest());
  out.plans = [0, 1, 20, 60, 300, 1440].map((tick) => fingerprint(engine.renderAt(tick)));
  engine.reset(1);
  assert.equal(engine.importBundle(exported.bytes).code, 0, `${id}: import`);
  out.loaded = fingerprint(engine.observe());
  return out;
}

test("each build says which it is, and the chooser hands the one asked for", async () => {
  assert.deepEqual(ENGINE_TARGETS, ["wasm-gc", "wasm"]);
  assert.equal(create_agent_field(builds.wasm).wasmTarget, "wasm");
  if (hasGc) {
    assert.equal(create_agent_field(builds["wasm-gc"]).wasmTarget, "wasm-gc");
    // the gc build is not the other one by another name
    assert.notEqual(createHash("sha256").update(builds["wasm-gc"]).digest("hex"), createHash("sha256").update(builds.wasm).digest("hex"));
  }
  assert.equal(sameBytes(await engineBytes("wasm"), builds.wasm), "");
  await assert.rejects(engineBytes("native"), /unknown engine target/);
  // the default is what ENGINE_TARGET names, else the gc build where this runtime
  // runs it and the other one elsewhere
  const wanted = process.env.ENGINE_TARGET ?? (hasGc ? "wasm-gc" : "wasm");
  assert.equal(sameBytes(await engineBytes(), builds[wanted]), "");
});

test("the loader takes the gc build where the engine validates it, and the other one elsewhere", async () => {
  const runtime = await import("../_build/js/release/build/packages/runtime/runtime.js");
  const serve = (table) => async (url) => {
    const held = table.get(url);
    return held === undefined ? { ok: false, status: 404 } : { ok: true, arrayBuffer: async () => held };
  };
  const asked = [];
  const real = { fetch: globalThis.fetch, validate: WebAssembly.validate, warn: console.warn };
  const notes = [];
  console.warn = (note) => notes.push(String(note));
  try {
    globalThis.fetch = async (url) => {
      asked.push(url);
      return serve(new Map([["gc", builds["wasm-gc"]], ["plain", builds.wasm]]))(url);
    };
    if (hasGc) {
      // a device with WasmGC: the gc build, and the other is never asked for
      assert.equal(sameBytes(new Uint8Array(await runtime.engine_bytes("gc", "plain")), builds["wasm-gc"]), "");
      assert.deepEqual(asked, ["gc"]);
      assert.equal((await runtime.load_agent_field("gc", "plain")).wasmTarget, "wasm-gc");
    }
    asked.length = 0;
    // a device without WasmGC: the engine does not validate the gc build, the plain
    // one is taken, and the page's console says so once
    // (the loader fetches its own copy of the bytes, so they are told apart by length)
    WebAssembly.validate = (bytes) => bytes.byteLength !== builds["wasm-gc"].byteLength && real.validate(bytes);
    assert.equal((await runtime.load_agent_field("gc", "plain")).wasmTarget, "wasm");
    assert.deepEqual(asked, ["gc", "plain"]);
    assert.equal(notes.length, 1);
    assert.match(notes[0], /no WasmGC/);
    // a deployment without the gc build: the plain one, and said
    asked.length = 0;
    WebAssembly.validate = real.validate;
    globalThis.fetch = async (url) => {
      asked.push(url);
      return serve(new Map([["plain", builds.wasm]]))(url);
    };
    assert.equal((await runtime.load_agent_field("gc", "plain")).wasmTarget, "wasm");
    assert.deepEqual(asked, ["gc", "plain"]);
    // nothing to load is an error, and not a page that starts without an engine
    globalThis.fetch = serve(new Map());
    await assert.rejects(runtime.load_agent_field("gc", "plain"), /Unable to load engine Wasm: 404/);
  } finally {
    globalThis.fetch = real.fetch;
    WebAssembly.validate = real.validate;
    console.warn = real.warn;
  }
});

test("a chapter modelled on both builds is the same chapter", { skip: !hasGc && "this runtime has no WasmGC" }, () => {
  for (const id of chapters) {
    const plain = modelled(builds.wasm, id);
    const gc = modelled(builds["wasm-gc"], id);
    assert.equal(plain.target, "wasm", `${id}: the plain build names itself`);
    assert.equal(gc.target, "wasm-gc", `${id}: the gc build names itself`);
    assert.equal(plain.words, gc.words, `${id}: the bundle's length`);
    assert.equal(sameBytes(plain.bundle, gc.bundle), "", `${id}: the bundle`);
    for (const key of ["digest", "observe", "manifest", "loaded"]) {
      assert.equal(gc[key], plain[key], `${id}: ${key}`);
    }
    assert.equal(sameText(gc.plans, plain.plans), "", `${id}: the plans`);
  }
});
