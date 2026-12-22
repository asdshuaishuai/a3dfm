// Which of the engine's two wasm builds a tool or a test loads, and where the engine comes
// from. The engine is a web dependency like any other — a page brings it in from npm, from a
// CDN or as files of its own — and needs no plugin. The plugin needs the engine: everything it
// explains is the engine's, so it is bound to one release of it, the one `engine.json` beside
// this file names with the SHA-256 of its three files, and a tool of the plugin runs on that
// release and no other: the same commands must mean the same thing to the tool that checks a
// scene and to the page that draws it.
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
// Where the files are read from. A project manages the engine the way it manages its other
// dependencies, and a tool takes it from where the project has it — never from a copy of its
// own, which could be another release than the one the page runs:
//   npm      a project with a package.json: the a3dfm package under node_modules, put there by
//            npm, pnpm, yarn or bun. Another release there is brought to the bound one, up or
//            down, by the tool that put it there: `a3dfm engine install` runs it.
//   cdn      a page imports runtime.js from an address: the tool takes the three files from
//            that same address, weighs them, and keeps them under PLUGIN_DATA for its own use.
//   offline  the three files inside the project, loaded by a page or not: read where they lie.
// What a page says it loads decides first. A project that holds another release is refused
// until it is brought to the bound one; one that holds none is refused too, and the answer
// says how `a3dfm engine install` brings it in by the way the project manages its
// dependencies. Before the project come a directory `A3DFM_ENGINE_HOME` names (held to the
// bound release too) and the release build of a checkout, where the plugin and the engine are
// made together. Every file is weighed wherever it comes from.
import { createHash } from "node:crypto";
import { spawnSync } from "node:child_process";
import { accessSync, constants, existsSync, readFileSync, readdirSync, realpathSync } from "node:fs";
import { copyFile, mkdir, readFile, rename, rm, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { tmpdir } from "node:os";
import { basename, delimiter, dirname, join, relative, resolve, sep } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

export const ENGINE_TARGETS = ["wasm-gc", "wasm"];

export const DEFAULT_TARGET = "wasm-gc";

// the ways a project brings the engine in — the ways a web project brings in a dependency
export const WAYS = ["npm", "cdn", "offline"];

// how a published engine names its files: what a page imports
const PUBLISHED = { "wasm-gc": "engine-gc.wasm", wasm: "engine.wasm" };
const RUNTIME_FILE = "runtime.js";
const FILES = [RUNTIME_FILE, ...Object.values(PUBLISHED)];
// the release the plugin is bound to: its name on GitHub, its version on npm, where a page
// loads it from on a CDN, and the SHA-256 of its files
const LOCK = new URL("../engine.json", import.meta.url);
// a path as the filesystem names it, links followed, so two spellings of one directory compare
const real = (dir) => {
  try {
    return realpathSync(dir);
  } catch {
    return resolve(dir);
  }
};
const PLUGIN_DIR = real(fileURLToPath(new URL("../", import.meta.url)));
// where a tool keeps what a page loads from an address: the directory a plugin client gives,
// else the system's temporary one
const DATA = () => process.env.PLUGIN_DATA ?? join(tmpdir(), "a3dfm-plugin");
// a project is searched this deep for the engine's files and for what a page loads, and never
// inside these
const DEPTH = 3;
const SKIPPED = new Set(["node_modules", ".git", "tmp", "_build", "dist", "build", ".cache"]);
const SCRIPT_FILE = /\.(m?js|ts|json|jsonc)$/;
// a test, a document or an example may quote an address without loading anything by it
const UNPAGES = new Set(["tests", "test", "__tests__", "spec", "specs", "docs", "examples", "plugin", "scripts"]);
// a page's import of the runtime: the base its files hang under, an address or a directory of
// the project written relative to the page
const RUNTIME_IMPORT = /((?:https?:\/\/|[.]{1,2}\/)[^\s"'`<>\\]*\/)runtime\.js/g;
// what manages an npm project's dependencies: said by package.json's packageManager, else by
// its lockfile, else npm; and the line that brings a dependency in — an exact version from
// the registry, or from an address (the release's archive on GitHub, which needs no git, no
// ssh and no registry)
const fromAddressSpec = /^[a-z][a-z0-9+]*:\/\//i;
const unlessFromAddress = (flag) => (spec) => (fromAddressSpec.test(spec) ? [] : [flag]);
const MANAGERS = [
  { name: "pnpm", locks: ["pnpm-lock.yaml"], add: (spec) => ["add", spec, ...unlessFromAddress("--save-exact")(spec)] },
  { name: "yarn", locks: ["yarn.lock"], add: (spec) => ["add", spec, ...unlessFromAddress("--exact")(spec)] },
  { name: "bun", locks: ["bun.lock", "bun.lockb"], add: (spec) => ["add", spec, ...unlessFromAddress("--exact")(spec)] },
  { name: "npm", locks: ["package-lock.json"], add: (spec) => ["install", spec, ...unlessFromAddress("--save-exact")(spec)] },
];

const builtWasm = (target) => new URL(`../../_build/${target}/release/build/packages/wasm/wasm.wasm`, import.meta.url);
export const BUILT_RUNTIME = new URL("../../_build/js/release/build/packages/runtime/runtime.js", import.meta.url);
const IN_BUILD = [BUILT_RUNTIME, ...ENGINE_TARGETS.map(builtWasm)].every((url) => existsSync(url));

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
const fileSha = (file) => sha256(readFileSync(file));
const slashed = (root) => (root.endsWith("/") ? root : `${root}/`);
const cap = (text) => text[0].toUpperCase() + text.slice(1);
const shown = (root, dir) => relative(root, dir) || ".";
// the plugin's own directory is no project: a client may start a tool in it
const insidePlugin = (dir) => real(dir) === PLUGIN_DIR || real(dir).startsWith(`${PLUGIN_DIR}/`);

// the release the plugin is bound to
export async function bound() {
  return JSON.parse(await readFile(LOCK, "utf8"));
}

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
// the engine's own repository, as the hooks know it too (hook.mjs): where the plugin and the
// engine are made together, and its build is the engine
const isEngineRepo = (root) => existsSync(join(root, "packages", "core")) && existsSync(join(root, "packages", "wasm"));

// a directory's three files against the bound release's: false when any differs
export const isRelease = (dir, lock) => FILES.every((file) => fileSha(join(dir, file)) === lock.sha256[file]);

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

// what the pages of a project load: every import of the engine's runtime, with the base its
// files hang under — an address, or a directory of the project written relative to the page.
// An HTML page near the top of the project, or a script or an import map at its root
function* pages(root) {
  for (const dir of walk(root, 2)) {
    if (dir !== root && UNPAGES.has(basename(dir))) continue;
    let entries;
    try {
      entries = readdirSync(dir, { withFileTypes: true });
    } catch {
      continue;
    }
    for (const entry of entries.sort((a, b) => (a.name < b.name ? -1 : 1))) {
      if (!entry.isFile()) continue;
      if (!/\.html?$/.test(entry.name) && !(dir === root && SCRIPT_FILE.test(entry.name))) continue;
      const file = join(dir, entry.name);
      for (const found of readFileSync(file, "utf8").matchAll(RUNTIME_IMPORT)) {
        yield { file, base: found[1], dir: found[1].startsWith(".") ? resolve(dir, found[1]) : null };
      }
    }
  }
}

// what a project holds of the engine, by the way it brings it in. What a page says it loads
// decides first: an address is the cdn way, a directory of the project the offline one. Then
// the package a package manager installed (npm), then the files anywhere in the project
// (offline). A project with a package.json and none of these is npm's to manage all the same
export function inProject(project) {
  const root = resolve(project);
  const loaded = [...pages(root)];
  const addresses = [...new Set(loaded.filter((page) => !page.dir).map((page) => slashed(page.base)))];
  if (addresses.length) return { kind: "cdn", from: `the address its page loads the engine from (${addresses[0]})`, addresses, pages: loaded.filter((page) => !page.dir) };
  const loaded_ = loaded.find((page) => page.dir && hasFiles(page.dir));
  if (loaded_) return { kind: "offline", from: `the engine files its page loads (${shown(root, loaded_.dir)})`, dir: loaded_.dir };
  let declared = false;
  try {
    const pkg = JSON.parse(readFileSync(join(root, "package.json"), "utf8"));
    declared = ["dependencies", "devDependencies", "optionalDependencies", "peerDependencies"].some((group) => Object.hasOwn(pkg[group] ?? {}, "a3dfm"));
  } catch {
    // no package.json here: not a package manager's to manage
  }
  try {
    const pkg = dirname(createRequire(join(root, "package.json")).resolve("a3dfm/package.json"));
    // the engine's own checkout answers to its name from every directory inside it (a package
    // refers to itself by name once it has exports) and, since a release's files travel in its
    // tag, holds them under dist/: that is the checkout the project sits in, not a package a
    // package manager installed, and the project brings the engine in by its own ways
    if (root === pkg || root.startsWith(`${pkg}${sep}`)) throw new Error("the engine's own checkout, not an installed package");
    // installed from the tag's archive, the files are where the tag keeps them, under dist/
    const engine = [pkg, join(pkg, "dist")].find(hasFiles);
    if (engine) return { kind: "npm", from: `the a3dfm package under ${relative(root, pkg) || "."}`, dir: engine, declared };
  } catch {
    // not installed here
  }
  for (const dir of walk(root, DEPTH)) {
    if (hasFiles(dir)) return { kind: "offline", from: `the engine files in this project (${shown(root, dir)})`, dir };
  }
  if (declared || existsSync(join(root, "package.json"))) return { kind: "npm", from: null, dir: null, declared };
  return null;
}

function packageManager(root) {
  let pkg;
  try {
    pkg = JSON.parse(readFileSync(join(root, "package.json"), "utf8"));
  } catch {
    return null;
  }
  const said = MANAGERS.find((manager) => manager.name === /^([a-z]+)/.exec(String(pkg.packageManager ?? ""))?.[1]);
  return said ?? MANAGERS.find((manager) => manager.locks.some((lock) => existsSync(join(root, lock)))) ?? MANAGERS.at(-1);
}

// an executable, where the PATH has it
const onPath = (name) => (process.env.PATH ?? "").split(delimiter).flatMap((dir) => (dir ? [join(dir, name)] : [])).find((file) => {
  try {
    accessSync(file, constants.X_OK);
    return true;
  } catch {
    return false;
  }
});

const npmLine = (root, lock) => {
  const manager = packageManager(root);
  return manager ? `${manager.name} ${manager.add(lock.npm).join(" ")}` : `npm install ${lock.npm} --save-exact`;
};

const other = (where, lock, how) => `${cap(where)} holds another release of the engine. This plugin is bound to ${lock.release} (a3dfm ${lock.version}) and its tools run on that one and no other: ${how}, or use the plugin that belongs to the engine this project has`;

// why a tool refuses a project that holds no engine, and the one thing that brings it: the
// way this project manages its dependencies
function nothing(lock, project, local) {
  const held = `point A3DFM_ENGINE_HOME at a directory holding the release's three files (${FILES.join(", ")})`;
  const boundTo = `This plugin is bound to ${lock.release} (a3dfm ${lock.version}) and its tools run on that one and no other`;
  if (insidePlugin(project)) return `no project here: this runs inside the plugin's own directory, which carries no engine. Run the command in a project, or ${held}. ${boundTo}: a3dfm engine install, run in a project, brings it in the way that project manages its dependencies`;
  if (isEngineRepo(real(project))) return `this is the engine's own repository, and its build is not here: the plugin and the engine are made together, so \`npm run build\` makes the pair a tool loads (the release build under _build); or ${held}. ${boundTo}`;
  if (local?.kind === "npm") return `${local.declared ? "the a3dfm package is declared in package.json but not installed here" : "this project's package.json holds no a3dfm"}. ${boundTo}: a3dfm engine install runs ${npmLine(project, lock)} — its dependencies are its package manager's to bring — then a3dfm doctor; offline, ${held}`;
  return `this project holds no engine. ${boundTo}: a3dfm engine install puts the release's files from ${slashed(lock.github)} into engine/ (or, with --way cdn, gives its page the lines to load them from ${slashed(lock.cdn)}); offline, ${held}`;
}

// the release's three files from one address, each weighed against the SHA-256 the plugin
// carries: kept whole under `home` (a `.part` file renamed into place) and asked for only when
// a file is missing or is no longer the release's. An address that serves other bytes, or
// answers with a status, is refused at once; a network that fails is tried once more, for it
// comes and goes. The address is never swapped for another: it is the one the page loads or
// the one the package names
async function fromAddress(base, lock, home) {
  const weighs = (file) => existsSync(join(home, file)) && fileSha(join(home, file)) === lock.sha256[file];
  const said = [];
  for (const file of FILES.filter((file) => !weighs(file))) {
    const url = new URL(file, base).href;
    for (const attempt of [1, 2]) {
      try {
        const response = await fetch(url, { signal: AbortSignal.timeout(120_000) });
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        const bytes = new Uint8Array(await response.arrayBuffer());
        const digest = sha256(bytes);
        if (digest !== lock.sha256[file]) throw new Error(`other bytes than the release's (SHA-256 ${digest.slice(0, 12)}…)`);
        // kept only once it weighed: an address that serves nothing leaves nothing behind
        await mkdir(home, { recursive: true });
        const part = join(home, `${file}.${process.pid}.part`);
        await writeFile(part, bytes);
        await rename(part, join(home, file));
        break;
      } catch (error) {
        const cause = error.cause;
        const why = /^(HTTP|other bytes)/.test(error.message) ? error.message : cause?.code ?? cause?.errors?.find((item) => item?.code)?.code ?? error.message;
        said.push(`${url}: ${why}`);
        // only a network that failed is worth a second try: a status, or other bytes, is an answer
        if (/^(HTTP|other bytes)/.test(why) || attempt === 2) break;
        await new Promise((done) => setTimeout(done, 1000));
      }
    }
  }
  const missing = FILES.filter((file) => !weighs(file));
  if (missing.length) throw new Error(`${missing.join(", ")} not had from ${base}: ${said.join("; ")}`);
  return home;
}

// a page's address and the kept copy a tool reads of it: one per address, for as long as this
// process runs. An address that names the version is asked once; one that does not (a moving
// tag) cannot be trusted from one day to the next, so it is asked again by every process
const asked = new Map();
const kept = (base, lock) => {
  if (!asked.has(base)) {
    const home = join(DATA(), "engine", lock.release, sha256(base).slice(0, 16));
    const pinned = base.includes(lock.version) || base.includes(lock.release);
    asked.set(base, (pinned ? Promise.resolve() : rm(home, { recursive: true, force: true }))
      .then(() => fromAddress(base, lock, home))
      .catch((error) => {
        asked.delete(base);
        throw error;
      }));
  }
  return asked.get(base);
};

// the engine as one source: where it was found (`a3dfm doctor` prints it), the release it is,
// and the URLs of its files. A directory is read where it lies; what a page loads from an
// address is kept for the tool. `project` says what refuses: a project that holds another
// release, or none
export async function locateEngine({ project = process.cwd() } = {}) {
  const lock = await bound();
  if (process.env.A3DFM_ENGINE_HOME) {
    const home = resolve(process.env.A3DFM_ENGINE_HOME);
    if (!hasFiles(home)) directory(home);
    if (!isRelease(home, lock)) throw new Error(other(`A3DFM_ENGINE_HOME (${home})`, lock, "point it at a directory holding the bound release"));
    return { from: "A3DFM_ENGINE_HOME", release: lock.release, project: null, ...directory(home) };
  }
  const local = inProject(project);
  // the checkout is where the plugin and the engine are made together: its build is the pair
  if (IN_BUILD) return { from: "the release build in _build", release: null, project: local, wasm: builtWasm, runtime: BUILT_RUNTIME };
  if (local?.kind === "cdn") {
    // the page's own address, whatever it is: the tool runs on what the page runs on
    let failure = null;
    for (const base of local.addresses) {
      try {
        const home = await kept(base, lock);
        return { from: `${lock.release}, as its page loads it from ${base} (kept under ${home})`, release: lock.release, project: local, ...directory(home) };
      } catch (error) {
        failure ??= { base, error };
      }
    }
    const { base, error } = failure;
    const version = /a3dfm@([^/]+)/.exec(base)?.[1];
    // what the address does wrong says what is to be done: another release is changed in the
    // page, an address that serves nothing is left for the files
    const next = /other bytes/.test(error.message)
      ? `holds another release of the engine${version && version !== lock.version ? ` (a3dfm ${version})` : ""}. This plugin is bound to ${lock.release} (a3dfm ${lock.version}) and its tools run on that one and no other: a3dfm engine install --way cdn --rewrite changes the address to the bound one (${slashed(lock.cdn)}), or use the plugin that belongs to the engine the page loads`
      : `serves nothing. This plugin is bound to ${lock.release} (a3dfm ${lock.version}) and its tools run on that one and no other: a3dfm engine install --way offline brings the release in as the project's own files instead (from ${slashed(lock.github)}), or, with a directory at hand, point A3DFM_ENGINE_HOME at it`;
    throw new Error(`The address its page loads the engine from (${base}) ${next}. (${error.message})`);
  }
  if (local?.dir) {
    if (!isRelease(local.dir, lock)) throw new Error(other(local.from, lock, local.kind === "npm" ? `bring the project to it with ${npmLine(project, lock)} (a3dfm engine install runs it)` : "a3dfm engine install replaces the files with the bound release's"));
    return { from: local.from, release: lock.release, project: local, ...directory(local.dir) };
  }
  throw new Error(nothing(lock, project, local));
}

// `a3dfm engine install`: bring a project to the bound release the way the project brings the
// engine in — said with `way`, else what the project already has, else by its shape: a project
// with a package.json takes it from npm, any other gets the release's files. npm is run, a
// page's address is rewritten with `rewrite`, and the files come from a directory at hand that
// holds the release or from the release page
export async function installEngine({ project = process.cwd(), dir = null, rewrite = false, way = null } = {}) {
  const lock = await bound();
  const root = resolve(project);
  const local = inProject(root);
  const manager = packageManager(root);
  const kind = way ?? local?.kind ?? (manager ? "npm" : "offline");
  const lines = [];
  if (kind === "npm") {
    if (!manager) {
      lines.push(`this project has no package.json, so no package manager brings its dependencies in: a3dfm engine install alone puts the release's files into it, and --way cdn gives its page the lines to load the release from ${slashed(lock.cdn)}`);
      return { code: 1, lines };
    }
    if (local?.kind === "npm" && local.dir && isRelease(local.dir, lock)) {
      lines.push(`this project already holds the bound release (${local.from})`);
      return { code: 0, lines };
    }
    const args = manager.add(lock.npm);
    lines.push(`${local?.kind === "npm" && local.dir ? `${cap(local.from)} holds another release; ` : ""}${manager.name} manages this project's dependencies, so it brings the engine to the release this plugin is bound to:`);
    lines.push(`  ${manager.name} ${args.join(" ")}`);
    const bin = onPath(manager.name);
    if (!bin) {
      lines.push(`${manager.name} is not on the PATH here: run the line above, then a3dfm doctor`);
      return { code: 1, lines };
    }
    const run = spawnSync(bin, args, { cwd: root, encoding: "utf8" });
    // the tail of what it said, without the line about its log
    const said = `${run.stdout}${run.stderr}`.split("\n").map((line) => line.trimEnd()).filter((line) => line && !/complete log/i.test(line));
    if (run.status !== 0) {
      lines.push(...said.slice(-5).map((line) => `  ${line.slice(0, 240)}`));
      if (/\b404\b/.test(said.join("\n"))) lines.push(fromAddressSpec.test(lock.npm)
        ? `nothing is served at ${lock.npm} (yet): a3dfm engine install --way offline brings the release in as the project's own files instead`
        : `a3dfm@${lock.version} is not on the npm registry, so no CDN mirror of npm has it either: bring the release in from its GitHub release (a3dfm engine install --way offline) or from a CDN of the repository (--way cdn)`);
      return { code: 1, lines };
    }
    const after = inProject(root);
    if (after?.kind === "npm" && after.dir && isRelease(after.dir, lock)) {
      lines.push(`${cap(after.from)} is the bound release ${lock.release} (a3dfm ${lock.version}) now`);
      return { code: 0, lines, to: after.dir };
    }
    lines.push(`${manager.name} ran, and what it brought is not the bound release: a3dfm doctor says what is here`);
    return { code: 1, lines };
  }
  if (kind === "cdn") {
    const published = slashed(lock.cdn);
    // the address the plugin names is asked whether it serves the bound release before a page
    // is pointed at it: an address that serves nothing is no advice, and never a rewrite's target
    let serves = true;
    try {
      await kept(published, lock);
    } catch (error) {
      serves = /other bytes/.test(error.message) ? "another release" : "nothing a tool can reach";
    }
    if (local?.kind !== "cdn") {
      if (serves !== true) {
        lines.push(`the CDN address named for the ${lock.release} release, ${published}, serves ${serves}: a page cannot load the engine from it yet. a3dfm engine install --way offline brings the release in as the project's own files instead (from ${slashed(lock.github)})`);
        return { code: 1, lines };
      }
      lines.push(`a page loads the bound release ${lock.release} (a3dfm ${lock.version}) from a CDN with:`);
      lines.push(`  <script type="importmap">{ "imports": { "a3dfm": "${published}runtime.js" } }</script>`);
      lines.push(`  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm";`);
      lines.push(`  const engine = await load_agent_field("${published}engine-gc.wasm", "${published}engine.wasm");`);
      lines.push("a tool then takes the engine from the address the page names, as it takes npm's package from node_modules");
      return { code: 0, lines };
    }
    // what each address serves: the bound release, another one, or nothing a tool can reach
    const stale = new Map();
    for (const base of local.addresses) {
      if (base === published) continue;
      let state = true;
      try {
        await kept(base, lock);
      } catch (error) {
        state = /other bytes/.test(error.message) ? "another release" : "nothing a tool can reach";
      }
      if (state !== true) stale.set(base, state);
    }
    if (!stale.size) {
      lines.push(`its page already loads the bound release from ${local.addresses.join(", ")}`);
      return { code: 0, lines };
    }
    for (const [base, state] of stale) lines.push(`its page loads the engine from ${base}, which serves ${state}. This plugin is bound to ${lock.release} (a3dfm ${lock.version}); the address it is published at is ${published}`);
    // a page is turned to that address only when it serves the bound release itself; a page
    // on an address that serves nothing is turned too, when the bound one serves
    if (serves !== true) {
      lines.push(`  that address serves ${serves} itself, so the page is left as it is: a3dfm engine install --way offline brings the release in as the project's own files instead (from ${slashed(lock.github)})`);
      return { code: 1, lines };
    }
    if (!rewrite) {
      lines.push("  a3dfm engine install --way cdn --rewrite changes the address where the page says it");
      return { code: 1, lines };
    }
    for (const page of local.pages) {
      if (!stale.has(page.base)) continue;
      await writeFile(page.file, readFileSync(page.file, "utf8").split(page.base).join(published));
      lines.push(`  ${shown(root, page.file)}: ${page.base} -> ${published}`);
    }
    return { code: 0, lines };
  }
  if (!lock.github) throw new Error(`the plugin names no release page for the ${lock.release} release (plugin/engine.json)`);
  const to = dir ? resolve(dir) : local?.kind === "offline" ? local.dir : join(root, "engine");
  const held = local?.kind === "offline" ? (isRelease(to, lock) ? "the same release" : "another release") : null;
  // the files: from what is at hand — a directory A3DFM_ENGINE_HOME names, or a copy a tool
  // kept of an address — each held to the bound release; else from the release page
  const home = process.env.A3DFM_ENGINE_HOME ? resolve(process.env.A3DFM_ENGINE_HOME) : null;
  const kept_ = join(DATA(), "engine", lock.release);
  const atHand = [home, ...(existsSync(kept_) ? readdirSync(kept_).map((name) => join(kept_, name)) : [])].find((dir) => dir && hasFiles(dir) && isRelease(dir, lock));
  const from = atHand ?? await fromAddress(slashed(lock.github), lock, join(kept_, "github"));
  await mkdir(to, { recursive: true });
  for (const file of FILES) await copyFile(join(from, file), join(to, file));
  if (held) lines.push(`${shown(root, to)} held ${held}: it now holds the bound release ${lock.release} (a3dfm ${lock.version}).`);
  else {
    const here = `${relative(root, to).startsWith("..") ? slashed(to) : `./${shown(root, to)}/`}`;
    lines.push(`the bound release ${lock.release} (a3dfm ${lock.version}) is in ${shown(root, to)}. A page loads it with:`);
    lines.push(`  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "${here}runtime.js";`);
    lines.push(`  const engine = await load_agent_field("${here}engine-gc.wasm", "${here}engine.wasm");`);
  }
  return { code: 0, lines, to };
}

// `a3dfm engine forget`: drop what a tool kept of the bound release (what a page loads from an
// address, the release page's files)
export async function forgetEngine() {
  const lock = await bound();
  await rm(join(DATA(), "engine", lock.release), { recursive: true, force: true });
  return lock.release;
}

// what the project a command runs in holds of the engine, said without asking anyone: the same
// lines in `a3dfm engine` and in `a3dfm doctor`. What an address serves is said when a tool
// loads it
export function projectLines(lock, project = process.cwd()) {
  if (insidePlugin(project)) return ["project: none — this runs inside the plugin's own directory, which carries no engine"];
  const local = inProject(project);
  if (isEngineRepo(real(project)) && !local?.dir && local?.kind !== "cdn") return ["project: the engine's own repository, not built here — npm run build makes the pair a tool loads"];
  if (!local) return ["project: no engine here — a3dfm engine install puts the release's files into engine/, or with --way cdn gives its page the lines to load them from a CDN"];
  if (local.kind === "npm") {
    if (local.dir) return [`project: ${local.from}, ${isRelease(local.dir, lock) ? "the bound release" : "another release — a3dfm engine install runs what brings it to the bound one"}`];
    return [`project: a package manager brings the dependencies here, and a3dfm is ${local.declared ? "declared in package.json but not installed" : "not among them"} — a3dfm engine install adds the bound release`];
  }
  if (local.kind === "cdn") return local.addresses.map((base) => `project: its page loads the engine from ${base}; a tool takes it from the same address`);
  return [`project: ${local.from}, ${isRelease(local.dir, lock) ? "the bound release" : "another release — a3dfm engine install replaces it with the bound one"}`];
}

export async function engineBytes(target = process.env.ENGINE_TARGET ?? DEFAULT_TARGET) {
  if (!ENGINE_TARGETS.includes(target)) {
    throw new Error(`unknown engine target '${target}': one of ${ENGINE_TARGETS.join(", ")}`);
  }
  const source = await locateEngine();
  const bytes = new Uint8Array(await readFile(source.wasm(target)));
  if (WebAssembly.validate(bytes)) return bytes;
  const askedFor = target !== DEFAULT_TARGET || process.env.ENGINE_TARGET;
  if (askedFor) throw new Error(`this runtime cannot run the '${target}' build of the engine`);
  console.error(`engine: this runtime has no WasmGC, so it runs the '${ENGINE_TARGETS[1]}' build`);
  return engineBytes(ENGINE_TARGETS[1]);
}
