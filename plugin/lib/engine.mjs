// Which of the engine's two wasm builds a tool or a test loads, and where the engine comes
// from. The engine is a package like any other — a page brings it in from a CDN, npm, GitHub or
// a download — and needs no plugin. The plugin needs the engine: everything it explains is the
// engine's, so it is bound to one release of it, the one `engine.json` beside this file names
// with the SHA-256 of its three files, and a tool of the plugin runs on that release and no
// other: the same commands must mean the same thing to the tool that checks a scene and to the
// page that draws it. A project that holds another release is brought to the bound one, up or
// down (`a3dfm engine install`).
//
// `npm run build` makes both builds from one source: `wasm-gc`, the build that needs WasmGC and
// the one a current browser is given, and `wasm`, the one that runs wherever plain WebAssembly
// does. They are the same engine: a digest, a plan or a bundle is the same bytes on both, which
// is what tests/targets.test.mjs judges. So the choice is the device's, and a tool that runs on
// this Node makes it the way the page does.
//
//   import { engineBytes, locateEngine } from "../plugin/lib/engine.mjs";
//   const bytes = await engineBytes();            // what ENGINE_TARGET names, else wasm-gc
//   const bytes = await engineBytes("wasm");
//   const { from, release, wasm, runtime } = await locateEngine();
//
// A default that this runtime cannot run (WasmGC came with Node 22) falls back to `wasm`
// and says so; a target asked for by name that cannot run is an error, for a test that
// silently ran against the other build proves nothing.
//
// Where the files are read from — the plugin's usage standard: look around first, then load the
// bound release.
//   1. `A3DFM_ENGINE_HOME`: a directory said to hold the three files. It is held to the bound
//      release like anything else, by the SHA-256 of its files.
//   2. a checkout that was built: the release build in `_build`, two levels above this file,
//      where the plugin and the engine are made together.
//   3. the project a command runs in, when it holds the engine: the package `a3dfm` under its
//      node_modules, or a directory with the three files in it. The files are weighed against
//      the bound release: the same bytes are used where they lie; others are refused, and the
//      answer says how to bring the project to the bound release.
//   4. the bound release itself, kept under `PLUGIN_DATA/engine/<release>/` (the system's
//      temporary directory without one) after the first time: loaded from the address
//      `engine.json` names, or from `A3DFM_ENGINE_URL` (a mirror of the same release), and
//      every file is checked against the SHA-256 the plugin carries, so a mirror serves the
//      same engine or nothing.
// A project whose page loads the engine from an address is not refused: the tool runs on the
// bound release, and `a3dfm doctor` and `a3dfm engine install` say whether the page's address
// is the bound one.
import { createHash } from "node:crypto";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { copyFile, mkdir, readFile, rename, rm, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { tmpdir } from "node:os";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

export const ENGINE_TARGETS = ["wasm-gc", "wasm"];

export const DEFAULT_TARGET = "wasm-gc";

// how a published engine names its files: what a page imports
const PUBLISHED = { "wasm-gc": "engine-gc.wasm", wasm: "engine.wasm" };
const RUNTIME_FILE = "runtime.js";
const FILES = [RUNTIME_FILE, ...Object.values(PUBLISHED)];
// the release the plugin is bound to, its address and the SHA-256 of its files
const LOCK = new URL("../engine.json", import.meta.url);
// where a tool keeps the bound release: the directory a plugin client gives, else the
// system's temporary one
const DATA = () => process.env.PLUGIN_DATA ?? join(tmpdir(), "a3dfm-plugin");
// a project is searched this deep for the engine's files and for the address a page loads
// them from, and never inside these
const DEPTH = 3;
const SKIPPED = new Set(["node_modules", ".git", "tmp", "_build", "dist", "build", ".cache"]);
const PAGE_FILE = /\.(html|js|mjs|ts|json)$/;

const builtWasm = (target) => new URL(`../../_build/${target}/release/build/packages/wasm/wasm.wasm`, import.meta.url);
export const BUILT_RUNTIME = new URL("../../_build/js/release/build/packages/runtime/runtime.js", import.meta.url);
const IN_BUILD = [BUILT_RUNTIME, ...ENGINE_TARGETS.map(builtWasm)].every((url) => existsSync(url));

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
const fileSha = (file) => sha256(readFileSync(file));

// the release the plugin is bound to
export async function bound() {
  return JSON.parse(await readFile(LOCK, "utf8"));
}

const slashed = (root) => (root.endsWith("/") ? root : `${root}/`);

// where the bound release is published: what a project's page is told to load
export const canonical = (lock) => slashed(String(lock.url).replaceAll("{release}", lock.release));
// where a tool loads it from: there, or the mirror `A3DFM_ENGINE_URL` names for it
export const address = (lock) => (process.env.A3DFM_ENGINE_URL ? slashed(process.env.A3DFM_ENGINE_URL) : canonical(lock));

// three files in one directory: the URLs of them, or why the directory is not an engine
function directory(home) {
  const wasm = (target) => pathToFileURL(join(home, PUBLISHED[target]));
  const runtime = pathToFileURL(join(home, RUNTIME_FILE));
  for (const url of [runtime, ...ENGINE_TARGETS.map(wasm)]) {
    if (!existsSync(url)) throw new Error(`no engine in ${home}: ${fileURLToPath(url)} is missing`);
  }
  return { wasm, runtime };
}

const hasFiles = (dir) => FILES.every((file) => existsSync(join(dir, file)));

// a directory's three files against the bound release's: false when any differs
export const isRelease = (dir, lock) => FILES.every((file) => fileSha(join(dir, file)) === lock.sha256[file]);

const other = (where, lock) => `${where} holds another release of the engine. This plugin is bound to ${lock.release} (a3dfm ${lock.version}) and its tools run on that one and no other: bring the project to it with a3dfm engine install, or use the plugin that belongs to the engine this project has.`;

// every directory of a project worth looking into, nearest first
function* walk(dir, depth) {
  yield dir;
  if (!depth) return;
  let entries;
  try {
    entries = readdirSync(dir, { withFileTypes: true });
  } catch {
    return;
  }
  for (const entry of entries.sort((a, b) => (a.name < b.name ? -1 : 1))) {
    if (entry.isDirectory() && !entry.name.startsWith(".") && !SKIPPED.has(entry.name)) yield* walk(join(dir, entry.name), depth - 1);
  }
}

// the address a page of a project loads the engine from: the base its `runtime.js` is
// imported by, with the first file that says so
function addressIn(root) {
  for (const dir of walk(root, 1)) {
    let entries;
    try {
      entries = readdirSync(dir, { withFileTypes: true });
    } catch {
      continue;
    }
    for (const entry of entries.sort((a, b) => (a.name < b.name ? -1 : 1))) {
      if (!entry.isFile() || !PAGE_FILE.test(entry.name)) continue;
      const file = join(dir, entry.name);
      const found = /(https?:\/\/[^\s"'`<>\\]+\/)runtime\.js/.exec(readFileSync(file, "utf8"));
      if (found) return { base: found[1], file };
    }
  }
  return null;
}

// what a project holds of the engine, by the way it brings it in: an installed package, the
// files it downloaded, or the address its page loads them from — or nothing
export function inProject(project) {
  const root = resolve(project);
  try {
    const pkg = dirname(createRequire(join(root, "package.json")).resolve("a3dfm/package.json"));
    if (hasFiles(pkg)) return { kind: "npm", from: `the a3dfm package under ${relative(root, pkg)}`, dir: pkg };
  } catch {
    // no such package here
  }
  for (const dir of walk(root, DEPTH)) {
    if (hasFiles(dir)) return { kind: "files", from: `the engine files in this project (${relative(root, dir) || "."})`, dir };
  }
  const page = addressIn(root);
  if (page) return { kind: "address", from: `the address its page loads the engine from (${page.base})`, ...page };
  return null;
}

// the engine as one source: where it was found (`a3dfm doctor` prints it), the release it is,
// and the URLs of its files. A directory is read where it lies; the bound release is loaded
// once and kept. `project` says what refuses: a project that holds another release
export async function locateEngine({ project = process.cwd() } = {}) {
  const lock = await bound();
  if (process.env.A3DFM_ENGINE_HOME) {
    const home = resolve(process.env.A3DFM_ENGINE_HOME);
    if (!hasFiles(home)) directory(home);
    if (!isRelease(home, lock)) throw new Error(other(`A3DFM_ENGINE_HOME (${home})`, lock));
    return { from: "A3DFM_ENGINE_HOME", release: lock.release, project: null, ...directory(home) };
  }
  const local = inProject(project);
  // the checkout is where the plugin and the engine are made together: its build is the pair
  if (IN_BUILD) return { from: "the release build in _build", release: null, project: local, wasm: builtWasm, runtime: BUILT_RUNTIME };
  if (local?.dir) {
    if (!isRelease(local.dir, lock)) throw new Error(other(local.from[0].toUpperCase() + local.from.slice(1), lock));
    return { from: local.from, release: lock.release, project: local, ...directory(local.dir) };
  }
  const home = await load(lock);
  return { from: `${lock.release} (kept under ${home})`, release: lock.release, project: local, ...directory(home) };
}

// the bound release's three files, fetched once into the plugin's data directory. Every file
// lands whole through a rename, so two tools starting at once both find a complete file
// whatever the order, and a file that is there already is not asked for again — it is weighed,
// and asked for again when it is not the release's
async function load(lock) {
  const home = join(DATA(), "engine", lock.release);
  const missing = FILES.filter((file) => !existsSync(join(home, file)) || fileSha(join(home, file)) !== lock.sha256[file]);
  if (!missing.length) return home;
  const base = address(lock);
  const at = (file) => new URL(file, base).href;
  const get = async (file) => {
    let response;
    try {
      response = await fetch(at(file), { signal: AbortSignal.timeout(120_000) });
    } catch (error) {
      throw new Error(`cannot load the engine from ${at(file)}: ${error.message}`);
    }
    if (!response.ok) throw new Error(`cannot load the engine from ${at(file)}: HTTP ${response.status}`);
    return new Uint8Array(await response.arrayBuffer());
  };
  try {
    await mkdir(home, { recursive: true });
    for (const file of missing) {
      const bytes = await get(file);
      const digest = sha256(bytes);
      if (digest !== lock.sha256[file]) throw new Error(`${file} from ${at(file)} is not the ${lock.release} release: its SHA-256 is ${digest}, the release's is ${lock.sha256[file]}`);
      const part = join(home, `${file}.${process.pid}.part`);
      await writeFile(part, bytes);
      await rename(part, join(home, file));
    }
    return home;
  } catch (error) {
    throw new Error(`${error.message}. The engine is loaded from ${base} or from the mirror A3DFM_ENGINE_URL names; offline, keep the ${lock.release} files (${FILES.join(", ")}) in a directory and point A3DFM_ENGINE_HOME at it`);
  }
}

// `a3dfm engine install`: bring a project to the bound release. The files it downloaded are
// written over where they lie; a project with none gets them in `dir` (its `engine/`), with the
// lines a page loads them by; a project that takes the engine from npm is told the dependency
// to change; one whose page loads an address is told the address to change, and with
// `rewrite` has it changed in the files that say it
export async function installEngine({ project = process.cwd(), dir = null, rewrite = false } = {}) {
  const lock = await bound();
  const root = resolve(project);
  const local = inProject(root);
  const lines = [];
  if (local?.kind === "npm") {
    lines.push(`this project takes the engine from npm (${local.from}). This plugin is bound to ${lock.release}: change the dependency to that release,`);
    lines.push(`  npm install a3dfm@${lock.version} --save-exact`);
    lines.push("then a3dfm doctor.");
    return { code: 1, lines };
  }
  if (local?.kind === "address") {
    const boundTo = canonical(lock);
    if (local.base === boundTo) {
      lines.push(`this project's page already loads the bound release from ${boundTo}`);
      return { code: 0, lines };
    }
    lines.push(`this project's page loads the engine from ${local.base} (${relative(root, local.file) || local.file}); this plugin is bound to ${lock.release}: ${boundTo}`);
    if (!rewrite) {
      lines.push("  a3dfm engine install --rewrite changes the address where the page says it");
      return { code: 1, lines };
    }
    const file = local.file;
    await writeFile(file, readFileSync(file, "utf8").split(local.base).join(boundTo));
    lines.push(`  ${relative(root, file) || file}: ${local.base} -> ${boundTo}`);
    return { code: 0, lines };
  }
  const home = await load(lock);
  const to = dir ? resolve(dir) : local?.dir ?? join(root, "engine");
  const before = local ? (isRelease(to, lock) ? "the same release" : "another release") : null;
  await mkdir(to, { recursive: true });
  for (const file of FILES) await copyFile(join(home, file), join(to, file));
  if (before) lines.push(`${relative(root, to)} held ${before}: it now holds the bound release ${lock.release} (a3dfm ${lock.version}).`);
  else {
    const here = `./${relative(root, to)}/`;
    lines.push(`the bound release ${lock.release} (a3dfm ${lock.version}) is in ${relative(root, to)}. A page loads it with:`);
    lines.push(`  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "${here}runtime.js";`);
    lines.push(`  const engine = await load_agent_field("${here}engine-gc.wasm", "${here}engine.wasm");`);
  }
  return { code: 0, lines, to };
}

// `a3dfm engine forget`: drop the kept copy of the bound release
export async function forgetEngine() {
  const lock = await bound();
  await rm(join(DATA(), "engine", lock.release), { recursive: true, force: true });
  return lock.release;
}

export async function engineBytes(target = process.env.ENGINE_TARGET ?? DEFAULT_TARGET) {
  if (!ENGINE_TARGETS.includes(target)) {
    throw new Error(`unknown engine target '${target}': one of ${ENGINE_TARGETS.join(", ")}`);
  }
  const source = await locateEngine();
  const bytes = new Uint8Array(await readFile(source.wasm(target)));
  if (WebAssembly.validate(bytes)) return bytes;
  const asked = target !== DEFAULT_TARGET || process.env.ENGINE_TARGET;
  if (asked) throw new Error(`this runtime cannot run the '${target}' build of the engine`);
  console.error(`engine: this runtime has no WasmGC, so it runs the '${ENGINE_TARGETS[1]}' build`);
  return engineBytes(ENGINE_TARGETS[1]);
}
