import test, { after } from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { createServer } from "node:http";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, renameSync, rmSync, statSync, writeFileSync, copyFileSync, cpSync } from "node:fs";
import { basename, delimiter, dirname, join, relative, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { publish } from "../scripts/dev/copy-wasm.mjs";
import { pack, releaseFaults, releaseName, ZIPPED_IN } from "../scripts/dev/pack.mjs";
import { DIST_FILES, checkDist, stageDist } from "../scripts/dev/dist.mjs";
import { quickstart, quickstartPage } from "../scripts/dev/quickstart.mjs";
import { TOOL_LIST } from "../plugin/lib/mcp.mjs";
import { checkAbi, compatibilityFaults } from "../plugin/lib/engine.mjs";
import { exit } from "../plugin/lib/exit.mjs";
import { addresses, compareEngine, engineVersion, fromNpm, midnight, npmVersion, pluginVersion } from "../plugin/lib/versions.mjs";
import { MCP_MODERN, bytes, mcpClient } from "./helpers.mjs";

// The agent plugin (plugin/): that it is one an Agent Plugins client can load, that the package
// scripts/dev/pack.mjs writes is what the commit holds, and that the plugin as unpacked anywhere
// — with no checkout and no build beside it — works the way it says. The plugin follows one
// engine version (plugin/engine.json) and runs on at most the four before it: a tool takes the
// engine from where the project has it, the way the project manages its dependencies — npm's
// package, the address its page loads, its own files; a project on an older version is brought
// to the one the plugin follows by that same way, one on a version outside the window is refused
// with what to upgrade, and a project with none is told it. The packages are made under tmp/,
// and every command here runs an unpacked copy of the plugin with only what a plugin client
// gives a subprocess.
const PLUGIN = realpathSync("plugin");
const quoted = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const ENGINE = ["engine-gc.wasm", "engine.wasm", "runtime.js"];
const sha256 = (path) => createHash("sha256").update(readFileSync(path)).digest("hex");
const read = (file) => readFileSync(join(PLUGIN, file), "utf8");
// the engine version the plugin follows (engine.json), which is the engine's tag too — the tag
// is the version — and the plugin's own version (plugin.json): the engine version it follows
// with its iteration after it, moving with every release of the plugin (the user, 2026-12-23).
// A new engine version changes engine.json, and what these tests expect of it follows: what an
// npm project installs is the version's archive on GitHub, the tag that carries dist/
const LOCK = JSON.parse(read("engine.json"));
const VERSION = LOCK.version;
const PLUGIN_VERSION = JSON.parse(read("plugin.json")).version;
const ARCHIVE = LOCK.npm;
// three other engine versions around the followed one's date: one a plugin runs on besides the
// version it follows, one older than its window, one newer than the versions it knows
const daysFrom = (days) => {
  const { stage, year, month, day } = engineVersion(VERSION);
  const date = new Date(Date.UTC(2000 + year, month - 1, day + days));
  return `${stage}.${String(date.getUTCFullYear()).slice(2)}.${date.getUTCMonth() + 1}.${date.getUTCDate()}`;
};
const OLDER = daysFrom(-3);
const BEFORE = daysFrom(-30);
const NEWER = daysFrom(3);
const made = [];
const scratch = (name) => {
  mkdirSync("tmp", { recursive: true });
  const dir = resolve(mkdtempSync(join("tmp", name)));
  made.push(dir);
  return dir;
};
after(() => { for (const dir of made) rmSync(dir, { recursive: true, force: true }); });

function filesUnder(directory, prefix = "") {
  const found = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    if (entry.isDirectory()) found.push(...filesUnder(join(directory, entry.name), `${prefix}${entry.name}/`));
    else found.push(`${prefix}${entry.name}`);
  }
  return found.sort();
}

// the tree as the pack judges it: a tracked file that differs from HEAD
const trackedChanges = () => spawnSync("git", ["status", "--porcelain", "--untracked-files=no"], { encoding: "utf8" }).stdout.trim();
// judged where git sees the tree as its own: a copy of it kept inside another repository (a
// scratch mirror) is ignored by that one, and an untracked file there is invisible to git
const own = () => spawnSync("git", ["rev-parse", "--show-toplevel"], { encoding: "utf8" }).stdout.trim() === realpathSync.native(process.cwd());

// the frontmatter of a SKILL.md as the Agent Skills specification reads it: top-level fields,
// a nested mapping kept as the lines under its key
function skill(dir) {
  const text = readFileSync(join(PLUGIN, "skills", dir, "SKILL.md"), "utf8");
  const [, head, body] = /^---\n([\s\S]*?)\n---\n([\s\S]*)$/.exec(text) ?? [];
  assert.ok(head !== undefined, `${dir}/SKILL.md starts with YAML frontmatter`);
  const fields = {};
  let current = null;
  for (const line of head.split("\n")) {
    const top = /^([A-Za-z-]+):(.*)$/.exec(line);
    if (top) {
      current = top[1];
      fields[current] = top[2].trim();
    } else if (/^\s+/.test(line) && current) fields[current] += `\n${line}`;
    else assert.fail(`${dir}/SKILL.md: a frontmatter line that is neither a field nor nested in one: ${line}`);
  }
  return { fields, body };
}

test("plugin/ is an Agent Plugins 1.1.0 plugin a client can load from the directory", () => {
  const manifest = JSON.parse(read("plugin.json"));
  const pkg = JSON.parse(readFileSync("package.json", "utf8"));
  // the manifest is closed: what it names is what 1.1.0 knows, and the plugin is this project's
  assert.equal(manifest.$schema, "https://agent-plugins.org/schemas/1.1.0/plugin.schema.json");
  const known = ["$schema", "name", "version", "displayName", "description", "author", "homepage", "repository", "license", "privacyPolicyUrl", "termsOfServiceUrl", "keywords", "extensions"];
  for (const key of Object.keys(manifest)) assert.ok(known.includes(key), `plugin.json: ${key}`);
  assert.ok(manifest.name.length >= 1 && manifest.name.length <= 64);
  assert.match(manifest.name, /^[a-z0-9]/);
  assert.doesNotMatch(manifest.name, /[^a-z0-9.-]|--|\.\.|[.-]$/);
  // the version is the plugin's own: the engine version it follows with its iteration after it
  // (alpha.26.12.23.ver1), and what package.json says is that engine version in npm's spelling
  // (0.0.0-alpha.26.12.23) — two lines that are not one number, and the plugin's moves with
  // every release of the plugin (the user, 2026-12-23)
  assert.equal(manifest.version, PLUGIN_VERSION);
  assert.equal(pluginVersion(manifest.version)?.engine, fromNpm(pkg.version), "the plugin's version names the engine version the engine's package.json names");
  assert.ok(pluginVersion(manifest.version)?.iteration >= 1);
  assert.equal(manifest.license, pkg.license);
  for (const key of Object.keys(manifest.author)) assert.ok(["name", "email", "url"].includes(key));
  assert.equal(typeof manifest.description, "string");
  // the MCP server is the plugin's own executable, named the way a bundled one must be
  const mcp = JSON.parse(read("mcp.json"));
  assert.deepEqual(Object.keys(mcp).sort(), ["$schema", "mcpServers"]);
  assert.equal(mcp.$schema, manifest.$schema.replace("plugin.schema", "mcp.schema"));
  const server = mcp.mcpServers[manifest.name];
  assert.equal(server.type, "stdio");
  assert.match(server.command, /^\.\/bin\/[a-z0-9.-]+$/);
  for (const key of Object.keys(server)) assert.ok(["type", "command", "args", "env", "cwd", "extensions"].includes(key), `mcp.json: ${key}`);
  for (const value of server.args ?? []) assert.equal(typeof value, "string");
  for (const [key, value] of Object.entries(server.env ?? {})) {
    assert.equal(typeof value, "string");
    assert.ok(!["PLUGIN_ROOT", "PLUGIN_DATA"].includes(key), `${key} is the client's to set`);
  }
  const bin = resolve(PLUGIN, server.command);
  assert.ok(bin.startsWith(`${PLUGIN}/`), "the command stays inside the plugin");
  assert.ok(existsSync(bin), `${server.command} is there`);
  assert.ok(statSync(bin).mode & 0o111, `${server.command} is executable`);
  assert.deepEqual(server.args, ["mcp"]);
  if (own()) assert.match(spawnSync("git", ["ls-files", "-s", "--", "plugin/bin/a3dfm.mjs"], { encoding: "utf8" }).stdout, /^100755 /, "git keeps the executable bit");
  // the hooks, when the plugin has them: the same version, the same executable, the events there are
  if (existsSync(join(PLUGIN, "hooks.json"))) {
    const hooks = JSON.parse(read("hooks.json"));
    assert.deepEqual(Object.keys(hooks).sort(), ["$schema", "hooks"]);
    assert.equal(hooks.$schema, manifest.$schema.replace("plugin.schema", "hooks.schema"));
    for (const [event, handlers] of Object.entries(hooks.hooks)) {
      assert.ok(["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Stop"].includes(event), event);
      assert.ok(handlers.length > 0, event);
      for (const handler of handlers) {
        assert.deepEqual(Object.keys(handler).sort(), ["args", "command"]);
        assert.equal(handler.command, server.command);
        assert.deepEqual(handler.args, ["hook"]);
      }
    }
  }
  // the thin manifests for the clients of the other family say the same thing about the plugin
  const compat = JSON.parse(read(".claude-plugin/plugin.json"));
  assert.equal(compat.name, manifest.name);
  assert.equal(compat.version, manifest.version);
  assert.equal(compat.license, manifest.license);
  assert.equal(compat.skills, "./skills");
  assert.equal(compat.mcpServers, ".mcp.json");
  const shim = JSON.parse(read(".mcp.json"));
  assert.deepEqual(Object.keys(shim.mcpServers), [manifest.name]);
  assert.equal(shim.mcpServers[manifest.name].command, "node");
  assert.ok(shim.mcpServers[manifest.name].args.includes("${CLAUDE_PLUGIN_ROOT}/bin/a3dfm.mjs"));
  if (compat.hooks) assert.ok(existsSync(join(PLUGIN, compat.hooks)), compat.hooks);
  // every skill is found by its directory and is valid Agent Skills: its name is the
  // directory's, its fields are the specification's, and its body is one a model loads whole
  const dirs = readdirSync(join(PLUGIN, "skills")).filter((dir) => existsSync(join(PLUGIN, "skills", dir, "SKILL.md")));
  assert.ok(dirs.includes("a3dfm-scene-authoring"));
  for (const dir of dirs) {
    const { fields, body } = skill(dir);
    assert.deepEqual(Object.keys(fields).filter((key) => !["name", "description", "license", "compatibility", "metadata", "allowed-tools"].includes(key)), [], `${dir}: unknown frontmatter`);
    assert.equal(fields.name, dir, `${dir}: the name is the directory's`);
    assert.match(fields.name, /^[a-z0-9]+(-[a-z0-9]+)*$/);
    assert.ok(fields.name.length <= 64);
    assert.ok(fields.description?.length >= 1 && fields.description.length <= 1024, `${dir}: description`);
    if (fields.compatibility !== undefined) assert.ok(fields.compatibility.length >= 1 && fields.compatibility.length <= 500, `${dir}: compatibility`);
    assert.ok(body.split("\n").length < 500, `${dir}: the body is under 500 lines`);
    // the frontmatter is YAML and a client parses it strictly: an unquoted plain scalar holds
    // neither a colon with a space (a second mapping) nor a hash with a space before it (a comment)
    for (const [key, value] of Object.entries(fields)) {
      if (key === "metadata") continue;
      assert.doesNotMatch(value, /: | #/, `${dir}: ${key} reads as YAML`);
    }
  }
  // the plugin imports nothing from outside itself: every relative import of its modules
  // resolves to a file under plugin/
  for (const file of filesUnder(PLUGIN).filter((name) => name.endsWith(".mjs"))) {
    // line comments are not imports: a header may show one
    const text = readFileSync(join(PLUGIN, file), "utf8").replace(/^\s*\/\/.*$/gm, "");
    for (const match of text.matchAll(/(?:from\s+|import\s*\(?\s*)["'](\.{1,2}\/[^"']+)["']/g)) {
      const target = resolve(dirname(join(PLUGIN, file)), match[1]);
      assert.ok(target.startsWith(`${PLUGIN}/`), `${file} imports ${match[1]}`);
      assert.ok(existsSync(target), `${file} imports ${match[1]}, which is not there`);
    }
  }
  // the plugin is guidance and tools and nothing else: no engine, no licence files, no
  // documents of the repository travel with it
  const carried = filesUnder(PLUGIN);
  assert.deepEqual(carried.filter((file) => file.endsWith(".wasm") || file.endsWith("/runtime.js") || /^(LICENSE|NOTICE|licenses|docs)(\/|$)/.test(file) || file.includes("/_build/") || file.includes("/node_modules/")), []);
  // it follows one engine version instead: its name — which is the tag, a version having one
  // spelling — where a project brings it in from by each of the three ways a web project has
  // (npm, a CDN, the release page), what its three files weigh and the Protocol and Plan it
  // spoke when it was released; the older versions it runs on besides, newest first, under
  // `compatible`; and under `abi` the Protocol and Plan its own reference and tools are written
  // against, which a release makes the version's own
  const lock = JSON.parse(read("engine.json"));
  assert.deepEqual(Object.keys(lock).sort(), ["abi", "cdn", "compatible", "github", "npm", "plan", "protocol", "sha256", "version"]);
  assert.deepEqual(engineVersion(lock.version)?.version, lock.version);
  assert.equal(pluginVersion(PLUGIN_VERSION)?.engine, lock.version, "the plugin's version names the engine version it follows");
  assert.ok(Number.isInteger(lock.protocol) && Number.isInteger(lock.plan));
  assert.deepEqual(lock.abi, { protocol: lock.protocol, plan: lock.plan }, "a release is written against the engine version it follows");
  // the window is the lock's own: every older version is older than the one before it, newest first (the first release under this rule, alpha.26.12.23, ran on its engine version alone; from alpha.26.12.24 on the release before is in the window)
  for (const [index, entry] of lock.compatible.entries()) assert.ok(compareEngine(entry.version, index ? lock.compatible[index - 1].version : lock.version) < 0, `${entry.version} is older than the one before it in the window`);
  assert.deepEqual(compatibilityFaults(lock), []);
  // the addresses are the version's: its release page, a CDN mirroring its tag (the one that
  // carries its files in dist/), and the archive of that tag's tree for a package manager
  assert.deepEqual({ npm: lock.npm, cdn: lock.cdn, github: lock.github }, addresses(lock.version, manifest.repository));
  assert.deepEqual(Object.keys(lock.sha256).sort(), ENGINE.slice().sort());
  for (const digest of Object.values(lock.sha256)) assert.match(digest, /^[0-9a-f]{64}$/);
  // and what it weighs is what the tree carries under dist/: the version's files travel in it
  for (const [file, digest] of Object.entries(lock.sha256)) assert.equal(digest, sha256(join("dist", file)), `dist/${file} is the engine version the plugin follows`);
});

// the engine as a release publishes it, made once: the package's commands load it many times
let release_ = null;
const release = () => (release_ ??= (async () => {
  const dir = scratch("a3dfm-release-");
  // published here and not read from demo/web: inside `npm test` this runs before the last
  // step has written it; its notice names the engine's tag, as a release's files do
  await publish({ to: dir, source: { commit: null, url: `https://github.com/asdshuaishuai/a3dfm/tree/${VERSION}`, note: "" } });
  return dir;
})());

// the package, made once for every test that needs it
let package_ = null;
const thePackage = () => (package_ ??= (async () => {
  const out = scratch("a3dfm-plugin-");
  return { out, ...await pack({ out, zip: true, allowDirty: true, release: "test-plugin" }) };
})());

// the plugin as a user gets it: unpacked anywhere, with no checkout and no build beside it,
// following — as a release does, by the SHA-256 of its files — the engine made above
let unpacked = null;
const theUnpacked = async () => {
  if (unpacked) return unpacked;
  const { out, archive } = await thePackage();
  const dir = join(resolve(out), "unpacked");
  mkdirSync(dir, { recursive: true });
  assert.equal(spawnSync("unzip", ["-q", archive, "-d", dir]).status, 0);
  const root = join(dir, "a3dfm");
  assert.ok(existsSync(join(root, "plugin.json")), "the zip holds the plugin under its own name");
  const home = await release();
  const lock = JSON.parse(readFileSync(join(root, "engine.json"), "utf8"));
  lock.sha256 = weigh(home);
  // and the addresses it names lead nowhere: every file a test loads comes from an address the
  // test serves, never from the internet. Its window is the version it follows alone — the first
  // release under this rule — so that these tests can reason about it; a plugin that runs on
  // older versions besides is another copy (theWindowed)
  lock.cdn = "http://127.0.0.1:1/";
  lock.github = "http://127.0.0.1:1/";
  lock.compatible = [];
  writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
  unpacked = { root, bin: join(root, "bin", "a3dfm.mjs"), data: join(dir, "data"), lock };
  return unpacked;
};

// a command of the unpacked plugin, given only what a plugin client gives a subprocess: the
// path and the two variables; this process keeps running meanwhile, so a command may take the
// engine from an address this test serves. `project` is where it runs, `copy` the unpacked copy
// (the plugin as it is released, unless a test made another of it)
async function run(args, env = {}, project = null, copy = null) {
  const { bin, root, data } = copy ?? await theUnpacked();
  const child = spawn(process.execPath, [bin, ...args], { cwd: project ?? root, env: { PATH: process.env.PATH, PLUGIN_ROOT: root, PLUGIN_DATA: data, ...env } });
  const out = { stdout: "", stderr: "" };
  child.stdout.on("data", (chunk) => { out.stdout += chunk; });
  child.stderr.on("data", (chunk) => { out.stderr += chunk; });
  return new Promise((done) => child.on("close", (status) => done({ status, ...out })));
}

// the engine as a CDN or a release page serves it, on this machine: its three files under
// a3dfm@<the version the plugin follows>/ and under latest/ and flaky/ (the same bytes, named
// by no version), another version's under a3dfm@<that version>/ — made the first time it is
// asked for — and nothing anywhere else; and what was asked for
async function serveRelease() {
  const home = await release();
  const held = new Map([[`a3dfm@${VERSION}`, home]]);
  const serving = (prefix) => {
    if (prefix === "latest" || prefix === "flaky") return home;
    if (!held.has(prefix)) held.set(prefix, asVersion(home, prefix.slice("a3dfm@".length)));
    return held.get(prefix);
  };
  const asked = [];
  const failed = new Set();
  const site = createServer((request, response) => {
    asked.push(request.url);
    const found = /^\/(a3dfm@[\w.]+|latest|flaky)\/([\w.-]+)$/.exec(request.url);
    const file = found ? ENGINE.find((name) => name === found[2]) : null;
    if (!file) { response.statusCode = 404; response.end(); return; }
    if (found[1] === "flaky" && !failed.has(file)) { failed.add(file); request.socket.destroy(); return; }
    response.end(readFileSync(join(serving(found[1]), file)));
  });
  await new Promise((ready) => site.listen(0, "127.0.0.1", ready));
  const served = (prefix) => asked.filter((url) => url.startsWith(`/${prefix}/`));
  return { home, other: otherRelease(home), serving, asked, served, url: `http://127.0.0.1:${site.address().port}/`, close: () => new Promise((done) => site.close(done)) };
}

// a directory holding "another release" of the engine: the same files but for one line of
// the runtime, which is enough to weigh differently — it carries the followed version's name
// and is not its files
function otherRelease(home) {
  const dir = scratch("a3dfm-other-");
  for (const file of ENGINE) copyFileSync(join(home, file), join(dir, file));
  writeFileSync(join(dir, "runtime.js"), `${readFileSync(join(dir, "runtime.js"), "utf8")}\n// another build\n`);
  return dir;
}

// a directory holding another version of the engine: the same files, but the source the
// runtime names is that version's tag, and one line more — enough to weigh differently, and
// saying which version it is the way a release says it
function asVersion(home, version) {
  assert.ok(engineVersion(version), `${version} is an engine's version`);
  const dir = scratch(`a3dfm-${version}-`);
  for (const file of ENGINE) copyFileSync(join(home, file), join(dir, file));
  const source = readFileSync(join(dir, "runtime.js"), "utf8");
  const said = source.replace(`tree/${VERSION}`, `tree/${version}`);
  assert.notEqual(said, source, "the runtime names the engine's tag");
  writeFileSync(join(dir, "runtime.js"), `${said}\n// another build\n`);
  return dir;
}

// what the three files of a directory weigh, as an engine version's record carries it
const weigh = (dir) => Object.fromEntries(ENGINE.map((file) => [file, sha256(join(dir, file))]));

// a package manager standing in for npm, pnpm, yarn and bun at once: it notes the line it was
// given, and brings the engine version in the way one does from the version's archive on GitHub
// — the files where the tag keeps them, under node_modules/a3dfm/dist/ — or answers as npm does
// for an address that serves nothing. The script is CommonJS by its extension, for an
// extensionless file takes the module type of the package.json above it
function fakeManager(home, answer = "ok") {
  const dir = scratch("a3dfm-bin-");
  const log = join(dir, "asked.log");
  const script = join(dir, "manager.cjs");
  writeFileSync(script, [
    'const { copyFileSync, mkdirSync, writeFileSync } = require("node:fs");',
    'const spec = process.argv.slice(2).findLast((word) => !word.startsWith("-"));',
    ...(answer === "missing" ? [
      'console.error("npm error 404 Not Found - GET " + spec + " - Not found");',
      "process.exit(1);",
    ] : []),
    'mkdirSync("node_modules/a3dfm/dist", { recursive: true });',
    `writeFileSync("node_modules/a3dfm/package.json", JSON.stringify({ name: "a3dfm", version: ${JSON.stringify(npmVersion(VERSION))} }));`,
    `for (const file of ${JSON.stringify(ENGINE)}) copyFileSync(${JSON.stringify(home)} + "/" + file, "node_modules/a3dfm/dist/" + file);`,
    "",
  ].join("\n"));
  for (const name of ["npm", "pnpm", "yarn", "bun"]) {
    const file = join(dir, name);
    writeFileSync(file, `#!/bin/sh\necho "$@" >> ${JSON.stringify(log)}\nexec node ${JSON.stringify(script)} "$@"\n`);
    chmodSync(file, 0o755);
  }
  return { log, path: `${dir}${delimiter}${process.env.PATH}` };
}

// the three files in the order a tool asks for them, as the paths they are asked by under a base
const ASKED = ["runtime.js", "engine-gc.wasm", "engine.wasm"].map((file) => `/a3dfm@${VERSION}/${file}`);
const site_ = (pattern) => pattern.replaceAll("@VERSION@", `a3dfm@${VERSION}`).replaceAll("@OLDER@", `a3dfm@${OLDER}`).replaceAll("@BEFORE@", `a3dfm@${BEFORE}`).replaceAll("@NEWER@", `a3dfm@${NEWER}`);

// a page that loads the engine from a base, the way a page on a CDN does
const pageFrom = (base) => `<script type="module">\n  import { load_agent_field } from "${base}runtime.js";\n  const engine = await load_agent_field("${base}engine-gc.wasm", "${base}engine.wasm");\n</script>\n`;

test("the package is what the commit holds, under one directory, with sums that hold, and the same bytes every time", async () => {
  const { out, ...packed } = await thePackage();
  assert.equal(packed.name, "a3dfm");
  assert.equal(packed.release, "test-plugin");
  assert.equal(packed.archive, resolve(join(out, "a3dfm-plugin-test-plugin.zip")));
  assert.equal(packed.target, resolve(join(out, "a3dfm")));
  const files = filesUnder(packed.target);
  for (const wanted of ["plugin.json", "mcp.json", "engine.json", "bin/a3dfm.mjs", "lib/cli.mjs", "lib/mcp.mjs", "lib/engine.mjs", "lib/versions.mjs", "lib/tiers.json", "lib/criteria/registry.mjs", "skills/a3dfm-scene-authoring/SKILL.md", "scenes/orbital.mjs", ".claude-plugin/plugin.json", ".mcp.json", "README.md", "SHA256SUMS"]) {
    assert.ok(files.includes(wanted), `${wanted} is in the package`);
  }
  // the committed files of plugin/, and nothing of the checkout's build tree, tests or benchmark
  if (own()) {
    const tracked = spawnSync("git", ["ls-files", "--", "plugin"], { encoding: "utf8" }).stdout.trim().split("\n").map((file) => file.slice("plugin/".length));
    assert.deepEqual(files.filter((file) => file !== "SHA256SUMS"), tracked);
  }
  assert.deepEqual(files.filter((file) => file.startsWith("_build/") || file.startsWith("tests/") || file.includes("bench") || file.endsWith(".wasm")), []);
  // every sum holds, and the list is the package's own
  const sums = readFileSync(join(packed.target, "SHA256SUMS"), "utf8").trim().split("\n").map((line) => line.split("  "));
  assert.deepEqual(sums.map(([, file]) => file), files.filter((file) => file !== "SHA256SUMS"));
  for (const [digest, file] of sums) assert.equal(sha256(join(packed.target, file)), digest, file);
  // the zip holds the package under the plugin's name: files only, in sorted order
  const listed = spawnSync("unzip", ["-Z1", packed.archive], { encoding: "utf8" }).stdout.trim().split("\n");
  assert.deepEqual(listed, files.map((file) => `a3dfm/${file}`));
  assert.equal(readFileSync(`${packed.archive}.sha256`, "utf8").split("  ")[0], sha256(packed.archive));
  // packed again, from the same commit, the archive is the same bytes
  const second = await pack({ out: scratch("a3dfm-plugin-again-"), zip: true, allowDirty: true, release: "test-plugin" });
  assert.equal(sha256(second.archive), sha256(packed.archive));
  // named after the release when no name is given: the plugin's tag on HEAD, which is its
  // version, else `v` and the plugin's own version plugin.json carries
  const named = releaseName();
  const plain = await pack({ out: scratch("a3dfm-plugin-plain-"), zip: false, allowDirty: true });
  assert.equal(plain.release, named ?? `v${PLUGIN_VERSION}`);
  assert.equal(plain.archive, null);
  assert.equal(relative(dirname(plain.target), plain.target), "a3dfm");
});

// what a tool says of an engine the plugin does not run on, with what this copy is: the reminder
// — where it is, what it calls itself, why not, the versions the plugin runs on, and the way to
// upgrade — as the command line prints it (`error: ` before it) or as `engine install` says it
const runsOn = (older = []) => `This plugin follows engine ${VERSION} and runs on it${older.length ? ` and on the older ${older.join(", ")}` : ""} — ${1 + older.length} of at most 5 engine versions`;
// what `doctor` and `engine` say of the window, as a regular expression's source: the older versions
// each with the Protocol / Plan it spoke when it was released
const theWindow = `and runs on it${LOCK.compatible.length ? ` and on the older ${LOCK.compatible.map((entry) => `${quoted(entry.version)} \\(Protocol \\d+ / Plan \\d+\\)`).join(", ")}` : ""} — ${1 + LOCK.compatible.length} of at most 5 engine versions`;
const reminder = (where, named, why, upgrade, printed = true) => `${printed ? "error: " : ""}${where} holds ${named}, which is not compatible with this plugin (${PLUGIN_VERSION}): ${why}. ${runsOn()}. ${upgrade}; or use the plugin release that belongs to the engine this project has.\n`;
const FILES = "(runtime.js, engine-gc.wasm, engine.wasm)";
// the way to an engine at hand, as a project without one is told it, and as one that points at the
// wrong directory is told it
const AT_HAND = `point A3DFM_ENGINE_HOME at a directory holding the three files of an engine version this plugin runs on ${FILES}`;
const POINT = `point it at a directory holding the three files of one of them ${FILES}`;
const OLDER_WHY = "it is older than the engine versions this plugin runs on, or comes from before a breaking change of the engine";
const NEWER_WHY = "it is newer than the engine versions this plugin knows";
const ALTERED_WHY = "its files are not that version's: it was changed after it was built, or built from another source";

test("the plugin unpacked anywhere is a working plugin: its command line, and the engine from a directory", async () => {
  const home = await release();
  const { bin } = await theUnpacked();
  assert.equal(statSync(bin).mode & 0o777, 0o755, "bin/a3dfm.mjs keeps the mode the commit records through the zip: executable, and nothing more");
  // run through its shebang too, the way mcp.json launches it
  // the plugin's own version first — the engine version it follows, with its iteration after it —
  // and the engine's version apart from it
  assert.equal(spawnSync(bin, ["version"], { encoding: "utf8", env: { PATH: process.env.PATH } }).stdout, `a3dfm ${PLUGIN_VERSION}  plugin a3dfm ${PLUGIN_VERSION}  follows engine ${VERSION}\n`);
  assert.deepEqual(JSON.parse((await run(["version", "--json"])).stdout), { a3dfm: PLUGIN_VERSION, plugin: { name: "a3dfm", version: PLUGIN_VERSION }, follows: { engine: VERSION, runsOn: [VERSION] } });
  const doctor = await run(["doctor"], { A3DFM_ENGINE_HOME: home });
  assert.equal(doctor.status, 0, doctor.stderr);
  assert.match(doctor.stdout, new RegExp(`^a3dfm ${quoted(PLUGIN_VERSION)}: the plugin on its own\n`));
  assert.match(doctor.stdout, new RegExp(`this plugin \\(${quoted(PLUGIN_VERSION)}\\) follows engine ${quoted(VERSION)} \\(Protocol \\d+ / Plan \\d+\\)\\nand runs on it and on no older version — 1 of at most 5 engine versions\n`));
  assert.match(doctor.stdout, /engine: A3DFM_ENGINE_HOME\nengine: Protocol \d+ \/ Plan \d+, loaded\nok/);
  assert.match(doctor.stdout, /page: not here/);
  const report = JSON.parse((await run(["doctor", "--json"], { A3DFM_ENGINE_HOME: home })).stdout);
  assert.deepEqual(report.follows, { engine: VERSION, runsOn: [VERSION], protocol: LOCK.protocol, plan: LOCK.plan });
  assert.deepEqual([report.engine.version, report.engine.protocol, report.engine.plan], [VERSION, LOCK.protocol, LOCK.plan]);
  // a directory said to hold the engine is held to the versions the plugin runs on: the followed
  // version's name on other files, and a version older than the window, are each refused with the
  // reminder — what it is, why not, and the way to upgrade
  const altered = otherRelease(home);
  const refused = await run(["inspect", "camera"], { A3DFM_ENGINE_HOME: altered });
  assert.equal(refused.status, 1);
  assert.equal(refused.stdout, "");
  assert.equal(refused.stderr, reminder(`A3DFM_ENGINE_HOME (${altered})`, `the engine ${VERSION}`, ALTERED_WHY, `upgrade the engine: ${POINT}`));
  const past = asVersion(home, BEFORE);
  assert.equal((await run(["inspect", "camera"], { A3DFM_ENGINE_HOME: past })).stderr, reminder(`A3DFM_ENGINE_HOME (${past})`, `the engine ${BEFORE}`, OLDER_WHY, `upgrade the engine: ${POINT}`));
  const ahead = asVersion(home, NEWER);
  assert.equal((await run(["inspect", "camera"], { A3DFM_ENGINE_HOME: ahead })).stderr, reminder(`A3DFM_ENGINE_HOME (${ahead})`, `the engine ${NEWER}`, NEWER_WHY, "update the plugin: its release for that engine version runs on it, and the engine here is not downgraded"));
  // a directory that is not there says what is missing of it. (A suffix, never a letter swapped:
  // the scratch name's last letter is random, and is x one time in 62 — CI met it, and the path
  // was the release's own)
  const nowhere = `${home}-nowhere`;
  assert.equal(existsSync(nowhere), false);
  const missing = await run(["inspect", "camera"], { A3DFM_ENGINE_HOME: nowhere });
  assert.equal(missing.status, 1);
  assert.equal(missing.stderr, `error: no engine in ${nowhere}: ${join(nowhere, "runtime.js")} is missing\n`);
  const schema = await run(["schema"], { A3DFM_ENGINE_HOME: home });
  assert.equal(schema.status, 0, schema.stderr);
  // the same reference the checkout writes to llms.txt, to the byte
  assert.equal(schema.stdout, readFileSync("llms.txt", "utf8"));
  assert.match((await run(["inspect", "camera"], { A3DFM_ENGINE_HOME: home })).stdout, /^## camera:/);
  const { root } = await theUnpacked();
  assert.equal((await run(["lint", join(root, "scenes/orbital.mjs"), "--tick", "60"], { A3DFM_ENGINE_HOME: home })).status, 0);
  assert.match((await run(["criteria", "list", "CC"])).stdout, /CC-01/);
  const sheet = await run(["sheet", join(root, "scenes/orbital.mjs"), "--ticks", "0"], { A3DFM_ENGINE_HOME: home });
  assert.notEqual(sheet.status, 0);
  assert.match(`${sheet.stdout}${sheet.stderr}`, /the showcase page is not here/);
});

test("the plugin's MCP server, launched the way a client launches it, serves the checkout's hashes", async () => {
  const home = await release();
  const { bin, root, data } = await theUnpacked();
  const server = JSON.parse(readFileSync(join(root, "mcp.json"), "utf8")).mcpServers.a3dfm;
  assert.equal(resolve(root, server.command), bin);
  const reference = create_agent_field(bytes);
  const stage = [
    { method: "buildMesh", args: [{ kind: "plane", width: 12, depth: 12 }] },
    { method: "spawnMesh", args: [{ meshId: 1, color: 0x26344a }] },
    { method: "spawn", args: [{ shape: "orb", position: [0, 1, 0], scale: [0.8, 0.8, 0.8], color: 0xffc65c }] },
    { method: "track", args: [{ id: 1, target: 2, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [2, 2], period: 240 }] },
    { method: "camera", args: [[0, 3.5, 6], [0, 1, 0]] },
    { method: "light", args: [[5, 8, 4], 0xffffff] },
  ];
  assert.equal(reference.applyScene({ ops: stage }).code, 0);
  const state = reference.observe().stateHashHex;
  // the command resolved against the plugin root, the working directory the plugin root, and
  // nothing in the environment but the path and the two variables a client must provide
  const client = mcpClient(bin, server.args, { cwd: root, env: { PATH: process.env.PATH, PLUGIN_ROOT: root, PLUGIN_DATA: data, A3DFM_ENGINE_HOME: home } });
  const call = (name, args) => client.send("tools/call", { ...MCP_MODERN, name, arguments: args }).then((message) => message.result);
  const text = (answer) => answer.content.map((item) => item.text ?? "").join("\n");
  try {
    const discovered = await client.send("server/discover", MCP_MODERN);
    assert.equal(discovered.result._meta["io.modelcontextprotocol/serverInfo"].name, "a3dfm");
    // the server is the plugin's and names the plugin's own version; the engine release it is bound
    // to is another matter, which version and doctor say
    assert.equal(discovered.result._meta["io.modelcontextprotocol/serverInfo"].version, PLUGIN_VERSION);
    const listed = await client.send("tools/list", MCP_MODERN);
    assert.deepEqual(listed.result.tools.map((tool) => tool.name), TOOL_LIST.map((tool) => tool.name));
    const built = await call("applyScene", { ops: stage });
    assert.equal(built.isError, false);
    assert.equal(built.structuredContent.code, 0);
    assert.equal(built.structuredContent.stateHash, state);
    // the tiers are the plugin's own table where the page was never built
    const quality = await call("inspect", { topic: "quality" });
    assert.equal(quality.isError, false);
    assert.match(text(quality), /The page's tiers/);
    assert.match(text(quality), /final: internal resolution 1/);
    const stepped = await call("gym", { action: "step", ticks: 60 });
    assert.equal(stepped.isError, false);
    // what the plugin does not have says so, as an error an agent can read
    const criteria = await call("criteria", { action: "run", ids: ["TM-01"] });
    assert.equal(criteria.isError, true);
    assert.match(text(criteria), /the repository's own tests and oracles/);
    assert.equal((await call("criteria", { action: "list", prefix: "TM" })).isError, false);
    const sheet = await call("sheet", { ticks: [0] });
    assert.equal(sheet.isError, true);
    assert.match(text(sheet), /the showcase page is not here/);
    assert.equal(client.stderr, "");
  } finally {
    await client.close();
  }
});

test("a tool takes the engine from where the project has it: its own files, or the address its page loads it from", async () => {
  // the checkout these projects sit in answers to the name a3dfm from every directory inside it
  // and, an engine version's files travelling in its tag, holds them under dist/: that is the
  // checkout, not a package the project installed, and what the project holds itself decides
  const site = await serveRelease();
  try {
    const { data, root, lock } = await theUnpacked();
    const env = { PLUGIN_DATA: join(data, "where") };
    rmSync(env.PLUGIN_DATA, { recursive: true, force: true });
    // offline: the files in the project, whether a page loads them or not: read where they lie,
    // and nothing is asked of anyone
    const project = scratch("a3dfm-project-");
    mkdirSync(join(project, "public", "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(site.home, file), join(project, "public", "engine", file));
    const here = await run(["doctor", "--json"], env, project);
    assert.equal(here.status, 0, here.stderr);
    assert.equal(JSON.parse(here.stdout).engine.from, "the engine files in this project (public/engine)");
    assert.match((await run(["engine"], env, project)).stdout, /project: the engine files in this project \(public\/engine\), engine [\w.]+ — the version this plugin follows\n/);
    // a page that loads them by a relative path names them
    writeFileSync(join(project, "index.html"), pageFrom("./public/engine/"));
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, project)).stdout).engine.from, "the engine files its page loads (public/engine)");
    assert.match((await run(["engine"], env, project)).stdout, /project: the engine files its page loads \(public\/engine\), engine [\w.]+ — the version this plugin follows\n/);
    // cdn: the page's own address is where a tool takes the files from — whatever the address
    // is — each once, weighed, and kept for the tool under PLUGIN_DATA
    const cdn = scratch("a3dfm-project-");
    writeFileSync(join(cdn, "index.html"), pageFrom(`${site.url}a3dfm@${VERSION}/`));
    const first = await run(["inspect", "camera"], env, cdn);
    assert.equal(first.status, 0, first.stderr);
    assert.match(first.stdout, /^## camera:/);
    assert.deepEqual(site.served(`a3dfm@${VERSION}`), ASKED);
    const kept = join(env.PLUGIN_DATA, "engine", VERSION);
    assert.equal(readdirSync(kept).length, 1, "one kept copy, by the address");
    for (const file of ENGINE) assert.equal(sha256(join(kept, readdirSync(kept)[0], file)), sha256(join(site.home, file)), `${file} is kept as it was served`);
    assert.equal((await run(["inspect", "camera"], env, cdn)).status, 0);
    assert.equal(site.served(`a3dfm@${VERSION}`).length, 3, "an address that names the version is asked once");
    assert.match(JSON.parse((await run(["doctor", "--json"], env, cdn)).stdout).engine.from, new RegExp(`^${quoted(VERSION)}, as its page loads it from http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@${quoted(VERSION)}\\/ \\(kept under `));
    assert.match((await run(["engine"], env, cdn)).stdout, new RegExp(`project: its page loads the engine from http://127\\.0\\.0\\.1:\\d+/a3dfm@${quoted(VERSION)}/; a tool takes it from the same address\n`));
    assert.match((await run(["engine", "install"], env, cdn)).stdout, new RegExp(`its page already loads engine ${quoted(VERSION)}, the version this plugin follows, from http://127\\.0\\.0\\.1:\\d+/a3dfm@${quoted(VERSION)}/\n`));
    // a page on a version older than the plugin's window: refused by the version its address
    // names — nothing is asked of the address — with the way to change it; --rewrite changes it
    // to the address the plugin names for the version it follows
    const stale = scratch("a3dfm-project-");
    writeFileSync(join(stale, "index.html"), pageFrom(`${site.url}a3dfm@${BEFORE}/`));
    const askedBefore = site.asked.length;
    const refused = await run(["inspect", "camera"], env, stale);
    assert.equal(refused.status, 1);
    assert.equal(site.asked.length, askedBefore, "an address that names a version the plugin does not run on is not asked");
    const TURN = `a3dfm engine install --way cdn --rewrite turns the page to the version this plugin follows (http://127.0.0.1:1/)`;
    assert.equal(refused.stderr, `error: The address its page loads the engine from (${site.url}a3dfm@${BEFORE}/) holds the engine ${BEFORE}, which is not compatible with this plugin (${PLUGIN_VERSION}): ${OLDER_WHY}. ${runsOn()}. upgrade the engine: ${TURN}; or use the plugin release that belongs to the engine this project has.\n`);
    const held = await run(["engine", "install"], env, stale);
    assert.equal(held.status, 1);
    const DEAD = "  the address the plugin follows, http://127.0.0.1:1/, serves nothing a tool can reach itself, so the page is left as it is: a3dfm engine install --way offline brings the engine in as the project's own files instead (from http://127.0.0.1:1/)\n";
    assert.equal(held.stdout, `${refused.stderr.slice("error: ".length)}${DEAD}`);
    assert.match(readFileSync(join(stale, "index.html"), "utf8"), new RegExp(`a3dfm@${quoted(BEFORE)}/runtime\\.js`));
    // a page is not turned to an address that serves nothing (the unpacked copy names one that
    // leads nowhere until the test says otherwise)
    const dead = await run(["engine", "install", "--rewrite"], env, stale);
    assert.equal(dead.status, 1);
    assert.equal(dead.stdout, held.stdout, "said the same without --rewrite as with it: the files are the way that works");
    assert.match(readFileSync(join(stale, "index.html"), "utf8"), new RegExp(`a3dfm@${quoted(BEFORE)}/runtime\\.js`));
    // (the unpacked copy names the address this test serves for the version it follows from here on)
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, cdn: `${site.url}a3dfm@${VERSION}/` }, null, 2)}\n`);
    const rewritten = await run(["engine", "install", "--rewrite"], env, stale);
    assert.equal(rewritten.status, 0, `${rewritten.stderr}${rewritten.stdout}`);
    const turn = (published) => `a3dfm engine install --way cdn --rewrite turns the page to the version this plugin follows (${published})`;
    assert.equal(rewritten.stdout, `The address its page loads the engine from (${site.url}a3dfm@${BEFORE}/) holds the engine ${BEFORE}, which is not compatible with this plugin (${PLUGIN_VERSION}): ${OLDER_WHY}. ${runsOn()}. upgrade the engine: ${turn(`${site.url}a3dfm@${VERSION}/`)}; or use the plugin release that belongs to the engine this project has.\n  index.html: ${site.url}a3dfm@${BEFORE}/ -> ${site.url}a3dfm@${VERSION}/\n`);
    const page = readFileSync(join(stale, "index.html"), "utf8");
    assert.doesNotMatch(page, new RegExp(quoted(BEFORE)));
    assert.match(page, new RegExp(`a3dfm@${quoted(VERSION)}/runtime\\.js`));
    const loaded = await run(["inspect", "camera"], env, stale);
    assert.equal(loaded.status, 0, `after the rewrite, inspect exited ${loaded.status}; stderr: ${JSON.stringify(loaded.stderr)}; stdout: ${JSON.stringify(loaded.stdout.slice(0, 200))}; asked: ${JSON.stringify(site.asked.slice(-6))}`);
    // an address that names no version is not trusted from one run to the next: asked again by
    // every tool that starts
    const moving = scratch("a3dfm-project-");
    writeFileSync(join(moving, "index.html"), pageFrom(`${site.url}latest/`));
    for (const attempt of [1, 2]) {
      const latest = await run(["inspect", "camera"], env, moving);
      assert.equal(latest.status, 0, `latest/, attempt ${attempt}: ${latest.stderr}${latest.stdout.slice(0, 200)}`);
    }
    assert.equal(site.served("latest").length, 6);
    // one that answers nothing: refused by name, and nothing pretends the engine loaded
    writeFileSync(join(moving, "index.html"), pageFrom(`${site.url}nowhere/`));
    const nowhere = await run(["inspect", "camera"], env, moving);
    assert.equal(nowhere.status, 1);
    assert.equal(nowhere.stderr, `error: The address its page loads the engine from (${site.url}nowhere/) serves nothing. ${runsOn()}. a3dfm engine install --way offline brings it in as the project's own files instead (from http://127.0.0.1:1/), or, with a directory at hand, ${AT_HAND}. (runtime.js, engine-gc.wasm, engine.wasm not had from ${site.url}nowhere/: ${ASKED.map((url) => url.replace(`/a3dfm@${VERSION}/`, "/nowhere/")).map((url) => `${site.url.slice(0, -1)}${url}: HTTP 404`).join("; ")})\n`);
    // the followed version's address serves (the unpacked copy names this test's): the page is turned to it
    assert.match((await run(["engine", "install"], env, moving)).stdout, new RegExp(`serves nothing a tool can reach itself\\. ${runsOn()}; the version it follows is published at ${quoted(site.url)}a3dfm@${quoted(VERSION)}/\n  a3dfm engine install --way cdn --rewrite changes the address where the page says it\n$`));
    assert.equal((await run(["engine", "install", "--rewrite"], env, moving)).status, 0);
    assert.equal((await run(["inspect", "camera"], env, moving)).status, 0);
    // a network that fails is tried once more, at the same address and no other
    const flaky = scratch("a3dfm-project-");
    writeFileSync(join(flaky, "index.html"), pageFrom(`${site.url}flaky/`));
    const twice = await run(["inspect", "camera"], env, flaky);
    assert.equal(twice.status, 0, twice.stderr);
    assert.deepEqual(site.served("flaky"), ASKED.map((url) => url.replace(`/a3dfm@${VERSION}/`, "/flaky/")).flatMap((url) => [url, url]));
    assert.equal((await run(["engine", "forget"], env, moving)).stdout, `what a tool kept of engine ${VERSION} and of the older versions this plugin runs on is dropped\n`);
    assert.deepEqual(readdirSync(join(env.PLUGIN_DATA, "engine")), []);
    writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
  } finally {
    await site.close();
  }
});

test("an npm project's engine is npm's to manage: installed from the version's archive on GitHub, read where npm put it, and another version replaced by npm itself", async () => {
  const site = await serveRelease();
  try {
    const { data, root, lock } = await theUnpacked();
    const fake = fakeManager(site.home);
    const env = { PLUGIN_DATA: join(data, "npm"), PATH: fake.path };
    rmSync(env.PLUGIN_DATA, { recursive: true, force: true });
    const line = `npm install ${ARCHIVE}`;
    // installed at a version older than the window — the files where the tag keeps them, under
    // dist/: refused, and the line that brings it to the one the plugin follows is the package
    // manager's own
    const npm = scratch("a3dfm-project-");
    writeFileSync(join(npm, "package.json"), '{ "name": "a-page", "dependencies": { "a3dfm": "https://example/another.tar.gz" } }\n');
    mkdirSync(join(npm, "node_modules", "a3dfm", "dist"), { recursive: true });
    writeFileSync(join(npm, "node_modules", "a3dfm", "package.json"), `${JSON.stringify({ name: "a3dfm", version: npmVersion(BEFORE) })}\n`);
    for (const file of ENGINE) copyFileSync(join(site.serving(`a3dfm@${BEFORE}`), file), join(npm, "node_modules", "a3dfm", "dist", file));
    const refused = await run(["inspect", "camera"], env, npm);
    assert.equal(refused.status, 1);
    assert.equal(refused.stderr, reminder("The a3dfm package under node_modules/a3dfm", `the engine ${BEFORE}`, OLDER_WHY, `upgrade the engine: \`npm install ${ARCHIVE}\` brings it to ${VERSION} (a3dfm engine install runs it)`));
    assert.equal((await run(["engine"], env, npm)).stdout.split("\n")[2], `project: the a3dfm package under node_modules/a3dfm, engine ${BEFORE}, which this plugin does not run on — not compatible with this plugin; a3dfm engine install runs what brings the engine to the version this plugin follows`);
    // engine install runs the line a person would type — the version's archive, over HTTPS, no
    // git, ssh or registry — and from then on the package manager's package is the engine
    const installed = await run(["engine", "install"], env, npm);
    assert.equal(installed.status, 0, `${installed.stderr}${installed.stdout}`);
    assert.equal(installed.stdout, `The a3dfm package under node_modules/a3dfm holds engine ${BEFORE}, which this plugin does not run on; the version this plugin follows is ${VERSION}, and npm manages this project's dependencies, so it brings the engine to it:\n  ${line}\nThe a3dfm package under node_modules/a3dfm is engine ${VERSION}, the version this plugin follows, now\n`);
    assert.equal(readFileSync(fake.log, "utf8"), `install ${ARCHIVE}\n`);
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, npm)).stdout).engine.from, "the a3dfm package under node_modules/a3dfm");
    assert.equal((await run(["engine"], env, npm)).stdout.split("\n")[2], `project: the a3dfm package under node_modules/a3dfm, engine ${VERSION} — the version this plugin follows`);
    assert.equal((await run(["engine", "install"], env, npm)).stdout, `this project already holds engine ${VERSION}, the version this plugin follows (the a3dfm package under node_modules/a3dfm)\n`);
    assert.equal(site.asked.length, 0, "nothing is taken from any address by the tool: the package manager brought it");
    // a project on an engine newer than the plugin knows is left alone: it is the plugin that is
    // behind, and nothing is run
    const ahead = scratch("a3dfm-project-");
    mkdirSync(join(ahead, "node_modules", "a3dfm", "dist"), { recursive: true });
    writeFileSync(join(ahead, "package.json"), '{ "name": "a-page", "dependencies": { "a3dfm": "https://example/next.tar.gz" } }\n');
    writeFileSync(join(ahead, "node_modules", "a3dfm", "package.json"), `${JSON.stringify({ name: "a3dfm", version: npmVersion(NEWER) })}\n`);
    for (const file of ENGINE) copyFileSync(join(site.serving(`a3dfm@${NEWER}`), file), join(ahead, "node_modules", "a3dfm", "dist", file));
    const newer = await run(["engine", "install"], env, ahead);
    assert.equal(newer.status, 1);
    assert.equal(newer.stdout, reminder("The a3dfm package under node_modules/a3dfm", `the engine ${NEWER}`, NEWER_WHY, "update the plugin: its release for that engine version runs on it, and the engine here is not downgraded", false));
    assert.equal(readFileSync(fake.log, "utf8"), `install ${ARCHIVE}\n`, "the package manager was not run");
    // the project's own package manager is the one that runs — pnpm by its lockfile — for a
    // project that declares a3dfm but has not installed it, and for one that does not declare it
    const pnpm = scratch("a3dfm-project-");
    writeFileSync(join(pnpm, "package.json"), '{ "name": "b-page", "dependencies": { "a3dfm": "https://example/old.tar.gz" } }\n');
    writeFileSync(join(pnpm, "pnpm-lock.yaml"), "");
    assert.equal((await run(["engine"], env, pnpm)).stdout.split("\n")[2], "project: a package manager brings the dependencies here, and a3dfm is declared in package.json but not installed — a3dfm engine install adds the engine version this plugin follows");
    const added = await run(["engine", "install"], env, pnpm);
    assert.equal(added.status, 0, `${added.stderr}${added.stdout}`);
    assert.match(added.stdout, new RegExp(`pnpm manages this project's dependencies.*\\n  pnpm add ${quoted(ARCHIVE)}\\n`));
    assert.equal(readFileSync(fake.log, "utf8"), `install ${ARCHIVE}\nadd ${ARCHIVE}\n`);
    assert.equal((await run(["inspect", "camera"], env, pnpm)).status, 0);
    const plain = scratch("a3dfm-project-");
    writeFileSync(join(plain, "package.json"), '{ "name": "c-page" }\n');
    const none = await run(["inspect", "camera"], env, plain);
    assert.equal(none.status, 1);
    assert.equal(none.stderr, `error: this project's package.json holds no a3dfm. ${runsOn()}. a3dfm engine install runs \`${line}\` — its dependencies are its package manager's to bring — then a3dfm doctor; offline, ${AT_HAND}\n`);
    // an address that answers nothing: the package manager's own words, and the way that works
    const absent = fakeManager(site.home, "missing");
    const failed = await run(["engine", "install"], { ...env, PATH: absent.path }, plain);
    assert.equal(failed.status, 1);
    assert.match(failed.stdout, new RegExp(`  ${quoted(line)}\\n  npm error 404 Not Found - GET ${quoted(ARCHIVE)} - Not found\\nnothing is served at ${quoted(ARCHIVE)} \\(yet\\): a3dfm engine install --way offline brings the engine in as the project's own files instead\\n$`));
    // no package manager on the PATH: the line to run
    assert.match((await run(["engine", "install"], { ...env, PATH: "/nowhere" }, plain)).stdout, /npm is not on the PATH here: run the line above, then a3dfm doctor\n$/);
    assert.equal(existsSync(join(plain, "node_modules")), false, "nothing was written into the project");
    // a version published to the registry instead is asked for by name, at an exact version —
    // in the spelling npm takes
    const spec = `a3dfm@${npmVersion(VERSION)}`;
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, npm: spec }, null, 2)}\n`);
    assert.equal((await run(["engine"], env, plain)).stdout.split("\n")[2], `project: a package manager brings the dependencies here, and a3dfm is not among them — a3dfm engine install adds the engine version this plugin follows`);
    const unpublished = await run(["engine", "install"], { ...env, PATH: absent.path }, plain);
    assert.equal(unpublished.stdout, `npm manages this project's dependencies, so it brings the engine to the version this plugin follows:\n  npm install ${spec} --save-exact\n  npm error 404 Not Found - GET ${spec} - Not found\n${spec} is not on the npm registry, so no CDN mirror of npm has it either: bring the engine in from its release page (a3dfm engine install --way offline) or from a CDN of the repository (--way cdn)\n`);
    writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
  } finally {
    await site.close();
  }
});

test("a project with no engine is refused, with the way to bring it in; engine install brings it in by that way", async () => {
  const site = await serveRelease();
  try {
    const { data, root, lock } = await theUnpacked();
    const env = { PLUGIN_DATA: join(data, "install") };
    rmSync(env.PLUGIN_DATA, { recursive: true, force: true });
    const at = `${site.url}a3dfm@${VERSION}/`;
    // the unpacked copy names, for the release page and the CDN, the address this test serves
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: at, cdn: at }, null, 2)}\n`);
    // another version's files in the project: refused; install replaces them where they lie
    const project = scratch("a3dfm-project-");
    mkdirSync(join(project, "lib", "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(site.serving(`a3dfm@${BEFORE}`), file), join(project, "lib", "engine", file));
    assert.equal((await run(["inspect", "camera"], env, project)).stderr, reminder("The engine files in this project (lib/engine)", `the engine ${BEFORE}`, OLDER_WHY, `upgrade the engine: a3dfm engine install replaces the files with ${VERSION}'s`));
    assert.equal((await run(["engine"], env, project)).stdout.split("\n")[2], `project: the engine files in this project (lib/engine), engine ${BEFORE}, which this plugin does not run on — not compatible with this plugin; a3dfm engine install replaces it with the version this plugin follows`);
    const before = site.asked.length;
    const replaced = await run(["engine", "install"], env, project);
    assert.equal(replaced.status, 0, `${replaced.stderr}${replaced.stdout}`);
    assert.equal(replaced.stdout, `lib/engine held engine ${BEFORE}, which this plugin does not run on: it now holds engine ${VERSION}, the version this plugin follows.\n`);
    // the files came from the release page, each weighed, and are kept for the next project
    assert.deepEqual(site.asked.slice(before), ASKED);
    for (const file of ENGINE) assert.equal(sha256(join(project, "lib", "engine", file)), sha256(join(site.home, file)), file);
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, project)).stdout).engine.from, "the engine files in this project (lib/engine)");
    // a project with none at all: refused, and the answer is the way in — its files from the
    // release page, a page's lines from a CDN, or a directory at hand
    const empty = scratch("a3dfm-project-");
    const none = await run(["inspect", "camera"], env, empty);
    assert.equal(none.status, 1);
    assert.equal(none.stderr, `error: this project holds no engine. ${runsOn()}. a3dfm engine install puts the files of engine ${VERSION} from ${at} into engine/ (or, with --way cdn, gives its page the lines to load them from ${at}); offline, ${AT_HAND}\n`);
    assert.equal((await run(["engine"], env, empty)).stdout.split("\n")[2], `project: no engine here — a3dfm engine install puts the files of engine ${VERSION}, the version this plugin follows, into engine/, or with --way cdn gives its page the lines to load them from a CDN`);
    // install: a project with no package.json gets the version's files — from the copy kept
    // from the release page — with the lines a page loads them by
    const fresh = await run(["engine", "install"], env, empty);
    assert.equal(fresh.status, 0, `${fresh.stderr}${fresh.stdout}`);
    assert.equal(fresh.stdout, `engine ${VERSION}, the version this plugin follows, is in ./engine/. A page loads it with:\n  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "./engine/runtime.js";\n  const engine = await load_agent_field("./engine/engine-gc.wasm", "./engine/engine.wasm");\n`);
    for (const file of ENGINE) assert.equal(sha256(join(empty, "engine", file)), sha256(join(site.home, file)), file);
    // from then on the project's own files are the engine, and nothing is taken from anywhere
    assert.equal((await run(["inspect", "camera"], env, empty)).status, 0);
    assert.equal(site.asked.length, before + 3);
    assert.equal((await run(["engine"], env, empty)).stdout.split("\n")[2], `project: the engine files in this project (engine), engine ${VERSION} — the version this plugin follows`);
    // a second project takes them from the kept copy of the release page
    const second = scratch("a3dfm-project-");
    const again = await run(["engine", "install"], env, second);
    assert.equal(again.status, 0, `${again.stderr}${again.stdout}`);
    assert.equal(site.asked.length, before + 3);
    // --way cdn: the lines for a page, and nothing written
    const page = scratch("a3dfm-project-");
    const lines = await run(["engine", "install", "--way", "cdn"], env, page);
    assert.equal(lines.status, 0, lines.stderr);
    // the address is asked whether it serves the version before a page is pointed at it
    assert.deepEqual(site.asked.slice(-3), ASKED);
    assert.equal(lines.stdout, `a page loads engine ${VERSION}, the version this plugin follows, from a CDN with:\n  <script type="importmap">{ "imports": { "a3dfm": "${at}runtime.js" } }</script>\n  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm";\n  const engine = await load_agent_field("${at}engine-gc.wasm", "${at}engine.wasm");\na tool then takes the engine from the address the page names, as it takes npm's package from node_modules\n`);
    assert.deepEqual(readdirSync(page), []);
    const settled = site.asked.length;
    // --way npm where no package manager manages anything: refused, with the ways that work
    const notNpm = await run(["engine", "install", "--way", "npm"], env, page);
    assert.equal(notNpm.status, 1);
    assert.equal(notNpm.stdout, `this project has no package.json, so no package manager brings its dependencies in: a3dfm engine install alone puts the files of the engine version this plugin follows into it, and --way cdn gives its page the lines to load them from ${at}\n`);
    assert.equal((await run(["engine", "install", "--way", "svn"], env, page)).status, 1, "a way that is not one");
    // a copy a tool kept of a page's address is at hand too: nothing is asked of the release page
    const fifth = scratch("a3dfm-project-");
    const ofAPage = join(env.PLUGIN_DATA, "engine", VERSION, "a-page-address");
    mkdirSync(ofAPage, { recursive: true });
    for (const file of ENGINE) copyFileSync(join(site.home, file), join(ofAPage, file));
    rmSync(join(env.PLUGIN_DATA, "engine", VERSION, "github"), { recursive: true, force: true });
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: "http://127.0.0.1:1/" }, null, 2)}\n`);
    const fromKept = await run(["engine", "install"], env, fifth);
    assert.equal(fromKept.status, 0, `${fromKept.stderr}${fromKept.stdout}`);
    for (const file of ENGINE) assert.equal(sha256(join(fifth, "engine", file)), sha256(join(site.home, file)), file);
    assert.equal(site.asked.length, settled);
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: at, cdn: at }, null, 2)}\n`);
    // a directory at hand that holds the version comes before the release page
    const third = scratch("a3dfm-project-");
    const atHand = await run(["engine", "install"], { ...env, A3DFM_ENGINE_HOME: site.home }, third);
    assert.equal(atHand.status, 0, `${atHand.stderr}${atHand.stdout}`);
    assert.equal(site.asked.length, settled);
    // the plugin's own directory is no project
    assert.equal((await run(["engine"], env)).stdout.split("\n")[2], "project: none — this runs inside the plugin's own directory, which carries no engine");
    // the engine's own repository, not built here: its build is the engine, not npm's package
    const repository = scratch("a3dfm-project-");
    for (const dir of ["packages/core", "packages/wasm"]) mkdirSync(join(repository, dir), { recursive: true });
    writeFileSync(join(repository, "package.json"), '{ "name": "a3dfm", "private": true }\n');
    const unbuilt = await run(["engine"], env, repository);
    assert.equal(unbuilt.stdout.split("\n")[2], "project: the engine's own repository, not built here — npm run build makes the pair a tool loads");
    assert.equal(unbuilt.stdout.split("\n")[3], `a tool here refuses: this is the engine's own repository, and its build is not here: the plugin and the engine are made together, so \`npm run build\` makes the pair a tool loads (the release build under _build); or ${AT_HAND}. ${runsOn()}`);
    // what the release page serves that is not the version is not put into a project
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: `${site.url}a3dfm@${NEWER}/` }, null, 2)}\n`);
    const fourth = scratch("a3dfm-project-");
    const tampered = await run(["engine", "install"], { ...env, PLUGIN_DATA: join(data, "tampered") }, fourth);
    assert.equal(tampered.status, 1);
    assert.match(tampered.stderr, new RegExp(`^error: runtime\\.js not had from ${quoted(site.url)}a3dfm@${quoted(NEWER)}/: ${quoted(site.url)}a3dfm@${quoted(NEWER)}/runtime\\.js: other bytes than the version's \\(SHA-256 \\w{12}…\\)\n$`));
    assert.equal(existsSync(join(fourth, "engine")), false);
    // an address the plugin names that serves nothing is no advice: said, with the way that
    // works, and nothing kept of the asking
    writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
    const noCdn = await run(["engine", "install", "--way", "cdn"], { ...env, PLUGIN_DATA: join(data, "no-cdn") }, page);
    assert.equal(noCdn.status, 1);
    assert.equal(noCdn.stdout, "the address named for engine alpha.26.12.24, http://127.0.0.1:1/, serves nothing a tool can reach: a page cannot load the engine from it yet. a3dfm engine install --way offline brings it in as the project's own files instead (from http://127.0.0.1:1/)\n".replace("alpha.26.12.24", VERSION));
    assert.equal(existsSync(join(data, "no-cdn", "engine")), false, "an address that serves nothing leaves nothing behind");
    assert.deepEqual(readdirSync(page), []);
    // forget drops what a tool kept
    assert.equal((await run(["engine", "forget"], env, fourth)).stdout, `what a tool kept of engine ${VERSION} and of the older versions this plugin runs on is dropped\n`);
    assert.deepEqual(readdirSync(join(env.PLUGIN_DATA, "engine")), []);
  } finally {
    await site.close();
  }
});

test("an engine version's files travel in its tag: dist.mjs writes dist/ from the build, held to the version the plugin follows", async () => {
  const home = await release();
  const lock = { version: VERSION, cdn: LOCK.cdn, sha256: weigh(home) };
  const out = scratch("a3dfm-dist-");
  // a build of other bytes is refused before anything is written
  await assert.rejects(stageDist({ from: otherRelease(home), out, lock }), new RegExp(`runtime\\.js is not the engine ${quoted(VERSION)} the plugin follows: SHA-256 [0-9a-f]{64}, plugin/engine\\.json says [0-9a-f]{64} for engine ${quoted(VERSION)}\\. Bind the plugin to this engine version's files first`));
  await assert.rejects(stageDist({ from: scratch("a3dfm-nothing-"), out, lock }), /engine-gc\.wasm is missing: build first/);
  assert.deepEqual(readdirSync(out), []);
  // and so is a build that names a commit as its source though it weighs what the plugin
  // follows: no commit holds the build of its own hash, so a version's files name the engine's tag
  const commit = "0".repeat(40);
  const byCommit = scratch("a3dfm-dist-commit-");
  await publish({ to: byCommit, source: { commit, url: `https://github.com/asdshuaishuai/a3dfm/tree/${commit}`, note: "" } });
  const boundToIt = { version: VERSION, cdn: LOCK.cdn, sha256: weigh(byCommit) };
  const naming = await stageDist({ from: byCommit, out, lock: boundToIt }).then(() => "", (error) => error.message);
  assert.match(naming, new RegExp(`engine-gc\\.wasm names https://github\\.com/asdshuaishuai/a3dfm/tree/${commit}: a version's files name its tag, https://github\\.com/asdshuaishuai/a3dfm/tree/${quoted(VERSION)}, so that building the tag gives them back \\(before the tag exists: A3DFM_SOURCE_REF=${quoted(VERSION)} npm run build\\)`));
  assert.equal(naming.split(" names ").length - 1, 3, "each of the three files is judged");
  assert.deepEqual(readdirSync(out), []);
  // the tag is the version: a lock whose CDN address mirrors another tag, or that names
  // something that is no engine version, is refused whatever the files are
  const elsewhere = await stageDist({ from: home, out, lock: { ...lock, cdn: `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@${NEWER}/dist/` } }).then(() => "", (error) => error.message);
  assert.equal(elsewhere, `plugin/engine.json's cdn address mirrors the tag ${NEWER}, and the tag of the engine ${VERSION} is the version itself: ${addresses(VERSION, "https://github.com/asdshuaishuai/a3dfm").cdn}`);
  await assert.rejects(stageDist({ from: home, out, lock: { ...lock, version: "alpha-2026.12.23" } }), /plugin\/engine\.json names "alpha-2026\.12\.23" as the engine version the plugin follows, which is not one \(alpha\|beta\|rc\.<YY>\.<M>\.<D>\)/);
  await assert.rejects(checkDist({ dir: home, lock: { ...lock, version: "0.1.0" } }), /which is not one/);
  assert.deepEqual(readdirSync(out), []);
  // the version's bytes: the three files and their sums, and nothing else
  const staged = await stageDist({ from: home, out, lock });
  assert.deepEqual([staged.version, staged.files], [VERSION, 4]);
  assert.deepEqual(readdirSync(out), [...DIST_FILES, "SHA256SUMS"].sort());
  for (const file of ENGINE) assert.equal(sha256(join(out, file)), lock.sha256[file], file);
  assert.equal(readFileSync(join(out, "SHA256SUMS"), "utf8"), DIST_FILES.map((file) => `${lock.sha256[file]}  ${file}\n`).join(""));
  // judged as it stands — the bytes of the version the plugin follows, and sums that hold —
  // until a file is changed under them or the sums no longer list the files
  assert.deepEqual(await checkDist({ dir: out, lock }), { version: VERSION, dir: out, files: [...DIST_FILES, "SHA256SUMS"].sort() });
  const honest = readFileSync(join(out, "runtime.js"));
  writeFileSync(join(out, "runtime.js"), `${honest}\n// another build\n`);
  await assert.rejects(checkDist({ dir: out, lock }), new RegExp(`runtime\\.js is not the engine ${quoted(VERSION)} the plugin follows`));
  writeFileSync(join(out, "runtime.js"), honest);
  writeFileSync(join(out, "SHA256SUMS"), `${readFileSync(join(out, "SHA256SUMS"), "utf8").trim().split("\n").slice(1).join("\n")}\n`);
  await assert.rejects(checkDist({ dir: out, lock }), /SHA256SUMS lists the three files by name/);
  writeFileSync(join(out, "SHA256SUMS"), DIST_FILES.map((file) => `${lock.sha256[file]}  ${file}\n`).join(""));
  writeFileSync(join(out, "extra.txt"), "");
  await assert.rejects(checkDist({ dir: out, lock }), / holds SHA256SUMS, engine-gc\.wasm, engine\.wasm, extra\.txt, runtime\.js: the three files and SHA256SUMS, and nothing else$/);
  // the command: another version's bytes are refused with the reason, a word that is not a
  // flag is the usage
  const command = spawnSync(process.execPath, ["scripts/dev/dist.mjs", "--from", otherRelease(home), "--out", scratch("a3dfm-dist-")], { encoding: "utf8" });
  assert.equal(command.status, 1);
  assert.match(command.stderr, new RegExp(`^dist: .*\\/(engine-gc\\.wasm|engine\\.wasm|runtime\\.js) is not the engine ${quoted(VERSION)} the plugin follows: SHA-256 [0-9a-f]{64}, plugin\\/engine\\.json says [0-9a-f]{64} for engine ${quoted(VERSION)}\\. Bind the plugin`));
  const usage = spawnSync(process.execPath, ["scripts/dev/dist.mjs", "--elsewhere"], { encoding: "utf8" });
  assert.equal(usage.status, 2);
  assert.match(usage.stderr, /^usage: node scripts\/dev\/dist\.mjs/);
});

test("the tree carries the engine version's dist/ with the plugin following it: what engine.json says, named for the version's tag", async () => {
  // dist/ as the version's commit holds it — the three files, their sums, the source each names
  // — so that a CDN serves from the tag's tree what building the tag gives back
  const held = await checkDist();
  assert.equal(held.version, VERSION);
  assert.equal(held.dir, resolve("dist"));
  assert.deepEqual(held.files, [...DIST_FILES, "SHA256SUMS"].sort());
  assert.match(readFileSync(join("dist", "runtime.js"), "utf8").slice(0, 4096), new RegExp(`Corresponding source: https://github\\.com/asdshuaishuai/a3dfm/tree/${quoted(VERSION)}\\b`));
});

test("the quickstart of an engine release is the guide's page beside the version's three files, flat: one zip on every machine and in every time zone", async () => {
  const out = scratch("a3dfm-quickstart-");
  // dist/ is judged first, as dist.mjs judges it: a tree without the version's files makes none
  const elsewhere = scratch("a3dfm-quickstart-nothing-");
  await assert.rejects(quickstart({ out, root: elsewhere }), /\/engine-gc\.wasm is missing/);
  // the page is the guide's own example, read from its section: a guide without it makes none
  const noExample = scratch("a3dfm-quickstart-no-example-");
  cpSync("dist", join(noExample, "dist"), { recursive: true });
  mkdirSync(join(noExample, "docs"));
  writeFileSync(join(noExample, "docs", "usage.md"), "# a guide without the section\n");
  await assert.rejects(quickstart({ out, root: noExample }), /docs\/usage\.md has no section ### 2\.1 for the quickstart to read its page from/);
  writeFileSync(join(noExample, "docs", "usage.md"), "### 2.1\n```html\n<p>not a page</p>\n```\n");
  await assert.rejects(quickstart({ out, root: noExample }), /the minimal page is not where the quickstart reads it from: the html block of docs\/usage\.md's section ### 2\.1/);
  assert.deepEqual(readdirSync(out), []);
  // the page, the three files of dist/ — the version the plugin follows — and nothing else
  const made = await quickstart({ out });
  assert.equal(made.version, VERSION);
  assert.equal(basename(made.archive), "quickstart.zip");
  assert.deepEqual(made.entries, ["engine-gc.wasm", "engine.wasm", "index.html", "runtime.js"]);
  assert.equal(made.digest, sha256(made.archive));
  const page = readFileSync(join(out, "quickstart", "index.html"), "utf8");
  assert.equal(page, await quickstartPage());
  assert.match(page, /from "\.\/runtime\.js"/);
  assert.match(page, /load_agent_field\("\.\/engine-gc\.wasm", "\.\/engine\.wasm"\)/);
  for (const file of ENGINE) assert.equal(sha256(join(out, "quickstart", file)), LOCK.sha256[file], file);
  // unpacked: four files, flat, each named with the version's date at 00:00 by the world's clock
  // (a zip's time carries no zone of its own)
  const unpacked = join(out, "unpacked");
  assert.equal(spawnSync("unzip", ["-q", made.archive, "-d", unpacked], { env: ZIPPED_IN }).status, 0);
  assert.deepEqual(readdirSync(unpacked), made.entries);
  for (const file of made.entries) assert.equal(statSync(join(unpacked, file)).mtimeMs, midnight(VERSION) * 1000, file);
  // the same zip again, and by other processes whose clocks are other time zones'
  assert.equal((await quickstart({ out: join(out, "again") })).digest, made.digest);
  for (const [zone, name] of [["UTC", "utc"], ["Asia/Shanghai", "shanghai"], ["America/New_York", "new-york"]]) {
    const dir = join(out, `zone-${name}`);
    const packed = spawnSync(process.execPath, ["scripts/dev/quickstart.mjs", "--out", dir], { encoding: "utf8", env: { ...process.env, TZ: zone } });
    assert.equal(packed.status, 0, `${zone}: ${packed.stderr}`);
    assert.equal(packed.stdout.trim().split(/\s+/).at(-1), made.digest, `packed with the clock of ${zone}`);
    assert.equal(sha256(join(dir, "quickstart.zip")), made.digest);
  }
  // the command: a word that is not a flag is the usage
  const usage = spawnSync(process.execPath, ["scripts/dev/quickstart.mjs", "--elsewhere"], { encoding: "utf8" });
  assert.equal(usage.status, 2);
  assert.match(usage.stderr, /^usage: node scripts\/dev\/quickstart\.mjs/);
});

test("the command line packs where it is told to, and refuses what it does not understand", async () => {
  const { out } = await thePackage();
  const run = (...args) => spawnSync(process.execPath, [join("scripts/dev/pack.mjs"), ...args], { encoding: "utf8" });
  const packed = run("--out", out, "--no-zip", "--allow-dirty");
  assert.equal(packed.status, 0, packed.stderr);
  assert.match(packed.stdout, /a3dfm\/  \d+ files/);
  // a flag without its value, and a word that is not a flag: the usage and exit 2
  assert.equal(run("--out").status, 2);
  assert.match(run("--out").stderr, /usage: node scripts\/dev\/pack\.mjs/);
  assert.equal(run("--elsewhere", out).status, 2);
  assert.equal(run("--help").status, 2);
});

test("a package is a release and names one commit: a tree with changes in it is refused, and names what changed", async () => {
  // judged where git sees the tree as its own; off a repository the pack has no commit to name
  if (!own()) return;
  const out = scratch("a3dfm-plugin-dirty-");
  const packed = pack({ out, zip: false });
  if (trackedChanges()) {
    await assert.rejects(packed, /the tree has changes in it/);
    assert.deepEqual(readdirSync(out), []);
  } else {
    assert.equal((await packed).archive, null);
  }
});

test("a file that was never committed under plugin/ does not travel with it", async () => {
  if (!own()) return;
  const out = scratch("a3dfm-plugin-stray-");
  const stray = join("plugin", "scenes", "zz-never-committed.mjs");
  writeFileSync(stray, "export default () => {};\n");
  try {
    const before = trackedChanges();
    // refused, naming it when it is the only change; nothing is written
    await assert.rejects(pack({ out, zip: false }), before ? /the tree has changes in it/ : /the tree has changes in it \([^)]*zz-never-committed\.mjs/);
    assert.deepEqual(readdirSync(out), []);
    // and with --allow-dirty — a package that is not a release — it travels, as the refusal said
    // it would: dropped, the package would lack a file a tracked one imports
    const packed = await pack({ out, zip: false, release: "stray", allowDirty: true });
    assert.ok(readdirSync(join(packed.target, "scenes")).includes("zz-never-committed.mjs"));
  } finally {
    rmSync(stray, { force: true });
  }
});

test("the command line's header is its one description: help prints a command's lines, and a flag they do not name is refused", () => {
  const cli = read("lib/cli.mjs");
  // the header by command, read the way the command line reads it at run time
  const header = new Map();
  let last = null;
  for (const line of cli.split("\n")) {
    const start = /^\/\/ {3}a3dfm (\S+)/.exec(line);
    if (start) {
      last = header.get(start[1]) ?? [];
      last.push(line);
      header.set(start[1], last);
      continue;
    }
    if (/^\/\/ {20,}\S/.test(line) && last) last.push(line);
  }
  const table = /const commands = \{([^}]+)\};/.exec(cli)[1];
  const entries = [...table.matchAll(/(\w+): (?:(\([^)]*\) => )?(\w+))/g)].map((match) => ({ name: match[1], fn: match[3] }));
  const named = (name) => new Set([...(header.get(name) ?? []).join("\n").matchAll(/--([a-z][a-z0-9-]*)/g)].map((match) => match[1]));
  // every command has its lines, a command with several forms has a line for each, and the
  // flags its code reads and the flags its lines name are the same flags: a flag either side
  // did not know about was how --grid, --max-diff, --min-within16, --min-psnr and visual's
  // --session, --width and --height went undocumented (2026-12-23)
  for (const { name, fn } of entries) {
    assert.ok(header.has(name), `${name} has no line in the header of plugin/lib/cli.mjs`);
    if (fn === "serveMain") continue;
    const at = cli.search(new RegExp(`^async function ${fn}\\(`, "m"));
    assert.ok(at >= 0, `${name}: no function ${fn}`);
    const body = cli.slice(at, cli.indexOf("\n}\n", at));
    const readFlags = new Set([...body.matchAll(/options(?:\.(\w+)|\["([\w-]+)"\])/g)].map((match) => match[1] ?? match[2]));
    // diff and visual read their thresholds through visualThresholds
    const shared = ["commandDiff", "commandVisual"].includes(fn) ? ["max-mean", "max-diff", "min-within16", "min-ssim", "min-iou", "min-edge-iou", "min-psnr"] : [];
    const set = named(name);
    assert.deepEqual([...readFlags].filter((flag) => flag !== "positionals" && !set.has(flag) && !shared.includes(flag)), [], `${name} reads a flag its lines do not name`);
    assert.deepEqual([...set].filter((flag) => !readFlags.has(flag) && !shared.includes(flag)), [], `${name}: its lines name a flag nothing reads`);
  }
  assert.deepEqual([...header.keys()], ["mcp", "schema", "inspect", "lint", "observe", "gym", "rsi", "sheet", "diff", "visual", "repair", "criteria", "tiers", "engine", "spec", "hook", "hooks", "doctor", "version"]);
  const run = (...args) => spawnSync(process.execPath, [join(PLUGIN, "bin", "a3dfm.mjs"), ...args], { encoding: "utf8" });
  // help prints a command's own lines from the header, under either spelling — a command as it
  // is typed, `a3dfm <command>`, never as the repository's path to it
  const sheet = run("help", "sheet");
  assert.equal(sheet.status, 0);
  assert.match(sheet.stdout, /^a3dfm sheet scene\.mjs --ticks 0,30,60 \[--out file\.png\]\n {22}\[--backend webgl2\|webgpu\] \[--session ep\.json\]\n/);
  assert.equal(run("sheet", "--help").status, 0);
  assert.equal(run("sheet", "--help").stdout, sheet.stdout);
  assert.match(run("help", "criteria").stdout, /^a3dfm criteria list[^\n]*\n {22}[^\n]*\na3dfm criteria run[^\n]*\n/);
  assert.match(run("help", "spec").stdout, /round end \[--slug S\] --gate pass\|fail \[--receipt receipt\.json\]/);
  assert.match(run("help", "gym").stdout, /^a3dfm gym reset scene\.mjs[^\n]*\na3dfm gym step/);
  // no command's lines name the repository's path to the entry (a scene's own .mjs is an
  // argument, and stays): the entry is said once, in the prose above the list
  for (const name of header.keys()) assert.doesNotMatch(run("help", name).stdout, /plugin\/bin/, `${name}'s lines name a path`);
  // the list, on either spelling, and the two flags read before any command
  const list = run("help");
  assert.equal(list.status, 0);
  assert.equal(run("--help").stdout, list.stdout);
  assert.equal(run("-h").stdout, list.stdout);
  assert.equal(run().status, 2);
  assert.equal(run("help", "bogus").status, 2);
  assert.match(run("help", "bogus").stderr, /^a3dfm: no command "bogus"\n\nusage: a3dfm <command> \.\.\.\n/);
  assert.match(list.stdout, /(^|\n)  tiers {6}the page's quality tiers as JSON\n/);
  assert.match(list.stdout, /\n  help {7}this list, or one command's own lines: help sheet/);
  const version = JSON.parse(run("--version", "--json").stdout);
  // the plugin's own version, and apart from it the engine version it follows
  assert.equal(version.a3dfm, PLUGIN_VERSION);
  assert.deepEqual(version.follows, { engine: VERSION, runsOn: [VERSION, ...LOCK.compatible.map((entry) => entry.version)] });
  assert.match(run("engine").stdout, new RegExp(`^this plugin \\(${quoted(PLUGIN_VERSION)}\\) follows engine ${quoted(VERSION)} \\(Protocol \\d+ / Plan \\d+\\)\n${theWindow}\n`));
  assert.match(run("-v").stdout, new RegExp(`^a3dfm ${version.a3dfm.replace(/\./g, "\\.")}`));
  // a flag a command does not take ends it before anything runs, with the one meant and its own lines
  const scene = join(PLUGIN, "scenes", "orbital.mjs");
  const misspelt = run("lint", scene, "--tickk", "5");
  assert.equal(misspelt.status, 2);
  assert.equal(misspelt.stdout, "");
  assert.match(misspelt.stderr, /^a3dfm lint: no flag --tickk \(did you mean --tick\?\)\n\na3dfm lint scene\.mjs \[--tick N\]/);
  assert.match(run("inspect", "--json").stderr, /^a3dfm inspect: no flag --json\n\n/);
  // a name that is no name's neighbour gets no guess
  assert.match(run("criteria", "receipt", "--out", "x.json", "--bogus").stderr, /^a3dfm criteria: no flag --bogus\n\n/);
  assert.match(run("criteria", "receipt", "--out", "x.json", "--browsr").stderr, /^a3dfm criteria: no flag --browsr \(did you mean --browser\?\)\n\n/);
  assert.match(run("sheet", scene, "--widht", "600").stderr, /^a3dfm sheet: no flag --widht \(did you mean --width\?\)/);
  assert.match(run("hooks", "status", "--format", "claude").stderr, /^a3dfm hooks: no flag --format\n\na3dfm hooks/);
  // and a flag a command does take still runs: lint at tick 60 reads the scene
  const linted = run("lint", scene, "--tick", "60", "--json");
  assert.equal(linted.status, 0, linted.stderr);
  assert.equal(JSON.parse(linted.stdout).tick, 60);
});

test("what a run wrote is waited for before the process goes: a stream that still holds something is waited for, one that holds nothing is not", async () => {
  // the entry ends every run through exit (plugin/lib/exit.mjs): on macOS a pipe takes what is
  // written to it after the write returns, and a process that exits at once loses what is still
  // on its way — `schema`'s answer arrived as the first 65 536 bytes of 80 524, the pipe's room
  const went = process.exit;
  const exits = [];
  process.exit = (code) => exits.push({ code, at: performance.now() });
  try {
    let pending = true;
    let landed = 0;
    const slow = {
      destroyed: false,
      get writableLength() { return pending ? 1 : 0; },
      write: (chunk, done) => {
        assert.equal(chunk, "", "what waits for a stream is an empty write, queued behind what is there");
        setTimeout(() => { pending = false; landed += 1; done(); }, 40);
      },
    };
    const quiet = { destroyed: false, writableLength: 0, write: () => assert.fail("a stream that holds nothing is not written to") };
    const closed = { destroyed: true, writableLength: 1, write: () => assert.fail("a destroyed stream is not written to") };
    const started = performance.now();
    await exit(7, [slow, quiet, closed]);
    assert.equal(exits.length, 1, "the process goes once");
    assert.equal(exits[0].code, 7, "with the code it was given");
    assert.ok(exits[0].at - started >= 35, `the process went ${Math.round(exits[0].at - started)} ms after the start`);
    assert.equal(landed, 1);
  } finally {
    process.exit = went;
  }
});

// a repository of one's own holding a plugin — its two manifests, an engine.json and an entry
// point — and the engine version's files under dist/, for what a release asks of the commit: the
// modes it records, and whether it says what its tag says. Its directories are this repository's
// scratch, beside the others; git runs there with no configuration of the machine's, so a hook or
// a signature of the user's does not answer. `plugin` is the plugin's version, `engine` the
// engine version it follows, `abi` what the plugin is written against, and `sums` what its
// dist/ says of the three files
function pluginRepository(name, { plugin, engine, abi = { protocol: 74, plan: 75 }, sums = null }) {
  const root = scratch(name);
  const env = { ...process.env, GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1", GIT_AUTHOR_NAME: "a3dfm tests", GIT_AUTHOR_EMAIL: "tests@example.invalid", GIT_COMMITTER_NAME: "a3dfm tests", GIT_COMMITTER_EMAIL: "tests@example.invalid" };
  const run = (args) => {
    const done = spawnSync("git", args, { cwd: root, encoding: "utf8", env });
    assert.equal(done.status, 0, `${args.join(" ")}: ${done.stderr}`);
    return done.stdout.trim();
  };
  const write = (file, content) => {
    mkdirSync(dirname(join(root, file)), { recursive: true });
    writeFileSync(join(root, file), content);
  };
  const lock = { version: engine, protocol: 74, plan: 75, ...addresses(engine, "https://github.com/asdshuaishuai/a3dfm"), sha256: { "runtime.js": "a".repeat(64), "engine-gc.wasm": "b".repeat(64), "engine.wasm": "c".repeat(64) }, compatible: [], abi };
  for (const file of ["plugin.json", ".claude-plugin/plugin.json"]) write(`plugin/${file}`, `${JSON.stringify({ name: "a3dfm", version: plugin }, null, 2)}\n`);
  write("plugin/engine.json", `${JSON.stringify(lock, null, 2)}\n`);
  write("plugin/bin/a3dfm.mjs", "#!/usr/bin/env node\n");
  chmodSync(join(root, "plugin/bin/a3dfm.mjs"), 0o755);
  write("plugin/README.md", "a plugin of four files\n");
  write("dist/SHA256SUMS", Object.entries(sums ?? lock.sha256).map(([file, digest]) => `${digest}  ${file}\n`).join(""));
  run(["init", "-q"]);
  run(["add", "--", "plugin", "dist"]);
  run(["commit", "-q", "-m", "a plugin following an engine version"]);
  const place = (label) => {
    const dir = join(root, label);
    mkdirSync(dir, { recursive: true });
    return dir;
  };
  const commit = (message) => run(["commit", "-q", "-a", "-m", message]);
  return { root, run, place, lock, write: (file, content) => write(file, content), commit, tag: (name) => run(["tag", "-a", name, "-m", name]) };
}

test("a package gives each file the mode the commit records, whatever the checkout gave it: one commit, one zip on every machine", async () => {
  const repo = pluginRepository("a3dfm-plugin-modes-", { plugin: `${VERSION}.ver1`, engine: VERSION });
  const first = await pack({ root: repo.root, out: repo.place("first"), zip: true });
  const digest = sha256(first.archive);
  // the commit records 100755 for the entry and 100644 for the rest: the package says 755 and 644
  assert.equal(statSync(join(first.target, "bin/a3dfm.mjs")).mode & 0o777, 0o755);
  assert.equal(statSync(join(first.target, "README.md")).mode & 0o777, 0o644);
  // the checkout says 700, then 777 — a umask of 002 gives 775 on this machine where CI gives
  // 755, which is how one commit came to two digests (2026-12-23). The index still says 100755,
  // so the zip is the same bytes
  for (const mode of [0o700, 0o777]) {
    chmodSync(join(repo.root, "plugin", "bin", "a3dfm.mjs"), mode);
    assert.equal(repo.run(["status", "--porcelain", "--untracked-files=no"]), "");
    const again = await pack({ root: repo.root, out: repo.place(`again-${mode.toString(8)}`), zip: true });
    assert.equal(sha256(again.archive), digest, `the checkout's ${mode.toString(8)} reached the zip`);
    assert.equal(statSync(join(again.target, "bin/a3dfm.mjs")).mode & 0o777, 0o755);
  }
  // the same commit packed by other processes whose clocks are other time zones': the same zip.
  // A zip entry names its file's time as the machine's clock shows it, and one commit was three
  // archives in three zones (2026-12-24) until the archiver was given the world's clock
  for (const [zone, name] of [["UTC", "utc"], ["Asia/Shanghai", "shanghai"], ["America/New_York", "new-york"]]) {
    const dir = repo.place(`zone-${name}`);
    const elsewhere = spawnSync(process.execPath, ["--input-type=module", "-e", "const { pack } = await import(process.argv[1]); console.log((await pack({ root: process.argv[2], out: process.argv[3] })).archive);", "--", pathToFileURL(resolve("scripts/dev/pack.mjs")).href, repo.root, dir], { encoding: "utf8", env: { ...process.env, TZ: zone } });
    assert.equal(elsewhere.status, 0, `${zone}: ${elsewhere.stderr}`);
    assert.equal(sha256(elsewhere.stdout.trim()), digest, `packed with the clock of ${zone}`);
  }
  // and unpacked, the entry is 755 and the rest 644: the bit survives the zip and nothing more travels
  const unpacked = repo.place("unpacked");
  assert.equal(spawnSync("unzip", ["-q", first.archive, "-d", unpacked]).status, 0);
  assert.equal(statSync(join(unpacked, "a3dfm", "bin", "a3dfm.mjs")).mode & 0o777, 0o755);
  assert.equal(statSync(join(unpacked, "a3dfm", "README.md")).mode & 0o777, 0o644);
  // and each file carries the commit's time, not this machine's and not the year 2062 (this
  // commit carries no tag, so the package is no release): utimes takes a number as seconds, and
  // the pack had given it milliseconds. The archive names the time by the world's clock and
  // carries no zone of its own, so it is read by that clock (a zip's time is good to two
  // seconds: an odd one comes back the even one after it)
  const clocked = repo.place("clocked");
  assert.equal(spawnSync("unzip", ["-q", first.archive, "-d", clocked], { env: ZIPPED_IN }).status, 0);
  const committed = Number(repo.run(["show", "-s", "--format=%ct", "HEAD"])) * 1000;
  const unpackedAt = statSync(join(clocked, "a3dfm", "README.md")).mtimeMs;
  assert.ok(Math.abs(unpackedAt - committed) < 2000, `README.md unpacked at ${new Date(unpackedAt).toISOString()}, the commit is at ${new Date(committed).toISOString()}`);
  assert.equal(new Date(unpackedAt).getUTCFullYear(), new Date().getUTCFullYear(), "the zip says a date of this year");
});

test("a commit that carries the plugin's tag is a release, and says what its tag says — or no package is made of it", async () => {
  const tag = `${VERSION}.ver1`;
  const one = `plugin/plugin.json says "${tag}" and the tag says ${VERSION}.ver2: the tag is the version, in one spelling`;
  const two = `plugin/.claude-plugin/plugin.json says "${tag}" and the tag says ${VERSION}.ver2: the tag is the version, in one spelling`;
  const repo = pluginRepository("a3dfm-plugin-release-", { plugin: tag, engine: VERSION });
  // no tag on the commit: a package that is not a release, named `v` and the plugin's version
  assert.equal(releaseName(repo.root), null);
  assert.equal((await pack({ root: repo.root, out: repo.place("unreleased"), zip: false })).release, `v${tag}`);
  // the engine's tag on the same commit is not the plugin's: the two are released apart
  repo.tag(VERSION);
  assert.equal(releaseName(repo.root), null);
  assert.equal((await pack({ root: repo.root, out: repo.place("engine-tag"), zip: false })).release, `v${tag}`);
  // the plugin's tag beside it: the commit says what it says, and the package is named by it
  repo.tag(tag);
  assert.equal(releaseName(repo.root), tag);
  assert.deepEqual(releaseFaults(repo.run, repo.root, tag), []);
  const release = await pack({ root: repo.root, out: repo.place("release"), zip: true });
  assert.equal(release.release, tag);
  assert.equal(basename(release.archive), `a3dfm-plugin-${tag}.zip`);
  // a release's files carry the version's date, not the commit's time: the zip is the same bytes
  // whichever commit of the plugin's content it is packed from, and wherever it is packed — the
  // same commit packed again after its own time was made another
  for (const [zone, name] of [["Asia/Shanghai", "shanghai"], ["America/New_York", "new-york"]]) {
    const dir = repo.place(`zone-${name}`);
    const elsewhere = spawnSync(process.execPath, ["--input-type=module", "-e", "const { pack } = await import(process.argv[1]); console.log((await pack({ root: process.argv[2], out: process.argv[3] })).archive);", "--", pathToFileURL(resolve("scripts/dev/pack.mjs")).href, repo.root, dir], { encoding: "utf8", env: { ...process.env, TZ: zone } });
    assert.equal(elsewhere.status, 0, `${zone}: ${elsewhere.stderr}`);
    assert.equal(sha256(elsewhere.stdout.trim()), sha256(release.archive), `packed with the clock of ${zone}`);
  }
  // the archive names the version's date at 00:00, and carries no zone of its own: read by the
  // world's clock it is that instant, read by a machine's it is that day's midnight where the
  // machine is
  const { year, month, day } = engineVersion(VERSION);
  assert.equal(midnight(VERSION) * 1000, Date.UTC(2000 + year, month - 1, day));
  const stamped = (env) => {
    const dir = repo.place(`dated-${env.TZ}`);
    assert.equal(spawnSync("unzip", ["-q", release.archive, "-d", dir], { env }).status, 0);
    return statSync(join(dir, "a3dfm", "README.md")).mtimeMs;
  };
  assert.equal(stamped(ZIPPED_IN), midnight(VERSION) * 1000);
  // That midnight is asked of a process whose clock is the zone's, never of this one's: a test
  // that read the date with this process's own clock was green on a machine of that zone and red
  // on CI, whose clock is UTC's
  const midnightIn = (zone) => Number(spawnSync(process.execPath, ["-e", `console.log(new Date(2000 + ${year}, ${month - 1}, ${day}).getTime())`], { encoding: "utf8", env: { ...process.env, TZ: zone } }).stdout);
  assert.equal(midnightIn("UTC"), midnight(VERSION) * 1000);
  for (const zone of ["Asia/Shanghai", "America/New_York"]) assert.equal(stamped({ ...process.env, TZ: zone }), midnightIn(zone), `read by a machine whose clock is ${zone}`);
  assert.equal(readFileSync(`${release.archive}.sha256`, "utf8"), `${sha256(release.archive)}  a3dfm-plugin-${tag}.zip\n`);
  // two plugin tags on one commit name the newer one: the package is named one way
  repo.tag(`${VERSION}.ver2`);
  assert.equal(releaseName(repo.root), `${VERSION}.ver2`);
  repo.run(["tag", "-d", `${VERSION}.ver2`]);
  assert.equal(releaseName(repo.root), tag);
  // the plugin changes and is tagged as its second iteration, but its manifests still say the
  // first: refused, each manifest named, and nothing written. A tag cannot be reused, so a
  // version is never released twice
  repo.write("plugin/README.md", "the second iteration\n");
  repo.commit("the plugin's second iteration, its manifests not brought along");
  repo.tag(`${VERSION}.ver2`);
  assert.deepEqual(releaseFaults(repo.run, repo.root, `${VERSION}.ver2`), [one, two]);
  const refused = repo.place("refused");
  // (assert.rejects matches a regular expression against the error's name and message together)
  await assert.rejects(pack({ root: repo.root, out: refused }), new RegExp(`${quoted(VERSION)}\\.ver2 does not say of this commit what a release of the plugin is:\n  ${quoted(one)}\n  ${quoted(two)}$`));
  assert.deepEqual(readdirSync(refused), []);
  // brought to the iteration its tag names — the tag moved onto the commit that says it — it is
  // a release
  for (const file of ["plugin.json", ".claude-plugin/plugin.json"]) repo.write(`plugin/${file}`, `${JSON.stringify({ name: "a3dfm", version: `${VERSION}.ver2` }, null, 2)}\n`);
  repo.commit("the manifests say the second iteration");
  repo.run(["tag", "-d", `${VERSION}.ver2`]);
  repo.tag(`${VERSION}.ver2`);
  assert.deepEqual(releaseFaults(repo.run, repo.root, `${VERSION}.ver2`), []);
  assert.equal((await pack({ root: repo.root, out: repo.place("second"), zip: false })).release, `${VERSION}.ver2`);
  // a tag that is not a plugin's version names no release of the plugin, whatever the manifests say
  const says = (tag, file) => `plugin/${file} says "${VERSION}.ver2" and the tag says ${tag}: the tag is the version, in one spelling`;
  assert.deepEqual(releaseFaults(repo.run, repo.root, VERSION), [says(VERSION, "plugin.json"), says(VERSION, ".claude-plugin/plugin.json"), `${VERSION} is not a plugin's version (${VERSION}.ver1): the engine version it follows, a dot, ver and its iteration`]);
  assert.deepEqual(releaseFaults(repo.run, repo.root, `${VERSION}.ver0`).at(-1), `${VERSION}.ver0 is not a plugin's version (${VERSION}.ver1): the engine version it follows, a dot, ver and its iteration`);
  // the engine version the tag names is the one the plugin follows
  const other = pluginRepository("a3dfm-plugin-release-engine-", { plugin: `${OLDER}.ver1`, engine: OLDER });
  other.tag(tag);
  assert.deepEqual(releaseFaults(other.run, other.root, tag), [
    `plugin/plugin.json says "${OLDER}.ver1" and the tag says ${tag}: the tag is the version, in one spelling`,
    `plugin/.claude-plugin/plugin.json says "${OLDER}.ver1" and the tag says ${tag}: the tag is the version, in one spelling`,
    `the plugin follows engine ${OLDER}, and this release's name says engine ${VERSION}`,
    `engine ${VERSION}, which this release's name says the plugin follows, has no tag: an engine version is released by its tag, and the plugin's addresses lead to it`,
  ]);
  // a release is written against the engine version it follows: an ABI ahead of it is a breaking
  // change of the engine that is not released yet — no plugin is released on it
  const ahead = pluginRepository("a3dfm-plugin-release-abi-", { plugin: tag, engine: VERSION, abi: { protocol: 75, plan: 76 } });
  ahead.tag(tag);
  assert.deepEqual(releaseFaults(ahead.run, ahead.root, tag), [
    "the plugin is written against Protocol 75 / Plan 76 (abi), and the engine version it follows speaks Protocol 74 / Plan 75: a release is written against the engine version it follows, so the engine version this checkout built is not released yet, or abi was not brought back",
    `engine ${VERSION}, which this release's name says the plugin follows, has no tag: an engine version is released by its tag, and the plugin's addresses lead to it`,
  ]);
  // the engine version is released by its own tag, and the tree carries its files
  const loose = pluginRepository("a3dfm-plugin-release-loose-", { plugin: `${NEWER}.ver1`, engine: NEWER });
  loose.write("dist/SHA256SUMS", `${"d".repeat(64)}  runtime.js\n${"b".repeat(64)}  engine-gc.wasm\n${"c".repeat(64)}  engine.wasm\n`);
  loose.commit("dist/ says something else");
  loose.tag(`${NEWER}.ver1`);
  assert.deepEqual(releaseFaults(loose.run, loose.root, `${NEWER}.ver1`), [
    `engine ${NEWER}, which this release's name says the plugin follows, has no tag: an engine version is released by its tag, and the plugin's addresses lead to it`,
    `dist/runtime.js in the commit's tree is not the engine ${NEWER} the plugin follows: the tree says ${"d".repeat(64)}, plugin/engine.json says ${"a".repeat(64)} (node scripts/dev/dist.mjs writes dist/ from the version's build)`,
  ]);
  // with the engine's tag, and only that fault left: still no package
  loose.tag(NEWER);
  assert.equal(releaseFaults(loose.run, loose.root, `${NEWER}.ver1`).length, 1);
  const still = loose.place("still");
  await assert.rejects(pack({ root: loose.root, out: still }), /dist\/runtime\.js in the commit's tree is not the engine/);
  assert.deepEqual(readdirSync(still), []);
});

test("a server whose engine cannot be loaded stays up: a tool called long after the start is answered with the reminder, not silence", async () => {
  const { bin, root, data } = await theUnpacked();
  const empty = scratch("a3dfm-project-");
  const client = mcpClient(bin, ["mcp"], { cwd: empty, env: { PATH: process.env.PATH, PLUGIN_ROOT: root, PLUGIN_DATA: join(data, "late") } });
  // a dead server answers nothing: every ask is raced against a clock
  const ask = (method, params) => Promise.race([
    client.send(method, params),
    new Promise((done) => setTimeout(() => done({ error: { message: `no answer to ${method}: the server is gone (exit ${client.child.exitCode})` } }), 8000)),
  ]);
  try {
    // longer than a load takes: the failure is old news, and nobody is waiting on it
    await new Promise((done) => setTimeout(done, 1200));
    const listed = await ask("tools/list", MCP_MODERN);
    assert.equal(listed.result?.tools?.length, 9, listed.error?.message);
    const answer = await ask("tools/call", { ...MCP_MODERN, name: "inspect", arguments: { topic: "camera" } });
    assert.equal(answer.result?.isError, true, answer.error?.message);
    assert.equal(answer.result.content.map((item) => item.text ?? "").join("\n"), `error inspect: Error: this project holds no engine. ${runsOn()}. a3dfm engine install puts the files of engine ${VERSION} from http://127.0.0.1:1/ into engine/ (or, with --way cdn, gives its page the lines to load them from http://127.0.0.1:1/); offline, ${AT_HAND}`);
    // and it goes on answering
    assert.equal((await ask("tools/call", { ...MCP_MODERN, name: "inspect", arguments: {} })).result?.isError, true);
    assert.equal(client.child.exitCode, null, "the server is still up");
  } finally {
    await client.close();
  }
});

// a second unpacked copy, whose plugin runs on one older engine version besides the one it
// follows: what a release of the plugin has once engine versions that were not breaking came
// before the one it follows
let windowed = null;
const theWindowed = async () => {
  if (windowed) return windowed;
  const { out, archive } = await thePackage();
  const dir = join(resolve(out), "windowed");
  mkdirSync(dir, { recursive: true });
  assert.equal(spawnSync("unzip", ["-q", archive, "-d", dir]).status, 0);
  const root = join(dir, "a3dfm");
  const home = await release();
  const older = asVersion(home, OLDER);
  const lock = {
    ...LOCK,
    sha256: weigh(home),
    cdn: "http://127.0.0.1:1/",
    github: "http://127.0.0.1:1/",
    compatible: [{ version: OLDER, protocol: LOCK.protocol, plan: LOCK.plan, ...addresses(OLDER, "https://github.com/asdshuaishuai/a3dfm"), sha256: weigh(older) }],
  };
  writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
  windowed = { root, bin: join(root, "bin", "a3dfm.mjs"), data: join(dir, "data"), lock, home, older };
  return windowed;
};

test("a plugin runs on the engine versions of its window — the one it follows and the older ones it lists — and refuses the others, saying which side to upgrade", async () => {
  const site = await serveRelease();
  try {
    const copy = await theWindowed();
    const { home, older } = copy;
    // the copy names, for the release page, the address this test serves
    const lock = { ...copy.lock, github: `${site.url}a3dfm@${VERSION}/` };
    writeFileSync(join(copy.root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
    const env = { PLUGIN_DATA: join(copy.data, "window") };
    rmSync(env.PLUGIN_DATA, { recursive: true, force: true });
    const on = (args, extra = {}, project = null) => run(args, { ...env, ...extra }, project, copy);
    const two = `This plugin follows engine ${VERSION} and runs on it and on the older ${OLDER} — 2 of at most 5 engine versions`;
    const say = (where, named, why, upgrade, printed = true) => `${printed ? "error: " : ""}${where} holds ${named}, which is not compatible with this plugin (${PLUGIN_VERSION}): ${why}. ${two}. ${upgrade}; or use the plugin release that belongs to the engine this project has.\n`;
    // the window is at most five engine versions — the one followed and the older ones, newest
    // first, none twice, each a version's record — and it says the ABI the plugin is written against
    assert.deepEqual(compatibilityFaults(lock), []);
    const record = lock.compatible[0];
    const more = [-6, -9, -12].map((days) => ({ ...record, version: daysFrom(days), ...addresses(daysFrom(days), "https://github.com/asdshuaishuai/a3dfm") }));
    assert.deepEqual(compatibilityFaults({ ...lock, compatible: [record, ...more] }), [], "four older versions with the one followed: five, the most");
    assert.deepEqual(compatibilityFaults({ ...lock, compatible: [record, ...more, { ...record, version: daysFrom(-15) }] }), ["6 engine versions: a plugin runs on at most 5"]);
    assert.deepEqual(compatibilityFaults({ ...lock, compatible: [more[0], record] }), [`compatible is the older versions, newest first: ${record.version} does not come before ${more[0].version}`]);
    assert.deepEqual(compatibilityFaults({ ...lock, compatible: [record, record] }), [`compatible is the older versions, newest first: ${OLDER} does not come before ${OLDER}`]);
    assert.deepEqual(compatibilityFaults({ ...lock, compatible: [{ ...record, version: NEWER }] }), [`compatible is the older versions, newest first: ${NEWER} does not come before ${VERSION}`]);
    assert.deepEqual(compatibilityFaults({ ...lock, compatible: [{ ...record, version: VERSION }] }), [`compatible is the older versions, newest first: ${VERSION} does not come before ${VERSION}`]);
    assert.deepEqual(compatibilityFaults({ ...lock, compatible: "older" }), ["compatible: the older engine versions the plugin runs on, a list"]);
    assert.deepEqual(compatibilityFaults({ ...lock, abi: undefined }), ["abi: the Protocol and Plan it speaks"]);
    assert.deepEqual(compatibilityFaults({ ...lock, abi: { protocol: 74, plan: "75" } }), ["abi: the Protocol and Plan it speaks"]);
    const broken = [
      [{ version: "0.1.0" }, /compatible\[0\]: 0\.1\.0 is not an engine's version/],
      [{ version: "alpha.26.12.05" }, /compatible\[0\]: alpha\.26\.12\.05 is not an engine's version/],
      [{ cdn: undefined }, /compatible\[0\]: where it is had from \(npm, cdn, github\)/],
      [{ plan: "75" }, /compatible\[0\]: the Protocol and Plan it speaks/],
      [{ sha256: { ...record.sha256, "engine.wasm": "abc" } }, /compatible\[0\]: the SHA-256 of its three files/],
      [{ sha256: { ...record.sha256, "engine.wasm": undefined } }, /compatible\[0\]: the SHA-256 of its three files/],
      [null, /compatible\[0\] is not an engine version's record/],
    ];
    for (const [entry, fault] of broken) assert.match(compatibilityFaults({ ...lock, compatible: [entry && { ...record, ...entry }] }).join("\n"), fault);
    assert.match(compatibilityFaults({ ...lock, version: "alpha-2026.12.23" }).join("\n"), /the engine version the plugin follows: alpha-2026\.12\.23 is not an engine's version/);
    assert.deepEqual(compatibilityFaults(null), ["the engine version the plugin follows is not an engine version's record", "abi: the Protocol and Plan it speaks"]);
    // a directory at hand: the older version is an engine the plugin runs on, and said so
    const report = JSON.parse((await on(["doctor", "--json"], { A3DFM_ENGINE_HOME: older })).stdout);
    assert.deepEqual([report.follows.engine, report.follows.runsOn, report.engine.version], [VERSION, [VERSION, OLDER], OLDER]);
    assert.equal((await on(["inspect", "camera"], { A3DFM_ENGINE_HOME: older })).status, 0);
    assert.equal(spawnSync(copy.bin, ["version"], { encoding: "utf8", env: { PATH: process.env.PATH } }).stdout, `a3dfm ${PLUGIN_VERSION}  plugin a3dfm ${PLUGIN_VERSION}  follows engine ${VERSION}\n`);
    // offline: the project's files are the older version's: a tool runs on them where they lie,
    // and install brings the project to the version the plugin follows
    const offline = scratch("a3dfm-project-");
    mkdirSync(join(offline, "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(older, file), join(offline, "engine", file));
    assert.equal((await on(["inspect", "camera"], {}, offline)).status, 0);
    assert.equal((await on(["engine"], {}, offline)).stdout, `this plugin (${PLUGIN_VERSION}) follows engine ${VERSION} (Protocol ${LOCK.protocol} / Plan ${LOCK.plan})\nand runs on it and on the older ${OLDER} (Protocol ${LOCK.protocol} / Plan ${LOCK.plan}) — 2 of at most 5 engine versions\nproject: the engine files in this project (engine), engine ${OLDER} — an older version this plugin runs on\na tool here loads: the engine files in this project (engine)\n`);
    const brought = await on(["engine", "install"], {}, offline);
    assert.equal(brought.status, 0, `${brought.stderr}${brought.stdout}`);
    assert.equal(brought.stdout, `engine held engine ${OLDER}, an older version this plugin runs on: it now holds engine ${VERSION}, the version this plugin follows.\n`);
    for (const file of ENGINE) assert.equal(sha256(join(offline, "engine", file)), sha256(join(site.home, file)), file);
    // npm: the package manager's package is the older version's; the line that brings the project
    // up is its own, and after it the package is the version the plugin follows
    const fake = fakeManager(site.home);
    const npm = scratch("a3dfm-project-");
    mkdirSync(join(npm, "node_modules", "a3dfm", "dist"), { recursive: true });
    writeFileSync(join(npm, "package.json"), '{ "name": "a-page", "dependencies": { "a3dfm": "https://example/older.tar.gz" } }\n');
    writeFileSync(join(npm, "node_modules", "a3dfm", "package.json"), `${JSON.stringify({ name: "a3dfm", version: npmVersion(OLDER) })}\n`);
    for (const file of ENGINE) copyFileSync(join(older, file), join(npm, "node_modules", "a3dfm", "dist", file));
    assert.equal((await on(["inspect", "camera"], { PATH: fake.path }, npm)).status, 0);
    assert.equal((await on(["engine"], { PATH: fake.path }, npm)).stdout.split("\n")[2], `project: the a3dfm package under node_modules/a3dfm, engine ${OLDER} — an older version this plugin runs on`);
    const up = await on(["engine", "install"], { PATH: fake.path }, npm);
    assert.equal(up.status, 0, `${up.stderr}${up.stdout}`);
    assert.equal(up.stdout, `The a3dfm package under node_modules/a3dfm holds engine ${OLDER}, an older version this plugin runs on; the version this plugin follows is ${VERSION}, and npm manages this project's dependencies, so it brings the engine to it:\n  npm install ${ARCHIVE}\nThe a3dfm package under node_modules/a3dfm is engine ${VERSION}, the version this plugin follows, now\n`);
    // cdn: the page's address names the older version, and serves it: a tool takes the engine
    // from there; install says it is an older version and turns the page with --rewrite
    const cdn = scratch("a3dfm-project-");
    writeFileSync(join(cdn, "index.html"), pageFrom(`${site.url}a3dfm@${OLDER}/`));
    const from = JSON.parse((await on(["doctor", "--json"], {}, cdn)).stdout).engine.from;
    assert.match(from, new RegExp(`^${quoted(OLDER)}, as its page loads it from ${quoted(site.url)}a3dfm@${quoted(OLDER)}/ \\(kept under `));
    const said = await on(["engine", "install"], {}, cdn);
    assert.equal(said.status, 0, `${said.stderr}${said.stdout}`);
    assert.equal(said.stdout, `The address its page loads the engine from (${site.url}a3dfm@${OLDER}/) serves an older engine version this plugin runs on; the version it follows is ${VERSION}, published at http://127.0.0.1:1/\n  the address the plugin follows, http://127.0.0.1:1/, serves nothing a tool can reach itself, so the page is left as it is: a3dfm engine install --way offline brings the engine in as the project's own files instead (from ${site.url}a3dfm@${VERSION}/)\n`);
    writeFileSync(join(copy.root, "engine.json"), `${JSON.stringify({ ...lock, cdn: `${site.url}a3dfm@${VERSION}/` }, null, 2)}\n`);
    const turned = await on(["engine", "install", "--rewrite"], {}, cdn);
    assert.equal(turned.status, 0, `${turned.stderr}${turned.stdout}`);
    assert.equal(turned.stdout, `The address its page loads the engine from (${site.url}a3dfm@${OLDER}/) serves an older engine version this plugin runs on; the version it follows is ${VERSION}, published at ${site.url}a3dfm@${VERSION}/\n  index.html: ${site.url}a3dfm@${OLDER}/ -> ${site.url}a3dfm@${VERSION}/\n`);
    assert.match(JSON.parse((await on(["doctor", "--json"], {}, cdn)).stdout).engine.from, new RegExp(`^${quoted(VERSION)}, as its page loads it from `));
    // outside the window, each way says what is held and which side to upgrade
    const past = site.serving(`a3dfm@${BEFORE}`);
    const behind = scratch("a3dfm-project-");
    mkdirSync(join(behind, "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(past, file), join(behind, "engine", file));
    const replace = `upgrade the engine: a3dfm engine install replaces the files with ${VERSION}'s`;
    assert.equal((await on(["inspect", "camera"], {}, behind)).stderr, say("The engine files in this project (engine)", `the engine ${BEFORE}`, OLDER_WHY, replace));
    assert.equal((await on(["engine"], {}, behind)).stdout.split("\n")[2], `project: the engine files in this project (engine), engine ${BEFORE}, which this plugin does not run on — not compatible with this plugin; a3dfm engine install replaces it with the version this plugin follows`);
    // and the way it names is the way: install replaces the files, and the tools run on them
    const remedied = await on(["engine", "install"], {}, behind);
    assert.equal(remedied.status, 0, `${remedied.stderr}${remedied.stdout}`);
    assert.equal(remedied.stdout, `engine held engine ${BEFORE}, which this plugin does not run on: it now holds engine ${VERSION}, the version this plugin follows.\n`);
    assert.equal((await on(["inspect", "camera"], {}, behind)).status, 0);
    const next = site.serving(`a3dfm@${NEWER}`);
    const ahead = scratch("a3dfm-project-");
    mkdirSync(join(ahead, "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(next, file), join(ahead, "engine", file));
    const keep = "update the plugin: its release for that engine version runs on it, and the engine here is not downgraded";
    assert.equal((await on(["inspect", "camera"], {}, ahead)).stderr, say("The engine files in this project (engine)", `the engine ${NEWER}`, NEWER_WHY, keep));
    const kept = await on(["engine", "install"], {}, ahead);
    assert.equal(kept.status, 1);
    assert.equal(kept.stdout, say("The engine files in this project (engine)", `the engine ${NEWER}`, NEWER_WHY, keep, false));
    for (const file of ENGINE) assert.equal(sha256(join(ahead, "engine", file)), sha256(join(next, file)), `${file}: a newer engine is not turned back`);
    // over MCP too the reminder is the tool's answer, an error the model reads and passes on
    const server = mcpClient(copy.bin, ["mcp"], { cwd: ahead, env: { PATH: process.env.PATH, PLUGIN_ROOT: copy.root, PLUGIN_DATA: join(copy.data, "mcp") } });
    try {
      const answer = await server.send("tools/call", { ...MCP_MODERN, name: "inspect", arguments: { topic: "camera" } });
      assert.equal(answer.error, undefined);
      assert.equal(answer.result.isError, true);
      assert.equal(answer.result.content.map((item) => item.text ?? "").join("\n"), `error inspect: Error: The engine files in this project (engine) holds the engine ${NEWER}, which is not compatible with this plugin (${PLUGIN_VERSION}): ${NEWER_WHY}. ${two}. ${keep}; or use the plugin release that belongs to the engine this project has.`);
    } finally {
      await server.close();
    }
    const npmAhead = scratch("a3dfm-project-");
    mkdirSync(join(npmAhead, "node_modules", "a3dfm", "dist"), { recursive: true });
    writeFileSync(join(npmAhead, "package.json"), '{ "name": "a-page", "dependencies": { "a3dfm": "https://example/next.tar.gz" } }\n');
    writeFileSync(join(npmAhead, "node_modules", "a3dfm", "package.json"), `${JSON.stringify({ name: "a3dfm", version: npmVersion(NEWER) })}\n`);
    for (const file of ENGINE) copyFileSync(join(next, file), join(npmAhead, "node_modules", "a3dfm", "dist", file));
    assert.equal((await on(["inspect", "camera"], { PATH: fake.path }, npmAhead)).stderr, say("The a3dfm package under node_modules/a3dfm", `the engine ${NEWER}`, NEWER_WHY, keep));
    const pageAhead = scratch("a3dfm-project-");
    writeFileSync(join(pageAhead, "index.html"), pageFrom(`${site.url}a3dfm@${NEWER}/`));
    const askedBefore = site.asked.length;
    assert.equal((await on(["inspect", "camera"], {}, pageAhead)).stderr, say(`The address its page loads the engine from (${site.url}a3dfm@${NEWER}/)`, `the engine ${NEWER}`, NEWER_WHY, "update the plugin: its release for that engine version runs on it, and the engine here is not downgraded"));
    assert.equal(site.asked.length, askedBefore, "nothing is asked of it");
    const left = await on(["engine", "install", "--rewrite"], {}, pageAhead);
    assert.equal(left.status, 1);
    assert.equal(left.stdout, `${say(`The address its page loads the engine from (${site.url}a3dfm@${NEWER}/)`, `the engine ${NEWER}`, NEWER_WHY, "update the plugin: its release for that engine version runs on it, and the engine here is not downgraded", false)}  the page is left as it is: an engine newer than this plugin knows is not turned back\n`);
    assert.match(readFileSync(join(pageAhead, "index.html"), "utf8"), new RegExp(`a3dfm@${quoted(NEWER)}/runtime\\.js`));
    // the older version's name on other files: not its files
    const forged = scratch("a3dfm-project-");
    for (const file of ENGINE) copyFileSync(join(older, file), join(forged, file));
    writeFileSync(join(forged, "runtime.js"), `${readFileSync(join(forged, "runtime.js"), "utf8")}\n// a third build\n`);
    const atHand = `A3DFM_ENGINE_HOME (${forged})`;
    assert.equal((await on(["inspect", "camera"], { A3DFM_ENGINE_HOME: forged })).stderr, say(atHand, `the engine ${OLDER}`, ALTERED_WHY, `upgrade the engine: ${POINT}`));
    // and forget drops what was kept of both versions
    assert.equal((await on(["engine", "forget"], {}, pageAhead)).stdout, `what a tool kept of engine ${VERSION} and of the older versions this plugin runs on is dropped\n`);
    assert.deepEqual(readdirSync(join(env.PLUGIN_DATA, "engine")), []);
    writeFileSync(join(copy.root, "engine.json"), `${JSON.stringify(copy.lock, null, 2)}\n`);
  } finally {
    await site.close();
  }
});

test("a checkout's build is no released version: a tool asks whether it still speaks the ABI the plugin is written against, and refuses one that does not", async () => {
  const lock = JSON.parse(read("engine.json"));
  const pair = { protocol: lock.abi.protocol, plan: lock.abi.plan };
  const says = (protocol, plan) => ({ exports: { protocol_version: () => protocol, plan_version: () => plan } });
  const build = { from: "the release build in _build" };
  const moved = (speaks, written) => `the engine built here speaks Protocol ${speaks.protocol} / Plan ${speaks.plan}, and this plugin was written against Protocol ${written.protocol} / Plan ${written.plan} (plugin/engine.json, abi, for engine ${lock.version}): the engine's ABI moved, and what this plugin's reference and tools say of the engine may no longer hold — the engine built here and this plugin are not compatible. Bring the plugin up to the engine before you author with it: write the Protocol and Plan it speaks now into plugin/engine.json (abi), then \`npm run llms\` for the reference the tools explain; or check out the engine version this plugin follows (${lock.version}).`;
  // the pair the plugin names: nothing to say
  assert.equal(await checkAbi(says(pair.protocol, pair.plan), build, { lock }), null);
  // a released version is judged by its files and never by its ABI: not asked
  for (const released of [{ from: "A3DFM_ENGINE_HOME" }, { from: `${VERSION}, as its page loads it from https://example/ (kept under /x)` }, null]) {
    assert.equal(await checkAbi(says(pair.protocol + 1, pair.plan + 1), released, { lock }), null);
  }
  // the build's ABI moved — a breaking change of the engine, made in the checkout where the plugin
  // is made with it — in either direction, and in the Plan alone
  assert.equal(await checkAbi(says(pair.protocol + 1, pair.plan + 1), build, { lock }), moved({ protocol: pair.protocol + 1, plan: pair.plan + 1 }, pair));
  assert.equal(await checkAbi(says(pair.protocol, pair.plan + 1), build, { lock }), moved({ protocol: pair.protocol, plan: pair.plan + 1 }, pair), "the Plan alone moving is a move");
  assert.equal(await checkAbi(says(pair.protocol - 1, pair.plan), build, { lock }), moved({ protocol: pair.protocol - 1, plan: pair.plan }, pair), "and so is going back");
  // the engine's own repository, made as one: the plugin as the package holds it beside a
  // release build, where the repository keeps them, and a tool that loads that build
  const { out, archive } = await thePackage();
  const checkout = join(resolve(out), "checkout");
  mkdirSync(join(checkout, "zip"), { recursive: true });
  assert.equal(spawnSync("unzip", ["-q", archive, "-d", join(checkout, "zip")]).status, 0);
  renameSync(join(checkout, "zip", "a3dfm"), join(checkout, "plugin"));
  for (const file of ["_build/js/release/build/packages/runtime/runtime.js", "_build/wasm-gc/release/build/packages/wasm/wasm.wasm", "_build/wasm/release/build/packages/wasm/wasm.wasm"]) {
    mkdirSync(dirname(join(checkout, file)), { recursive: true });
    copyFileSync(file, join(checkout, file));
  }
  const bin = join(checkout, "plugin", "bin", "a3dfm.mjs");
  const env = { PATH: process.env.PATH, PLUGIN_ROOT: join(checkout, "plugin"), PLUGIN_DATA: join(checkout, "data") };
  const cli = (args, engineJson) => {
    writeFileSync(join(checkout, "plugin", "engine.json"), `${JSON.stringify(engineJson, null, 2)}\n`);
    return spawnSync(process.execPath, [bin, ...args], { cwd: checkout, encoding: "utf8", env });
  };
  // the build speaks the pair the plugin names: every tool runs on it, and doctor says so
  const fine = cli(["doctor"], lock);
  assert.equal(fine.status, 0, fine.stderr);
  assert.equal(fine.stdout.trimEnd().split("\n").slice(-3).join("\n"), `engine: the release build in _build\nengine: Protocol ${pair.protocol} / Plan ${pair.plan}, loaded — the ABI this plugin is written against (${pair.protocol} / ${pair.plan})\nok`);
  const linted = cli(["lint", join(checkout, "plugin", "scenes/orbital.mjs"), "--tick", "60", "--json"], lock);
  assert.equal(linted.status, 0, linted.stderr);
  assert.equal(JSON.parse(linted.stdout).tick, 60);
  // the build and the plugin disagree on the ABI — the engine's moved and the plugin was not
  // brought up: every tool refuses with the reminder and says nothing else
  const behind = { ...lock, abi: { protocol: pair.protocol + 1, plan: pair.plan + 1 } };
  const refused = cli(["inspect", "camera"], behind);
  assert.equal(refused.status, 1);
  assert.equal(refused.stdout, "");
  assert.equal(refused.stderr, `error: ${moved(pair, behind.abi)}\n`);
  assert.equal(cli(["schema"], behind).status, 1);
  const notOk = cli(["doctor", "--json"], behind);
  assert.equal(notOk.status, 1);
  assert.equal(JSON.parse(notOk.stdout).error, moved(pair, behind.abi));
  assert.equal(notOk.status, 1);
    // over MCP the same reminder is the tool's answer, as an error a model reads and acts on
    const server = mcpClient(bin, ["mcp"], { cwd: checkout, env });
    try {
      const answer = await server.send("tools/call", { ...MCP_MODERN, name: "inspect", arguments: { topic: "camera" } });
      assert.equal(answer.error, undefined);
      assert.equal(answer.result.isError, true);
      assert.equal(answer.result.content.map((item) => item.text ?? "").join("\n"), `error inspect: Error: ${moved(pair, behind.abi)}`);
      assert.deepEqual(answer.result.structuredContent, { error: `Error: ${moved(pair, behind.abi)}` });
      // and a tool that changes nothing is answered the same way
      assert.equal((await server.send("tools/call", { ...MCP_MODERN, name: "inspect", arguments: {} })).result.isError, true);
    } finally {
      await server.close();
    }
  // brought up — the plugin written against the pair the build speaks — the tools run again
  assert.equal(cli(["inspect", "camera"], lock).status, 0);
});
