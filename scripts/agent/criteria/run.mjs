// Running the criteria by id and writing the receipt. A criterion stands on the tests the
// registry names for it, run by name in one process per test file, or on a physics oracle,
// which needs the verification browser. A test the registry names and the file does not hold
// is a failure: the register is what says a criterion is covered, and it may not point at
// nothing. A red criterion is a test marked todo, and reads as one
import { execFile } from "node:child_process";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import { CRITERIA, FAMILIES, HISTORY, STATES, escapePattern, select, tables } from "./registry.mjs";

const exec = promisify(execFile);
export const ROOT = fileURLToPath(new URL("../../../", import.meta.url));
export const RESULTS = ["pass", "fail", "todo", "needs-browser", "absent"];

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
  const wanted = new Set(selection.map((criterion) => criterion.id));
  const files = new Map();
  let wantsOracles = false;
  for (const criterion of selection) {
    for (const run of criterion.runs) {
      if (run.oracle) wantsOracles = true;
      else {
        if (!files.has(run[0])) files.set(run[0], new Set());
        files.get(run[0]).add(run[1]);
      }
    }
  }
  const runs = new Map();
  for (const [file, names] of files) runs.set(file, await runFile(root, file, [...names]));
  const oracles = wantsOracles && browser ? await runOracles(root) : null;
  const summary = Object.fromEntries(RESULTS.map((name) => [name, 0]));
  const results = selection.map((criterion) => {
    const entry = { id: criterion.id, family: criterion.family, status: criterion.status, method: criterion.method, result: "absent", ms: 0, tests: [], oracle: null };
    let ms = 0;
    // a criterion may stand on more than one oracle; the one physics run is theirs together
    const oracleRuns = criterion.runs.filter((run) => run.oracle).length;
    for (const run of criterion.runs) {
      if (run.oracle) {
        entry.oracle = entry.oracle ? `${entry.oracle}, ${run.oracle}` : run.oracle;
        if (!oracles) {
          entry.result = "needs-browser";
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
    results: outcome.results.map(({ id, family, status, method, result, ms, reason, oracle }) => ({ id, family, status, method, result, ms: Math.round(ms), ...(reason ? { reason } : {}), ...(oracle ? { oracle } : {}) })),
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
    const detail = entry.result === "needs-browser" ? "node scripts/check/gpu.mjs physics" : (entry.reason ?? where);
    return `${entry.id}  ${entry.result.padEnd(13)} ${entry.result === "absent" || entry.result === "needs-browser" ? "".padEnd(8) : `${Math.round(entry.ms).toString().padStart(6)} ms`}  ${detail}`.trimEnd();
  });
  lines.push(outcome.summary ? Object.entries(outcome.summary).filter(([, count]) => count).map(([name, count]) => `${name} ${count}`).join("  ") : "");
  return lines.join("\n");
}

export const criteriaReference = () => [
  "## Criteria: the numbered checks of the four baselines",
  "",
  "`npm run agent -- criteria list [--prefix TM] [--status 现有]` names them, `criteria run <id|prefix|all>` runs the tests and oracles behind them, `criteria receipt` writes what a run read (commit, tree, environment, every result), and `criteria doc` prints the four tables the baselines document carries. The MCP server has the same as its `criteria` tool. The statements are in `docs/baselines-and-repair-workflow.md` (section 2), in Chinese.",
  "",
  ...FAMILIES.map((family) => `- ${family.code}: ${CRITERIA.filter((criterion) => criterion.family === family.code).length} criteria (section ${family.section})`),
  `- a criterion is one of: ${STATES.join(", ")} (exists, partly there, to be added, red on purpose, absent, not scheduled); a red one is a test marked todo, and the full gate stays green`,
  `- the register only grows: ${HISTORY.length} entries say when each was added; a criterion is retired, relaxed or rebaselined only by another entry`,
  "",
].join("\n");

export { CRITERIA, FAMILIES, STATES, HISTORY, select, tables };
