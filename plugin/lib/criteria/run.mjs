// Running the criteria by id and writing the receipt. A criterion stands on the tests the
// registry names for it, run by name in one process per test file, on a physics oracle, which
// needs the verification browser, or on the frames of every chapter in one environment, which
// needs a real GPU's browser (TM-12: `gpu.mjs cost --scene all` reads them against the
// recorded budgets). A test the registry names and the file does not hold is a failure: the
// register is what says a criterion is covered, and it may not point at nothing. A red
// criterion is a test marked todo, and reads as one
import { execFile } from "node:child_process";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import { CRITERIA, FAMILIES, HISTORY, STATES, escapePattern, select, tables } from "./registry.mjs";

const exec = promisify(execFile);
export const ROOT = fileURLToPath(new URL("../../../", import.meta.url));
export const RESULTS = ["pass", "fail", "todo", "needs-browser", "absent"];
// the checks a criterion stands on are the checkout's: its tests and its oracles. The agent
// suite's package lists the criteria and carries their reference, and runs none of them
export const NO_CHECKOUT = "the checks behind the criteria are the repository's own tests and oracles: run them from a checkout of the repository (`npm run agent -- criteria run …`); this package lists the criteria and carries their reference";

// the test runner's TAP: one line per top-level test, with its directive if it has one
export function parseTap(text) {
  const tests = [];
  for (const line of text.split("\n")) {
    const match = /^(not )?ok \d+ - (.*)$/.exec(line);
    if (!match) continue;
    const directive = / # (TODO|SKIP)$/.exec(match[2]);
    tests.push({
      name: directive ? match[2].slice(0, directive.index) : match[2],
      ok: match[1] !== "not ",
      todo: directive !== null && directive[1] === "TODO",
    });
  }
  return tests;
}

// what `gpu.mjs physics` printed for the oracles named: pass only where every line of an
// oracle says so (it prints one per backend)
export function parseOracles(text, names) {
  const found = Object.fromEntries(names.map((name) => [name, []]));
  for (const line of text.split("\n")) {
    const match = /^\s+(\S+)\s+(pass|FAIL)\b/.exec(line);
    if (match && Object.hasOwn(found, match[1])) found[match[1]].push(match[2] === "pass");
  }
  return found;
}

// what `gpu.mjs cost --scene all` printed for an environment: one line per chapter and
// backend, by the chapter's id
export function parseFrames(text) {
  const found = new Map();
  for (const line of text.split("\n")) {
    const match = /^\s+frames (\S+) (webgl2|webgpu) (pass|FAIL)\b/.exec(line);
    if (!match) continue;
    if (!found.has(match[1])) found.set(match[1], {});
    found.get(match[1])[match[2]] = match[3] === "pass";
  }
  return found;
}

// the DevTools port of the browser an environment's frames are read on: CDP_URL names the
// hardware one when it is set, and CDP_URL_<ENVIRONMENT> names any; otherwise the port the
// browser launchers leave them on (browser.mjs's hardware one, and the Vulkan one)
const FRAME_PORTS = { hardware: 9334, vulkan: 9335 };

async function runFrames(root, environment) {
  const started = performance.now();
  const env = { ...process.env };
  const own = process.env[`CDP_URL_${environment.toUpperCase()}`];
  env.CDP_URL = own ?? (environment === "hardware" && process.env.CDP_URL ? process.env.CDP_URL : `http://127.0.0.1:${FRAME_PORTS[environment] ?? 9333}`);
  let text = "";
  let code = 0;
  try {
    const out = await exec(process.execPath, ["scripts/check/gpu.mjs", "cost", "--scene", "all", "--environment", environment], { cwd: root, maxBuffer: 64 * 1024 * 1024, env });
    text = out.stdout + out.stderr;
  } catch (error) {
    code = error.code ?? 1;
    text = (error.stdout ?? "") + (error.stderr ?? "");
  }
  return { text, code, ms: performance.now() - started };
}

// a runner started from inside another test runner answers to that runner unless it is
// started as a runner of its own
const env = { ...process.env };
delete env.NODE_TEST_CONTEXT;

async function runFile(root, file, names) {
  const pattern = names.map(escapePattern).join("|");
  const started = performance.now();
  let stdout = "";
  let stderr = "";
  let code = 0;
  try {
    const out = await exec(process.execPath, ["--test", "--test-reporter=tap", `--test-name-pattern=${pattern}`, file], { cwd: root, maxBuffer: 64 * 1024 * 1024, env });
    stdout = out.stdout;
    stderr = out.stderr;
  } catch (error) {
    code = error.code ?? 1;
    stdout = error.stdout ?? "";
    stderr = error.stderr ?? "";
  }
  return { tests: parseTap(stdout), ms: performance.now() - started, code, stderr };
}

async function runOracles(root) {
  const started = performance.now();
  let text = "";
  let code = 0;
  try {
    const out = await exec(process.execPath, ["scripts/check/gpu.mjs", "physics"], { cwd: root, maxBuffer: 64 * 1024 * 1024 });
    text = out.stdout + out.stderr;
  } catch (error) {
    code = error.code ?? 1;
    text = (error.stdout ?? "") + (error.stderr ?? "");
  }
  return { text, code, ms: performance.now() - started };
}

// the criteria a selection names, each with its reading
export async function runCriteria(selection, { root = ROOT, browser = false } = {}) {
  if (!existsSync(join(root, "tests"))) throw new Error(NO_CHECKOUT);
  const wanted = new Set(selection.map((criterion) => criterion.id));
  const files = new Map();
  let wantsOracles = false;
  for (const criterion of selection) {
    for (const run of criterion.runs) {
      if (run.oracle) wantsOracles = true;
      else if (run.frames) continue;
      else {
        if (!files.has(run[0])) files.set(run[0], new Set());
        files.get(run[0]).add(run[1]);
      }
    }
  }
  const runs = new Map();
  for (const [file, names] of files) runs.set(file, await runFile(root, file, [...names]));
  const oracles = wantsOracles && browser ? await runOracles(root) : null;
  // the frames of every chapter, in each environment a selection names, once each
  const frames = new Map();
  if (browser) {
    for (const criterion of selection) {
      for (const run of criterion.runs) {
        if (run.frames && !frames.has(run.frames)) frames.set(run.frames, await runFrames(root, run.frames));
      }
    }
  }
  const summary = Object.fromEntries(RESULTS.map((name) => [name, 0]));
  const results = selection.map((criterion) => {
    const entry = { id: criterion.id, family: criterion.family, status: criterion.status, method: criterion.method, result: "absent", ms: 0, tests: [], oracle: null, frames: [] };
    let ms = 0;
    // a criterion may stand on more than one oracle; the one physics run is theirs together
    const oracleRuns = criterion.runs.filter((run) => run.oracle).length;
    for (const run of criterion.runs) {
      if (run.oracle) {
        entry.oracle = entry.oracle ? `${entry.oracle}, ${run.oracle}` : run.oracle;
        // a reading that cannot be taken does not undo a failure already read
        if (!oracles) {
          if (entry.result !== "fail") entry.result = "needs-browser";
          continue;
        }
        ms += oracles.ms / oracleRuns;
        const lines = parseOracles(oracles.text, [run.oracle])[run.oracle];
        if (!lines.length) {
          entry.result = "fail";
          entry.reason = "the physics run printed nothing for this oracle";
        } else if (entry.result !== "fail") {
          entry.result = lines.every(Boolean) ? "pass" : "fail";
        }
        continue;
      }
      if (run.frames) {
        entry.frames.push(run.frames);
        const outcome = frames.get(run.frames);
        // no browser for the environment is not a failure of the criterion: it is one the
        // run could not read
        if (!outcome || outcome.code === 2) {
          if (entry.result !== "fail") entry.result = "needs-browser";
          continue;
        }
        ms += outcome.ms / criterion.runs.filter((other) => other.frames).length;
        const read = parseFrames(outcome.text);
        if (read.size === 0) {
          entry.result = "fail";
          entry.reason = `the frame run on ${run.frames} printed no chapter`;
        } else if (entry.result !== "fail") {
          const over = [...read].filter(([, backends]) => !backends.webgl2 || !backends.webgpu).map(([chapter]) => chapter);
          if (over.length) {
            entry.result = "fail";
            entry.reason = `over the recorded frames on ${run.frames}: ${over.join(", ")}`;
          } else if (entry.result === "absent") {
            entry.result = "pass";
          }
        }
        continue;
      }
      const file = runs.get(run[0]);
      ms += file.ms;
      const test = file.tests.find((item) => item.name.startsWith(run[1]));
      if (!test) {
        entry.result = "fail";
        entry.tests.push({ file: run[0], name: run[1], found: false });
        continue;
      }
      entry.tests.push({ file: run[0], name: run[1], found: true, ok: test.ok, todo: test.todo });
      if (!test.ok) entry.result = "fail";
      else if (entry.result === "absent") entry.result = test.todo ? "todo" : "pass";
      else if (entry.result === "todo" && !test.todo) entry.result = "pass";
    }
    if (criterion.status === "先红" && entry.result === "absent") entry.result = "todo";
    entry.ms = ms;
    summary[entry.result] += 1;
    return entry;
  });
  return { results, summary, browser: Boolean(oracles), files: [...files.keys()] };
}

export async function makeReceipt(outcome, { root = ROOT } = {}) {
  const git = async (args) => {
    try { return (await exec("git", args, { cwd: root })).stdout.trim(); } catch { return null; }
  };
  return {
    kit: "a3dfm-criteria",
    version: 1,
    at: new Date().toISOString(),
    commit: await git(["rev-parse", "HEAD"]),
    dirty: (await git(["status", "--porcelain"])) !== "",
    environment: { node: process.version, platform: `${process.platform} ${process.arch}`, browser: outcome.browser },
    summary: outcome.summary,
    results: outcome.results.map(({ id, family, status, method, result, ms, reason, oracle, frames }) => ({ id, family, status, method, result, ms: Math.round(ms), ...(reason ? { reason } : {}), ...(oracle ? { oracle } : {}), ...(frames && frames.length ? { frames: frames.join(", ") } : {}) })),
  };
}

// one line per criterion for the terminal
export function listText(selection) {
  return selection.map((criterion) => `${criterion.id}  ${criterion.status.padEnd(2, "　")}  ${criterion.method.padEnd(4)}  ${criterion.statement}`).join("\n");
}

export function runText(outcome) {
  const lines = outcome.results.map((entry) => {
    const where = entry.oracle
      ? `oracle ${entry.oracle}`
      : entry.tests.filter((test) => test.found).map((test) => test.file).filter((file, index, all) => all.indexOf(file) === index).join(", ");
    const detail = entry.result === "needs-browser"
      ? (entry.frames?.length ? `node scripts/check/gpu.mjs cost --scene all --environment ${entry.frames.join("|")} (a real GPU's browser)` : "node scripts/check/gpu.mjs physics")
      : (entry.reason ?? where);
    return `${entry.id}  ${entry.result.padEnd(13)} ${entry.result === "absent" || entry.result === "needs-browser" ? "".padEnd(8) : `${Math.round(entry.ms).toString().padStart(6)} ms`}  ${detail}`.trimEnd();
  });
  lines.push(outcome.summary ? Object.entries(outcome.summary).filter(([, count]) => count).map(([name, count]) => `${name} ${count}`).join("  ") : "");
  return lines.join("\n");
}

export const criteriaReference = () => [
  "## Criteria: the numbered checks of the four baselines",
  "",
  "`npm run agent -- criteria list [TM|PH|MO|CC] [--status 现有]` names them, `criteria run <id|TM|PH|MO|CC|all>` runs the tests and oracles behind them, `criteria receipt` writes what a run read (commit, tree, environment, every result), and `criteria doc` prints the four tables the baselines document carries. The MCP server has the same as its `criteria` tool (which takes `ids` and `prefix` as arguments). The statements are in `docs/baselines-and-repair-workflow.md` (section 2), in Chinese.",
  "",
  ...FAMILIES.map((family) => `- ${family.code}: ${CRITERIA.filter((criterion) => criterion.family === family.code).length} criteria (section ${family.section})`),
  `- a criterion is one of: ${STATES.join(", ")} (exists, partly there, to be added, red on purpose, absent, not scheduled); a red one is a test marked todo, and the full gate stays green`,
  `- the register only grows: ${HISTORY.length} entries say when each was added; a criterion is retired, relaxed or rebaselined only by another entry`,
  "",
].join("\n");

export { CRITERIA, FAMILIES, STATES, HISTORY, select, tables };
