// The agent behaviour benchmark (V2 work package 1.4): twelve authoring tasks
// given to a model as natural language and judged in closed form on what the
// engine evaluated, so that pass rates, rounds, tokens and cost can be compared
// between models and between the two tool surfaces. Zero dependencies.
//
//   node scripts/agent/bench.mjs --models gpt-4o,qwen-max        run the twelve tasks on the MCP tools
//   node scripts/agent/bench.mjs --models a,b --surface both     the MCP tools and the control surface
//   node scripts/agent/bench.mjs --list                          the twelve tasks as a model reads them
//   node scripts/agent/bench.mjs --selftest                      the judges against the reference and the near misses
//
// Flags: --surface mcp | raw | both (mcp), --tasks m1,t1 (all), --runs N (1),
// --max-rounds N (24), --config file.json (per-model URLs, key names, prices:
// see bench/model.mjs), --out file.json (tmp/bench-<date>.json),
// --transcripts dir (every conversation, one file per run). Models also come
// from A3DFM_BENCH_MODELS. The endpoint is any OpenAI-compatible
// chat-completions API: A3DFM_BENCH_URL (default https://api.openai.com/v1)
// and A3DFM_BENCH_KEY, or the names a configuration file gives.
//
// `mcp` is the server's seven tools in process (the reference by inspect topic,
// the observation as a delta); `raw` is the control, the surface as it was
// before the batch protocol and the compact observation: one generic tool that
// runs any engine method and answers with its whole result, the flat reference
// in the system prompt. A judge reads the engine's final state only, so it
// cannot tell one surface from the other.
//
// It needs a release build (npm run build). Nothing here starts a browser: the
// judges are closed-form over the evaluated state, not pixels.
//
// Exit codes: 0 every run passed (or the self-test holds), 1 a run failed, 2
// usage, an unknown task or surface, a model without a key.
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { chat, endpoint } from "./bench/model.mjs";
import { markdown, summarise } from "./bench/report.mjs";
import { runTask } from "./bench/run.mjs";
import { selftest } from "./bench/selftest.mjs";
import { SURFACES } from "./bench/surfaces.mjs";
import { GROUPS, TASKS } from "./bench/tasks.mjs";
import { parse } from "../../plugin/lib/lib.mjs";

const USAGE = "usage: node scripts/agent/bench.mjs --models a,b [--surface mcp|raw|both] [--tasks m1,t1] [--runs 1] [--max-rounds 24] [--config file.json] [--out file.json] [--transcripts dir] | --list | --selftest";
const stamp = (date) => `${date.getFullYear()}${String(date.getMonth() + 1).padStart(2, "0")}${String(date.getDate()).padStart(2, "0")}-${String(date.getHours()).padStart(2, "0")}${String(date.getMinutes()).padStart(2, "0")}`;
const safe = (name) => name.replace(/[^A-Za-z0-9.-]+/g, "_");

async function list() {
  for (const group of GROUPS) {
    console.log(`\n# ${group}`);
    for (const task of TASKS.filter((item) => item.group === group)) console.log(`\n## ${task.id}: ${task.title}\n\n${task.spec}`);
  }
  console.log(`\n${TASKS.length} tasks; each is judged on the engine's final state at the ticks it names.`);
  return 0;
}

async function check() {
  const { rows, ok } = await selftest();
  const width = Math.max(...rows.map((row) => `${row.task} ${row.name}`.length));
  for (const row of rows) {
    const verdict = row.ok ? "as expected" : "WRONG";
    console.log(`${`${row.task} ${row.name}`.padEnd(width)}  ${row.shouldPass ? "passes" : `fails ${row.failed.join(", ")}`.padEnd(60)}  ${verdict}`);
  }
  console.log(`\n${rows.length} scripts: ${rows.filter((row) => row.ok).length} judged as they should be.`);
  return ok ? 0 : 1;
}

async function main() {
  const { options } = parse(["bench", ...process.argv.slice(2)]);
  if (options.list) return list();
  if (options.selftest) return check();
  const models = String(options.models ?? process.env.A3DFM_BENCH_MODELS ?? "").split(",").map((name) => name.trim()).filter(Boolean);
  if (!models.length || options.help) {
    console.error(USAGE);
    return 2;
  }
  const names = String(options.surface ?? "mcp").split(",");
  const surfaces = names.includes("both") ? ["mcp", "raw"] : names;
  if (surfaces.some((name) => !SURFACES[name])) {
    console.error(`unknown surface "${options.surface}": mcp, raw or both`);
    return 2;
  }
  const wanted = options.tasks ? String(options.tasks).split(",") : TASKS.map((task) => task.id);
  const unknown = wanted.filter((id) => !TASKS.some((task) => task.id === id));
  if (unknown.length) {
    console.error(`unknown task ${unknown.join(", ")}: ${TASKS.map((task) => task.id).join(", ")}`);
    return 2;
  }
  const tasks = TASKS.filter((task) => wanted.includes(task.id));
  const runs = Number(options.runs ?? 1);
  const maxRounds = Number(options["max-rounds"] ?? 24);
  if (!(runs >= 1) || !(maxRounds >= 1)) {
    console.error("runs and max-rounds are whole numbers above zero");
    return 2;
  }
  const config = options.config ? JSON.parse(await readFile(String(options.config), "utf8")) : {};
  // a model without a key is reported before anything runs, not after
  const targets = models.map((model) => endpoint(model, config));
  const missing = targets.filter((target) => !target.key);
  if (missing.length) {
    console.error(`no key for ${missing.map((target) => `${target.model} (${"$" + target.keyName})`).join(", ")}`);
    return 2;
  }
  const results = [];
  const prices = {};
  for (const surface of surfaces) {
    for (const target of targets) {
      prices[`${target.model}|${surface}`] = target.price;
      for (const task of tasks) {
        for (let run = 1; run <= runs; run += 1) {
          process.stderr.write(`${surface} ${target.model} ${task.id} ${run}/${runs}: `);
          const result = await runTask({ surface: SURFACES[surface], task, complete: (request) => chat(target, request), maxRounds, model: target.model });
          results.push(result);
          process.stderr.write(`${result.passed ? "pass" : "FAIL"} (${result.checks.filter((check) => !check.ok).map((check) => check.name).join(", ")}), ${result.rounds} rounds, ${result.calls} calls, ${result.prompt + result.completion} tokens, ${(result.ms / 1000).toFixed(1)} s\n`);
          if (options.transcripts) {
            const file = `${options.transcripts}/${safe(surface)}-${safe(target.model)}-${task.id}-${run}.json`;
            await mkdir(dirname(file), { recursive: true });
            await writeFile(file, JSON.stringify({ task: task.id, spec: task.spec, model: target.model, surface, passed: result.passed, checks: result.checks, messages: result.messages }, null, 1));
          }
        }
      }
    }
  }
  const report = summarise(results, { tasks, prices });
  const out = String(options.out ?? `tmp/bench-${stamp(new Date())}.json`);
  await mkdir(dirname(out), { recursive: true });
  await writeFile(out, JSON.stringify({ date: new Date().toISOString(), runs, maxRounds, results: results.map(({ messages, ...rest }) => rest) }, null, 1));
  process.stdout.write(`${markdown(report)}\nwritten to ${out}\n`);
  return results.every((result) => result.passed) ? 0 : 1;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try {
    process.exit(await main());
  } catch (error) {
    console.error(`bench: ${error.message}`);
    process.exit(2);
  }
}
