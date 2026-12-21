import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { join } from "node:path";
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { publish } from "../scripts/dev/copy-wasm.mjs";
import { pack, releaseName } from "../scripts/dev/pack.mjs";
import { MCP_MODERN, bytes, mcpClient } from "./helpers.mjs";

// The agent suite's package, as scripts/dev/pack.mjs writes it, used the way an agent uses
// it: unpacked anywhere, with no checkout of the repository and no build. Its paths are all
// its own (nothing walks up to a `_build`), so the package is made under tmp/ and everything
// here is run from inside it, with that directory as the working directory.
const stage = [
  { method: "buildMesh", args: [{ kind: "plane", width: 12, depth: 12 }] },
  { method: "spawnMesh", args: [{ meshId: 1, color: 0x26344a }] },
  { method: "spawn", args: [{ shape: "orb", position: [0, 1, 0], scale: [0.8, 0.8, 0.8], color: 0xffc65c }] },
  { method: "track", args: [{ id: 1, target: 2, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [2, 2], period: 240 }] },
  { method: "camera", args: [[0, 3.5, 6], [0, 1, 0]] },
  { method: "light", args: [[5, 8, 4], 0xffffff] },
];
const call = (client, name, args) => client.send("tools/call", { ...MCP_MODERN, name, arguments: args }).then((message) => message.result);
const text = (answer) => answer.content.map((item) => item.text ?? "").join("\n");
const sha256 = (path) => createHash("sha256").update(readFileSync(path)).digest("hex");

function filesUnder(directory, prefix = "") {
  const found = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    if (entry.isDirectory()) found.push(...filesUnder(join(directory, entry.name), `${prefix}${entry.name}/`));
    else found.push(`${prefix}${entry.name}`);
  }
  return found.sort();
}

// pack() is async; the package is made once per test that needs it, and removed after
async function made(run) {
  mkdirSync("tmp", { recursive: true });
  const out = mkdtempSync(join("tmp", "a3dfm-suite-"));
  try {
    return await run(await pack({ out, zip: true, allowDirty: true, release: "test-suite" }));
  } finally {
    rmSync(out, { recursive: true, force: true });
  }
}

test("the package carries the engine as published, the tools, the reference, and sums that hold", async () => {
  await made(async (packed) => {
    const { version } = JSON.parse(readFileSync("package.json", "utf8"));
    assert.equal(packed.release, "test-suite");
    assert.equal(packed.name, "a3dfm-agent-suite-test-suite");
    const files = filesUnder(packed.target);
    for (const wanted of ["SKILL.md", "llms.txt", "usage.md", "baselines.md", "LICENSE", "NOTICE", "licenses/Apache-2.0.txt", "engine/runtime.js", "engine/engine-gc.wasm", "engine/engine.wasm", "engine/tiers.json", "engine/suite.json", "scripts/agent/agent.mjs", "scripts/agent/mcp.mjs", "scripts/agent/criteria/registry.mjs", "scripts/agent/scenes/orbital.mjs", "scripts/dev/engine.mjs", "SHA256SUMS"]) {
      assert.ok(files.includes(wanted), `${wanted} is in the package`);
    }
    // nothing of the checkout's build tree, tests or page travels with it
    assert.deepEqual(files.filter((file) => file.startsWith("_build/") || file.startsWith("tests/") || file.includes("bench")), []);
    // the engine is what the copy step publishes, notice included, byte for byte (published
    // again here: inside `npm test` this runs before the last step has written demo/web)
    mkdirSync("tmp", { recursive: true });
    const published = mkdtempSync(join("tmp", "a3dfm-published-"));
    try {
      await publish({ to: published });
      for (const file of ["engine-gc.wasm", "engine.wasm", "runtime.js", "LICENSE", "NOTICE", "licenses/Apache-2.0.txt"]) {
        const inPackage = ["engine-gc.wasm", "engine.wasm", "runtime.js"].includes(file) ? join("engine", file) : file;
        assert.equal(sha256(join(packed.target, inPackage)), sha256(join(published, file)), `${file} is what the copy step publishes`);
      }
    } finally {
      rmSync(published, { recursive: true, force: true });
    }
    // every sum holds, and the list is the package's own
    const sums = readFileSync(join(packed.target, "SHA256SUMS"), "utf8").trim().split("\n").map((line) => line.split("  "));
    assert.deepEqual(sums.map(([, file]) => file), files.filter((file) => file !== "SHA256SUMS"));
    for (const [digest, file] of sums) assert.equal(sha256(join(packed.target, file)), digest, file);
    // the zip holds the package under its own name, and its digest is written beside it (the
    // listing's directory entries are not files)
    const listed = spawnSync("unzip", ["-Z1", packed.archive], { encoding: "utf8" }).stdout.trim().split("\n").filter((entry) => !entry.endsWith("/"));
    assert.deepEqual(listed.filter((file) => file !== `${packed.name}/`).map((file) => file.slice(packed.name.length + 1)).sort(), files);
    assert.equal(readFileSync(`${packed.archive}.sha256`, "utf8").split("  ")[0], sha256(packed.archive));
    // what the package says about itself
    const suite = JSON.parse(readFileSync(join(packed.target, "engine/suite.json"), "utf8"));
    const engine = create_agent_field(bytes);
    assert.equal(suite.version, version);
    assert.equal(suite.release, "test-suite");
    assert.deepEqual(suite.engine, { protocol: engine.exports.protocol_version(), plan: engine.exports.plan_version() });
    assert.match(suite.commit ?? "", /^([0-9a-f]{40})?$/);
    // the tiers are the page's own table
    const tiers = JSON.parse(readFileSync(join(packed.target, "engine/tiers.json"), "utf8"));
    assert.deepEqual(tiers.map((tier) => tier.name), ["interactive", "preview", "final"]);
    assert.equal(tiers.at(-1).scale, 1);
    assert.match(readFileSync(join(packed.target, "README.md"), "utf8"), /"mcpServers": \{ "a3dfm": \{ "command": "node", "args": \["<suite>\/scripts\/agent\/mcp\.mjs"\] \} \}/);
    assert.match(readFileSync(join(packed.target, "README.md"), "utf8"), /随引擎的 `test-suite` 发布/);
  });
  // named after the release when no name is given: the tag on HEAD (alpha-0.1 on the release
  // line), else `v` and the version package.json carries
  const named = releaseName();
  assert.ok(named === null || typeof named === "string");
  mkdirSync("tmp", { recursive: true });
  const out = mkdtempSync(join("tmp", "a3dfm-suite-"));
  try {
    const packed = await pack({ out, zip: false, allowDirty: true });
    assert.equal(packed.release, named ?? `v${JSON.parse(readFileSync("package.json", "utf8")).version}`);
    assert.equal(packed.name, `a3dfm-agent-suite-${packed.release}`);
    assert.equal(JSON.parse(readFileSync(join(packed.target, "engine/suite.json"), "utf8")).release, packed.release);
  } finally {
    rmSync(out, { recursive: true, force: true });
  }
});

test("the package's MCP server runs off the repository, and reaches the repository's hashes", async () => {
  await made(async (packed) => {
    const reference = create_agent_field(bytes);
    assert.equal(reference.applyScene({ ops: stage }).code, 0);
    const state = reference.observe().stateHashHex;
    const client = mcpClient(process.execPath, [join(packed.target, "scripts/agent/mcp.mjs")], { cwd: packed.target });
    try {
      const discovered = await client.send("server/discover", MCP_MODERN);
      assert.equal(discovered.result._meta["io.modelcontextprotocol/serverInfo"].name, "a3dfm");
      // in the package the server names the release it belongs to, not package.json's version
      assert.equal(discovered.result._meta["io.modelcontextprotocol/serverInfo"].version, "test-suite");
      const listed = await client.send("tools/list", MCP_MODERN);
      assert.deepEqual(listed.result.tools.map((tool) => tool.name), ["applyScene", "observe", "inspect", "tx", "gym", "rsi", "sheet", "criteria"]);
      const built = await call(client, "applyScene", { ops: stage });
      assert.equal(built.isError, false);
      assert.equal(built.structuredContent.code, 0);
      assert.equal(built.structuredContent.stateHash, state);
      // the reference is written there too, from the tiers the package carries
      const quality = await call(client, "inspect", { topic: "quality" });
      assert.equal(quality.isError, false);
      assert.match(text(quality), /The page's tiers/);
      assert.match(text(quality), /final: internal resolution 1/);
      const stepped = await call(client, "gym", { action: "step", ticks: 60 });
      assert.equal(stepped.isError, false);
      // what the package does not have says so, as an error an agent can read
      const criteria = await call(client, "criteria", { action: "run", ids: ["TM-01"] });
      assert.equal(criteria.isError, true);
      assert.match(text(criteria), /the repository's own tests and oracles/);
      const listed2 = await call(client, "criteria", { action: "list", prefix: "TM" });
      assert.equal(listed2.isError, false);
      assert.match(text(listed2), /TM-01/);
      const sheet = await call(client, "sheet", { ticks: [0] });
      assert.equal(sheet.isError, true);
      assert.match(text(sheet), /the showcase page is not here/);
      assert.equal(client.stderr, "");
    } finally {
      await client.close();
    }
  });
});

test("the package's command line prints the reference, lints a scene, and refuses what needs the page", async () => {
  await made(async (packed) => {
    const run = (...args) => spawnSync(process.execPath, [join(packed.target, "scripts/agent/agent.mjs"), ...args], { cwd: packed.target, encoding: "utf8" });
    const schema = run("schema");
    assert.equal(schema.status, 0, schema.stderr);
    assert.match(schema.stdout, /^# AgentField-min engine API\n/);
    assert.match(schema.stdout, /## quality: the renderer's statement/);
    // the same reference the checkout writes to llms.txt, to the byte
    assert.equal(schema.stdout, readFileSync("llms.txt", "utf8"));
    const linted = run("lint", join(packed.target, "scripts/agent/scenes/orbital.mjs"), "--tick", "60");
    assert.equal(linted.status, 0, linted.stderr);
    assert.match(linted.stdout, /no errors/);
    const listed = run("criteria", "list", "CC");
    assert.equal(listed.status, 0, listed.stderr);
    assert.match(listed.stdout, /CC-01/);
    const sheet = run("sheet", join(packed.target, "scripts/agent/scenes/orbital.mjs"), "--ticks", "0");
    assert.notEqual(sheet.status, 0);
    assert.match(`${sheet.stdout}${sheet.stderr}`, /the showcase page is not here/);
  });
});

test("the command line packs where it is told to, and refuses what it does not understand", async () => {
  mkdirSync("tmp", { recursive: true });
  const out = mkdtempSync(join("tmp", "a3dfm-suite-"));
  try {
    const run = (...args) => spawnSync(process.execPath, [join("scripts/dev/pack.mjs"), ...args], { encoding: "utf8" });
    const packed = run("--out", out, "--no-zip", "--allow-dirty");
    assert.equal(packed.status, 0, packed.stderr);
    const [name] = readdirSync(out);
    assert.equal(name, `a3dfm-agent-suite-${releaseName() ?? `v${JSON.parse(readFileSync("package.json", "utf8")).version}`}`);
    assert.match(packed.stdout, new RegExp(`${name}/  \\d+ files`));
    // a flag without its value, and a word that is not a flag: the usage and exit 2, nothing written
    assert.equal(run("--out").status, 2);
    assert.match(run("--out").stderr, /usage: node scripts\/dev\/pack\.mjs/);
    assert.equal(run("--elsewhere", out).status, 2);
    assert.deepEqual(readdirSync(out), [name]);
  } finally {
    rmSync(out, { recursive: true, force: true });
  }
});

// the tree as the pack judges it: a tracked file that differs from HEAD
const trackedChanges = () => spawnSync("git", ["status", "--porcelain", "--untracked-files=no"], { encoding: "utf8" }).stdout.trim();

test("a package is a release and names one commit: a tree with changes in it is refused, and names what changed", async () => {
  mkdirSync("tmp", { recursive: true });
  const out = mkdtempSync(join("tmp", "a3dfm-suite-"));
  try {
    const packed = pack({ out, zip: false });
    if (trackedChanges()) {
      await assert.rejects(packed, /the tree has changes in it/);
      assert.deepEqual(readdirSync(out), []);
    } else {
      assert.equal((await packed).archive, null);
    }
  } finally {
    rmSync(out, { recursive: true, force: true });
  }
});

test("a file that was never committed, in a directory the package copies whole, does not travel with it", async () => {
  // judged where git sees the tree as its own: a copy of it kept inside another repository (a
  // scratch mirror) is ignored by that one, and an untracked file there is invisible to git
  const own = spawnSync("git", ["rev-parse", "--show-toplevel"], { encoding: "utf8" }).stdout.trim() === realpathSync.native(process.cwd());
  mkdirSync("tmp", { recursive: true });
  const out = mkdtempSync(join("tmp", "a3dfm-suite-"));
  const stray = join("scripts/agent/scenes/zz-never-committed.mjs");
  writeFileSync(stray, "export default () => {};\n");
  try {
    // a symlink to node_modules is how a worktree is given its dependencies: untracked, and not a change
    if (!own) return;
    const before = trackedChanges();
    // refused, naming it when it is the only change; nothing is written
    await assert.rejects(pack({ out, zip: false }), before ? /the tree has changes in it/ : /the tree has changes in it \([^)]*zz-never-committed\.mjs/);
    assert.deepEqual(readdirSync(out), []);
    // and committed first, it is packaged: what a package holds is the commit's
    const packed = await pack({ out, zip: false, release: "stray", allowDirty: true });
    assert.ok(readdirSync(join(packed.target, "scripts/agent/scenes")).includes("zz-never-committed.mjs"));
  } finally {
    rmSync(stray, { force: true });
    rmSync(out, { recursive: true, force: true });
  }
});
