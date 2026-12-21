import test, { after } from "node:test";
import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { createServer } from "node:http";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, statSync, writeFileSync, copyFileSync } from "node:fs";
import { dirname, join, relative, resolve } from "node:path";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { publish } from "../scripts/dev/copy-wasm.mjs";
import { pack, releaseName } from "../scripts/dev/pack.mjs";
import { TOOL_LIST } from "../plugin/lib/mcp.mjs";
import { MCP_MODERN, bytes, mcpClient } from "./helpers.mjs";

// The agent plugin (plugin/): that it is one an Agent Plugins client can load, that the package
// scripts/dev/pack.mjs writes is what the commit holds, and that the plugin as unpacked anywhere
// — with no checkout and no build beside it — works the way it says. The plugin is bound to one
// release of the engine (plugin/engine.json) and runs on that one and no other: a project that
// holds it is used where it lies, one that holds another release is brought to the bound one,
// and a project with none gets it. The packages are made under tmp/, and every command here
// runs an unpacked copy of the plugin with only what a plugin client gives a subprocess.
const PLUGIN = realpathSync("plugin");
const ENGINE = ["engine-gc.wasm", "engine.wasm", "runtime.js"];
const sha256 = (path) => createHash("sha256").update(readFileSync(path)).digest("hex");
const read = (file) => readFileSync(join(PLUGIN, file), "utf8");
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
  assert.equal(manifest.version, pkg.version);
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
  // it is bound to one release of the engine instead: a name, an address, and what the release's
  // three files weigh, so that whatever is found or loaded is held to it
  const lock = JSON.parse(read("engine.json"));
  assert.match(lock.release, /^[a-z0-9][a-z0-9.-]*$/);
  assert.equal(lock.version, manifest.version);
  assert.ok(Number.isInteger(lock.protocol) && Number.isInteger(lock.plan));
  assert.ok(lock.url.startsWith("https://") && lock.url.includes("{release}"), lock.url);
  assert.deepEqual(Object.keys(lock.sha256).sort(), ENGINE.slice().sort());
  for (const digest of Object.values(lock.sha256)) assert.match(digest, /^[0-9a-f]{64}$/);
});

// the engine as a release publishes it, made once: the package's commands load it many times
let release_ = null;
const release = () => (release_ ??= (async () => {
  const dir = scratch("a3dfm-release-");
  // published here and not read from demo/web: inside `npm test` this runs before the last
  // step has written it
  await publish({ to: dir });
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
  writeFileSync(join(root, "engine.json"), `${JSON.stringify(lock, null, 2)}\n`);
  unpacked = { root, bin: join(root, "bin", "a3dfm.mjs"), data: join(dir, "data") };
  return unpacked;
};

// a command of the unpacked plugin, given only what a plugin client gives a subprocess: the
// path and the two variables; this process keeps running meanwhile, so a command may load
// the engine from an address this test serves. `project` is where it runs
async function run(args, env = {}, project = null) {
  const { bin, root, data } = await theUnpacked();
  const child = spawn(process.execPath, [bin, ...args], { cwd: project ?? root, env: { PATH: process.env.PATH, PLUGIN_ROOT: root, PLUGIN_DATA: data, ...env } });
  const out = { stdout: "", stderr: "" };
  child.stdout.on("data", (chunk) => { out.stdout += chunk; });
  child.stderr.on("data", (chunk) => { out.stderr += chunk; });
  return new Promise((done) => child.on("close", (status) => done({ status, ...out })));
}

// the release's address, on this machine: its files over HTTP, and what was asked for
async function serveRelease() {
  const home = await release();
  const asked = [];
  const site = createServer((request, response) => {
    asked.push(request.url);
    const file = join(home, decodeURIComponent(request.url.slice(1)));
    if (!existsSync(file)) { response.statusCode = 404; response.end(); return; }
    response.end(readFileSync(file));
  });
  await new Promise((ready) => site.listen(0, "127.0.0.1", ready));
  return { home, asked, url: `http://127.0.0.1:${site.address().port}/`, close: () => new Promise((done) => site.close(done)) };
}

// a directory holding "another release" of the engine: the same files but for one line of
// the runtime, which is enough to weigh differently
function otherRelease(home) {
  const dir = scratch("a3dfm-other-");
  for (const file of ENGINE) copyFileSync(join(home, file), join(dir, file));
  writeFileSync(join(dir, "runtime.js"), `${readFileSync(join(dir, "runtime.js"), "utf8")}\n// another build\n`);
  return dir;
}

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
  // named after the release when no name is given: the tag on HEAD (alpha-0.1 on the release
  // line), else `v` and the version package.json carries
  const named = releaseName();
  const plain = await pack({ out: scratch("a3dfm-plugin-plain-"), zip: false, allowDirty: true });
  assert.equal(plain.release, named ?? `v${JSON.parse(readFileSync("package.json", "utf8")).version}`);
  assert.equal(plain.archive, null);
  assert.equal(relative(dirname(plain.target), plain.target), "a3dfm");
});

test("the plugin unpacked anywhere is a working plugin: its command line, and the engine from a directory", async () => {
  const home = await release();
  const { bin } = await theUnpacked();
  assert.ok(statSync(bin).mode & 0o111, "the executable bit survives the zip");
  // run through its shebang too, the way mcp.json launches it
  assert.equal(spawnSync(bin, ["version"], { encoding: "utf8", env: { PATH: process.env.PATH } }).stdout, "a3dfm 0.1.0 (the release alpha-0.1)  plugin a3dfm 0.1.0\n");
  const doctor = await run(["doctor"], { A3DFM_ENGINE_HOME: home });
  assert.equal(doctor.status, 0, doctor.stderr);
  assert.match(doctor.stdout, /engine bound to: alpha-0\.1 \(a3dfm 0\.1\.0, Protocol \d+ \/ Plan \d+\)/);
  assert.match(doctor.stdout, /engine: A3DFM_ENGINE_HOME\nengine: Protocol \d+ \/ Plan \d+, loaded\nok/);
  assert.match(doctor.stdout, /page: not here/);
  assert.equal(JSON.parse((await run(["doctor", "--json"], { A3DFM_ENGINE_HOME: home })).stdout).engine.release, "alpha-0.1");
  // a directory said to hold the engine is held to the bound release: another one is refused
  const refused = await run(["inspect", "camera"], { A3DFM_ENGINE_HOME: otherRelease(home) });
  assert.equal(refused.status, 1);
  assert.match(refused.stderr, /holds another release of the engine\. This plugin is bound to alpha-0\.1/);
  assert.match(refused.stderr, /a3dfm engine install/);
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
    // on its own the server names the release it is bound to
    assert.equal(discovered.result._meta["io.modelcontextprotocol/serverInfo"].version, "alpha-0.1");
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

test("a project that holds the bound release is used where it lies; the bound release is loaded once, weighed, and kept", async () => {
  const site = await serveRelease();
  try {
    const { data, bin } = await theUnpacked();
    const fresh = { PLUGIN_DATA: join(data, "kept") };
    rmSync(fresh.PLUGIN_DATA, { recursive: true, force: true });
    // a project holding the bound release's files: used where they lie, nothing asked of anyone
    const project = scratch("a3dfm-project-");
    mkdirSync(join(project, "public", "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(site.home, file), join(project, "public", "engine", file));
    const here = await run(["doctor", "--json"], fresh, project);
    assert.equal(here.status, 0, here.stderr);
    assert.equal(JSON.parse(here.stdout).engine.from, "the engine files in this project (public/engine)");
    assert.equal(site.asked.length, 0);
    assert.match((await run(["engine"], fresh, project)).stdout, /the engine files in this project \(public\/engine\), the bound release/);
    // with no engine around, the first command loads the bound release from its address (here
    // a mirror, through A3DFM_ENGINE_URL): each file once, then kept and not asked for again
    const online = { ...fresh, PLUGIN_DATA: join(data, "online"), A3DFM_ENGINE_URL: site.url };
    rmSync(online.PLUGIN_DATA, { recursive: true, force: true });
    const first = await run(["inspect", "camera"], online);
    assert.equal(first.status, 0, first.stderr);
    assert.match(first.stdout, /^## camera:/);
    assert.deepEqual(site.asked.slice().sort(), ENGINE.map((file) => `/${file}`));
    const kept = join(online.PLUGIN_DATA, "engine", "alpha-0.1");
    for (const file of ENGINE) assert.equal(sha256(join(kept, file)), sha256(join(site.home, file)), `${file} is kept as it was published`);
    assert.equal((await run(["inspect", "camera"], online)).status, 0);
    assert.equal(site.asked.length, 3);
    assert.match(JSON.parse((await run(["doctor", "--json"], online)).stdout).engine.from, /^alpha-0\.1 \(kept under /);
    // a kept file that is no longer the release's is asked for again; a served file that is
    // not the release's is refused, and nothing pretends the engine loaded
    writeFileSync(join(kept, "runtime.js"), "export {};\n");
    assert.equal((await run(["inspect", "camera"], online)).status, 0);
    assert.equal(site.asked.length, 4);
    const honest = readFileSync(join(site.home, "runtime.js"));
    writeFileSync(join(site.home, "runtime.js"), `${honest}\n// another build\n`);
    rmSync(online.PLUGIN_DATA, { recursive: true, force: true });
    const tampered = await run(["inspect", "camera"], online);
    assert.equal(tampered.status, 1);
    assert.match(tampered.stderr, /runtime\.js from .* is not the alpha-0\.1 release: its SHA-256 is/);
    assert.deepEqual(readdirSync(kept), []);
    writeFileSync(join(site.home, "runtime.js"), honest);
    // an address with nothing there says so, and where the engine can come from instead
    const nowhere = await run(["inspect", "camera"], { ...online, PLUGIN_DATA: join(data, "nowhere"), A3DFM_ENGINE_URL: "http://127.0.0.1:1/" });
    assert.equal(nowhere.status, 1);
    assert.match(nowhere.stderr, /cannot load the engine from http:\/\/127\.0\.0\.1:1\/runtime\.js/);
    assert.match(nowhere.stderr, /A3DFM_ENGINE_HOME/);
  } finally {
    await site.close();
  }
});

test("a project that holds another release is refused until `engine install` brings it to the bound one; a project with none gets it", async () => {
  const site = await serveRelease();
  try {
    const { data } = await theUnpacked();
    const env = { PLUGIN_DATA: join(data, "install"), A3DFM_ENGINE_URL: site.url };
    rmSync(env.PLUGIN_DATA, { recursive: true, force: true });
    // downloaded files of another release: a tool refuses, and says what to do
    const project = scratch("a3dfm-project-");
    const other = otherRelease(site.home);
    mkdirSync(join(project, "lib", "engine"), { recursive: true });
    for (const file of ENGINE) copyFileSync(join(other, file), join(project, "lib", "engine", file));
    const refused = await run(["inspect", "camera"], env, project);
    assert.equal(refused.status, 1);
    assert.match(refused.stderr, /The engine files in this project \(lib\/engine\) holds another release of the engine\. This plugin is bound to alpha-0\.1/);
    const status = await run(["engine"], env, project);
    assert.match(status.stdout, /the engine files in this project \(lib\/engine\), another release — a3dfm engine install replaces it/);
    // install brings the project to the bound release, up or down: the files where they lie
    const installed = await run(["engine", "install"], env, project);
    assert.equal(installed.status, 0, installed.stderr);
    assert.match(installed.stdout, /lib\/engine held another release: it now holds the bound release alpha-0\.1/);
    for (const file of ENGINE) assert.equal(sha256(join(project, "lib", "engine", file)), sha256(join(site.home, file)), file);
    assert.match((await run(["engine"], env, project)).stdout, /the engine files in this project \(lib\/engine\), the bound release/);
    const after = await run(["inspect", "camera"], env, project);
    assert.equal(after.status, 0, after.stderr);
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, project)).stdout).engine.from, "the engine files in this project (lib/engine)");
    // a project with no engine at all gets the bound release in engine/, with the lines a page
    // loads it by; from then on its own files are used and nothing is loaded again
    const empty = scratch("a3dfm-project-");
    const fresh = await run(["engine", "install"], env, empty);
    assert.equal(fresh.status, 0, fresh.stderr);
    assert.match(fresh.stdout, /the bound release alpha-0\.1 \(a3dfm 0\.1\.0\) is in engine\. A page loads it with:/);
    assert.match(fresh.stdout, /from "\.\/engine\/runtime\.js"/);
    assert.match(fresh.stdout, /load_agent_field\("\.\/engine\/engine-gc\.wasm", "\.\/engine\/engine\.wasm"\)/);
    for (const file of ENGINE) assert.equal(sha256(join(empty, "engine", file)), sha256(join(site.home, file)), file);
    const asked = site.asked.length;
    assert.equal((await run(["inspect", "camera"], env, empty)).status, 0);
    assert.equal(site.asked.length, asked);
    assert.match((await run(["engine"], env, empty)).stdout, /the engine files in this project \(engine\), the bound release/);
  } finally {
    await site.close();
  }
});

test("a project that takes the engine from npm, or loads it from an address, is told the change that brings it to the bound release", async () => {
  const site = await serveRelease();
  try {
    const { data } = await theUnpacked();
    const env = { PLUGIN_DATA: join(data, "ways"), A3DFM_ENGINE_URL: site.url };
    rmSync(env.PLUGIN_DATA, { recursive: true, force: true });
    // npm: the installed package is the engine, used where node_modules put it when it is the
    // bound release, and the dependency to change when it is not
    const npm = scratch("a3dfm-project-");
    mkdirSync(join(npm, "node_modules", "a3dfm"), { recursive: true });
    writeFileSync(join(npm, "package.json"), '{ "name": "a-page", "dependencies": { "a3dfm": "0.9.0" } }\n');
    writeFileSync(join(npm, "node_modules", "a3dfm", "package.json"), '{ "name": "a3dfm", "version": "0.9.0" }\n');
    for (const file of ENGINE) copyFileSync(join(otherRelease(site.home), file), join(npm, "node_modules", "a3dfm", file));
    assert.equal((await run(["inspect", "camera"], env, npm)).status, 1);
    const told = await run(["engine", "install"], env, npm);
    assert.equal(told.status, 1);
    assert.match(told.stdout, /takes the engine from npm.*bound to alpha-0\.1: change the dependency to that release,\n  npm install a3dfm@0\.1\.0 --save-exact/);
    for (const file of ENGINE) copyFileSync(join(site.home, file), join(npm, "node_modules", "a3dfm", file));
    assert.equal(JSON.parse((await run(["doctor", "--json"], env, npm)).stdout).engine.from, "the a3dfm package under node_modules/a3dfm");
    // an address: the page's own import is not second-guessed; the tool runs on the bound
    // release, and the address to change is named — and changed with --rewrite
    const cdn = scratch("a3dfm-project-");
    writeFileSync(join(cdn, "index.html"), '<script type="module">\n  import { load_agent_field } from "https://cdn.example/a3dfm@0.9.0/runtime.js";\n  const engine = await load_agent_field("https://cdn.example/a3dfm@0.9.0/engine-gc.wasm", "https://cdn.example/a3dfm@0.9.0/engine.wasm");\n</script>\n');
    assert.equal((await run(["inspect", "camera"], env, cdn)).status, 0);
    assert.match((await run(["engine"], env, cdn)).stdout, /its page loads the engine from https:\/\/cdn\.example\/a3dfm@0\.9\.0\/, not the bound release — a3dfm engine install --rewrite changes it/);
    const held = await run(["engine", "install"], env, cdn);
    assert.equal(held.status, 1);
    assert.match(held.stdout, /a3dfm engine install --rewrite changes the address where the page says it/);
    assert.match(readFileSync(join(cdn, "index.html"), "utf8"), /a3dfm@0\.9\.0\/runtime\.js/);
    const rewritten = await run(["engine", "install", "--rewrite"], env, cdn);
    assert.equal(rewritten.status, 0, rewritten.stderr);
    assert.match(rewritten.stdout, /index\.html: https:\/\/cdn\.example\/a3dfm@0\.9\.0\/ -> https:\/\/github\.com\/asdshuaishuai\/a3dfm\/releases\/download\/alpha-0\.1\//);
    const page = readFileSync(join(cdn, "index.html"), "utf8");
    assert.doesNotMatch(page, /0\.9\.0/);
    assert.match(page, /releases\/download\/alpha-0\.1\/runtime\.js/);
    assert.equal((await run(["engine", "install", "--rewrite"], env, cdn)).status, 0);
    assert.equal((await run(["engine", "forget"], env, cdn)).stdout, "the kept copy of alpha-0.1 is dropped\n");
  } finally {
    await site.close();
  }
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
    // and committed first, it is packaged: what a package holds is the commit's
    const packed = await pack({ out, zip: false, release: "stray", allowDirty: true });
    assert.ok(readdirSync(join(packed.target, "scenes")).includes("zz-never-committed.mjs"));
  } finally {
    rmSync(stray, { force: true });
  }
});
