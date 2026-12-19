// The register of the four baselines' criteria: its shape, that the document's four tables are
// what it prints, that it only grows, and that the criteria command and the MCP tool run a
// criterion on the tests the register names for it
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import test from "node:test";
import { CRITERIA, FAMILIES, HISTORY, STATES, byId, select, tables } from "../scripts/agent/criteria/registry.mjs";
import { makeReceipt, parseOracles, parseTap, runCriteria } from "../scripts/agent/criteria/run.mjs";

const read = (path) => readFileSync(new URL(`../${path}`, import.meta.url), "utf8");
const command = (...args) => spawnSync(process.execPath, ["scripts/agent/agent.mjs", ...args], { encoding: "utf8" });

test("the register holds the four baselines: ids unique and numbered in order, a state of the six, and every run naming a test, an oracle or a frames environment that exists", () => {
  const ids = CRITERIA.map((criterion) => criterion.id);
  assert.equal(new Set(ids).size, ids.length);
  assert.deepEqual(FAMILIES.map((family) => family.code), ["TM", "PH", "MO", "CC"]);
  for (const family of FAMILIES) {
    const mine = CRITERIA.filter((criterion) => criterion.family === family.code);
    assert.deepEqual(mine.map((criterion) => Number(criterion.id.slice(3))), mine.map((_, index) => index + 1), family.code);
  }
  const oracles = read("scripts/check/gpu_oracles.mjs");
  for (const criterion of CRITERIA) {
    assert.ok(STATES.includes(criterion.status), `${criterion.id}: ${criterion.status}`);
    assert.equal(criterion.statusCell, criterion.note ? `${criterion.status}（${criterion.note}）` : criterion.status, criterion.id);
    assert.ok(criterion.method.split("、").every((letter) => ["N", "G", "S"].includes(letter)), criterion.id);
    // a pixel criterion is measured by an oracle, or by the frames of every chapter in an
    // environment; the others by tests
    assert.equal(criterion.runs.some((run) => run.oracle || run.frames), criterion.method.includes("G") && criterion.runs.length > 0, criterion.id);
    for (const run of criterion.runs) {
      if (run.oracle) {
        assert.match(oracles, new RegExp(`\\b${run.oracle}\\b`), `${criterion.id}: no oracle ${run.oracle}`);
        continue;
      }
      if (run.frames) {
        // the frames are read where the cost budget recorded them, a real GPU's browser
        assert.ok(["hardware", "vulkan"].includes(run.frames), `${criterion.id}: no frames environment ${run.frames}`);
        continue;
      }
      assert.ok(read(run[0]).includes(`test("${run[1]}`), `${criterion.id} names a test that ${run[0]} does not hold: ${run[1]}`);
    }
    // what exists, or is partly there, stands on something
    if (["现有", "部分"].includes(criterion.status)) assert.ok(criterion.runs.length > 0, `${criterion.id} is ${criterion.status} and names nothing that shows it`);
  }
});

test("the four tables of the baselines document are what the register prints", () => {
  // the four tables of section 2 have five cells; the mapping table of section 2.5 has three
  const rows = (text) => text.split("\n").filter((line) => /^\| (TM|PH|MO|CC)-\d\d \|/.test(line) && line.split(" | ").length === 5);
  const printed = rows(tables());
  assert.equal(printed.length, CRITERIA.length);
  assert.deepEqual(rows(read("docs/baselines-and-repair-workflow.md")), printed);
});

test("the register only grows: every criterion has its entry of being added, and an id that ever was added is in the register or retired", () => {
  const added = new Set(HISTORY.filter((entry) => entry.change === "added").map((entry) => entry.id));
  const retired = new Set(HISTORY.filter((entry) => entry.change === "retired").map((entry) => entry.id));
  for (const criterion of CRITERIA) assert.ok(added.has(criterion.id), `${criterion.id} has no entry of being added`);
  for (const id of added) assert.ok(byId(id) || retired.has(id), `${id} was added and is neither in the register nor retired`);
  for (const entry of HISTORY) {
    assert.ok(["added", "retired", "relaxed", "rebaselined"].includes(entry.change), entry.change);
    assert.match(entry.at, /^\d{4}-\d\d-\d\d$/, `${entry.id}: when`);
    assert.ok(typeof entry.reason === "string" && entry.reason.length > 8, `${entry.id}: why`);
  }
});

test("a selection names criteria by id, by family and by state", () => {
  assert.deepEqual(select({ ids: ["TM-01"] }).map((criterion) => criterion.id), ["TM-01"]);
  assert.deepEqual(select({ prefix: "PH" }).map((criterion) => criterion.id.slice(3)), Array.from({ length: 14 }, (_, index) => String(index + 1).padStart(2, "0")));
  assert.deepEqual(select({ status: "先红" }).map((criterion) => criterion.id), ["TM-06", "TM-07", "PH-08", "PH-10", "PH-11", "CC-09", "CC-11"]);
  assert.equal(select({ all: true }).length, CRITERIA.length);
  assert.deepEqual(select({}), []);
});

test("the test runner's TAP and the physics log are read as they are written", () => {
  const tap = parseTap(["TAP version 13", "# Subtest: a", "ok 1 - a", "  ---", "  duration_ms: 1.2", "    ok 1 - a nested line is not a test", "# Subtest: b", "not ok 2 - b", "ok 3 - c # TODO", ""].join("\n"));
  assert.deepEqual(tap, [
    { name: "a", ok: true, todo: false },
    { name: "b", ok: false, todo: false },
    { name: "c", ok: true, todo: true },
  ]);
  assert.deepEqual(
    parseOracles(["webgl2", "  falloff    pass  measured 0.502", "  particleCollide pass  drop emitter", "webgpu", "  particleCollide FAIL  drop emitter", ""].join("\n"), ["particleCollide", "falloff", "lampLevel"]),
    { particleCollide: [true, false], falloff: [true], lampLevel: [] },
  );
});

test("a criterion is run on its tests: one that exists passes, a red one without its test reads todo, an absent one absent, a pixel one needs the browser", async () => {
  const outcome = await runCriteria([byId("CC-03"), byId("TM-06"), byId("PH-02"), byId("PH-12")]);
  assert.deepEqual(outcome.summary, { pass: 1, fail: 0, todo: 1, "needs-browser": 1, absent: 1 });
  const [obb, red, absent, pixel] = outcome.results;
  assert.equal(obb.result, "pass");
  assert.equal(obb.tests.length, 5);
  assert.ok(obb.tests.every((entry) => entry.found && entry.ok && !entry.todo));
  assert.equal(red.result, "todo");
  assert.deepEqual(absent.tests, []);
  assert.equal(pixel.result, "needs-browser");
  assert.equal(pixel.oracle, "particleCollide");
  assert.equal(outcome.browser, false);
});

test("a criterion whose registered test is gone fails instead of passing silently", async () => {
  const ghost = { ...byId("CC-03"), runs: [["tests/obb.test.mjs", "no test of this name is in the file"]] };
  const outcome = await runCriteria([ghost]);
  assert.equal(outcome.results[0].result, "fail");
  assert.equal(outcome.results[0].tests[0].found, false);
  assert.equal(outcome.summary.fail, 1);
});

test("the receipt names the commit, the tree and the environment", async () => {
  const receipt = await makeReceipt(await runCriteria([byId("PH-02")]));
  assert.equal(receipt.kit, "a3dfm-criteria");
  assert.match(receipt.commit, /^[0-9a-f]{40}$/);
  assert.equal(typeof receipt.dirty, "boolean");
  assert.equal(receipt.environment.node, process.version);
  assert.equal(receipt.environment.browser, false);
  assert.deepEqual(receipt.summary, { pass: 0, fail: 0, todo: 0, "needs-browser": 0, absent: 1 });
  assert.deepEqual(Object.keys(receipt.results[0]), ["id", "family", "status", "method", "result", "ms"]);
});

test("the criteria command lists, runs and documents from the command line", () => {
  const listed = command("criteria", "list", "MO", "--json");
  assert.equal(listed.status, 0, listed.stderr);
  assert.equal(JSON.parse(listed.stdout).length, 10);
  assert.match(command("criteria", "list", "--status", "先红").stdout, /^TM-06  先红/m);
  const doc = command("criteria", "doc");
  assert.equal(doc.status, 0, doc.stderr);
  assert.ok(doc.stdout.startsWith("**判据**\n\n| 编号 | 判据 | 测法 | 容差或目标 | 状态 |"));
  assert.equal(command("criteria", "run", "XX-99").status, 1);
  assert.equal(command("criteria", "run").status, 1);
  const obb = command("criteria", "run", "CC-03", "PH-12");
  assert.equal(obb.status, 0, obb.stderr);
  assert.match(obb.stdout, /^CC-03 {2}pass\s+\d+ ms {2}tests\/obb\.test\.mjs$/m);
  assert.match(obb.stdout, /^PH-12 {2}needs-browser\s+node scripts\/check\/gpu\.mjs physics$/m);
  assert.match(obb.stdout, /pass 1 {2}needs-browser 1$/m);
  const red = command("criteria", "run", "TM-06", "PH-02");
  assert.equal(red.status, 0);
  assert.match(red.stdout, /todo 1 {2}absent 1$/m);
});

test("the MCP server's criteria tool lists, runs and refuses an unknown id", async () => {
  const { createSession, callTool } = await import("../scripts/agent/mcp.mjs");
  const session = createSession();
  const call = (args) => callTool(session, { name: "criteria", arguments: args }, "2026-07-28");
  const listed = await call({ action: "list", prefix: "PH" });
  assert.equal(listed.isError, false);
  assert.equal(listed.structuredContent.listed, 14);
  assert.match(listed.content[0].text, /^PH-01 {2}现有/m);
  const run = await call({ action: "run", ids: ["CC-03", "PH-12"] });
  assert.equal(run.isError, false);
  assert.deepEqual(run.structuredContent.summary, { pass: 1, fail: 0, todo: 0, "needs-browser": 1, absent: 0 });
  assert.equal(typeof run.structuredContent.stateHash, "string");
  const unknown = await call({ action: "run", ids: ["XX-99"] });
  assert.equal(unknown.isError, true);
  assert.match(unknown.content[0].text, /no criterion XX-99/);
  const nothing = await call({ action: "run" });
  assert.equal(nothing.isError, true);
  const bad = await call({ action: "destroy" });
  assert.equal(bad.isError, true);
});
