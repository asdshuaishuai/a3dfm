import test, { after } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { template } from "../plugin/lib/spec.mjs";

// The plugin's hooks (plugin/lib/hook.mjs, run by hooks.json as `a3dfm hook`): the points of
// enforcement of the flow in docs/baselines-and-repair-workflow.md §4, each one an event on
// stdin and a decision on stdout. A scratch project stands in for the engine's repository, a
// scratch directory for PLUGIN_DATA, and nothing else is given to a hook.
const A3DFM = resolve("plugin/bin/a3dfm.mjs");
const made = [];
const scratch = (name) => {
  mkdirSync("tmp", { recursive: true });
  const dir = resolve(mkdtempSync(join("tmp", name)));
  made.push(dir);
  return dir;
};
// every scratch directory goes when the file's tests are over: a test run leaves nothing under tmp/
after(() => { for (const dir of made) rmSync(dir, { recursive: true, force: true }); });
// a directory shaped like the engine's repository, or like any other project
function project(engine = true) {
  const dir = scratch("a3dfm-hooks-");
  writeFileSync(join(dir, "README.md"), "# a project\n");
  if (engine) {
    for (const file of ["packages/core/world.mbt", "packages/wasm/engine.mbt", "plugin/lib/criteria/registry.mjs", "plugin/lib/criteria/cost-budget.json", "tests/state.test.mjs"]) {
      mkdirSync(resolve(dir, file, ".."), { recursive: true });
      writeFileSync(join(dir, file), "// as committed\n");
    }
  } else {
    mkdirSync(join(dir, "packages", "widgets"), { recursive: true });
    writeFileSync(join(dir, "packages", "widgets", "a.js"), "export {};\n");
  }
  return dir;
}
const data = () => scratch("a3dfm-hook-data-");
const spec = (dir, ...args) => spawnSync(process.execPath, [A3DFM, "spec", ...args], { cwd: dir, encoding: "utf8", env: { PATH: process.env.PATH } });
const hooks = (dir, ...args) => spawnSync(process.execPath, [A3DFM, "hooks", ...args], { cwd: dir, encoding: "utf8", env: { PATH: process.env.PATH } });
// a card that says enough to work by, opened
function withCard(dir, slug = "k1") {
  mkdirSync(join(dir, "specs", slug), { recursive: true });
  writeFileSync(join(dir, "specs", slug, "card.md"), template(slug)
    .replace("- 目标：", "- 目标：the feet stay on the pedals")
    .replace("- 方向：", "- 方向：time structure first")
    .replace("- 层级：", "- 层级：引擎机制")
    .replace("- 不变量：", "- 不变量：the reference scene's hashes")
    .replace("- 穿模：", "- 穿模：脚与踏板，CC-23"));
  assert.equal(spec(dir, "open", slug).status, 0);
  return slug;
}
function passedRound(dir) {
  assert.equal(spec(dir, "round", "start").status, 0);
  writeFileSync(join(dir, "r.json"), JSON.stringify({ kit: "a3dfm-criteria", summary: { pass: 1, fail: 0 } }));
  assert.equal(spec(dir, "round", "end", "--gate", "pass", "--receipt", "r.json").status, 0);
}

// one event, as a plugin client sends it: the portable profile, or the native fields a client
// without profiles sends
const base = (dir, name, extra = {}) => ({ hook_event_name: name, session_id: "s-1", cwd: dir, tool_use_id: "t-1", ...extra });
const edit = (dir, path, name = "PreToolUse", result = undefined) => base(dir, name, {
  tool_name: "Edit",
  tool_input: { file_path: path },
  tool_profile: { name: "file.modify", input: { operations: [{ kind: "edit", path }] }, ...(result === undefined ? {} : { result }) },
});
const shell = (dir, command, name = "PreToolUse") => base(dir, name, { tool_name: "Bash", tool_input: { command }, tool_profile: { name: "shell", input: { command } } });
const nativeEdit = (dir, path, tool = "Edit") => base(dir, "PreToolUse", { tool_name: tool, tool_input: { file_path: path } });

function hook(dir, event, env = {}) {
  const args = [A3DFM, "hook", ...(env.format ? ["--format", env.format] : [])];
  return spawnSync(process.execPath, args, { cwd: dir, encoding: "utf8", input: typeof event === "string" ? event : JSON.stringify(event), env: { PATH: process.env.PATH, ...(env.PLUGIN_DATA ? { PLUGIN_DATA: env.PLUGIN_DATA } : {}) } });
}
// the decision of one event, or null for no opinion — and always exit 0 with a JSON answer that is a denial and nothing else
function decision(dir, event, env) {
  const result = hook(dir, event, env);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stderr, "");
  if (!result.stdout) return null;
  const answer = JSON.parse(result.stdout);
  assert.deepEqual(Object.keys(answer).sort(), ["decision", "reason"]);
  assert.equal(answer.decision, "deny");
  assert.ok(answer.reason.length > 20);
  return answer.reason;
}

test("a change under packages/ with no spec card open is denied; with a card open it is not, and nothing else is asked", () => {
  const engine = project();
  const world = join(engine, "packages", "core", "world.mbt");
  assert.match(decision(engine, edit(engine, world)), /packages\/ is the engine's, and no spec card is open.*a3dfm spec open <slug>/);
  assert.equal(decision(engine, edit(engine, world, "PostToolUse", {})), null, "a change that already went through is not judged again");
  assert.equal(decision(engine, edit(engine, join(engine, "README.md"))), null, "the documents are free");
  assert.equal(decision(engine, edit(engine, join(engine, "tests", "state.test.mjs"))), null, "the tests are free");
  assert.equal(decision(engine, edit(engine, join(engine, "packages-core", "x.mbt"))), null, "packages-core is not packages/");
  const other = project(false);
  assert.equal(decision(other, edit(other, join(other, "packages", "widgets", "a.js"))), null, "a project that merely has a packages/ directory is not the engine's");
  withCard(engine);
  assert.equal(decision(engine, edit(engine, world)), null);
  // a client that sends no profile is read by the native fields of its tools: an edit is an edit, a read is not
  const plain = project();
  assert.match(decision(plain, nativeEdit(plain, join(plain, "packages", "wasm", "engine.mbt"))), /no spec card is open/);
  assert.equal(decision(plain, nativeEdit(plain, join(plain, "packages", "wasm", "engine.mbt"), "Read")), null);
  assert.equal(decision(plain, base(plain, "PreToolUse", { tool_name: "Edit", tool_input: { file_path: "" } })), null, "no path, no opinion");
  assert.equal(decision(plain, base(plain, "PreToolUse", { tool_name: "mcp__a3dfm__applyScene", tool_input: { ops: [] } })), null);
});

test("the criteria register changes only under a revision that released a criterion with the user's confirmation", () => {
  const engine = project();
  const register = join(engine, "plugin", "lib", "criteria", "registry.mjs");
  // with no card open the register is under the same rule, and the rule names the card
  assert.match(decision(engine, edit(engine, register)), /the criteria register only grows/);
  withCard(engine);
  assert.match(decision(engine, edit(engine, register)), /the criteria register only grows: plugin\/lib\/criteria\/registry\.mjs changes under an open spec card.*--confirmed-by-user/);
  assert.match(decision(engine, edit(engine, join(engine, "plugin", "lib", "criteria", "cost-budget.json"))), /the criteria register only grows/);
  assert.equal(spec(engine, "revise", "--reason", "the tolerance is the evaluated pose", "--criteria", "CC-18", "--confirmed-by-user").status, 0);
  assert.equal(decision(engine, edit(engine, register)), null);
});

test("a commit waits for a round that passed with a receipt, and for no governed change after that pass", () => {
  const engine = project();
  const memory = data();
  const world = join(engine, "packages", "core", "world.mbt");
  assert.equal(decision(engine, shell(engine, "git commit -am 'docs'"), { PLUGIN_DATA: memory }), null, "with no card open, nothing is gated");
  withCard(engine);
  assert.match(decision(engine, shell(engine, "git commit -am 'wip'"), { PLUGIN_DATA: memory }), /the card k1 has no round that passed its gate/);
  assert.equal(decision(engine, shell(engine, "git status"), { PLUGIN_DATA: memory }), null);
  assert.equal(decision(engine, shell(engine, "git commit --dry-run"), { PLUGIN_DATA: memory }), null);
  assert.equal(spec(engine, "round", "start").status, 0);
  assert.match(decision(engine, shell(engine, "git commit -am 'wip'"), { PLUGIN_DATA: memory }), /round 1 \(R1\) of the card k1 is open and its gate has not run/);
  // the change of the round is remembered as it completes, and is no offence: the gate runs after it
  assert.equal(decision(engine, edit(engine, world, "PostToolUse", {}), { PLUGIN_DATA: memory }), null);
  assert.equal(JSON.parse(readFileSync(join(memory, "a3dfm", "edits.json"), "utf8"))[engine].files[0], "packages/core/world.mbt", "the change is kept under PLUGIN_DATA, by project");
  assert.equal(decision(engine, edit(engine, world, "PostToolUse", { error: "old_string not found" }), { PLUGIN_DATA: memory }), null);
  assert.equal(spec(engine, "round", "end", "--gate", "fail", "--worst", "CC-23").status, 0);
  assert.match(decision(engine, shell(engine, "git commit"), { PLUGIN_DATA: memory }), /has no round that passed its gate/);
  passedRound(engine);
  assert.equal(decision(engine, shell(engine, "git commit -m 'round 2'"), { PLUGIN_DATA: memory }), null);
  // a governed change after the pass is a round of its own
  decision(engine, edit(engine, world, "PostToolUse", {}), { PLUGIN_DATA: memory });
  assert.match(decision(engine, shell(engine, "git commit -m 'round 2'"), { PLUGIN_DATA: memory }), /packages\/core\/world\.mbt changed after round 2 passed: that change is a round of its own/);
  assert.equal(decision(engine, edit(engine, join(engine, "README.md"), "PostToolUse", {}), { PLUGIN_DATA: memory }), null);
  assert.match(decision(engine, shell(engine, "git commit -m 'round 2'"), { PLUGIN_DATA: memory }), /changed after round 2 passed/);
  passedRound(engine);
  assert.equal(decision(engine, shell(engine, "git commit -m 'round 3'"), { PLUGIN_DATA: memory }), null);
  // without PLUGIN_DATA the gate sees the card alone
  const bare = project();
  withCard(bare);
  assert.match(decision(bare, shell(bare, "git commit"), {}), /has no round that passed its gate/);
  passedRound(bare);
  assert.equal(decision(bare, shell(bare, "git commit"), {}), null);
});

test("the hooks are switched off by a person: with a card open, the agent may not throw the switch", () => {
  const engine = project();
  const world = join(engine, "packages", "core", "world.mbt");
  assert.match(hooks(engine, "status").stdout, /the hooks are on/);
  assert.match(hooks(engine, "off").stdout, /the hooks are off for this project \(specs\/\.hooks-off\)/);
  assert.equal(decision(engine, edit(engine, world)), null);
  assert.equal(decision(engine, shell(engine, "git commit")), null);
  assert.match(hooks(engine, "on").stdout, /the hooks are on again/);
  assert.match(decision(engine, edit(engine, world)), /no spec card is open/);
  assert.equal(hooks(engine, "on").stdout, "the hooks were on already\n");
  withCard(engine);
  assert.match(decision(engine, edit(engine, join(engine, "specs", ".hooks-off"))), /the hooks stay on while a spec card is open/);
  assert.match(decision(engine, shell(engine, "node plugin/bin/a3dfm.mjs hooks off")), /switching them off is a person's to do/);
});

test("an event that cannot be read is no opinion, the other events are no opinion, and --format claude answers with an exit code", () => {
  const engine = project();
  const world = join(engine, "packages", "core", "world.mbt");
  for (const text of ["", "not json", "[]", "42", "{}"]) {
    const silent = hook(engine, text);
    assert.equal(silent.status, 0, text);
    assert.equal(silent.stdout, "", text);
  }
  for (const name of ["SessionStart", "UserPromptSubmit", "Stop", "PostToolUse", "Notification"]) {
    assert.equal(decision(engine, base(engine, name, { prompt: "commit the engine" })), null, name);
  }
  const claude = hook(engine, edit(engine, world), { format: "claude" });
  assert.equal(claude.status, 2);
  assert.equal(claude.stdout, "");
  assert.match(claude.stderr, /no spec card is open/);
  const quiet = hook(engine, edit(engine, join(engine, "README.md")), { format: "claude" });
  assert.equal(quiet.status, 0);
  assert.equal(`${quiet.stdout}${quiet.stderr}`, "");
  assert.equal(hook(engine, "", { format: "claude" }).status, 0);
  assert.equal(hook(engine, edit(engine, world), { format: "json" }).status, 1, "a format that is not one is a usage error");
});
