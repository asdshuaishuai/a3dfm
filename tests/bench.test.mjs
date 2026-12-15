import test from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { readFile, unlink } from "node:fs/promises";
import { createServer } from "node:http";
import { fileURLToPath } from "node:url";
import { chat, endpoint } from "../scripts/agent/bench/model.mjs";
import { markdown, summarise } from "../scripts/agent/bench/report.mjs";
import { runTask } from "../scripts/agent/bench/run.mjs";
import { selftest } from "../scripts/agent/bench/selftest.mjs";
import { SURFACES } from "../scripts/agent/bench/surfaces.mjs";
import { TASKS } from "../scripts/agent/bench/tasks.mjs";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

const task = (id) => TASKS.find((item) => item.id === id);

// A model that follows a script. Each `call` the script makes is one tool call
// the harness has to answer before the script goes on, so a script walks the
// real loop step by step, the steps that depend on an observation included.
function scripted(script) {
  const model = { seq: 0 };
  let waiting = null;
  let state = "fresh";
  let failure = null;
  const call = (name, args) => new Promise((resolve) => { waiting = { name, args, resolve }; });
  model.reply = async (messages) => {
    const last = messages.at(-1);
    // the outcome of the call made last time is the last tool message
    if (model.pending && last?.role === "tool") {
      const pending = model.pending;
      model.pending = null;
      pending.resolve({ text: last.content, isError: false });
    }
    if (state === "fresh") {
      state = "running";
      script(call).then(() => { state = "done"; }, (error) => { failure = error; state = "done"; });
    }
    await new Promise((resolve) => {
      const poll = () => (waiting || state === "done" ? resolve() : setImmediate(poll));
      poll();
    });
    if (waiting) {
      const next = waiting;
      waiting = null;
      model.pending = next;
      return { content: null, tool_calls: [{ id: `call_${++model.seq}`, type: "function", function: { name: next.name, arguments: JSON.stringify(next.args) } }] };
    }
    if (failure) throw failure;
    return { content: "The scene is built." };
  };
  return model;
}

// An OpenAI-compatible chat-completions endpoint with a scripted model behind
// it, on a port of its own: the harness talks HTTP as it would to a real one.
// `statuses` are answered first, in order, as failures.
async function fakeModel(reply, { statuses = [] } = {}) {
  const requests = [];
  const server = createServer(async (request, response) => {
    let body = "";
    for await (const chunk of request) body += chunk;
    try {
      const parsed = JSON.parse(body);
      requests.push({ url: request.url, authorization: request.headers.authorization, body: parsed });
      const status = statuses.shift() ?? 200;
      if (status !== 200) {
        response.writeHead(status, { "content-type": "application/json" });
        response.end(JSON.stringify({ error: { message: "not this time" } }));
        return;
      }
      const message = await reply(parsed.messages);
      response.writeHead(200, { "content-type": "application/json" });
      response.end(JSON.stringify({ choices: [{ message, finish_reason: message.tool_calls ? "tool_calls" : "stop" }], usage: { prompt_tokens: Math.ceil(JSON.stringify(parsed.messages).length / 4), completion_tokens: Math.ceil(JSON.stringify(message).length / 4) } }));
    } catch (error) {
      // a broken script answers with the failure instead of leaving the request open
      response.writeHead(500, { "content-type": "application/json" });
      response.end(JSON.stringify({ error: { message: `fake model: ${error.message}` } }));
    }
  });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const url = `http://127.0.0.1:${server.address().port}/v1`;
  // the pause between retries and the timeout are short here: a second and
  // three minutes by default
  const target = { ...endpoint("fake", {}, { A3DFM_BENCH_KEY: "test-key" }), url, pause: 1, timeout: 20_000 };
  return { url, requests, target, close: () => new Promise((resolve) => server.close(resolve)) };
}

// one run of a task behind the fake endpoint: the model is either a script it
// follows (scripted) or a model object with a reply function
async function drive(model, id, { surface = "mcp", maxRounds } = {}) {
  const fake = await fakeModel((typeof model === "function" ? scripted(model) : model).reply);
  try {
    const result = await runTask({ surface: SURFACES[surface], task: task(id), complete: (request) => chat(fake.target, request), maxRounds, model: "fake" });
    return { ...result, requests: fake.requests };
  } finally {
    await fake.close();
  }
}

test("the judges pass every reference and fail every near miss on the check written for it", async () => {
  const { rows, ok } = await selftest();
  assert.equal(rows.filter((row) => row.shouldPass).length, TASKS.length);
  // a near miss is a scene the engine took: it fails on its merits, not on a refusal
  for (const row of rows) assert.equal(row.refused, false, `${row.task} ${row.name}: the script itself was refused`);
  assert.deepEqual(rows.filter((row) => !row.ok), []);
  assert.ok(ok);
  // radians where ticks belong used to be cut to a whole tick and orbit a
  // fraction of a turn off; the engine refuses the fraction and names it
  const engine = create_agent_field(bytes);
  const radians = engine.track({ id: 1, target: engine.spawn({ shape: "orb" }).lastSpawned, property: "position", kind: "orbit", length: 240, centre: [0, 1, 0], radii: [3, 2], period: 240, phase: Math.PI / 2 });
  assert.equal(radians.lastError, -5);
  assert.deepEqual(radians.diagnostics.map((entry) => [entry.code, entry.param]), [["AF202", "phase"]]);
  for (const group of ["modelling", "time", "rendering", "physics"]) assert.equal(TASKS.filter((item) => item.group === group).length, 3, group);
  // the spec is all a model is given: plain language, no engine names in it
  for (const item of TASKS) {
    assert.ok(item.spec.length > 100 && !/applyScene|engine\.|\bops\b/.test(item.spec), `${item.id}: the spec is plain language`);
    assert.ok(item.negatives.length >= 2, `${item.id}: near misses`);
  }
});

test("a model builds three columns through the eight tools in one round and the judge passes it", async () => {
  const result = await drive(task("m1").script, "m1");
  assert.equal(result.passed, true, JSON.stringify(result.checks));
  assert.deepEqual([result.rounds, result.calls, result.refused], [2, 1, 0]);
  // what the endpoint was asked: the eight tools, no temperature, the instructions and the task
  const [first, second] = result.requests;
  assert.equal(first.url, "/v1/chat/completions");
  assert.equal(first.authorization, "Bearer test-key");
  assert.equal(first.body.model, "fake");
  assert.equal(first.body.temperature, 0);
  assert.equal(first.body.tool_choice, "auto");
  assert.deepEqual(first.body.tools.map((tool) => tool.function.name), ["applyScene", "observe", "inspect", "tx", "gym", "rsi", "sheet", "criteria"]);
  assert.ok(first.body.messages[0].content.includes(task("m1").spec));
  assert.ok(first.body.messages[0].content.includes("inspect({ topic })"));
  assert.deepEqual(first.body.messages.map((message) => message.role), ["system"]);
  assert.deepEqual(second.body.messages.map((message) => message.role), ["system", "assistant", "tool"]);
  // the answer is the delta with the ids the batch made, not the whole scene
  const answer = second.body.messages.at(-1).content;
  assert.ok(answer.includes("created: e1(op 0) e2(op 1) e3(op 2)"), answer.slice(0, 200));
  assert.ok(answer.length < 1500, `${answer.length} bytes`);
  assert.ok(result.prompt > 0 && result.completion > 0);
  assert.equal(result.messages.at(-1).role, "assistant");
  assert.equal(result.messages.at(-1).content, "The scene is built.");
});

test("a model skins the rod over four rounds, reading the vertices of the mesh it built", async () => {
  const result = await drive(task("m2").script, "m2");
  assert.equal(result.passed, true, JSON.stringify(result.checks));
  assert.deepEqual([result.rounds, result.calls, result.refused], [4, 3, 0]);
  const listing = result.messages.find((message) => message.role === "tool" && message.content.startsWith("mesh 1:"));
  assert.ok(listing, "the mesh listing reached the model");
  assert.ok(/v0 0\.1 -1 -0\.1/.test(listing.content), listing.content.slice(0, 120));
  assert.ok(listing.content.includes("skin none"), "the mesh is listed before it is bound");
});

test("on the control surface the same columns take a call per command and a far larger context", async () => {
  const ops = task("m1").script;
  // the control has no batch: a script issues one generic call per command
  const raw = await drive(async (call) => {
    const commands = [];
    await ops(async (name, args) => { commands.push(...args.ops); });
    for (const op of commands) await call("call", { method: op.method, args: op.args });
  }, "m1", { surface: "raw" });
  const mcp = await drive(ops, "m1");
  assert.equal(raw.passed, true, JSON.stringify(raw.checks));
  assert.deepEqual([raw.rounds, raw.calls], [11, 10]);
  const context = (result) => result.requests[0].body.messages[0].content.length;
  // the flat reference, sixty commands, sits in the control's system prompt
  assert.ok(context(raw) > 20_000, `${context(raw)}`);
  assert.ok(context(mcp) < 2_000, `${context(mcp)}`);
  assert.ok(raw.requests[0].body.messages[0].content.includes("### engine.parent") && !raw.requests[0].body.messages[0].content.includes("### engine.applyScene"));
  assert.deepEqual(raw.requests[0].body.tools.map((tool) => tool.function.name), ["call"]);
  // and every answer is the whole observation where the seven tools answer a delta
  const first = raw.messages.find((message) => message.role === "tool").content;
  assert.ok(first.startsWith("{") && first.includes('"lastError":0'), first.slice(0, 80));
  assert.ok(mcp.messages.find((message) => message.role === "tool").content.startsWith("ok "));
  assert.ok(raw.prompt > mcp.prompt, `${raw.prompt} against ${mcp.prompt}`);
});

test("a model that calls nothing, one that calls a tool that is not there, one that never stops and one that leaves a revision open", async () => {
  const silent = await drive({ reply: () => ({ content: "I would rather not." }) }, "t1");
  assert.equal(silent.passed, false);
  assert.deepEqual(silent.checks.map((check) => check.name), ["label ball"]);
  const stranger = await drive({ reply: (messages) => (messages.length === 1 ? { content: null, tool_calls: [{ id: "a", type: "function", function: { name: "fly", arguments: "{" } }] } : { content: "done" }) }, "t1");
  assert.equal(stranger.passed, false);
  assert.equal(stranger.refused, 1);
  assert.ok(stranger.messages.at(-2).content.includes("error"), stranger.messages.at(-2).content);
  const endless = await drive({ reply: () => ({ content: null, tool_calls: [{ id: "b", type: "function", function: { name: "inspect", arguments: "{}" } }] }) }, "t1", { maxRounds: 4 });
  assert.equal(endless.passed, false);
  assert.deepEqual(endless.checks, [{ name: "run", ok: false, detail: "stopped after 4 rounds without a final answer" }]);
  assert.equal(endless.calls, 4);
  const open = await drive(async (call) => {
    await call("tx", { action: "begin" });
    await call("applyScene", { ops: [{ method: "spawn", args: [{ shape: "orb", position: [0, 1, 0] }] }] });
  }, "m1");
  assert.equal(open.passed, false);
  assert.equal(open.checks[0].name, "published");
});

test("the adapter sends a bearer token, retries a rate limit and reports a bad request", async () => {
  const fake = await fakeModel(() => ({ content: "done" }), { statuses: [429, 500] });
  try {
    const answer = await chat(fake.target, { messages: [{ role: "user", content: "hi" }], tools: [] });
    assert.equal(answer.message.content, "done");
    assert.equal(fake.requests.length, 3);
    assert.equal(fake.requests[0].authorization, "Bearer test-key");
    assert.ok(answer.usage.prompt_tokens > 0);
  } finally {
    await fake.close();
  }
  const refused = await fakeModel(() => ({ content: "done" }), { statuses: [400] });
  try {
    await assert.rejects(chat(refused.target, { messages: [], tools: [] }), /HTTP 400/);
    assert.equal(refused.requests.length, 1, "a bad request is not retried");
  } finally {
    await refused.close();
  }
  const config = endpoint("qwen", { key: "OPENAI_KEY", price: [1, 2], models: { qwen: { url: "https://example.com/v1", key: "DASHSCOPE_KEY" } } }, { A3DFM_BENCH_KEY: "default", DASHSCOPE_KEY: "dashscope" });
  assert.deepEqual([config.url, config.key, config.keyName, config.price], ["https://example.com/v1", "dashscope", "DASHSCOPE_KEY", [1, 2]]);
  assert.equal(endpoint("gpt", {}, {}).url, "https://api.openai.com/v1");
  assert.equal(endpoint("gpt", { key: "A_KEY" }, {}).key, "", "a key is read from the environment only");
});

test("the command line lists the tasks, self-tests, refuses a bad name and runs against a chat-completions endpoint", async () => {
  const bench = fileURLToPath(new URL("../scripts/agent/bench.mjs", import.meta.url));
  const run = (args, env = {}) => new Promise((resolve) => {
    const child = spawn(process.execPath, [bench, ...args], { env: { ...process.env, ...env }, stdio: ["ignore", "pipe", "pipe"] });
    let out = "";
    let err = "";
    child.stdout.on("data", (chunk) => { out += chunk; });
    child.stderr.on("data", (chunk) => { err += chunk; });
    child.on("exit", (code) => resolve({ code, out, err }));
  });
  const listed = await run(["--list"]);
  assert.equal(listed.code, 0);
  for (const item of TASKS) assert.ok(listed.out.includes(`## ${item.id}: ${item.title}`), item.id);
  const held = await run(["--selftest"]);
  assert.equal(held.code, 0, held.out);
  const scripts = TASKS.length + TASKS.reduce((sum, item) => sum + item.negatives.length, 0);
  assert.ok(held.out.endsWith(`${scripts} scripts: ${scripts} judged as they should be.\n`), held.out.slice(-120));
  assert.equal((await run(["--tasks", "zz"])).code, 2);
  assert.equal((await run(["--tasks", "m1", "--surface", "side"])).code, 2);
  assert.equal((await run(["--tasks", "m1"])).code, 2, "a model without a key stops before anything runs");
  // the ops of the first task, answered by an endpoint on the first turn
  let ops;
  await task("m1").script(async (name, args) => { ops = args.ops; });
  const fake = await fakeModel((messages) => (messages.length === 1 ? { content: null, tool_calls: [{ id: "c", type: "function", function: { name: "applyScene", arguments: JSON.stringify({ ops }) } }] } : { content: "done" }));
  const out = `tmp/bench-cli-${process.pid}.json`;
  try {
    const ran = await run(["--models", "cli", "--tasks", "m1", "--surface", "both", "--out", out], { A3DFM_BENCH_URL: fake.url, A3DFM_BENCH_KEY: "x" });
    assert.equal(ran.code, 1, ran.err, "the run on the control surface fails, so the exit code is 1");
    assert.equal(fake.requests.length, 4, "two runs of two turns");
    const report = JSON.parse(await readFile(out, "utf8"));
    assert.deepEqual(report.results.map((result) => [result.surface, result.passed, result.rounds, result.calls]), [["mcp", true, 2, 1], ["raw", false, 2, 1]]);
    assert.ok(ran.out.includes("| cli | mcp | ✓ |") && ran.out.includes("| cli | raw | ✗ |"), ran.out);
    assert.ok(ran.out.endsWith(`written to ${out}\n`));
  } finally {
    await fake.close();
    await unlink(out).catch(() => {});
  }
});

test("the report counts passes, rounds and tokens per model and per task", () => {
  const run = (model, surface, id, passed, rounds, tokens) => ({ model, surface, task: id, group: task(id).group, passed, checks: passed ? [] : [{ name: "x", ok: false }], rounds, calls: rounds - 1, refused: 0, prompt: tokens - 10, completion: 10, cached: 0, ms: 1000 });
  const runs = [run("a", "mcp", "m1", true, 2, 100), run("a", "mcp", "m1", false, 3, 300), run("a", "mcp", "t1", false, 5, 200), run("b", "raw", "m1", true, 11, 9000)];
  const report = summarise(runs, { tasks: [task("m1"), task("t1"), task("p3")], prices: { "a|mcp": [1, 1] } });
  const [a, b] = report.models;
  assert.deepEqual([a.model, a.runs, a.tasks, a.attempted, a.passAt1, a.passAtK, a.roundsMedian, a.tokensMean, a.cost], ["a", 3, 1, 2, 0.333, 0.5, 3, 200, 0.0006]);
  assert.deepEqual([b.tokensMean, b.cost], [9000, null]);
  const text = markdown(report);
  assert.ok(text.includes("| a | mcp | 1/2 | ✗ | - | 1/2 |"), text);
  assert.ok(text.includes("| b | raw | ✓ | - | - | 1/1 |"));
  assert.ok(text.includes("| m1 | Three columns on the ground | 2/3 | 3 | 3133.3 | x (1) |"));
  assert.ok(text.includes("| p3 | Particles that settle | - | - | - |  |"));
});
