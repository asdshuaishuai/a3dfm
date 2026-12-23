import test, { after } from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { createServer } from "node:http";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, statSync, writeFileSync, copyFileSync } from "node:fs";
import { delimiter, dirname, join, relative, resolve } from "node:path";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { publish } from "../scripts/dev/copy-wasm.mjs";
import { pack, releaseName, releasedBefore } from "../scripts/dev/pack.mjs";
import { DIST_FILES, checkDist, stageDist } from "../scripts/dev/dist.mjs";
import { TOOL_LIST } from "../plugin/lib/mcp.mjs";
import { MCP_MODERN, bytes, mcpClient } from "./helpers.mjs";

// The agent plugin (plugin/): that it is one an Agent Plugins client can load, that the package
// scripts/dev/pack.mjs writes is what the commit holds, and that the plugin as unpacked anywhere
// — with no checkout and no build beside it — works the way it says. The plugin is bound to one
// release of the engine (plugin/engine.json) and runs on that one and no other: a tool takes
// the engine from where the project has it, the way the project manages its dependencies —
// npm's package, the address its page loads, its own files; one that holds another release is
// brought to the bound one by that same way, and a project with none is told it. The packages
// are made under tmp/, and every command here runs an unpacked copy of the plugin with only
// what a plugin client gives a subprocess.
const PLUGIN = realpathSync("plugin");
const quoted = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const ENGINE = ["engine-gc.wasm", "engine.wasm", "runtime.js"];
const sha256 = (path) => createHash("sha256").update(readFileSync(path)).digest("hex");
const read = (file) => readFileSync(join(PLUGIN, file), "utf8");
// the release the plugin is bound to, its version and the engine's tag its three addresses
// name: a release has two tags named by date, `<release>-engine` and `<release>-plugin`; a
// release changes engine.json, and what these tests expect of the release follows it. What an
// npm project installs is the release's archive on GitHub, as the tag that carries dist/
const LOCK = JSON.parse(read("engine.json"));
const RELEASE = LOCK.release;
const VERSION = LOCK.version;
// the plugin's own version (plugin.json): its line is apart from the engine's that engine.json
// names, and moves with every release of the plugin (the user, 2026-12-23)
const PLUGIN_VERSION = JSON.parse(read("plugin.json")).version;
const TAG = /@([^/]+)\/dist\/$/.exec(LOCK.cdn)?.[1];
const ARCHIVE = LOCK.npm;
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
  // the version is the plugin's own line, apart from the engine's in package.json: it moves with
  // every release of the plugin and is not the engine's number (the user, 2026-12-23; until then
  // the two were pinned equal, and alpha-2026.12.23.2 shipped as 0.1.0 again)
  assert.equal(manifest.version, PLUGIN_VERSION);
  assert.match(manifest.version, /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/);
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
  // it is bound to one release of the engine instead: its name, its version, where a project
  // brings it in from by each of the three ways a web project has — npm, a CDN, the release
  // page — and what the release's three files weigh, so that whatever is found is held to it
  const lock = JSON.parse(read("engine.json"));
  assert.match(lock.release, /^[a-z0-9][a-z0-9.-]*$/);
  // the version engine.json names is the engine's (package.json), for it is the release's; the
  // plugin's own version is another number
  assert.equal(lock.version, JSON.parse(readFileSync("package.json", "utf8")).version);
  assert.ok(Number.isInteger(lock.protocol) && Number.isInteger(lock.plan));
  assert.deepEqual(Object.keys(lock).sort(), ["cdn", "github", "npm", "plan", "protocol", "release", "sha256", "version"]);
  // a release is named by its date, its stage before it (alpha-2026.12.23; a second release
  // on a day adds its number after a dot: alpha-2026.12.23.2 — `-2` until the user set the dot
  // on 2026-12-23), and has two tags: the engine's and the plugin's, its name and the product —
  // or the plugin's alone, when only the plugin is released again and the engine it binds did
  // not move (alpha-2026.12.23.2-plugin). The package the plugin is named after, the repository
  // the manifest names: the engine's release page, and a CDN mirroring the engine's tag, the
  // one that carries the release's files in dist/
  assert.match(lock.release, /^(?:[a-z]+-)?\d{4}\.\d{2}\.\d{2}(?:[.-]\d+)?$/);
  assert.equal(lock.github, `${manifest.repository}/releases/download/${lock.release}-engine/`);
  const repository = manifest.repository.replace(/^https:\/\/github\.com\//, "");
  assert.match(lock.cdn, new RegExp(`^https://cdn\\.jsdelivr\\.net/gh/${quoted(repository)}@${quoted(lock.release)}-engine/dist/$`));
  // and an npm project installs that same tag's archive: the tarball of its tree, over HTTPS
  const tag = /@([^/]+)\/dist\/$/.exec(lock.cdn)?.[1];
  assert.equal(lock.npm, `https://github.com/${repository}/archive/refs/tags/${tag}.tar.gz`);
  assert.deepEqual(Object.keys(lock.sha256).sort(), ENGINE.slice().sort());
  for (const digest of Object.values(lock.sha256)) assert.match(digest, /^[0-9a-f]{64}$/);
});

// the engine as a release publishes it, made once: the package's commands load it many times
let release_ = null;
const release = () => (release_ ??= (async () => {
  const dir = scratch("a3dfm-release-");
  // published here and not read from demo/web: inside `npm test` this runs before the last
  // step has written it; its notice names the engine's tag, as a release's files do
  await publish({ to: dir, source: { commit: null, url: `https://github.com/asdshuaishuai/a3dfm/tree/${TAG}`, note: "" } });
  return dir;
})());

// the package, made once for every test that needs it
let package_ = null;
const thePackage = () => (package_ ??= (async () => {
  const out = scratch("a3dfm-plugin-");
  return { out, ...await pack({ out, zip: true, allowDirty: true, release: "test-plugin" }) };
})());

// the plugin as a user gets it: unpacked anywhere, with no checkout and no build beside it,
// bound — as a release is bound, by the SHA-256 of its files — to the engine made above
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
  lock.sha256 = Object.fromEntries(ENGINE.map((file) => [file, sha256(join(home, file))]));
  // and the addresses it names lead nowhere: every file a test loads comes from an address the
  // test serves, never from the internet
  lock.cdn = "http://127.0.0.1:1/";
  lock.github = "http://127.0.0.1:1/";
  writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
  unpacked = { root, bin: join(root, "bin", "a3dfm.mjs"), data: join(dir, "data"), lock };
  return unpacked;
};

// a command of the unpacked plugin, given only what a plugin client gives a subprocess: the
// path and the two variables; this process keeps running meanwhile, so a command may take the
// engine from an address this test serves. `project` is where it runs
async function run(args, env = {}, project = null) {
  const { bin, root, data } = await theUnpacked();
  const child = spawn(process.execPath, [bin, ...args], { cwd: project ?? root, env: { PATH: process.env.PATH, PLUGIN_ROOT: root, PLUGIN_DATA: data, ...env } });
  const out = { stdout: "", stderr: "" };
  child.stdout.on("data", (chunk) => { out.stdout += chunk; });
  child.stderr.on("data", (chunk) => { out.stderr += chunk; });
  return new Promise((done) => child.on("close", (status) => done({ status, ...out })));
}

// the release as a CDN or a release page serves it, on this machine: its three files under
// a3dfm@0.1.0/ (the bound release, named by its version) and under latest/ (the same bytes,
// named by no version), another release's under a3dfm@0.9.0/, under flaky/ the network fails
// the first time each file is asked for, nothing anywhere else; and what was asked for
async function serveRelease() {
  const home = await release();
  const other = otherRelease(home);
  const asked = [];
  const failed = new Set();
  const site = createServer((request, response) => {
    asked.push(request.url);
    const found = /^\/(a3dfm@0\.1\.0|a3dfm@0\.9\.0|latest|flaky)\/([\w.-]+)$/.exec(request.url);
    const file = found ? ENGINE.find((name) => name === found[2]) : null;
    if (!file) { response.statusCode = 404; response.end(); return; }
    if (found[1] === "flaky" && !failed.has(file)) { failed.add(file); request.socket.destroy(); return; }
    response.end(readFileSync(join(found[1] === "a3dfm@0.9.0" ? other : home, file)));
  });
  await new Promise((ready) => site.listen(0, "127.0.0.1", ready));
  const served = (prefix) => asked.filter((url) => url.startsWith(`/${prefix}/`));
  return { home, other, asked, served, url: `http://127.0.0.1:${site.address().port}/`, close: () => new Promise((done) => site.close(done)) };
}

// a directory holding "another release" of the engine: the same files but for one line of
// the runtime, which is enough to weigh differently
function otherRelease(home) {
  const dir = scratch("a3dfm-other-");
  for (const file of ENGINE) copyFileSync(join(home, file), join(dir, file));
  writeFileSync(join(dir, "runtime.js"), `${readFileSync(join(dir, "runtime.js"), "utf8")}\n// another build\n`);
  return dir;
}

// a package manager standing in for npm, pnpm, yarn and bun at once: it notes the line it was
// given, and brings the bound release in the way one does from the release's archive on GitHub —
// the files where the tag keeps them, under node_modules/a3dfm/dist/ — or answers as npm does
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
    'writeFileSync("node_modules/a3dfm/package.json", JSON.stringify({ name: "a3dfm", version: "0.1.0" }));',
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
const ASKED = ["runtime.js", "engine-gc.wasm", "engine.wasm"].map((file) => `/a3dfm@0.1.0/${file}`);

// a page that loads the engine from a base, the way a page on a CDN does
const pageFrom = (base) => `<script type="module">\n  import { load_agent_field } from "${base}runtime.js";\n  const engine = await load_agent_field("${base}engine-gc.wasm", "${base}engine.wasm");\n</script>\n`;

test("the package is what the commit holds, under one directory, with sums that hold, and the same bytes every time", async () => {
  const { out, ...packed } = await thePackage();
  assert.equal(packed.name, "a3dfm");
  assert.equal(packed.release, "test-plugin");
  assert.equal(packed.archive, resolve(join(out, "a3dfm-plugin-test-plugin.zip")));
  assert.equal(packed.target, resolve(join(out, "a3dfm")));
  const files = filesUnder(packed.target);
  for (const wanted of ["plugin.json", "mcp.json", "engine.json", "bin/a3dfm.mjs", "lib/cli.mjs", "lib/mcp.mjs", "lib/engine.mjs", "lib/tiers.json", "lib/criteria/registry.mjs", "skills/a3dfm-scene-authoring/SKILL.md", "scenes/orbital.mjs", ".claude-plugin/plugin.json", ".mcp.json", "README.md", "SHA256SUMS"]) {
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
  // named after the release when no name is given: the plugin's tag on HEAD without its
  // `-plugin`, else `v` and the plugin's own version plugin.json carries
  const named = releaseName();
  const plain = await pack({ out: scratch("a3dfm-plugin-plain-"), zip: false, allowDirty: true });
  assert.equal(plain.release, named ?? `v${PLUGIN_VERSION}`);
  assert.equal(plain.archive, null);
  assert.equal(relative(dirname(plain.target), plain.target), "a3dfm");
});

test("the plugin unpacked anywhere is a working plugin: its command line, and the engine from a directory", async () => {
  const home = await release();
  const { bin } = await theUnpacked();
  assert.equal(statSync(bin).mode & 0o777, 0o755, "bin/a3dfm.mjs keeps the mode the commit records through the zip: executable, and nothing more");
  // run through its shebang too, the way mcp.json launches it
  // the plugin's own version first, then the engine release it is bound to, with the engine's
  // version: two lines that are not one number
  assert.equal(spawnSync(bin, ["version"], { encoding: "utf8", env: { PATH: process.env.PATH } }).stdout, `a3dfm ${PLUGIN_VERSION}  plugin a3dfm ${PLUGIN_VERSION}  bound to the engine release ${RELEASE} (a3dfm ${VERSION})\n`);
  assert.deepEqual(JSON.parse((await run(["version", "--json"])).stdout), { a3dfm: PLUGIN_VERSION, plugin: { name: "a3dfm", version: PLUGIN_VERSION }, bound: { release: RELEASE, version: VERSION } });
  const doctor = await run(["doctor"], { A3DFM_ENGINE_HOME: home });
  assert.equal(doctor.status, 0, doctor.stderr);
  assert.match(doctor.stdout, new RegExp(`^a3dfm ${quoted(PLUGIN_VERSION)}: the plugin on its own\n`));
  assert.match(doctor.stdout, new RegExp(`engine bound to: ${quoted(RELEASE)} \\(a3dfm ${quoted(VERSION)}, Protocol \\d+ \\/ Plan \\d+\\)`));
  assert.match(doctor.stdout, /engine: A3DFM_ENGINE_HOME\nengine: Protocol \d+ \/ Plan \d+, loaded\nok/);
  assert.match(doctor.stdout, /page: not here/);
  assert.equal(JSON.parse((await run(["doctor", "--json"], { A3DFM_ENGINE_HOME: home })).stdout).engine.release, RELEASE);
  // a directory said to hold the engine is held to the bound release: another one is refused
  const refused = await run(["inspect", "camera"], { A3DFM_ENGINE_HOME: otherRelease(home) });
  assert.equal(refused.status, 1);
  assert.match(refused.stderr, new RegExp(`A3DFM_ENGINE_HOME \\(.*\\) holds another release of the engine\\. This plugin is bound to ${quoted(RELEASE)}`));
  assert.match(refused.stderr, /point it at a directory holding the bound release/);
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
  // and, a release's files travelling in its tag, holds them under dist/: that is the checkout,
  // not a package the project installed, and what the project holds itself decides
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
    assert.match((await run(["engine"], env, project)).stdout, /project: the engine files in this project \(public\/engine\), the bound release\n/);
    // a page that loads them by a relative path names them
    writeFileSync(join(project, "index.html"), pageFrom("./public/engine/"));
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, project)).stdout).engine.from, "the engine files its page loads (public/engine)");
    assert.match((await run(["engine"], env, project)).stdout, /project: the engine files its page loads \(public\/engine\), the bound release\n/);
    // cdn: the page's own address is where a tool takes the files from — whatever the address
    // is — each once, weighed, and kept for the tool under PLUGIN_DATA
    const cdn = scratch("a3dfm-project-");
    writeFileSync(join(cdn, "index.html"), pageFrom(`${site.url}a3dfm@0.1.0/`));
    const first = await run(["inspect", "camera"], env, cdn);
    assert.equal(first.status, 0, first.stderr);
    assert.match(first.stdout, /^## camera:/);
    assert.deepEqual(site.served("a3dfm@0.1.0"), ASKED);
    const kept = join(env.PLUGIN_DATA, "engine", RELEASE);
    assert.equal(readdirSync(kept).length, 1, "one kept copy, by the address");
    for (const file of ENGINE) assert.equal(sha256(join(kept, readdirSync(kept)[0], file)), sha256(join(site.home, file)), `${file} is kept as it was served`);
    assert.equal((await run(["inspect", "camera"], env, cdn)).status, 0);
    assert.equal(site.served("a3dfm@0.1.0").length, 3, "an address that names the version is asked once");
    assert.match(JSON.parse((await run(["doctor", "--json"], env, cdn)).stdout).engine.from, new RegExp(`^${quoted(RELEASE)}, as its page loads it from http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@0\\.1\\.0\\/ \\(kept under `));
    assert.match((await run(["engine"], env, cdn)).stdout, /project: its page loads the engine from http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.1\.0\/; a tool takes it from the same address\n/);
    assert.match((await run(["engine", "install"], env, cdn)).stdout, /its page already loads the bound release from http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.1\.0\//);
    // a page on another release: refused, with the version its address names and the way to
    // change it; --rewrite changes it to the address the plugin names for the bound release
    const stale = scratch("a3dfm-project-");
    writeFileSync(join(stale, "index.html"), pageFrom(`${site.url}a3dfm@0.9.0/`));
    const refused = await run(["inspect", "camera"], env, stale);
    assert.equal(refused.status, 1);
    assert.match(refused.stderr, new RegExp(`The address its page loads the engine from \\(http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@0\\.9\\.0\\/\\) holds another release of the engine \\(a3dfm 0\\.9\\.0\\)\\. This plugin is bound to ${quoted(RELEASE)} \\(a3dfm ${quoted(VERSION)}\\) and its tools run on that one and no other: a3dfm engine install --way cdn --rewrite changes the address to the bound one \\(http:\\/\\/127\\.0\\.0\\.1:1\\/\\)`));
    const held = await run(["engine", "install"], env, stale);
    assert.equal(held.status, 1);
    assert.match(held.stdout, new RegExp(`which serves another release\\. This plugin is bound to ${quoted(RELEASE)}.*; the address it is published at is http:\\/\\/127\\.0\\.0\\.1:1\\/\\n  that address serves nothing a tool can reach itself, so the page is left as it is: a3dfm engine install --way offline brings the release in as the project's own files instead \\(from http:\\/\\/127\\.0\\.0\\.1:1\\/\\)\\n$`));
    assert.match(readFileSync(join(stale, "index.html"), "utf8"), /a3dfm@0\.9\.0\/runtime\.js/);
    // a page is not turned to an address that serves nothing (the unpacked copy names one that
    // leads nowhere until the test says otherwise)
    const dead = await run(["engine", "install", "--rewrite"], env, stale);
    assert.equal(dead.status, 1);
    assert.equal(dead.stdout, held.stdout, "said the same without --rewrite as with it: the files are the way that works");
    assert.equal(dead.status, 1);
    assert.match(readFileSync(join(stale, "index.html"), "utf8"), /a3dfm@0\.9\.0\/runtime\.js/);
    // (the unpacked copy names the address this test serves for the bound release from here on)
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, cdn: `${site.url}a3dfm@0.1.0/` }, null, 2)}\n`);
    const rewritten = await run(["engine", "install", "--rewrite"], env, stale);
    assert.equal(rewritten.status, 0, `${rewritten.stderr}${rewritten.stdout}`);
    assert.match(rewritten.stdout, /index\.html: http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.9\.0\/ -> http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.1\.0\/\n$/);
    const page = readFileSync(join(stale, "index.html"), "utf8");
    assert.doesNotMatch(page, /0\.9\.0/);
    assert.match(page, /a3dfm@0\.1\.0\/runtime\.js/);
    assert.equal((await run(["inspect", "camera"], env, stale)).status, 0);
    // an address that names no version is not trusted from one run to the next: asked again by
    // every tool that starts
    const moving = scratch("a3dfm-project-");
    writeFileSync(join(moving, "index.html"), pageFrom(`${site.url}latest/`));
    assert.equal((await run(["inspect", "camera"], env, moving)).status, 0);
    assert.equal((await run(["inspect", "camera"], env, moving)).status, 0);
    assert.equal(site.served("latest").length, 6);
    // one that answers nothing: refused by name, and nothing pretends the engine loaded
    writeFileSync(join(moving, "index.html"), pageFrom(`${site.url}nowhere/`));
    const nowhere = await run(["inspect", "camera"], env, moving);
    assert.equal(nowhere.status, 1);
    assert.match(nowhere.stderr, new RegExp(`The address its page loads the engine from \\(http:\\/\\/127\\.0\\.0\\.1:\\d+\\/nowhere\\/\\) serves nothing\\. This plugin is bound to ${quoted(RELEASE)} \\(a3dfm ${quoted(VERSION)}\\) and its tools run on that one and no other: a3dfm engine install --way offline brings the release in as the project's own files instead \\(from http:\\/\\/127\\.0\\.0\\.1:1\\/\\), or, with a directory at hand, point A3DFM_ENGINE_HOME at it\\. \\(runtime\\.js, engine-gc\\.wasm, engine\\.wasm not had from http:\\/\\/127\\.0\\.0\\.1:\\d+\\/nowhere\\/: http:\\/\\/127\\.0\\.0\\.1:\\d+\\/nowhere\\/runtime\\.js: HTTP 404; .*\\)\\n$`));
    // the bound address serves (the unpacked copy names this test's): the page is turned to it
    assert.match((await run(["engine", "install"], env, moving)).stdout, /which serves nothing a tool can reach\..*; the address it is published at is http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.1\.0\/\n  a3dfm engine install --way cdn --rewrite changes the address where the page says it\n$/);
    assert.equal((await run(["engine", "install", "--rewrite"], env, moving)).status, 0);
    assert.equal((await run(["inspect", "camera"], env, moving)).status, 0);
    // a network that fails is tried once more, at the same address and no other
    const flaky = scratch("a3dfm-project-");
    writeFileSync(join(flaky, "index.html"), pageFrom(`${site.url}flaky/`));
    const twice = await run(["inspect", "camera"], env, flaky);
    assert.equal(twice.status, 0, twice.stderr);
    assert.deepEqual(site.served("flaky"), ASKED.map((url) => url.replace("/a3dfm@0.1.0/", "/flaky/")).flatMap((url) => [url, url]));
    assert.equal((await run(["engine", "forget"], env, moving)).stdout, `what a tool kept of ${RELEASE} is dropped\n`);
    assert.deepEqual(readdirSync(join(env.PLUGIN_DATA, "engine")), []);
    writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
  } finally {
    await site.close();
  }
});

test("an npm project's engine is npm's to manage: installed from the release's archive on GitHub, read where npm put it, and another release replaced by npm itself", async () => {
  const site = await serveRelease();
  try {
    const { data, root, lock } = await theUnpacked();
    const fake = fakeManager(site.home);
    const env = { PLUGIN_DATA: join(data, "npm"), PATH: fake.path };
    rmSync(env.PLUGIN_DATA, { recursive: true, force: true });
    const line = `npm install ${ARCHIVE}`;
    // installed at another release — the files where the tag keeps them, under dist/: refused,
    // and the line that brings it to the bound one is the package manager's own
    const npm = scratch("a3dfm-project-");
    writeFileSync(join(npm, "package.json"), '{ "name": "a-page", "dependencies": { "a3dfm": "https://example/another.tar.gz" } }\n');
    mkdirSync(join(npm, "node_modules", "a3dfm", "dist"), { recursive: true });
    writeFileSync(join(npm, "node_modules", "a3dfm", "package.json"), '{ "name": "a3dfm", "version": "0.9.0" }\n');
    for (const file of ENGINE) copyFileSync(join(site.other, file), join(npm, "node_modules", "a3dfm", "dist", file));
    const refused = await run(["inspect", "camera"], env, npm);
    assert.equal(refused.status, 1);
    assert.match(refused.stderr, new RegExp(`The a3dfm package under node_modules/a3dfm holds another release of the engine\\. This plugin is bound to ${quoted(RELEASE)} \\(a3dfm 0\\.1\\.0\\) and its tools run on that one and no other: bring the project to it with ${quoted(line)} \\(a3dfm engine install runs it\\)`));
    assert.match((await run(["engine"], env, npm)).stdout, /project: the a3dfm package under node_modules\/a3dfm, another release — a3dfm engine install runs what brings it to the bound one\n/);
    // engine install runs the line a person would type — the release's archive, over HTTPS, no
    // git, ssh or registry — and from then on the package manager's package is the engine
    const installed = await run(["engine", "install"], env, npm);
    assert.equal(installed.status, 0, `${installed.stderr}${installed.stdout}`);
    assert.match(installed.stdout, new RegExp(`The a3dfm package under node_modules/a3dfm holds another release; npm manages this project's dependencies, so it brings the engine to the release this plugin is bound to:\\n  ${quoted(line)}\\nThe a3dfm package under node_modules/a3dfm is the bound release ${quoted(RELEASE)} \\(a3dfm 0\\.1\\.0\\) now\\n$`));
    assert.equal(readFileSync(fake.log, "utf8"), `install ${ARCHIVE}\n`);
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, npm)).stdout).engine.from, "the a3dfm package under node_modules/a3dfm");
    assert.match((await run(["engine"], env, npm)).stdout, /project: the a3dfm package under node_modules\/a3dfm, the bound release\n/);
    assert.match((await run(["engine", "install"], env, npm)).stdout, /this project already holds the bound release \(the a3dfm package under node_modules\/a3dfm\)\n/);
    assert.equal(site.asked.length, 0, "nothing is taken from any address by the tool: the package manager brought it");
    // the project's own package manager is the one that runs — pnpm by its lockfile — for a
    // project that declares a3dfm but has not installed it, and for one that does not declare it
    const pnpm = scratch("a3dfm-project-");
    writeFileSync(join(pnpm, "package.json"), '{ "name": "b-page", "dependencies": { "a3dfm": "https://example/old.tar.gz" } }\n');
    writeFileSync(join(pnpm, "pnpm-lock.yaml"), "");
    assert.match((await run(["engine"], env, pnpm)).stdout, /project: a package manager brings the dependencies here, and a3dfm is declared in package.json but not installed — a3dfm engine install adds the bound release\n/);
    const added = await run(["engine", "install"], env, pnpm);
    assert.equal(added.status, 0, `${added.stderr}${added.stdout}`);
    assert.match(added.stdout, new RegExp(`pnpm manages this project's dependencies.*\\n  pnpm add ${quoted(ARCHIVE)}\\n`));
    assert.equal(readFileSync(fake.log, "utf8"), `install ${ARCHIVE}\nadd ${ARCHIVE}\n`);
    assert.equal((await run(["inspect", "camera"], env, pnpm)).status, 0);
    const plain = scratch("a3dfm-project-");
    writeFileSync(join(plain, "package.json"), '{ "name": "c-page" }\n');
    const none = await run(["inspect", "camera"], env, plain);
    assert.equal(none.status, 1);
    assert.match(none.stderr, new RegExp(`this project's package\\.json holds no a3dfm\\. This plugin is bound to ${quoted(RELEASE)} \\(a3dfm 0\\.1\\.0\\) and its tools run on that one and no other: a3dfm engine install runs ${quoted(line)} — its dependencies are its package manager's to bring — then a3dfm doctor; offline, point A3DFM_ENGINE_HOME at a directory holding the release's three files \\(runtime\\.js, engine-gc\\.wasm, engine\\.wasm\\)`));
    // an address that answers nothing: the package manager's own words, and the way that works
    const absent = fakeManager(site.home, "missing");
    const failed = await run(["engine", "install"], { ...env, PATH: absent.path }, plain);
    assert.equal(failed.status, 1);
    assert.match(failed.stdout, new RegExp(`  ${quoted(line)}\\n  npm error 404 Not Found - GET ${quoted(ARCHIVE)} - Not found\\nnothing is served at ${quoted(ARCHIVE)} \\(yet\\): a3dfm engine install --way offline brings the release in as the project's own files instead\\n$`));
    // no package manager on the PATH: the line to run
    assert.match((await run(["engine", "install"], { ...env, PATH: "/nowhere" }, plain)).stdout, /npm is not on the PATH here: run the line above, then a3dfm doctor\n$/);
    assert.equal(existsSync(join(plain, "node_modules")), false, "nothing was written into the project");
    // a release published to the registry instead is asked for by name, at an exact version
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, npm: "a3dfm@0.1.0" }, null, 2)}\n`);
    assert.match((await run(["engine"], env, plain)).stdout, /a3dfm engine install runs npm install a3dfm@0\.1\.0 --save-exact/);
    const unpublished = await run(["engine", "install"], { ...env, PATH: absent.path }, plain);
    assert.match(unpublished.stdout, /  npm install a3dfm@0\.1\.0 --save-exact\n  npm error 404 Not Found - GET a3dfm@0\.1\.0 - Not found\na3dfm@0\.1\.0 is not on the npm registry, so no CDN mirror of npm has it either: bring the release in from its GitHub release \(a3dfm engine install --way offline\) or from a CDN of the repository \(--way cdn\)\n$/);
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
    // the unpacked copy names, for the release page and the CDN, the address this test serves
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: `${site.url}a3dfm@0.1.0/`, cdn: `${site.url}a3dfm@0.1.0/` }, null, 2)}\n`);
    // another release's files in the project: refused; install replaces them where they lie
    const project = scratch("a3dfm-project-");
    mkdirSync(join(project, "lib", "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(site.other, file), join(project, "lib", "engine", file));
    assert.equal((await run(["inspect", "camera"], env, project)).status, 1);
    assert.match((await run(["engine"], env, project)).stdout, /project: the engine files in this project \(lib\/engine\), another release — a3dfm engine install replaces it with the bound one\n/);
    const before = site.asked.length;
    const replaced = await run(["engine", "install"], env, project);
    assert.equal(replaced.status, 0, `${replaced.stderr}${replaced.stdout}`);
    assert.match(replaced.stdout, new RegExp(`lib\\/engine held another release: it now holds the bound release ${quoted(RELEASE)} \\(a3dfm ${quoted(VERSION)}\\)\\.\\n$`));
    // the files came from the release page, each weighed, and are kept for the next project
    assert.deepEqual(site.asked.slice(before), ASKED);
    for (const file of ENGINE) assert.equal(sha256(join(project, "lib", "engine", file)), sha256(join(site.home, file)), file);
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, project)).stdout).engine.from, "the engine files in this project (lib/engine)");
    // a project with none at all: refused, and the answer is the way in — its files from the
    // release page, a page's lines from a CDN, or a directory at hand
    const empty = scratch("a3dfm-project-");
    const none = await run(["inspect", "camera"], env, empty);
    assert.equal(none.status, 1);
    assert.match(none.stderr, new RegExp(`this project holds no engine\\. This plugin is bound to ${quoted(RELEASE)} \\(a3dfm ${quoted(VERSION)}\\) and its tools run on that one and no other: a3dfm engine install puts the release's files from http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@0\\.1\\.0\\/ into engine\\/ \\(or, with --way cdn, gives its page the lines to load them from http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@0\\.1\\.0\\/\\); offline, point A3DFM_ENGINE_HOME at a directory holding the release's three files \\(runtime\\.js, engine-gc\\.wasm, engine\\.wasm\\)\\n$`));
    assert.match((await run(["engine"], env, empty)).stdout, /project: no engine here — a3dfm engine install puts the release's files into engine\/, or with --way cdn gives its page the lines to load them from a CDN\n/);
    // install: a project with no package.json gets the release's files — from the copy kept
    // from the release page — with the lines a page loads them by
    const fresh = await run(["engine", "install"], env, empty);
    assert.equal(fresh.status, 0, `${fresh.stderr}${fresh.stdout}`);
    assert.match(fresh.stdout, new RegExp(`the bound release ${quoted(RELEASE)} \\(a3dfm ${quoted(VERSION)}\\) is in engine\\. A page loads it with:\\n  import \\{ load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph \\} from "\\.\\/engine\\/runtime\\.js";\\n  const engine = await load_agent_field\\("\\.\\/engine\\/engine-gc\\.wasm", "\\.\\/engine\\/engine\\.wasm"\\);\\n$`));
    for (const file of ENGINE) assert.equal(sha256(join(empty, "engine", file)), sha256(join(site.home, file)), file);
    // from then on the project's own files are the engine, and nothing is taken from anywhere
    assert.equal((await run(["inspect", "camera"], env, empty)).status, 0);
    assert.equal(site.asked.length, before + 3);
    assert.match((await run(["engine"], env, empty)).stdout, /project: the engine files in this project \(engine\), the bound release\n/);
    // a second project takes them from the kept copy of the release page
    const second = scratch("a3dfm-project-");
    const again = await run(["engine", "install"], env, second);
    assert.equal(again.status, 0, `${again.stderr}${again.stdout}`);
    assert.equal(site.asked.length, before + 3);
    // --way cdn: the lines for a page, and nothing written
    const page = scratch("a3dfm-project-");
    const lines = await run(["engine", "install", "--way", "cdn"], env, page);
    assert.equal(lines.status, 0, lines.stderr);
    // the address is asked whether it serves the release before a page is pointed at it
    assert.deepEqual(site.asked.slice(-3), ASKED);
    assert.match(lines.stdout, new RegExp(`a page loads the bound release ${quoted(RELEASE)} \\(a3dfm ${quoted(VERSION)}\\) from a CDN with:\\n  <script type="importmap">\\{ "imports": \\{ "a3dfm": "http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@0\\.1\\.0\\/runtime\\.js" \\} \\}<\\/script>\\n  import \\{ load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph \\} from "a3dfm";\\n  const engine = await load_agent_field\\("http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@0\\.1\\.0\\/engine-gc\\.wasm", "http:\\/\\/127\\.0\\.0\\.1:\\d+\\/a3dfm@0\\.1\\.0\\/engine\\.wasm"\\);\\n`));
    assert.deepEqual(readdirSync(page), []);
    const settled = site.asked.length;
    // --way npm where no package manager manages anything: refused, with the ways that work
    const notNpm = await run(["engine", "install", "--way", "npm"], env, page);
    assert.equal(notNpm.status, 1);
    assert.match(notNpm.stdout, /this project has no package\.json, so no package manager brings its dependencies in: a3dfm engine install alone puts the release's files into it, and --way cdn gives its page the lines to load the release from http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.1\.0\/\n$/);
    assert.equal((await run(["engine", "install", "--way", "svn"], env, page)).status, 1, "a way that is not one");
    // a copy a tool kept of a page's address is at hand too: nothing is asked of the release page
    const fifth = scratch("a3dfm-project-");
    const ofAPage = join(env.PLUGIN_DATA, "engine", RELEASE, "a-page-address");
    mkdirSync(ofAPage, { recursive: true });
    for (const file of ENGINE) copyFileSync(join(site.home, file), join(ofAPage, file));
    rmSync(join(env.PLUGIN_DATA, "engine", RELEASE, "github"), { recursive: true, force: true });
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: "http://127.0.0.1:1/" }, null, 2)}\n`);
    const fromKept = await run(["engine", "install"], env, fifth);
    assert.equal(fromKept.status, 0, `${fromKept.stderr}${fromKept.stdout}`);
    for (const file of ENGINE) assert.equal(sha256(join(fifth, "engine", file)), sha256(join(site.home, file)), file);
    assert.equal(site.asked.length, settled);
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: `${site.url}a3dfm@0.1.0/`, cdn: `${site.url}a3dfm@0.1.0/` }, null, 2)}\n`);
    // a directory at hand that holds the release comes before the release page
    const third = scratch("a3dfm-project-");
    const atHand = await run(["engine", "install"], { ...env, A3DFM_ENGINE_HOME: site.home }, third);
    assert.equal(atHand.status, 0, `${atHand.stderr}${atHand.stdout}`);
    assert.equal(site.asked.length, settled);
    // the plugin's own directory is no project
    assert.match((await run(["engine"], env)).stdout, /project: none — this runs inside the plugin's own directory, which carries no engine\n/);
    // the engine's own repository, not built here: its build is the engine, not npm's package
    const repository = scratch("a3dfm-project-");
    for (const dir of ["packages/core", "packages/wasm"]) mkdirSync(join(repository, dir), { recursive: true });
    writeFileSync(join(repository, "package.json"), '{ "name": "a3dfm", "private": true }\n');
    const unbuilt = await run(["engine"], env, repository);
    assert.match(unbuilt.stdout, /project: the engine's own repository, not built here — npm run build makes the pair a tool loads\n/);
    assert.match(unbuilt.stdout, /a tool here refuses: this is the engine's own repository, and its build is not here: the plugin and the engine are made together, so `npm run build` makes the pair a tool loads \(the release build under _build\); or point A3DFM_ENGINE_HOME at a directory holding the release's three files/);
    // what the release page serves that is not the release is not put into a project
    writeFileSync(join(root, "engine.json"), `${JSON.stringify({ ...lock, github: `${site.url}a3dfm@0.9.0/` }, null, 2)}\n`);
    const fourth = scratch("a3dfm-project-");
    const tampered = await run(["engine", "install"], { ...env, PLUGIN_DATA: join(data, "tampered") }, fourth);
    assert.equal(tampered.status, 1);
    assert.match(tampered.stderr, /^error: runtime\.js not had from http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.9\.0\/: http:\/\/127\.0\.0\.1:\d+\/a3dfm@0\.9\.0\/runtime\.js: other bytes than the release's \(SHA-256 \w{12}…\)\n$/);
    assert.equal(existsSync(join(fourth, "engine")), false);
    // an address the plugin names that serves nothing is no advice: said, with the way that
    // works, and nothing kept of the asking
    writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
    const noCdn = await run(["engine", "install", "--way", "cdn"], { ...env, PLUGIN_DATA: join(data, "no-cdn") }, page);
    assert.equal(noCdn.status, 1);
    assert.match(noCdn.stdout, new RegExp(`the CDN address named for the ${quoted(RELEASE)} release, http:\\/\\/127\\.0\\.0\\.1:1\\/, serves nothing a tool can reach: a page cannot load the engine from it yet\\. a3dfm engine install --way offline brings the release in as the project's own files instead \\(from http:\\/\\/127\\.0\\.0\\.1:1\\/\\)\\n$`));
    assert.equal(existsSync(join(data, "no-cdn", "engine")), false, "an address that serves nothing leaves nothing behind");
    assert.deepEqual(readdirSync(page), []);
    // forget drops what a tool kept
    assert.equal((await run(["engine", "forget"], env, fourth)).stdout, `what a tool kept of ${RELEASE} is dropped\n`);
    assert.deepEqual(readdirSync(join(env.PLUGIN_DATA, "engine")), []);
  } finally {
    await site.close();
  }
});

test("a release's files travel in its tag: dist.mjs writes dist/ from the build, held to what the plugin binds", async () => {
  const home = await release();
  const lock = { release: RELEASE, cdn: LOCK.cdn, sha256: Object.fromEntries(ENGINE.map((file) => [file, sha256(join(home, file))])) };
  const out = scratch("a3dfm-dist-");
  // a build of other bytes is refused before anything is written
  await assert.rejects(stageDist({ from: otherRelease(home), out, lock }), new RegExp(`runtime\\.js is not what the plugin is bound to: SHA-256 [0-9a-f]{64}, plugin\\/engine\\.json says [0-9a-f]{64} for ${quoted(RELEASE)}\\. Bind the plugin to this release's files first`));
  await assert.rejects(stageDist({ from: scratch("a3dfm-nothing-"), out, lock }), /engine-gc\.wasm is missing: build first/);
  assert.deepEqual(readdirSync(out), []);
  // and so is a build that names a commit as its source though it weighs what the plugin binds:
  // no commit holds the build of its own hash, so a release's files name the engine's tag
  const commit = "0".repeat(40);
  const byCommit = scratch("a3dfm-dist-commit-");
  await publish({ to: byCommit, source: { commit, url: `https://github.com/asdshuaishuai/a3dfm/tree/${commit}`, note: "" } });
  const boundToIt = { release: RELEASE, cdn: LOCK.cdn, sha256: Object.fromEntries(ENGINE.map((file) => [file, sha256(join(byCommit, file))])) };
  const naming = await stageDist({ from: byCommit, out, lock: boundToIt }).then(() => "", (error) => error.message);
  assert.match(naming, new RegExp(`engine-gc\\.wasm names https://github\\.com/asdshuaishuai/a3dfm/tree/${commit}: a release's files name their tag, https://github\\.com/asdshuaishuai/a3dfm/tree/${quoted(TAG)}, so that building the tag gives them back \\(before the tag exists: A3DFM_SOURCE_REF=${quoted(TAG)} npm run build\\)`));
  assert.equal(naming.split(" names ").length - 1, 3, "each of the three files is judged");
  assert.deepEqual(readdirSync(out), []);
  // the release's bytes: the three files and their sums, and nothing else
  const staged = await stageDist({ from: home, out, lock });
  assert.deepEqual([staged.release, staged.files], [RELEASE, 4]);
  assert.deepEqual(readdirSync(out), [...DIST_FILES, "SHA256SUMS"].sort());
  for (const file of ENGINE) assert.equal(sha256(join(out, file)), lock.sha256[file], file);
  assert.equal(readFileSync(join(out, "SHA256SUMS"), "utf8"), DIST_FILES.map((file) => `${lock.sha256[file]}  ${file}\n`).join(""));
  // judged as it stands — the bytes the plugin is bound to, and sums that hold — until a file
  // is changed under them or the sums no longer list the files
  assert.deepEqual(await checkDist({ dir: out, lock }), { release: RELEASE, dir: out, files: [...DIST_FILES, "SHA256SUMS"].sort() });
  const honest = readFileSync(join(out, "runtime.js"));
  writeFileSync(join(out, "runtime.js"), `${honest}\n// another build\n`);
  await assert.rejects(checkDist({ dir: out, lock }), /runtime\.js is not what the plugin is bound to/);
  writeFileSync(join(out, "runtime.js"), honest);
  writeFileSync(join(out, "SHA256SUMS"), `${readFileSync(join(out, "SHA256SUMS"), "utf8").trim().split("\n").slice(1).join("\n")}\n`);
  await assert.rejects(checkDist({ dir: out, lock }), /SHA256SUMS lists the three files by name/);
  writeFileSync(join(out, "SHA256SUMS"), DIST_FILES.map((file) => `${lock.sha256[file]}  ${file}\n`).join(""));
  writeFileSync(join(out, "extra.txt"), "");
  await assert.rejects(checkDist({ dir: out, lock }), / holds SHA256SUMS, engine-gc\.wasm, engine\.wasm, extra\.txt, runtime\.js: the three files and SHA256SUMS, and nothing else$/);
  // the command: another release's bytes are refused with the reason, a word that is not a flag
  // is the usage
  const command = spawnSync(process.execPath, ["scripts/dev/dist.mjs", "--from", otherRelease(home), "--out", scratch("a3dfm-dist-")], { encoding: "utf8" });
  assert.equal(command.status, 1);
  assert.match(command.stderr, new RegExp(`^dist: .*\\/(engine-gc\\.wasm|engine\\.wasm|runtime\\.js) is not what the plugin is bound to: SHA-256 [0-9a-f]{64}, plugin\\/engine\\.json says [0-9a-f]{64} for ${quoted(RELEASE)}\\. Bind the plugin`));
  const usage = spawnSync(process.execPath, ["scripts/dev/dist.mjs", "--elsewhere"], { encoding: "utf8" });
  assert.equal(usage.status, 2);
  assert.match(usage.stderr, /^usage: node scripts\/dev\/dist\.mjs/);
});

test("the tree carries the release's dist/ with the binding: what the plugin binds, named for the engine's tag", async () => {
  // dist/ as the release's commit holds it — the three files, their sums, the source each names
  // — so that a CDN serves from the tag's tree what building the tag gives back
  const held = await checkDist();
  assert.equal(held.release, RELEASE);
  assert.equal(held.dir, resolve("dist"));
  assert.deepEqual(held.files, [...DIST_FILES, "SHA256SUMS"].sort());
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
  // the plugin's own version, and apart from it the engine release it is bound to
  assert.equal(version.a3dfm, PLUGIN_VERSION);
  assert.deepEqual(version.bound, { release: RELEASE, version: VERSION });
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

// a repository of one's own holding a plugin — three files and a manifest — for what a release
// asks of the commit: the modes it records, and whether its version was released before. Its
// directories are this repository's scratch, beside the others; git runs there with no
// configuration of the machine's, so a hook or a signature of the user's does not answer
function pluginRepository(name, version) {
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
  write("plugin/plugin.json", `${JSON.stringify({ name: "a3dfm", version }, null, 2)}\n`);
  write("plugin/bin/a3dfm.mjs", "#!/usr/bin/env node\n");
  chmodSync(join(root, "plugin/bin/a3dfm.mjs"), 0o755);
  write("plugin/README.md", "a plugin of three files\n");
  run(["init", "-q"]);
  run(["add", "--", "plugin"]);
  run(["commit", "-q", "-m", "a plugin"]);
  const place = (label) => {
    const dir = join(root, label);
    mkdirSync(dir, { recursive: true });
    return dir;
  };
  return { root, run, place, write: (file, content) => write(file, content), commit: (message) => run(["commit", "-q", "-a", "-m", message]), tag: (name) => run(["tag", "-a", name, "-m", name]) };
}

test("a package gives each file the mode the commit records, whatever the checkout gave it: one commit, one zip on every machine", async () => {
  const repo = pluginRepository("a3dfm-plugin-modes-", "0.1.0");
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
    assert.equal(statSync(join(again.target, "bin", "a3dfm.mjs")).mode & 0o777, 0o755);
  }
  // and unpacked, the entry is 755 and the rest 644: the bit survives the zip and nothing more travels
  const unpacked = repo.place("unpacked");
  assert.equal(spawnSync("unzip", ["-q", first.archive, "-d", unpacked]).status, 0);
  assert.equal(statSync(join(unpacked, "a3dfm", "bin", "a3dfm.mjs")).mode & 0o777, 0o755);
  assert.equal(statSync(join(unpacked, "a3dfm", "README.md")).mode & 0o777, 0o644);
});

test("a release is a new version of the plugin: on a commit that carries the plugin's tag, a version an earlier tag released is refused", async () => {
  const repo = pluginRepository("a3dfm-plugin-versions-", "0.1.0");
  // the first release: nothing came before it, and its version is its own
  repo.tag("day-1-plugin");
  assert.deepEqual(releasedBefore(repo.run), []);
  assert.equal((await pack({ root: repo.root, out: repo.place("first"), zip: false })).release, "day-1");
  // the plugin changes and its version does not: a package that is not a release names no commit
  // and is written, as `v` and the version
  repo.write("plugin/README.md", "changed\n");
  repo.commit("a change to the plugin, the version kept");
  assert.equal((await pack({ root: repo.root, out: repo.place("unreleased"), zip: false })).release, "v0.1.0");
  // tagged as the second release, it is refused: 0.1.0 is the first release's, and the plugin's
  // version is its own line that moves with every release of it
  repo.tag("day-2-plugin");
  assert.deepEqual(releasedBefore(repo.run), [{ tag: "day-1-plugin", version: "0.1.0" }]);
  const refused = repo.place("refused");
  await assert.rejects(pack({ root: repo.root, out: refused }), /the plugin's version 0\.1\.0 is the one day-1-plugin already released: a release is a new version of the plugin/);
  assert.deepEqual(readdirSync(refused), []);
  // the version moves with the release, and the third is one
  repo.write("plugin/plugin.json", `${JSON.stringify({ name: "a3dfm", version: "0.1.1" }, null, 2)}\n`);
  repo.commit("the version moves with the release");
  repo.tag("day-3-plugin");
  assert.deepEqual(releasedBefore(repo.run), [{ tag: "day-1-plugin", version: "0.1.0" }, { tag: "day-2-plugin", version: "0.1.0" }]);
  assert.equal((await pack({ root: repo.root, out: repo.place("third"), zip: false })).release, "day-3");
});
