// Which of the engine's two wasm builds a tool or a test loads, and where the engine comes
// from. The engine is a web dependency like any other — a page brings it in from npm, from a
// CDN or as files of its own — and needs no plugin. The plugin needs the engine: everything it
// explains is the engine's. It follows the engine's latest version, the one `engine.json` beside
// this file names with the SHA-256 of its three files, and runs besides on the older versions
// that file lists under `compatible` — at most WINDOW versions in all. That is the compatibility
// the user set on 2026-12-23: an engine's non-breaking changes are compatible, and a breaking one
// takes the versions before it off the list. An engine of another version is refused, and the
// refusal tells the agent that the versions are not compatible and what to upgrade — the engine,
// when it is older than the window or comes from before a breaking change; the plugin, when the
// engine is newer than the versions it knows.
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
// own, which could be another version than the one the page runs:
//   npm      a project with a package.json: the a3dfm package under node_modules, put there by
//            npm, pnpm, yarn or bun. Another version there is brought to the one the plugin
//            follows, up or down, by the tool that put it there: `a3dfm engine install` runs it —
//            unless it is newer than the plugin knows, for then it is the plugin that is behind.
//   cdn      a page imports runtime.js from an address: the tool takes the three files from
//            that same address, weighs them, and keeps them under PLUGIN_DATA for its own use.
//   offline  the three files inside the project, loaded by a page or not: read where they lie.
// What a page says it loads decides first. A project that holds an engine of a version the plugin
// does not run on is refused until it is brought to the one the plugin follows, and one that
// holds none is refused too; the answer says how `a3dfm engine install` brings it in by the way
// the project manages its dependencies. Before the project come a directory `A3DFM_ENGINE_HOME`
// names and the release build of a checkout, where the plugin and the engine are made together:
// a build is no released version, so what is asked of it is the ABI the plugin was written
// against (`checkAbi`), and an ABI that moved is refused until the plugin is brought up to it —
// the reminder a breaking change owes the agent who develops the engine with the plugin. Every
// file is weighed wherever it comes from.

import { createHash } from "node:crypto";
import { spawnSync } from "node:child_process";
import { accessSync, constants, existsSync, readFileSync, readdirSync, realpathSync } from "node:fs";
import { copyFile, mkdir, readFile, rename, rm, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { tmpdir } from "node:os";
import { basename, delimiter, dirname, join, relative, resolve, sep } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { WINDOW, compareEngine, engineVersion, fromNpm, pluginVersion } from "./versions.mjs";

export const ENGINE_TARGETS = ["wasm-gc", "wasm"];

export const DEFAULT_TARGET = "wasm-gc";

// the ways a project brings the engine in — the ways a web project brings in a dependency
export const WAYS = ["npm", "cdn", "offline"];

// how a published engine names its files: what a page imports
const PUBLISHED = { "wasm-gc": "engine-gc.wasm", wasm: "engine.wasm" };
const RUNTIME_FILE = "runtime.js";
const FILES = [RUNTIME_FILE, ...Object.values(PUBLISHED)];

// what engine.json says: the engine version the plugin follows (`version`, with the three ways it
// is had by, what its three files weigh and the Protocol and Plan it spoke when it was
// released), under `compatible` the older versions it runs on besides, and under `abi` the
// Protocol and Plan the plugin itself is written against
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

// what engine.json says, held to what it must be (compatibilityFaults): read for every question,
// for a test rewrites it between two commands
export async function bound() {
  const lock = JSON.parse(await readFile(LOCK, "utf8"));
  const wrong = compatibilityFaults(lock);
  if (wrong.length) throw new Error(`plugin/engine.json is not the compatibility it should be:\n  ${wrong.join("\n  ")}`);
  return lock;
}

// what is wrong with an engine.json, or nothing: the version the plugin follows and each older
// one under `compatible` is an engine's version with the three ways it is had by, the SHA-256 of
// its three files and the Protocol and Plan it spoke when it was released — a fact that does not
// change after that; the older ones come newest first and none twice; with the one followed they
// are at most WINDOW — a plugin runs on the last five engine versions, fewer where a breaking
// change took the versions before it off the list. And `abi`: the Protocol and Plan the plugin's
// reference and tools are written against, which a release makes the version's own
// (releaseFaults) and a checkout's breaking change moves first
export function compatibilityFaults(lock) {
  const wrong = [];
  const pair = (where, item) => (Number.isInteger(item?.protocol) && Number.isInteger(item.plan) ? [] : [`${where}: the Protocol and Plan it speaks`]);
  const record = (where, item) => {
    if (!item || typeof item !== "object") return [`${where} is not an engine version's record`];
    const found = [];
    if (!engineVersion(item.version)) found.push(`${where}: ${item.version} is not an engine's version (alpha.26.12.23)`);
    if (typeof item.npm !== "string" || typeof item.cdn !== "string" || typeof item.github !== "string") found.push(`${where}: where it is had from (npm, cdn, github)`);
    found.push(...pair(where, item));
    if (FILES.some((file) => !/^[0-9a-f]{64}$/.test(item.sha256?.[file] ?? ""))) found.push(`${where}: the SHA-256 of its three files (${FILES.join(", ")})`);
    return found;
  };
  wrong.push(...record("the engine version the plugin follows", lock));
  wrong.push(...pair("abi", lock?.abi ?? null));
  if (lock?.compatible !== undefined && !Array.isArray(lock.compatible)) wrong.push("compatible: the older engine versions the plugin runs on, a list");
  const older = Array.isArray(lock?.compatible) ? lock.compatible : [];
  older.forEach((item, index) => wrong.push(...record(`compatible[${index}]`, item)));
  if (older.length + 1 > WINDOW) wrong.push(`${older.length + 1} engine versions: a plugin runs on at most ${WINDOW}`);
  const versions = [lock?.version, ...older.map((item) => item?.version)];
  for (let index = 1; index < versions.length; index += 1) {
    if (engineVersion(versions[index]) && engineVersion(versions[index - 1]) && compareEngine(versions[index], versions[index - 1]) >= 0) {
      wrong.push(`compatible is the older versions, newest first: ${versions[index]} does not come before ${versions[index - 1]}`);
    }
  }
  return wrong;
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

// the engine versions a tool of the plugin runs on: the one it follows, then the older ones
const versionsOf = (lock) => [lock, ...(lock.compatible ?? [])];

// which of them a directory's three files are — by what they weigh — or null
const releaseOf = (dir, lock) => (hasFiles(dir) ? versionsOf(lock).find((entry) => FILES.every((file) => fileSha(join(dir, file)) === entry.sha256[file])) ?? null : null);

// what an engine that is none of the plugin's versions calls itself, where it says: the package a
// package manager installed (the version in its package.json, an engine's where it is one), else
// the source its runtime names in the notice above it — a release names its version there, a
// build of a commit its hash. Null where it says nothing
function saysVersion(dir, kind) {
  try {
    if (kind === "npm") {
      const version = JSON.parse(readFileSync(join(basename(dir) === "dist" ? dirname(dir) : dir, "package.json"), "utf8")).version;
      if (typeof version !== "string" || !version) return null;
      return fromNpm(version) ?? `a3dfm ${version}`;
    }
    const notice = readFileSync(join(dir, RUNTIME_FILE), "utf8").slice(0, 4096);
    const source = /Corresponding source: \S+\/tree\/(\S+)/.exec(notice)?.[1];
    return source ? (/^[0-9a-f]{40}$/.test(source) ? `an unreleased build (${source.slice(0, 12)})` : source) : null;
  } catch {
    return null;
  }
}

// the engine version a CDN address names (`…/a3dfm@<version>/…`), where it names one
const versionInAddress = (base) => engineVersion(/a3dfm@([^/]+)\//.exec(base)?.[1] ?? "")?.version ?? null;

// where an engine the plugin does not run on stands to it: newer than the versions it knows,
// older than the window, one of theirs by name but not by its files, or not saying
function relationOf(said, lock) {
  if (!said || !engineVersion(said)) return "unknown";
  if (versionsOf(lock).some((entry) => entry.version === said)) return "altered";
  return compareEngine(said, lock.version) > 0 ? "newer" : "older";
}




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


// the plugin's own version as its manifest says it, for a message that names both sides
const PLUGIN_SAYS = readFile(new URL("../plugin.json", import.meta.url), "utf8").then((text) => JSON.parse(text).version, () => "this plugin");

// the engine versions a tool runs on, as a sentence
function runsOn(lock) {
  const older = (lock.compatible ?? []).map((entry) => entry.version);
  return `This plugin follows engine ${lock.version} and runs on it${older.length ? ` and on the older ${older.join(", ")}` : ""} — ${1 + older.length} of at most ${WINDOW} engine versions`;
}

// an engine that is none of the versions a plugin runs on, as a message names it by what it calls
// itself (saysVersion): a version, an unreleased build, another name, or nothing
function callsItself(said) {
  if (!said) return "an engine this plugin does not run on";
  if (engineVersion(said)) return `engine ${said}, which this plugin does not run on`;
  return said.startsWith("an unreleased build") ? said : `an engine that calls itself ${said}`;
}

// what a project holds that is not the engine version the plugin follows, for a line that goes
// on to say what became of it: an older version it runs on, files that carry the name of one of
// its versions without being its files, or an engine it does not run on
const notFollowed = (entry, said, lock) => entry ? `engine ${entry.version}, an older version this plugin runs on` : versionsOf(lock).some((item) => item.version === said) ? `files that say engine ${said} but are not its files` : callsItself(said);

// why a tool refuses an engine the plugin does not run on, and what to upgrade. `said` is what
// the engine calls itself (saysVersion) and `relation` where it stands (relationOf); `how` is the
// way to bring this project's engine to the version the plugin follows
function incompatible(lock, plugin, where, said, relation, how) {
  const named = !said ? "an engine that is none of the engine versions this plugin runs on" : said.startsWith("an unreleased build") ? said : said.startsWith("a3dfm ") ? `an engine that calls itself ${said}` : `the engine ${said}`;
  const why = {
    newer: "it is newer than the engine versions this plugin knows",
    older: "it is older than the engine versions this plugin runs on, or comes from before a breaking change of the engine",
    altered: "its files are not that version's: it was changed after it was built, or built from another source",
    unknown: "it is not among the engine versions this plugin runs on",
  }[relation];
  const upgrade = relation === "newer" ? "update the plugin: its release for that engine version runs on it, and the engine here is not downgraded" : `upgrade the engine: ${how}`;
  return `${cap(where)} holds ${named}, which is not compatible with this plugin (${plugin}): ${why}. ${runsOn(lock)}. ${upgrade}; or use the plugin release that belongs to the engine this project has.`;
}

// why a tool refuses a project that holds no engine, and the one thing that brings it: the
// way this project manages its dependencies
function nothing(lock, project, local) {
  const held = "point A3DFM_ENGINE_HOME at a directory holding the three files of an engine version this plugin runs on";
  const follows = runsOn(lock);
  if (insidePlugin(project)) return `no project here: this runs inside the plugin's own directory, which carries no engine. Run the command in a project, or ${held} (${FILES.join(", ")}). ${follows}. a3dfm engine install, run in a project, brings it in the way that project manages its dependencies`;
  if (isEngineRepo(real(project))) return `this is the engine's own repository, and its build is not here: the plugin and the engine are made together, so \`npm run build\` makes the pair a tool loads (the release build under _build); or ${held} (${FILES.join(", ")}). ${follows}`;
  if (local?.kind === "npm") return `${local.declared ? "the a3dfm package is declared in package.json but not installed here" : "this project's package.json holds no a3dfm"}. ${follows}. a3dfm engine install runs \`${npmLine(project, lock)}\` — its dependencies are its package manager's to bring — then a3dfm doctor; offline, ${held} (${FILES.join(", ")})`;
  return `this project holds no engine. ${follows}. a3dfm engine install puts the files of engine ${lock.version} from ${slashed(lock.github)} into engine/ (or, with --way cdn, gives its page the lines to load them from ${slashed(lock.cdn)}); offline, ${held} (${FILES.join(", ")})`;
}

// the engine's three files from one address. An address that names an engine version (`entry`,
// that version's record) has its files held to the SHA-256 the record carries: kept whole under
// `home` (a `.part` file renamed into place) and asked for only when a file is missing or is no
// longer the version's. An address that names none (`entry` null) is kept as it came and judged
// afterwards by what it weighs. An address that serves other bytes than the version's, or answers
// with a status, is refused at once; a network that fails is tried once more, for it comes and
// goes. The address is never swapped for another: it is the one the page loads or the one the
// package names
async function fromAddress(base, entry, home) {
  const weighs = (file) => existsSync(join(home, file)) && (!entry || fileSha(join(home, file)) === entry.sha256[file]);
  const said = [];
  for (const file of FILES.filter((file) => !weighs(file))) {
    const url = new URL(file, base).href;
    for (const attempt of [1, 2]) {
      try {
        const response = await fetch(url, { signal: AbortSignal.timeout(120_000) });
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        const bytes = new Uint8Array(await response.arrayBuffer());
        const digest = sha256(bytes);
        if (entry && digest !== entry.sha256[file]) throw new Error(`other bytes than the version's (SHA-256 ${digest.slice(0, 12)}…)`);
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
// process runs. An address that names a version is asked once; one that does not (a moving tag)
// cannot be trusted from one day to the next, so it is asked again by every process. `entry` is
// the version the address is held to, or null where it names none: what it serves is then kept
// as it came and told by what it weighs
const asked = new Map();
const kept = (base, lock, entry) => {
  if (!asked.has(base)) {
    const home = join(DATA(), "engine", entry?.version ?? "unversioned", sha256(base).slice(0, 16));
    const pinned = entry && base.includes(entry.version);
    asked.set(base, (pinned ? Promise.resolve() : rm(home, { recursive: true, force: true }))
      .then(() => fromAddress(base, entry, home))
      .catch((error) => {
        asked.delete(base);
        throw error;
      }));
  }
  return asked.get(base);
};

// the engine as one source: where it was found (`a3dfm doctor` prints it), the engine version it
// is, and the URLs of its files. A directory is read where it lies; what a page loads from an
// address is kept for the tool. `project` says what refuses: a project that holds an engine of a
// version the plugin does not run on, or none
export async function locateEngine({ project = process.cwd() } = {}) {
  const lock = await bound();
  if (process.env.A3DFM_ENGINE_HOME) {
    const home = resolve(process.env.A3DFM_ENGINE_HOME);
    if (!hasFiles(home)) directory(home);
    const entry = releaseOf(home, lock);
    if (!entry) {
      const said = saysVersion(home);
      throw new Error(incompatible(lock, await PLUGIN_SAYS, `A3DFM_ENGINE_HOME (${home})`, said, relationOf(said, lock), `point it at a directory holding the three files of one of them (${FILES.join(", ")})`));
    }
    return { from: "A3DFM_ENGINE_HOME", release: entry.version, project: null, ...directory(home) };
  }
  const local = inProject(project);
  // the checkout is where the plugin and the engine are made together: its build is the pair,
  // and checkAbi is what is asked of it once it is loaded
  if (IN_BUILD) return { from: "the release build in _build", release: null, project: local, wasm: builtWasm, runtime: BUILT_RUNTIME };
  if (local?.kind === "cdn") {
    // the page's own address, whatever it is: the tool runs on what the page runs on
    let failure = null;
    for (const base of local.addresses) {
      // an address that names an engine version is judged by the name before anything is asked
      // of it: one the plugin does not run on is refused as what it names
      const named = versionInAddress(base);
      const entry = named ? versionsOf(lock).find((item) => item.version === named) ?? false : null;
      if (entry === false) {
        failure ??= { base, error: new Error(incompatible(lock, await PLUGIN_SAYS, `the address its page loads the engine from (${base})`, named, relationOf(named, lock), `a3dfm engine install --way cdn --rewrite turns the page to the version this plugin follows (${slashed(lock.cdn)})`)), incompatible: true };
        continue;
      }
      try {
        const home = await kept(base, lock, entry);
        const found = releaseOf(home, lock);
        if (!found) throw new Error("other bytes than any engine version this plugin runs on");
        return { from: `${found.version}, as its page loads it from ${base} (kept under ${home})`, release: found.version, project: local, ...directory(home) };
      } catch (error) {
        failure ??= { base, error, other: /other bytes/.test(error.message) };
      }
    }
    const { base, error } = failure;
    if (/^The address its page loads/.test(error.message)) throw error;
    const turn = `a3dfm engine install --way cdn --rewrite turns the page to the version this plugin follows (${slashed(lock.cdn)})`;
    const heldAsBefore = `point A3DFM_ENGINE_HOME at a directory holding the three files of an engine version this plugin runs on (${FILES.join(", ")})`;
    const next = failure.other
      ? incompatible(lock, await PLUGIN_SAYS, `the address its page loads the engine from (${base})`, saysVersion(join(DATA(), "engine", "unversioned", sha256(base).slice(0, 16))), "unknown", turn)
      : `serves nothing. ${runsOn(lock)}. a3dfm engine install --way offline brings it in as the project's own files instead (from ${slashed(lock.github)}), or, with a directory at hand, ${heldAsBefore}`;
    throw new Error(`The address its page loads the engine from (${base}) ${next}. (${error.message})`);
  }
  if (local?.dir) {
    const entry = releaseOf(local.dir, lock);
    if (entry) return { from: local.from, release: entry.version, project: local, ...directory(local.dir) };
    const said = saysVersion(local.dir, local.kind);
    throw new Error(incompatible(lock, await PLUGIN_SAYS, local.from, said, relationOf(said, lock), local.kind === "npm" ? `\`${npmLine(project, lock)}\` brings it to ${lock.version} (a3dfm engine install runs it)` : `a3dfm engine install replaces the files with ${lock.version}'s`));
  }
  throw new Error(nothing(lock, project, local));
}

// a checkout's build against the plugin. The build is no released version, so what is asked of
// it is the ABI the plugin's reference and tools are written against — `abi` in engine.json,
// which a release makes the Protocol and Plan of the engine version it follows. An ABI that moved
// takes what the plugin says of the engine with it, so no tool runs until the plugin is brought
// up: the reminder a breaking upgrade owes the agent who develops the engine with the plugin (the
// user, 2026-12-23). A released version is not asked, for it is judged by the list engine.json
// is. Says what is wrong, or null
export async function checkAbi(engine, source, { lock = null } = {}) {
  if (source?.from !== "the release build in _build") return null;
  const held = lock ?? await bound();
  const protocol = engine.exports.protocol_version();
  const plan = engine.exports.plan_version();
  if (protocol === held.abi.protocol && plan === held.abi.plan) return null;
  return `the engine built here speaks Protocol ${protocol} / Plan ${plan}, and this plugin was written against Protocol ${held.abi.protocol} / Plan ${held.abi.plan} (plugin/engine.json, abi, for engine ${held.version}): the engine's ABI moved, and what this plugin's reference and tools say of the engine may no longer hold — the engine built here and this plugin are not compatible. Bring the plugin up to the engine before you author with it: write the Protocol and Plan it speaks now into plugin/engine.json (abi), then \`npm run llms\` for the reference the tools explain; or check out the engine version this plugin follows (${held.version}).`;
}

// what is wrong with an engine.json as a release of the plugin wears it — the tag it is released
// under names the engine version the plugin follows — or nothing: a release is written against
// the engine version it follows, so `abi` is that version's own Protocol and Plan (in a checkout
// between two engine versions it may be ahead: a breaking change moves it first)
export function releaseFaults(lock, tag) {
  const wrong = [];
  const version = pluginVersion(tag);
  if (!version) return [`${tag} is not a plugin's version (${lock.version}.ver1): the engine version it follows, a dot, ver and its iteration`];
  if (version.engine !== lock.version) wrong.push(`the plugin follows engine ${lock.version}, and this release's name says engine ${version.engine}`);
  if (lock.abi?.protocol !== lock.protocol || lock.abi?.plan !== lock.plan) wrong.push(`the plugin is written against Protocol ${lock.abi?.protocol} / Plan ${lock.abi?.plan} (abi), and the engine version it follows speaks Protocol ${lock.protocol} / Plan ${lock.plan}: a release is written against the engine version it follows, so the engine version this checkout built is not released yet, or abi was not brought back`);
  return wrong;
}



// what an address the page loads the engine from serves that is not the version the plugin
// follows: the engine version its name says, where it says one, else what the files it served
// call themselves
const servedAs = (base, state) => (state === "older" || state === "newer" ? versionInAddress(base) : saysVersion(join(DATA(), "engine", "unversioned", sha256(base).slice(0, 16))));

// `a3dfm engine install`: bring a project to the engine version the plugin follows, the way the
// project brings the engine in — said with `way`, else what the project already has, else by its
// shape: a project with a package.json takes it from npm, any other gets the version's files. A
// project on an older version is brought up, one the plugin runs on as well as one it does not;
// one on an engine newer than the plugin knows is left alone and told why, for there it is the
// plugin that is behind. npm is run, a page's address is rewritten with `rewrite`, and the files
// come from a directory at hand that holds the version or from the release page
export async function installEngine({ project = process.cwd(), dir = null, rewrite = false, way = null } = {}) {
  const lock = await bound();
  const plugin = await PLUGIN_SAYS;
  const root = resolve(project);
  const local = inProject(root);
  const manager = packageManager(root);
  const kind = way ?? local?.kind ?? (manager ? "npm" : "offline");
  const lines = [];
  // what the project holds, where it holds the engine's files: the version the plugin follows, an
  // older one it runs on, or one it does not — the last with what it calls itself
  const entry = local?.dir ? releaseOf(local.dir, lock) : null;
  const said = local?.dir ? saysVersion(local.dir, local.kind) : null;
  // an engine newer than the plugin knows is never replaced: it is the plugin that is out of date
  const newer = () => {
    lines.push(incompatible(lock, plugin, local.from, said, "newer", ""));
    return { code: 1, lines };
  };
  if (kind === "npm") {
    if (!manager) {
      lines.push(`this project has no package.json, so no package manager brings its dependencies in: a3dfm engine install alone puts the files of the engine version this plugin follows into it, and --way cdn gives its page the lines to load them from ${slashed(lock.cdn)}`);
      return { code: 1, lines };
    }
    if (local?.kind === "npm" && local.dir) {
      if (entry?.version === lock.version) {
        lines.push(`this project already holds engine ${lock.version}, the version this plugin follows (${local.from})`);
        return { code: 0, lines };
      }
      if (relationOf(said, lock) === "newer") return newer();
      lines.push(`${cap(local.from)} holds ${notFollowed(entry, said, lock)}; the version this plugin follows is ${lock.version}, and ${manager.name} manages this project's dependencies, so it brings the engine to it:`);
    } else {
      lines.push(`${manager.name} manages this project's dependencies, so it brings the engine to the version this plugin follows:`);
    }
    const args = manager.add(lock.npm);
    lines.push(`  ${manager.name} ${args.join(" ")}`);
    const bin = onPath(manager.name);
    if (!bin) {
      lines.push(`${manager.name} is not on the PATH here: run the line above, then a3dfm doctor`);
      return { code: 1, lines };
    }
    const run = spawnSync(bin, args, { cwd: root, encoding: "utf8" });
    // the tail of what it said, without the line about its log
    const saidByNpm = `${run.stdout}${run.stderr}`.split("\n").map((line) => line.trimEnd()).filter((line) => line && !/complete log/i.test(line));
    if (run.status !== 0) {
      lines.push(...saidByNpm.slice(-5).map((line) => `  ${line.slice(0, 240)}`));
      if (/\b404\b/.test(saidByNpm.join("\n"))) lines.push(fromAddressSpec.test(lock.npm)
        ? `nothing is served at ${lock.npm} (yet): a3dfm engine install --way offline brings the engine in as the project's own files instead`
        : `${lock.npm} is not on the npm registry, so no CDN mirror of npm has it either: bring the engine in from its release page (a3dfm engine install --way offline) or from a CDN of the repository (--way cdn)`);
      return { code: 1, lines };
    }
    const after = inProject(root);
    if (after?.kind === "npm" && after.dir && releaseOf(after.dir, lock)?.version === lock.version) {
      lines.push(`${cap(after.from)} is engine ${lock.version}, the version this plugin follows, now`);
      return { code: 0, lines, to: after.dir };
    }
    lines.push(`${manager.name} ran, and what it brought is not engine ${lock.version}, the version this plugin follows: a3dfm doctor says what is here`);
    return { code: 1, lines };
  }
  if (kind === "cdn") {
    const published = slashed(lock.cdn);
    // the address the plugin names for the version it follows is asked whether it serves it
    // before a page is pointed at it: an address that serves nothing is no advice
    let serves = true;
    try {
      await kept(published, lock, lock);
    } catch (error) {
      serves = /other bytes/.test(error.message) ? "another engine" : "nothing a tool can reach";
    }
    if (local?.kind !== "cdn") {
      if (serves !== true) {
        lines.push(`the address named for engine ${lock.version}, ${published}, serves ${serves}: a page cannot load the engine from it yet. a3dfm engine install --way offline brings it in as the project's own files instead (from ${slashed(lock.github)})`);
        return { code: 1, lines };
      }
      lines.push(`a page loads engine ${lock.version}, the version this plugin follows, from a CDN with:`);
      lines.push(`  <script type="importmap">{ "imports": { "a3dfm": "${published}runtime.js" } }</script>`);
      lines.push(`  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm";`);
      lines.push(`  const engine = await load_agent_field("${published}engine-gc.wasm", "${published}engine.wasm");`);
      lines.push("a tool then takes the engine from the address the page names, as it takes npm's package from node_modules");
      return { code: 0, lines };
    }
    // what each of the page's addresses serves, the published one apart: an older version the
    // plugin runs on, one it does not, a newer one, other bytes, or nothing a tool can reach
    const stale = new Map();
    for (const base of local.addresses) {
      if (base === published) continue;
      const named = versionInAddress(base);
      const known = named ? versionsOf(lock).find((item) => item.version === named) ?? false : null;
      if (known === false) {
        stale.set(base, relationOf(named, lock));
        continue;
      }
      let state = true;
      try {
        const found = releaseOf(await kept(base, lock, known), lock);
        if (!found) state = "altered";
        else if (found.version !== lock.version) state = "compatible";
      } catch (error) {
        state = /other bytes/.test(error.message) ? "altered" : "nothing a tool can reach";
      }
      if (state !== true) stale.set(base, state);
    }
    if (!stale.size) {
      lines.push(`its page already loads engine ${lock.version}, the version this plugin follows, from ${local.addresses.join(", ")}`);
      return { code: 0, lines };
    }
    for (const [base, state] of stale) {
      const where = `the address its page loads the engine from (${base})`;
      lines.push(state === "compatible"
        ? `${cap(where)} serves an older engine version this plugin runs on; the version it follows is ${lock.version}, published at ${published}`
        : state === "nothing a tool can reach" || state === "altered"
          ? `${cap(where)} ${state === "altered" ? "serves an engine that is none of the versions this plugin runs on" : "serves nothing a tool can reach itself"}. ${runsOn(lock)}; the version it follows is published at ${published}`
          : incompatible(lock, plugin, where, servedAs(base, state), state, `a3dfm engine install --way cdn --rewrite turns the page to the version this plugin follows (${published})`));
    }
    if ([...stale.values()].includes("newer")) {
      lines.push("  the page is left as it is: an engine newer than this plugin knows is not turned back");
      return { code: 1, lines };
    }
    if (serves !== true) {
      lines.push(`  the address the plugin follows, ${published}, serves ${serves} itself, so the page is left as it is: a3dfm engine install --way offline brings the engine in as the project's own files instead (from ${slashed(lock.github)})`);
      return { code: [...stale.values()].every((state) => state === "compatible") ? 0 : 1, lines };
    }
    if (!rewrite) {
      lines.push([...stale.values()].every((state) => state === "compatible")
        ? "  a3dfm engine install --way cdn --rewrite turns the page to the version this plugin follows"
        : "  a3dfm engine install --way cdn --rewrite changes the address where the page says it");
      return { code: [...stale.values()].every((state) => state === "compatible") ? 0 : 1, lines };
    }
    for (const page of local.pages) {
      if (!stale.has(page.base)) continue;
      await writeFile(page.file, readFileSync(page.file, "utf8").split(page.base).join(published));
      lines.push(`  ${shown(root, page.file)}: ${page.base} -> ${published}`);
    }
    return { code: 0, lines };
  }
  if (!lock.github) throw new Error(`the plugin names no release page for engine ${lock.version} (plugin/engine.json)`);
  if (local?.kind === "offline" && relationOf(said, lock) === "newer") return newer();
  const to = dir ? resolve(dir) : local?.kind === "offline" ? local.dir : join(root, "engine");
  // the files: from what is at hand — a directory A3DFM_ENGINE_HOME names, or a copy a tool
  // kept of an address — each held to the version it follows; else from the release page
  const home = process.env.A3DFM_ENGINE_HOME ? resolve(process.env.A3DFM_ENGINE_HOME) : null;
  const kept_ = join(DATA(), "engine", lock.version);
  const atHand = [home, ...(existsSync(kept_) ? readdirSync(kept_).map((name) => join(kept_, name)) : [])].find((candidate) => candidate && hasFiles(candidate) && releaseOf(candidate, lock)?.version === lock.version);
  const from = atHand ?? await fromAddress(slashed(lock.github), lock, join(kept_, "github"));
  await mkdir(to, { recursive: true });
  for (const file of FILES) await copyFile(join(from, file), join(to, file));
  const here = `${relative(root, to).startsWith("..") ? slashed(to) : `./${shown(root, to)}/`}`;
  if (local?.kind === "offline") {
    lines.push(entry?.version === lock.version
      ? `${shown(root, to)} already holds engine ${lock.version}, the version this plugin follows.`
      : `${shown(root, to)} held ${notFollowed(entry, said, lock)}: it now holds engine ${lock.version}, the version this plugin follows.`);
  } else {
    lines.push(`engine ${lock.version}, the version this plugin follows, is in ${here}. A page loads it with:`);
    lines.push(`  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "${here}runtime.js";`);
    lines.push(`  const engine = await load_agent_field("${here}engine-gc.wasm", "${here}engine.wasm");`);
  }
  return { code: 0, lines, to };
}



// `a3dfm engine forget`: drop what a tool kept of the engine versions it runs on (what a page
// loads from an address, the release page's files)
export async function forgetEngine() {
  const lock = await bound();
  for (const entry of [...versionsOf(lock).map((item) => item.version), "unversioned"]) await rm(join(DATA(), "engine", entry), { recursive: true, force: true });
  return lock.version;
}




// what the project a command runs in holds of the engine, said without asking anyone: the same
// lines in `a3dfm engine` and in `a3dfm doctor`. What an address serves is said when a tool
// loads it
export function projectLines(lock, project = process.cwd()) {
  if (insidePlugin(project)) return ["project: none — this runs inside the plugin's own directory, which carries no engine"];
  const local = inProject(project);
  if (isEngineRepo(real(project)) && !local?.dir && local?.kind !== "cdn") return ["project: the engine's own repository, not built here — npm run build makes the pair a tool loads"];
  if (!local) return [`project: no engine here — a3dfm engine install puts the files of engine ${lock.version}, the version this plugin follows, into engine/, or with --way cdn gives its page the lines to load them from a CDN`];
  const held = (dir, kind, from) => {
    const entry = releaseOf(dir, lock);
    if (entry) return `project: ${from}, engine ${entry.version}${entry.version === lock.version ? " — the version this plugin follows" : " — an older version this plugin runs on"}`;
    return `project: ${from}, ${notFollowed(entry, saysVersion(dir, kind), lock)} — not compatible with this plugin; a3dfm engine install ${kind === "npm" ? "runs what brings the engine to the version this plugin follows" : "replaces it with the version this plugin follows"}`;
  };
  if (local.kind === "npm") {
    if (local.dir) return [held(local.dir, "npm", local.from)];
    return [`project: a package manager brings the dependencies here, and a3dfm is ${local.declared ? "declared in package.json but not installed" : "not among them"} — a3dfm engine install adds the engine version this plugin follows`];
  }
  if (local.kind === "cdn") return local.addresses.map((base) => `project: its page loads the engine from ${base}; a tool takes it from the same address`);
  return [held(local.dir, "offline", local.from)];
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
