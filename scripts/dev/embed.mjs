// The engine in one file: runtime.js as the version's tag carries it, then the engine's WasmGC
// build as a data: URL — one module for a page that would rather not say where the wasm is.
//
// The loader takes two URLs and fetches them (packages/runtime/ffi/browser.mbt,
// `load_agent_field_ffi`), and fetch reads a data: URL, so nothing in the engine changes: the
// page calls `load_agent_field(embedded_engine_url, embedded_engine_url)` and the engine's own
// probe of WasmGC runs as it does for a file. What is appended is data, not runtime code
// (docs/engine/hard-rules-and-abi.md: engine code is MoonBit only):
//
//   export const embedded_engine_url = "data:application/wasm;base64,…";
//
// Only the WasmGC build is embedded (the user, 2026-12-25): where there is no WasmGC this file
// cannot run the engine, and a page there takes the three files instead, which fall back to
// engine.wasm. Made from dist/ alone, so one version gives one file: at a release (npm-pack.mjs)
// or for a page of this checkout. It is not written into dist/, which holds the tag's files.
//
//   node scripts/dev/embed.mjs [--from dist] [--out demo/web]
//
// Exit codes: 0 written, 1 dist/ is not the version's, 2 usage.
import { mkdir, readFile, utimes, writeFile } from "node:fs/promises";
import { join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { midnight } from "../../plugin/lib/versions.mjs";
import { checkDist } from "./dist.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
export const EMBEDDED = "a3dfm.js";
const PREFIX = "data:application/wasm;base64,";
const MARK = `export const embedded_engine_url = "${PREFIX}`;

// the one file: runtime.js as it is, then the WasmGC build as a data: URL
export function embeddedOf(runtime, wasm) {
  const text = runtime.toString("utf8");
  return `${text}${text.endsWith("\n") ? "" : "\n"}\n// The engine's WasmGC build as the data: URL \`load_agent_field\` takes: this one file loads the engine.\n//   import { load_agent_field, embedded_engine_url } from "a3dfm/embedded";\n//   const engine = await load_agent_field(embedded_engine_url, embedded_engine_url);\n// Where there is no WasmGC it cannot: a page there takes the three files instead, which fall back.\n${MARK}${wasm.toString("base64")}";\n`;
}

// the engine in one file, made from a directory's three files: runtime.js as it is, engine-gc.wasm
// as a data: URL. The directory is judged first, as `dist.mjs --check` judges it
export async function embedded({ from = resolve(ROOT, "dist"), lock = null } = {}) {
  const held = await checkDist({ dir: from, ...(lock ? { lock } : {}) });
  const runtime = await readFile(join(held.dir, "runtime.js"));
  const wasm = await readFile(join(held.dir, "engine-gc.wasm"));
  return { version: held.version, dir: held.dir, file: EMBEDDED, bytes: Buffer.from(embeddedOf(runtime, wasm), "utf8"), runtime, wasm };
}

// a file presented as the engine in one file, held to two files it says it was made of: what is
// wrong, or nothing
export function embeddedFaults(bytes, runtime, wasm) {
  const wrong = [];
  if (!bytes || !bytes.length) return ["the file is empty"];
  const text = bytes.toString("utf8");
  const at = text.lastIndexOf(MARK);
  if (at < 0) return ["it does not export embedded_engine_url as a data: URL"];
  let decoded = null;
  try {
    decoded = Buffer.from(text.slice(at + MARK.length, text.indexOf('"', at + MARK.length)), "base64");
  } catch { /* left null */ }
  if (!decoded || !decoded.equals(wasm)) wrong.push("its embedded_engine_url is not the version's engine-gc.wasm");
  if (text.slice(0, at) !== embeddedOf(runtime.toString("utf8"), Buffer.alloc(0)).slice(0, at)) wrong.push("what stands before it is not the version's runtime.js");
  return wrong;
}

// the file written beside a directory's three files (demo/web, or a package's dist/), carrying
// the version's date
export async function writeEmbedded({ from = resolve(ROOT, "dist"), out = resolve(ROOT, "demo/web"), lock = null } = {}) {
  const made = await embedded({ from, lock });
  await mkdir(out, { recursive: true });
  const file = join(out, made.file);
  await writeFile(file, made.bytes);
  // utimes takes a number as seconds
  const stamp = midnight(made.version);
  await utimes(file, stamp, stamp);
  return { ...made, out, file };
}

const USAGE = "usage: node scripts/dev/embed.mjs [--from <dir>] [--out <dir>]";

async function main(argv) {
  const options = { from: resolve(ROOT, "dist"), out: resolve(ROOT, "demo/web") };
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === "--from" && argv[index + 1]) { options.from = resolve(argv[index + 1]); index += 1; }
    else if (argv[index] === "--out" && argv[index + 1]) { options.out = resolve(argv[index + 1]); index += 1; }
    else { console.error(USAGE); return 2; }
  }
  const made = await writeEmbedded(options);
  console.log(`${relative(process.cwd(), made.file)}  ${made.bytes.length} bytes, the engine ${made.version} in one file`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exit(await main(process.argv.slice(2)));
  } catch (error) {
    console.error(`embed: ${error.message}`);
    process.exit(1);
  }
}
