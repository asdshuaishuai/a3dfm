import test, { after } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { openCard, parseCard, standing, template, today } from "../plugin/lib/spec.mjs";

// The spec card and the rounds of a change to the engine (plugin/lib/spec.mjs): the flow of
// docs/baselines-and-repair-workflow.md §4, driven through the command line in a scratch
// project. A card is a file and nothing else is kept, so every test starts from a directory.
const A3DFM = resolve("plugin/bin/a3dfm.mjs");
const made = [];
const project = () => {
  mkdirSync("tmp", { recursive: true });
  const dir = resolve(mkdtempSync(join("tmp", "a3dfm-spec-")));
  made.push(dir);
  return dir;
};
// every scratch directory goes when the file's tests are over: a test run leaves nothing under tmp/
after(() => { for (const dir of made) rmSync(dir, { recursive: true, force: true }); });
const run = (dir, ...args) => spawnSync(process.execPath, [A3DFM, "spec", ...args], { cwd: dir, encoding: "utf8", env: { PATH: process.env.PATH } });
const out = (result) => `${result.stdout}${result.stderr}`;
const receipt = (dir, summary = { pass: 10, fail: 0, todo: 2, absent: 0, "needs-browser": 1 }) => {
  const file = join(dir, "r.json");
  writeFileSync(file, JSON.stringify({ kit: "a3dfm-criteria", version: 1, at: new Date().toISOString(), commit: "0".repeat(40), dirty: true, summary, results: [] }));
  return file;
};
// a card that says enough to work by
function filled(slug, extra = "") {
  return template(slug)
    .replace("- 目标：", "- 目标：the feet stay on the pedals over the whole run")
    .replace("- 方向：", "- 方向：time structure first; no scene-specific branch")
    .replace("- 层级：", "- 层级：引擎机制")
    .replace("- 不变量：", "- 不变量：the reference scene's three hashes")
    .replace("- 穿模：", "- 穿模：脚与踏板，CC-23，全部 720 个 tick")
    + extra;
}
const open = (dir, slug = "k1", text = filled(slug)) => {
  mkdirSync(join(dir, "specs", slug), { recursive: true });
  writeFileSync(join(dir, "specs", slug, "card.md"), text);
  return run(dir, "open", slug);
};
// a round that ends the given way, so that a test reaches a standing in few calls
const round = (dir, gate, extra = []) => {
  assert.equal(run(dir, "round", "start", ...extra).status, 0);
  const ended = gate === "pass"
    ? run(dir, "round", "end", "--gate", "pass", "--receipt", receipt(dir))
    : run(dir, "round", "end", "--gate", "fail", "--worst", "CC-18");
  assert.equal(ended.status, 0, out(ended));
  return ended;
};

test("a card starts from the template and opens only once it says enough to work by", () => {
  const dir = project();
  const first = run(dir, "open", "k1");
  assert.equal(first.status, 1);
  assert.match(first.stdout, /specs\/k1\/card\.md is written from the template/);
  const card = parseCard(readFileSync(join(dir, "specs", "k1", "card.md"), "utf8"));
  assert.equal(card.slug, "k1");
  assert.equal(card.version, 1);
  assert.equal(card.status, "进行中");
  assert.equal(card.budget, 12);
  assert.deepEqual(card.rounds, []);
  assert.equal(standing(card).exhausted, false);
  const again = run(dir, "open", "k1");
  assert.equal(again.status, 1);
  assert.match(out(again), /does not say enough to work by: 目标, 方向, 层级, 不变量, 穿模 are empty/);
  // a round waits for the same fields: no row is written while the card is still the template
  const early = run(dir, "round", "start", "--direction", "general; passes the principles; byte-identical by default");
  assert.equal(early.status, 1);
  assert.match(out(early), /does not say enough to work by: 目标, 方向, 层级, 不变量, 穿模 are empty \(.*\): fill in the fields, then a3dfm spec open k1/);
  assert.equal(parseCard(readFileSync(join(dir, "specs", "k1", "card.md"), "utf8")).rounds.length, 0);
  assert.equal(open(dir).status, 0);
  assert.match(open(dir).stdout, /the card k1 is open \(version 1, budget 12 rounds, 0 used\)/);
  assert.equal(run(dir, "open", "Bad Slug").status, 1);
  assert.equal(run(dir, "status").status, 0);
  assert.match(run(dir, "status").stdout, /the card k1, version 1, 进行中; 0 of 12 rounds used\n  目标：the feet stay on the pedals/);
});

test("a round is one row: it starts with the direction gate, a pass carries a receipt with no failure, a fail names its criterion", () => {
  const dir = project();
  open(dir);
  const started = run(dir, "round", "start", "--direction", "general; passes the principles; byte-identical by default");
  assert.equal(started.status, 0, out(started));
  assert.match(run(dir, "status").stdout, /round 1 R1 进行中\nround 1 \(R1\) is open/);
  assert.match(readFileSync(join(dir, "specs", "k1", "card.md"), "utf8"), /> 第 1 轮 · 方向闸：general; passes the principles; byte-identical by default/);
  assert.equal(run(dir, "round", "start").status, 1, "one round at a time");
  assert.match(out(run(dir, "round", "end", "--gate", "pass")), /a pass carries its evidence/);
  const failing = receipt(dir, { pass: 9, fail: 1, todo: 2, absent: 0 });
  assert.match(out(run(dir, "round", "end", "--gate", "pass", "--receipt", failing)), /has 1 failing criterion: that is --gate fail, not a pass/);
  writeFileSync(join(dir, "not-a-receipt.json"), '{"kit":"something-else"}');
  assert.match(out(run(dir, "round", "end", "--gate", "pass", "--receipt", join(dir, "not-a-receipt.json"))), /is not what a3dfm criteria receipt wrote/);
  const passed = run(dir, "round", "end", "--gate", "pass", "--receipt", receipt(dir), "--changed", "pedal constraint", "--before", "3 ticks off", "--after", "0");
  assert.equal(passed.status, 0, out(passed));
  assert.match(passed.stdout, /round 1 \(R1\) ends: 过 — 回执 r\.json；1 条需浏览器，未判 · \d{4}-\d{2}-\d{2}T[\d:.]+Z\nthe exit of a round is a green tree/);
  const card = openCard(dir).card;
  assert.deepEqual(card.rounds.map(({ n, layer, verdict, changed, ended }) => [n, layer, verdict, changed, Boolean(ended)]), [[1, "R1", "过", "pedal constraint", true]]);
  assert.equal(run(dir, "round", "end", "--gate", "fail").status, 1, "no round is open");
  assert.equal(run(dir, "round", "start").status, 0);
  assert.match(out(run(dir, "round", "end", "--gate", "fail")), /a fail names its worst criterion/);
  const failed = run(dir, "round", "end", "--gate", "fail", "--worst", "CC-18", "--summary", "still 3 ticks off");
  assert.equal(failed.status, 0, out(failed));
  assert.match(failed.stdout, /round 2 \(R1\) ends: 不过/);
  assert.match(run(dir, "status").stdout, /round 2 R1 不过 \(CC-18\) — still 3 ticks off · /);
});

test("the parameters of the recursion: three R1 failures on one criterion end R1, two R2 rounds point to R3, and the budget is the ceiling", () => {
  const dir = project();
  open(dir, "k1", filled("k1").replace("轮数上限 12", "轮数上限 14"));
  for (let n = 0; n < 3; n += 1) round(dir, "fail");
  const fourth = run(dir, "round", "start", "--layer", "R1");
  assert.equal(fourth.status, 1);
  assert.match(fourth.stdout, /R1 has failed on CC-18 3 rounds in a row: no fourth patch\. Go to R2 \(a3dfm spec round start --layer R2\)/);
  assert.match(run(dir, "round", "start", "--layer", "R3").stdout, /R3 comes after R2 has run twice without converging/);
  round(dir, "fail", ["--layer", "R2"]);
  // after an R2 round R1 runs again: three more failures on the same criterion, and R2 once more
  round(dir, "fail");
  round(dir, "fail");
  round(dir, "fail");
  round(dir, "fail", ["--layer", "R2"]);
  const third = run(dir, "round", "start", "--layer", "R2");
  assert.equal(third.status, 1);
  assert.match(third.stdout, /R2 has run 2 rounds without converging: this is R3/);
  round(dir, "fail");
  round(dir, "fail");
  round(dir, "fail");
  assert.match(run(dir, "round", "start", "--layer", "R1").stdout, /and R2 has run 2: this is R3/);
  const r3 = run(dir, "round", "start", "--layer", "R3");
  assert.equal(r3.status, 0, out(r3));
  assert.match(r3.stdout, /round 12 starts \(R3\).*\nan R3 round is a revision/);
  assert.match(out(run(dir, "round", "end", "--gate", "pass", "--receipt", receipt(dir))), /round 12 is R3, a revision: it ends with a3dfm spec revise/);
  const revised = run(dir, "revise", "--reason", "CC-18 is judged at the evaluated pose, not the bind pose", "--criteria", "CC-18, CC-21", "--confirmed-by-user");
  assert.equal(revised.status, 0, out(revised));
  assert.match(revised.stdout, /the card k1 is version 2; the register may now change CC-18, CC-21\nround 12 \(R3\) ends: 过 — back to R1/);
  // the revision is written over the round that was in progress: one row for round 12
  assert.match(run(dir, "status").stdout, /the card k1, version 2, 进行中; 12 of 14 rounds used\n(?:.*\n)*  判据可改（用户已确认）：CC-18, CC-21\n(?:.*\n)*  round 12 R3 过 \(CC-18, CC-21\)/);
  // the budget is the ceiling: round 13 says the last one is coming, and after 14 none starts
  const thirteenth = run(dir, "round", "start");
  assert.match(thirteenth.stdout, /round 13 starts[\s\S]*one round is left in the budget/);
  assert.equal(run(dir, "round", "end", "--gate", "fail", "--worst", "CC-18").status, 0);
  round(dir, "fail");
  const spent = run(dir, "round", "start");
  assert.equal(spent.status, 1);
  assert.match(spent.stdout, /the budget is spent: 14 rounds of 14\. Write up what was reached/);
  assert.match(run(dir, "close").stdout, /the card k1 is closed: 14 rounds, version 2/);
});

test("a revision needs the user's confirmation to release a criterion, waits for an open round, and a closed card stays closed", () => {
  const dir = project();
  open(dir);
  assert.match(out(run(dir, "revise", "--reason", "loosen", "--criteria", "CC-20")), /only with the user's confirmation/);
  assert.equal(run(dir, "revise", "--reason", "the goal is narrowed to the rear axle").status, 0);
  assert.equal(openCard(dir).card.version, 2);
  assert.deepEqual([...openCard(dir).card.released], []);
  assert.equal(run(dir, "round", "start").status, 0);
  assert.match(out(run(dir, "revise", "--reason", "half-way")), /round 1 is R1: finish it/);
  assert.match(out(run(dir, "close")), /round 1 is still open: end it first/);
  assert.equal(run(dir, "round", "end", "--gate", "fail", "--worst", "CC-18").status, 0);
  const closed = run(dir, "close", "--summary", "out of time: CC-23 still red");
  assert.equal(closed.status, 0, out(closed));
  assert.match(closed.stdout, /the card k1 is closed: 1 round, version 2/);
  assert.equal(openCard(dir), null);
  assert.match(run(dir, "status").stdout, /the card k1, version 2, 关闭; 1 of 12 rounds used/);
  assert.match(out(run(dir, "open", "k1")), /the card k1 is 关闭: a new round of work starts with a new card/);
  assert.equal(run(dir, "round", "start").status, 1, "no card, no round");
});

test("with more than one card open a command asks which, and the hooks' question has one answer", () => {
  const dir = project();
  open(dir, "k1");
  open(dir, "k2");
  const both = run(dir, "status");
  assert.equal(both.status, 1);
  assert.match(out(both), /more than one card is open \(k1, k2\): name it with --slug/);
  assert.match(run(dir, "status", "--slug", "k2").stdout, /the card k2, version 1/);
  assert.equal(run(dir, "round", "start", "--slug", "k2").status, 0);
  assert.throws(() => openCard(dir), /more than one card is open/);
  assert.equal(run(dir, "status").status, 1);
  rmSync(join(dir, "specs", "k2"), { recursive: true });
  assert.equal(run(dir, "status").status, 0);
});

test("a card that is not there, a command that is not one, and a project with no specs directory", () => {
  const dir = project();
  const none = run(dir, "status");
  assert.equal(none.status, 0);
  assert.match(none.stdout, /no spec card here \(specs\/<slug>\/card\.md\)/);
  assert.equal(run(dir, "status", "--slug", "k9").status, 1);
  assert.equal(run(dir, "round", "start").status, 1);
  assert.match(out(run(dir, "round", "start")), /no spec card is open here/);
  assert.equal(run(dir, "spin").status, 1);
  assert.match(out(run(dir, "spin")), /spec takes open <slug>, status, round start, round end, revise or close; not spin/);
  assert.equal(run(dir, "round", "sideways").status, 1);
});

test("a card whose budget is written lower spends it sooner, and the table is read back as it was written", () => {
  const dir = project();
  open(dir, "k1", filled("k1").replace("轮数上限 12", "轮数上限 2"));
  assert.match(run(dir, "status").stdout, /0 of 2 rounds used/);
  round(dir, "fail");
  round(dir, "pass");
  assert.match(run(dir, "round", "start").stdout, /the budget is spent: 2 rounds of 2/);
  const card = openCard(dir).card;
  assert.equal(card.budget, 2);
  assert.deepEqual(card.rounds.map(({ n, verdict }) => [n, verdict]), [[1, "不过"], [2, "过"]]);
});

test("a card is dated by the day of the clock it is written on, not by the UTC day", (t) => {
  // one in the morning in Shanghai is still the day before in UTC
  const zone = process.env.TZ;
  process.env.TZ = "Asia/Shanghai";
  // the clock is replaced here rather than mocked: the mock timers are an experimental API and print a warning
  const Clock = globalThis.Date;
  const now = new Clock(2026, 11, 26, 1, 0, 0).getTime();
  globalThis.Date = class extends Clock {
    constructor(...args) { if (args.length === 0) { super(now); } else { super(...args); } }
    static now() { return now; }
  };
  t.after(() => {
    globalThis.Date = Clock;
    if (zone === undefined) delete process.env.TZ; else process.env.TZ = zone;
  });
  assert.equal(new Date().toISOString().slice(0, 10), "2026-12-25");
  assert.equal(today(), "2026-12-26");
});
