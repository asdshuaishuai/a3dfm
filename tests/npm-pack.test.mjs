// The engine as an npm package (scripts/dev/npm-pack.mjs): one tgz for a version, holding the
// tag's three files and their sums, the engine in one file (scripts/dev/embed.mjs), the licence
// texts and a manifest — installed by its address into an empty project with nothing fetched, and
// what it brings is the version's. The package is made from this checkout's dist/, which is the
// version the plugin follows. Nothing here asks the network or a browser.
import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { copyFile, mkdir, readdir, readFile, rm, writeFile } from "node:fs/promises";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { EMBEDDED, embedded, embeddedFaults, embeddedOf } from "../scripts/dev/embed.mjs";
import { installedFaults, manifest, npmPack, packageFaults, packageFiles, packageName } from "../scripts/dev/npm-pack.mjs";
import { npmVersion } from "../plugin/lib/versions.mjs";

const lock = JSON.parse(await readFile(new URL("../plugin/engine.json", import.meta.url), "utf8"));
const version = lock.version;
const WORK = resolve("tmp/test/npm-pack");
// the notice the build wrote is not in a checkout until the copy step, which `npm test` runs after
// the Node tests: the tests hand the package one made the way tests/release-check.test.mjs makes it
const reference = await readFile("NOTICE", "utf8");
await mkdir(WORK, { recursive: true });
const notice = join(WORK, "NOTICE");
await writeFile(notice, `a notice a build wrote\n${reference.slice(reference.indexOf("\n") + 1)}`);

test("the engine in one file is runtime.js as it is, then the WasmGC build as a data: URL — the same bytes for the same version", async () => {
  const first = await embedded();
  const again = await embedded();
  assert.equal(first.version, version);
  assert.ok(first.bytes.equals(again.bytes), "the same three files give different bytes");
  const runtime = await readFile("dist/runtime.js", "utf8");
  const text = first.bytes.toString("utf8");
  assert.ok(text.startsWith(runtime), "it does not begin with the version's runtime.js");
  assert.equal(first.wasm.length, (await readFile("dist/engine-gc.wasm")).length, "it embeds something other than the version's engine-gc.wasm");
  assert.deepEqual(embeddedFaults(first.bytes, first.runtime, first.wasm), []);
  // it is data and nothing else: one export, and the loader's two arguments are the page's to give
  assert.equal((text.match(/^export const /gm) ?? []).length, 1);
  assert.match(text, /\nexport const embedded_engine_url = "data:application\/wasm;base64,[A-Za-z0-9+/=]+";\n$/);
  assert.equal(EMBEDDED, "a3dfm.js");
});

test("a file that is not the version's runtime.js with the version's WasmGC build is named", async () => {
  const made = await embedded();
  const other = Buffer.from(made.wasm);
  other[other.length - 1] ^= 1;
  assert.deepEqual(embeddedFaults(made.bytes, made.runtime, other), ["its embedded_engine_url is not the version's engine-gc.wasm"]);
  const trimmed = Buffer.from(made.bytes.toString("utf8").replace(/export const embedded_engine_url = "data:[^"]*";\n$/, ""), "utf8");
  assert.deepEqual(embeddedFaults(trimmed, made.runtime, made.wasm), ["it does not export embedded_engine_url as a data: URL"]);
  const told = Buffer.from(made.bytes.toString("utf8").replace("const engine = await load_agent_field", "const engine = await load_agent_field_x"), "utf8");
  assert.deepEqual(embeddedFaults(told, made.runtime, made.wasm), ["what stands before it is not the version's runtime.js"]);
});

test("the package is one tgz for the version: packed twice alike, holding the version's files and nothing else", async () => {
  const first = await npmPack({ notice, out: join(WORK, "a") });
  const again = await npmPack({ notice, out: join(WORK, "b") });
  assert.equal(first.name, packageName(version));
  assert.equal(first.name, `a3dfm-${npmVersion(version)}.tgz`);
  assert.equal(first.digest, again.digest, "the package, packed twice, is not one tgz");
  assert.equal((await readFile(`${first.archive}.sha256`, "utf8")).trim(), `${first.digest}  ${first.name}`);
  assert.deepEqual(await packageFaults({ archive: first.archive, version, lock, work: join(WORK, "a") }), []);
  const names = execFileSync("tar", ["-tzf", first.archive], { encoding: "utf8" }).split("\n").filter((name) => name && !name.endsWith("/")).sort();
  assert.deepEqual(names, packageFiles(version));
  assert.ok(!names.some((name) => /(^|\/)(tests|scripts|plugin|docs|packages|demo)\//.test(name)), "the package holds something of the repository");
});

test("the manifest says what the package is, and nothing of the repository", () => {
  const own = manifest(process.cwd(), version);
  assert.equal(own.name, "a3dfm");
  assert.equal(own.version, npmVersion(version));
  assert.equal(own.type, "module");
  assert.equal(own.exports["."], "./dist/runtime.js");
  assert.equal(own.exports["./embedded"], "./dist/a3dfm.js");
  assert.ok(own.files.includes("NOTICE"), "npm does not bring the notice by itself");
  assert.equal(own.private, undefined);
  assert.equal(own.scripts, undefined);
  assert.match(own.repository.url, new RegExp(`#${version}$`));
});

test("the package installs into an empty project with nothing fetched, and what it brings is the version's", async () => {
  const packed = await npmPack({ notice, out: join(WORK, "install") });
  assert.deepEqual(await installedFaults({ archive: packed.archive, lock, work: join(WORK, "install") }), []);
  const dist = join(WORK, "install", "project", "node_modules", "a3dfm", "dist");
  assert.deepEqual((await readdir(dist)).sort(), [...Object.keys(lock.sha256), EMBEDDED, "SHA256SUMS"].sort());
  // Node's fetch reads no data: URL, so a tool in Node hands the bytes the file carries to
  // create_agent_field itself; a page gives the URL to load_agent_field
  const one = await import(pathToFileURL(join(dist, EMBEDDED)).href);
  const bytes = Buffer.from(one.embedded_engine_url.slice(one.embedded_engine_url.indexOf(",") + 1), "base64");
  assert.ok(bytes.equals(await readFile(join(dist, "engine-gc.wasm"))));
  if (!WebAssembly.validate(bytes)) return;
  const scene = (engine) => {
    engine.reset(1);
    engine.frameSize(768, 480);
    engine.spawn({ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5], color: 0xE07030 });
    engine.camera([2.4, 1.8, 3.2], [0, 0.4, 0]);
    return engine.observe();
  };
  const fromTheFile = scene(create_agent_field(new Uint8Array(await readFile(join(dist, "engine-gc.wasm")))));
  const fromTheOneFile = scene(create_agent_field(bytes));
  assert.equal(fromTheOneFile.stateHashHex, fromTheFile.stateHashHex);
  assert.equal(fromTheOneFile.entityCount, 1);
});

test("a package that is not what it was made to be is refused", async () => {
  const packed = await npmPack({ notice, out: join(WORK, "faults") });
  const work = join(WORK, "faults", "tampered");
  await rm(work, { recursive: true, force: true });
  await mkdir(work, { recursive: true });
  execFileSync("tar", ["-xzf", packed.archive, "-C", work]);
  const byte = await readFile(join(work, "package", "dist", "engine-gc.wasm"));
  byte[byte.length - 1] ^= 1;
  await writeFile(join(work, "package", "dist", "engine-gc.wasm"), byte);
  const made = (name) => {
    const archive = join(work, name);
    execFileSync("tar", ["-czf", archive, "-C", work, "package"]);
    return archive;
  };
  const faults = await packageFaults({ archive: made("changed.tgz"), version, lock, work });
  assert.ok(faults.some((fault) => fault.startsWith("dist/engine-gc.wasm is not the engine")), faults.join("; "));
  // the one file with another build inside it, the three files left as they are
  const text = await readFile(join(work, "package", "dist", EMBEDDED), "utf8");
  const other = (await readFile("dist/engine.wasm")).toString("base64");
  await writeFile(join(work, "package", "dist", EMBEDDED), text.replace(/base64,[A-Za-z0-9+/]+";\n$/, `base64,${other}";\n`));
  await copyFile(join(WORK, "faults", "npm", "package", "dist", "engine-gc.wasm"), join(work, "package", "dist", "engine-gc.wasm"));
  const told = await packageFaults({ archive: made("other.tgz"), version, lock, work });
  assert.ok(told.some((fault) => fault === `dist/${EMBEDDED}: its embedded_engine_url is not the version's engine-gc.wasm`), told.join("; "));
  // a file of the repository slipped in
  await copyFile(join(WORK, "faults", "npm", "package", "dist", EMBEDDED), join(work, "package", "dist", EMBEDDED));
  await copyFile("package.json", join(work, "package", "scripts.js"));
  const extra = await packageFaults({ archive: made("extra.tgz"), version, lock, work });
  assert.ok(extra.some((fault) => fault.includes("package/scripts.js")), extra.join("; "));
});

test("the one file is what two files give, and nothing of a third", () => {
  const runtime = Buffer.from("/*! a banner */\nexport const x = 1;\n");
  const wasm = Buffer.from([0, 97, 115, 109, 1, 0, 0, 0]);
  const text = embeddedOf(runtime, wasm);
  assert.ok(text.startsWith(runtime.toString()));
  assert.ok(text.endsWith(`export const embedded_engine_url = "data:application/wasm;base64,AGFzbQEAAAA=";\n`));
  assert.deepEqual(embeddedFaults(Buffer.from(text), runtime, wasm), []);
});
