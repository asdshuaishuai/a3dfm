// The plugin's command line, the `a3dfm` behind bin/a3dfm.mjs: agent-facing tools for
// the a3dfm engine in the spirit of a closed authoring loop — the engine describes its own
// API, explains every rejected command, lints a scene, and lets an agent step through time
// deterministically. The MCP server (mcp.mjs) is the `mcp` command here; the hooks a plugin
// client runs are `hook` (hook.mjs); the spec cards and the rounds of a change to the engine are
// `spec` (spec.mjs).
//
// The lines below are the command line's one description: `a3dfm <command> --help` (or
// `a3dfm help <command>`) prints a command's lines from here, and a flag that is not
// named in them is refused, so the header cannot drift from the code that reads it (a
// test holds every flag the code reads to a line here). A command is written as it is
// typed, `a3dfm <command>`: in the repository `a3dfm` is plugin/bin/a3dfm.mjs (also
// `npm run agent -- <command>`), in a package bin/a3dfm.mjs. Two flags are read before
// any command: --version (or -v) and --help (or -h).
//
//   a3dfm mcp [--log session.jsonl] | --replay session.jsonl | --tools
//                         the MCP server on stdio (what mcp.json launches)
//   a3dfm schema [--json]        API reference (llms.txt style) or JSON
//   a3dfm inspect [topic]        the API by topic, as the MCP tool inspect does
//   a3dfm lint scene.mjs [--tick N] [--readiness] [--stretch-budget N] [--json]
//   a3dfm observe scene.mjs [--tick N] [--json]
//   a3dfm gym reset scene.mjs --session ep.json [--ticks N] [--watch id,id] [--compact]
//   a3dfm gym step --session ep.json --ticks N [--actions '<json>'] [--watch id,id] [--compact]
//   a3dfm rsi scene.mjs --spec spec.json [--target N] [--tick N] [--tier interactive|preview|final] [--json]
//                         run one controlled improvement; the spec is a JSON file or inline JSON
//   a3dfm sheet scene.mjs --ticks 0,30,60 [--out file.png]
//                         [--backend webgl2|webgpu] [--session ep.json]
//                         [--quality final|preview|interactive] [--grid]
//                         [--width 768] [--height 480] [--columns 3]; the sheet goes to tmp/sheet.png
//                         (drawn with the statement of a page tier, final by default)
//   a3dfm diff actual.png reference.png [--out diff.png]
//                         [--max-mean N] [--max-diff N] [--min-within16 N] [--min-ssim N]
//                         [--min-psnr N] [--min-iou N] [--min-edge-iou N] [--json]
//                         a gate is a threshold that is given; exit 1 when one fails
//   a3dfm visual scene.mjs --ref reference.png [--tick N] [--backend webgl2|webgpu]
//                         [--session ep.json] [--width 768] [--height 480]
//                         [--out frame.png] [--diff-out diff.png]
//                         [--max-mean N] [--max-diff N] [--min-within16 N] [--min-ssim N]
//                         [--min-psnr N] [--min-iou N] [--min-edge-iou N] [--json]
//                         the thresholds gate as diff's do
//   a3dfm repair scene.mjs [--tick N] [--max-rounds N] [--json]
//   a3dfm criteria list [TM|PH|MO|CC] [--status 现有] [--json]
//                         the criteria of the four baselines (docs/baselines-and-repair-workflow.md)
//   a3dfm criteria run <id|TM|PH|MO|CC|all> [...] [--status 现有] [--browser] [--json]
//                         the tests and oracles behind them; a pixel criterion needs --browser
//                         and the verification browser (CDP_URL, DEMO_URL); exit 1 on a failure
//   a3dfm criteria receipt [--out file.json] [--browser]
//                         what a run of all of them read: commit, tree, environment, every result
//   a3dfm criteria doc
//                         the four tables the baselines document carries, printed from the register
//   a3dfm tiers                 the page's quality tiers as JSON (`npm run tiers` keeps a copy for the plugin)
//   a3dfm engine                the engine version the plugin follows and the older ones it runs on, what
//                         this project holds, and whether they agree; engine install [--way npm|cdn|offline]
//                         [--dir D] [--rewrite] brings the project to the version the plugin follows the
//                         way it brings the engine in; engine forget drops what a tool kept
//   a3dfm spec open <slug> | status | round start | round end | revise | close
//                         the spec card and the rounds of a change to the engine (spec.mjs):
//                         the flow of docs/baselines-and-repair-workflow.md §4; a card opens, and a round
//                         starts, only once it says enough to work by. By action:
//                         open <slug> · status [--slug S]
//                         round start [--slug S] [--layer R1|R2|R3] [--direction "<three answers>"]
//                         round end [--slug S] --gate pass|fail [--receipt receipt.json] [--worst <id>]
//                           [--changed "<what>"] [--before "<value>"] [--after "<value>"] [--summary "<why>"]
//                         revise [--slug S] --reason "<why>" [--criteria <id,id> --confirmed-by-user]
//                         close [--slug S] [--summary "<what was reached>"]
//   a3dfm hook [--format agent-plugins|claude]
//                         one hook event on stdin, its decision on stdout (what hooks.json runs)
//   a3dfm hooks status|off|on
//                         whether the hooks decide here, and the switch — a person's to throw
//   a3dfm doctor [--json]      what this copy of the plugin is, has, and can reach
//   a3dfm version [--json]     the plugin's own version, and the engine version it follows
//
// In a checkout the same commands are `npm run agent -- <command>` (and `npm run mcp`). The
// entry is .mjs on purpose: it is a module by its extension, so it runs the same under every
// Node 22 whether or not a package.json sits above it.
//
// A scene file default-exports one function of the engine:
//
//   export default (engine) => {
//     engine.reset(7);
//     const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0] }).lastSpawned;
//     engine.camera([4, 3, 6], [0, 0.5, 0]);
//   };
//
// schema, inspect, lint, observe, gym and rsi need Node and the engine (a release build in a
// checkout, `npm run build`; elsewhere what the project holds — its package, its files, or what
// its page loads from an address — as engine.mjs says) and no browser.
// sheet also needs the demo server and a browser with a DevTools port (CDP_URL, DEMO_URL,
// as for scripts/check/gpu.mjs). A gym step applies its actions (`[{ method, args }]`) and
// then advances; every call replays the scene and the logged steps from tick 0, so the same
// session always gives the same observation. `--compact` prints the step as
// engine.observeText() text (what changed since the previous step) instead of the full
// projection, and `observe` prints the scene as one compact listing. `rsi` is the improvement
// loop of design doc §11 without a page: the scene is replayed to --tick (default 0), then
// engine.rsi runs the objective spec (target entity id, metrics, hard constraints, mutations,
// budget, acceptance; see `a3dfm schema`) and the answer is printed: what stopped the run,
// the baseline and the best score, one line per candidate. --target overrides spec.target;
// it needs no browser. `--json` is on the commands whose answer is data an agent parses
// (schema, lint, observe, rsi, diff, visual, repair, criteria list|run, doctor, version);
// the others answer in prose, and gym's answer is JSON unless --compact.
//
// Exit codes: 0 ok, 1 error findings or a failed scene, 2 environment unusable or a usage
// mistake (no command, a command or a flag that is not there).
import { existsSync, readFileSync } from "node:fs";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { WAYS, bound, forgetEngine, installEngine, locateEngine, projectLines } from "./engine.mjs";
import { HAS_PAGE, NO_PAGE, PLUGIN, ROOT, failures, identity, indexText, loadEngine, loadEngineFrom, loadLevers, loadTiers, parse, plain, replay, renderSheet, rsiLines, sceneSource, schemaText, topicText, TIERS } from "./lib.mjs";
import { serveMain } from "./mcp.mjs";
import { WINDOW } from "./versions.mjs";
import { CRITERIA, FAMILIES, select, tables } from "./criteria/registry.mjs";
import { listText, makeReceipt, runCriteria, runText } from "./criteria/run.mjs";
import { autoRepairScene, compareImages, decodePng, encodePng, formatVisualSummary, gateVisual, renderDiffImage } from "./visual.mjs";
import { OFF, hookMain, hooksOff, setHooks } from "./hook.mjs";
import { closeSpec, endRound, openSpec, reviseSpec, specStatus, startRound } from "./spec.mjs";

// the plugin's manifest: plugin.json at the plugin's root, when this is one
async function manifest() {
  try {
    const { name, version } = JSON.parse(await readFile(new URL("plugin.json", PLUGIN), "utf8"));
    return { name, version };
  } catch {
    return null;
  }
}

async function commandSchema(options) {
  const engine = await loadEngine();
  const schema = engine.apiSchema();
  const codes = engine.diagnosticCodes();
  if (options.json) console.log(JSON.stringify({ commands: schema, diagnostics: codes }, null, 2));
  else process.stdout.write(schemaText(schema, codes, engine.fieldOpcodes(), await loadLevers(), await loadTiers()));
  return 0;
}

async function commandLint(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("lint needs a scene file");
  // --readiness asks for the nine rulers of readiness; --stretch-budget holds the uv one to
  // a stretch budget and asks for them with it
  const stretchBudget = Number(options["stretch-budget"] ?? 0);
  const readiness = options.readiness === true || options["stretch-budget"] !== undefined;
  if (readiness && !(stretchBudget >= 0 && stretchBudget <= 1000)) throw new Error("--stretch-budget must be a number from 0 to 1000");
  const lintConfig = readiness ? { readiness: true, stretchBudget } : undefined;
  const { log, observation } = await replay({ scene: resolve(path), steps: [{ ticks: Number(options.tick ?? 0), actions: [] }] }, [], { lintConfig });
  const report = { ...observation, diagnostics: log };
  const problems = failures(report);
  if (options.json) console.log(JSON.stringify({ ...report, failures: problems }, null, 2));
  else {
    console.log(`tick ${report.tick}: ${report.entities} entities, ${report.inView ?? report.lint.inView} in view, frame coverage ${(100 * report.lint.coverage).toFixed(1)}%`);
    for (const entry of report.diagnostics) for (const item of entry.diagnostics) console.log(`${item.severity} ${item.code} ${entry.method}: ${item.message}`);
    for (const finding of report.lint.findings) console.log(`${finding.severity} ${finding.code} ${finding.message}${finding.entities?.length ? ` [${finding.entities.join(", ")}]` : ""}`);
    for (const entry of report.lint.readiness ?? []) console.log(`readiness ${entry.ruler}: ${entry.status}; ${entry.detail}`);
    const physics = Array.isArray(report.physics) ? report.physics : report.physics?.findings ?? [];
    for (const finding of physics) console.log(`physics ${JSON.stringify(finding)}`);
    if (report.triangles !== undefined) console.log(`triangles ${report.triangles}`);
    console.log(problems.length ? `${problems.length} error finding(s)` : "no errors");
  }
  return problems.length ? 1 : 0;
}

async function commandGym(options) {
  const sessionPath = options.session;
  if (!sessionPath) throw new Error("gym needs --session <file>");
  let session;
  if (options.positionals[0] === "reset") {
    const [_, path] = options.positionals;
    if (!path) throw new Error("gym reset needs a scene file");
    session = { scene: resolve(path), steps: [] };
    if (Number(options.ticks ?? 0) > 0) session.steps.push({ ticks: Number(options.ticks), actions: [] });
    await writeFile(sessionPath, JSON.stringify(session, null, 2));
  } else if (options.positionals[0] === "step") {
    session = JSON.parse(await readFile(sessionPath, "utf8"));
    session.steps.push({ ticks: Number(options.ticks ?? 0), actions: options.actions ?? [] });
    await writeFile(sessionPath, JSON.stringify(session, null, 2));
  } else {
    throw new Error("gym needs reset or step");
  }
  const { log, observation, compact } = await replay(session, options.watch, { compact: options.compact === true });
  await writeFile(sessionPath, JSON.stringify(session, null, 2));
  const report = { ...observation, diagnostics: log, failures: failures({ ...observation, diagnostics: log }) };
  if (compact) {
    console.log(compact.text);
    for (const finding of report.lint.findings) {
      if (finding.severity === "error") console.log(`lint ${finding.code} ${finding.message}${finding.entities?.length ? ` [${finding.entities.join(", ")}]` : ""}`);
    }
    return report.failures.length || (compact.lastError ?? 0) < 0 ? 1 : 0;
  }
  console.log(JSON.stringify(report, null, 2));
  return report.failures.length ? 1 : 0;
}

async function commandObserve(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("observe needs a scene file");
  const { engine, log } = await replay({ scene: resolve(path), steps: [{ ticks: Number(options.tick ?? 0), actions: [] }] }, [], { project: false });
  const result = engine.observeText();
  const problems = failures({ diagnostics: log });
  if (options.json) console.log(JSON.stringify({ ...result, diagnostics: log, failures: problems }, null, 2));
  else {
    console.log(result.text);
    for (const entry of log) for (const item of entry.diagnostics) console.log(`${item.severity} ${item.code} ${entry.method}: ${item.message}`);
  }
  return problems.length || (result.lastError ?? 0) < 0 ? 1 : 0;
}

async function commandRsi(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("rsi needs a scene file");
  if (!options.spec) throw new Error("rsi needs --spec: a JSON file, or inline JSON, holding the objective spec");
  const { engine, log } = await replay({ scene: resolve(path), steps: [{ ticks: Number(options.tick ?? 0), actions: [] }] }, [], { project: false });
  const text = String(options.spec).trimStart().startsWith("{") ? String(options.spec) : await readFile(resolve(String(options.spec)), "utf8");
  let spec;
  try {
    spec = JSON.parse(text);
  } catch (error) {
    throw new Error(`the spec is not JSON: ${error.message}`);
  }
  if (options.target !== undefined) spec = { ...spec, target: Number(options.target) };
  // a cost metric is read at the quality levers of the tier named, as the page states it;
  // left out, the model reads every effect as on
  if (options.tier !== undefined) {
    const tiers = await loadTiers();
    const tier = tiers.find((entry) => entry.name === options.tier);
    if (!tier) throw new Error(`--tier must be one of ${tiers.map((entry) => entry.name).join(", ")}`);
    spec = { ...spec, tier: { ...tier.config, sceneIndirectStride: 1 } };
  }
  const result = engine.rsi(spec);
  if (options.json) console.log(JSON.stringify(plain(result), null, 2));
  else {
    for (const entry of log) for (const item of entry.diagnostics) console.log(`${item.severity} ${item.code} ${entry.method}: ${item.message}`);
    console.log(rsiLines(result).join("\n"));
  }
  return result.code < 0 ? 1 : 0;
}

async function commandSheet(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("sheet needs a scene file");
  const source = await sceneSource(path);
  const steps = [];
  if (options.session) steps.push(...JSON.parse(await readFile(options.session, "utf8")).steps);
  const config = {
    source,
    steps,
    ticks: options.ticks ?? [],
    backend: options.backend ?? "webgl2",
    width: Number(options.width ?? 768),
    height: Number(options.height ?? 480),
    columns: Number(options.columns ?? 3),
    grid: Boolean(options.grid),
    // the statement of a page tier the frames are drawn with
    quality: options.quality ?? "final",
  };
  if (!TIERS.includes(config.quality)) throw new Error(`quality is one of ${TIERS.join(", ")}, not ${config.quality}`);
  try {
    const frame = await renderSheet(config);
    const quality = frame.quality;
    console.log(`quality ${quality.tier}: internal resolution ${quality.scale}, temporalUp ${quality.temporalUp}`);
    // the sheet lands under tmp/ unless a file is named: the repository root stays clean
    const out = options.out ?? "tmp/sheet.png";
    await mkdir(dirname(out), { recursive: true });
    await writeFile(out, Buffer.from(frame.png.split(",")[1], "base64"));
    for (const entry of frame.diagnostics) for (const item of entry.diagnostics) console.log(`${item.severity} ${item.code} ${entry.method}: ${item.message}`);
    for (const item of frame.frames) console.log(`tick ${item.tick}: ${item.lint.entities} entities, ${item.lint.inView} in view, coverage ${(100 * item.lint.coverage).toFixed(0)}%, history ${item.history}${item.lint.findings.length ? ` ${item.lint.findings.map((finding) => finding.code).join(" ")}` : ""}`);
    if (frame.gpuErrors.length) console.log(`WebGPU errors: ${frame.gpuErrors.join(" | ")}`);
    return 0;
  } catch (error) {
    console.error(`environment: ${error.message}`);
    return 2;
  }
}

function visualThresholds(options) {
  const thresholds = {};
  if (options["max-mean"] !== undefined) thresholds.maxMean = Number(options["max-mean"]);
  if (options["max-diff"] !== undefined) thresholds.maxDiff = Number(options["max-diff"]);
  if (options["min-within16"] !== undefined) thresholds.minWithin16 = Number(options["min-within16"]);
  if (options["min-ssim"] !== undefined) thresholds.minSsim = Number(options["min-ssim"]);
  if (options["min-iou"] !== undefined) thresholds.minSilhouetteIoU = Number(options["min-iou"]);
  if (options["min-edge-iou"] !== undefined) thresholds.minEdgeIoU = Number(options["min-edge-iou"]);
  if (options["min-psnr"] !== undefined) thresholds.minPsnr = Number(options["min-psnr"]);
  return thresholds;
}

async function commandDiff(options) {
  const [actualPath, refPath] = options.positionals;
  if (!actualPath || !refPath) throw new Error("diff needs two PNG files: actual.png reference.png");
  const actual = decodePng(await readFile(resolve(actualPath)));
  const reference = decodePng(await readFile(resolve(refPath)));
  const metrics = compareImages(actual, reference);
  const thresholds = visualThresholds(options);
  const gate = Object.keys(thresholds).length ? gateVisual(metrics, thresholds) : null;
  if (options.out) await writeFile(resolve(String(options.out)), encodePng(renderDiffImage(actual, reference)));
  const payload = { ...metrics, psnr: Number.isFinite(metrics.psnr) ? metrics.psnr : null, gate };
  if (options.json) console.log(JSON.stringify(payload, null, 2));
  else console.log(formatVisualSummary(metrics, gate));
  return gate && !gate.pass ? 1 : 0;
}

async function commandVisual(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("visual needs a scene file");
  if (!options.ref) throw new Error("visual needs --ref <reference.png>");
  const source = await sceneSource(path);
  const steps = [];
  if (options.session) steps.push(...JSON.parse(await readFile(options.session, "utf8")).steps);
  const tick = Number(options.tick ?? 0);
  const config = {
    source,
    steps,
    ticks: [tick],
    backend: options.backend ?? "webgl2",
    width: Number(options.width ?? 768),
    height: Number(options.height ?? 480),
    columns: 1,
    grid: false,
    exact: true,
  };
  let frame;
  try {
    frame = await renderSheet(config);
  } catch (error) {
    console.error(`environment: ${error.message}`);
    return 2;
  }
  const pngBytes = Buffer.from(frame.png.split(",")[1], "base64");
  if (options.out) await writeFile(resolve(String(options.out)), pngBytes);
  const actual = decodePng(pngBytes);
  const reference = decodePng(await readFile(resolve(String(options.ref))));
  const metrics = compareImages(actual, reference);
  const thresholds = visualThresholds(options);
  const gate = Object.keys(thresholds).length ? gateVisual(metrics, thresholds) : null;
  if (options["diff-out"]) await writeFile(resolve(String(options["diff-out"])), encodePng(renderDiffImage(actual, reference)));
  const payload = { ...metrics, psnr: Number.isFinite(metrics.psnr) ? metrics.psnr : null, gate, lint: frame.frames[0]?.lint ?? null, gpuErrors: frame.gpuErrors };
  if (options.json) console.log(JSON.stringify(payload, null, 2));
  else console.log(formatVisualSummary(metrics, gate));
  return (gate && !gate.pass) || frame.gpuErrors.length ? 1 : 0;
}

async function commandRepair(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("repair needs a scene file");
  const { engine, log } = await replay({ scene: resolve(path), steps: [{ ticks: Number(options.tick ?? 0), actions: [] }] }, [], { project: false });
  const maxRounds = options["max-rounds"] !== undefined ? Number(options["max-rounds"]) : 4;
  const result = autoRepairScene(engine, { maxRounds });
  if (options.json) console.log(JSON.stringify({ ...result, diagnostics: log }, null, 2));
  else {
    console.log(`repair: ${result.rounds} step(s), issues ${result.before.totalIssues} -> ${result.after.totalIssues} (lint errors ${result.before.lintErrors} -> ${result.after.lintErrors}, physics ${result.before.physicsCount} -> ${result.after.physicsCount})`);
    for (const step of result.applied) console.log(`  round ${step.round}: ${step.reason} -> ${JSON.stringify(step.ops)}`);
    console.log(`stateHash ${result.before.stateHashHex} -> ${result.after.stateHashHex}`);
  }
  return result.after.lintErrors > 0 || result.after.physicsCount > 0 ? 1 : 0;
}

// the criteria of the four baselines by id, by family (TM, PH, MO, CC), by state or all:
// listed, run, or run and written up as a receipt
async function commandCriteria(options) {
  const [action = "list", ...names] = options.positionals;
  if (action === "doc") {
    console.log(tables());
    return 0;
  }
  if (!["list", "run", "receipt"].includes(action)) throw new Error(`criteria has list, run, receipt and doc, not ${action}`);
  const families = names.filter((name) => FAMILIES.some((family) => family.code === name));
  const ids = names.filter((name) => name !== "all" && !families.includes(name));
  for (const id of ids) if (!CRITERIA.some((criterion) => criterion.id === id)) throw new Error(`there is no criterion ${id}`);
  const chosen = select({ ids, status: options.status, all: action === "receipt" || names.includes("all") });
  const selection = CRITERIA.filter((criterion) => chosen.includes(criterion) || families.includes(criterion.family));
  if (action === "list") {
    if (options.json) console.log(JSON.stringify(selection.map(({ id, family, statement, method, tolerance, status, note, runs }) => ({ id, family, statement, method, tolerance, status, note, runs })), null, 2));
    else console.log(listText(selection));
    return 0;
  }
  if (!selection.length) throw new Error(`criteria ${action} needs an id, a family (TM, PH, MO, CC), --status or all`);
  const outcome = await runCriteria(selection, { browser: Boolean(options.browser || process.env.CDP_URL) });
  if (action === "receipt") {
    const receipt = await makeReceipt(outcome);
    if (options.out) {
      await mkdir(dirname(resolve(options.out)), { recursive: true });
      await writeFile(options.out, JSON.stringify(receipt, null, 2) + "\n");
      console.log(`receipt written to ${options.out}: ${runText(outcome).split("\n").at(-1)}`);
    } else console.log(JSON.stringify(receipt, null, 2));
  } else if (options.json) console.log(JSON.stringify(outcome, null, 2));
  else console.log(runText(outcome));
  return outcome.summary.fail > 0 ? 1 : 0;
}

const commands = { mcp: (options) => serveMain(options), schema: commandSchema, inspect: commandInspect, lint: commandLint, observe: commandObserve, gym: commandGym, rsi: commandRsi, sheet: commandSheet, diff: commandDiff, visual: commandVisual, repair: commandRepair, criteria: commandCriteria, tiers: commandTiers, engine: commandEngine, spec: commandSpec, hook: commandHook, hooks: commandHooks, doctor: commandDoctor, version: commandVersion };

const USAGE = `usage: a3dfm <command> ...

  mcp        the MCP server on stdio: [--log session.jsonl] | --replay session.jsonl | --tools
  schema     the API reference (llms.txt), or --json
  inspect    the API by topic: [topic] (no topic lists them)
  lint       lint a scene file: scene.mjs [--tick N] [--readiness] [--stretch-budget N] [--json]
  observe    the scene as one compact listing: scene.mjs [--tick N] [--json]
  gym        reset scene.mjs --session ep.json [--ticks N] | step --session ep.json --ticks N [--actions '<json>']
  rsi        one controlled improvement: scene.mjs --spec spec.json [--target N] [--tick N] [--tier T] [--json]
  sheet      a contact sheet: scene.mjs --ticks 0,30,60 [--out file.png] [--backend B] [--quality Q]
  diff       two PNGs against each other: actual.png reference.png [--out diff.png] [--max-mean N] ...
  visual     a scene against a reference PNG: scene.mjs --ref reference.png [--tick N] ...
  repair     fix framing and physics findings: scene.mjs [--tick N] [--max-rounds N] [--json]
  criteria   the criteria of the four baselines: list | run <id|prefix|all> | receipt | doc
  tiers      the page's quality tiers as JSON
  engine     the engine version the plugin follows and what this project holds: [install [--way npm|cdn|offline] [--dir D] [--rewrite] | forget]
  spec       the spec card and the rounds of a change to the engine: open <slug> | status | round start | round end | revise | close
  hook       one hook event on stdin, its decision on stdout: [--format agent-plugins|claude]
  hooks      whether the hooks decide here: status | off | on
  doctor     what this copy of the plugin is, has, and can reach [--json]
  version    the plugin's own version, and the engine version it follows [--json]
  help       this list, or one command's own lines: help sheet (the same as: sheet --help)

--version (-v) and --help (-h) are read before any command. A flag a command does not
take is refused with the one nearest to it, so nothing given on the command line is
silently ignored. Every command and flag is written out in the header of plugin/lib/cli.mjs
as \`a3dfm <command>\` (here it is plugin/bin/a3dfm.mjs), and \`a3dfm help <command>\` prints
its lines. Exit codes: 0 ok, 1 error findings or a failed scene, 2 environment unusable or a
usage mistake`;

// the header of this file by command: the line that names a command and the lines under
// it. It is what help prints and what a flag is held to, so the header cannot drift
// from the code below it (tests/plugin.test.mjs holds every flag the code reads to it)
let blocks = null;
function headerBlocks() {
  if (blocks) return blocks;
  blocks = new Map();
  let last = null;
  for (const line of readFileSync(new URL(import.meta.url), "utf8").split("\n")) {
    const start = /^\/\/ {3}a3dfm (\S+)/.exec(line);
    if (start) {
      // a command with several forms (gym reset and step, criteria's four) has a line each
      last = blocks.get(start[1]) ?? [];
      last.push(line);
      blocks.set(start[1], last);
      continue;
    }
    if (/^\/\/ {20,}\S/.test(line) && last) last.push(line);
  }
  return blocks;
}

// the flags a command's lines name
function flagsOf(command) {
  const lines = headerBlocks().get(command)?.join("\n") ?? "";
  return new Set([...lines.matchAll(/--([a-z][a-z0-9-]*)/g)].map((match) => match[1]));
}

function helpLines(command) {
  return headerBlocks().get(command)?.map((line) => line.replace(/^\/\/ {3}/, "")).join("\n") ?? null;
}

// one command's own lines, or the list; an unknown command is refused like the entry refuses it
function help(command) {
  const lines = command === undefined ? USAGE : helpLines(command);
  if (lines === null) {
    console.error(`a3dfm: no command "${command}"\n\n${USAGE}`);
    return 2;
  }
  console.log(lines);
  return 0;
}

// the edit distance between two names, a swapped pair of letters being one edit: the two
// typos a hand makes on a flag are a wrong letter and two neighbours the wrong way round
function edits(left, right) {
  let older = null;
  let previous = Array.from({ length: right.length + 1 }, (_, index) => index);
  for (let i = 0; i < left.length; i += 1) {
    const current = [i + 1];
    for (let j = 0; j < right.length; j += 1) {
      const swapped = i > 0 && j > 0 && left[i] === right[j - 1] && left[i - 1] === right[j];
      current[j + 1] = Math.min(previous[j + 1] + 1, current[j] + 1, previous[j] + (left[i] === right[j] ? 0 : 1), swapped ? older[j - 1] + 1 : Infinity);
    }
    older = previous;
    previous = current;
  }
  return previous[right.length];
}

// the flag that was meant, when one is close: the nearest within a third of its
// length, and never more than two edits away
function nearest(flag, named) {
  let best = null;
  for (const candidate of named) {
    const distance = edits(flag, candidate);
    if (distance <= Math.min(2, Math.floor(candidate.length / 3)) && (!best || distance < best.distance)) best = { candidate, distance };
  }
  return best ? ` (did you mean --${best.candidate}?)` : "";
}

// the entry's one call: the exit code of the command, with what a command throws reported
// as one line (the command line is what an agent reads, so the reason comes first)
export async function run(argv) {
  // the two flags every command line is asked for first
  if (argv[0] === "--version" || argv[0] === "-v") return commandVersion({ json: argv.includes("--json") });
  if (argv[0] === "--help" || argv[0] === "-h") return help(commands[argv[1]] ? argv[1] : undefined);
  const { command, options } = parse(argv);
  if (command === "help") return help(options.positionals[0]);
  if (!command) {
    console.error(USAGE);
    return 2;
  }
  if (options.help === true) return help(command);
  if (!commands[command]) return help(command);
  // a flag the command's lines do not name is a mistake to make on a command line,
  // where a misspelt flag would otherwise run the command as if it were not there
  const named = flagsOf(command);
  const unknown = argv.slice(1).filter((token) => token.startsWith("--")).map((token) => token.slice(2)).filter((flag) => !named.has(flag));
  if (unknown.length) {
    console.error(`a3dfm ${command}: no flag ${unknown.map((flag) => `--${flag}${nearest(flag, named)}`).join(", ")}\n\n${helpLines(command)}`);
    return 2;
  }
  try {
    return await commands[command](options);
  } catch (error) {
    console.error(`error: ${error.message}`);
    return 1;
  }
}

// the API by topic, the text the MCP tool `inspect` answers with; `lint` there reads the
// session's scene, which the command line does not have
async function commandInspect(options) {
  const [topic] = options.positionals;
  if (topic === "lint") throw new Error('there is no scene here to read: lint takes a scene file (a3dfm lint scene.mjs); over MCP, inspect({ topic: "lint" }) reads the session\'s scene');
  const engine = await loadEngine();
  const schema = engine.apiSchema();
  if (topic === undefined) {
    console.log(indexText(schema));
    return 0;
  }
  const text = topicText(schema, engine.diagnosticCodes(), topic, engine.fieldOpcodes?.(), await loadLevers(), await loadTiers());
  if (text === undefined) throw new Error(`unknown topic "${topic}": inspect with no topic lists them`);
  console.log(text);
  return 0;
}

// the engine version the plugin follows and the older ones it runs on, what this project holds,
// and where a tool here loads the engine from; `install` brings the project to the version the
// plugin follows the way the project brings the engine in, `forget` drops what a tool kept of it
async function commandEngine(options) {
  const [action] = options.positionals;
  const lock = await bound();
  if (action === undefined) {
    for (const line of followsLines(lock, (await manifest())?.version ?? "this plugin")) console.log(line);
    for (const line of projectLines(lock)) console.log(line);
    try {
      console.log(`a tool here loads: ${(await locateEngine()).from}`);
    } catch (error) {
      console.log(`a tool here refuses: ${error.message}`);
    }
    return 0;
  }
  if (action === "forget") {
    await forgetEngine();
    console.log(`what a tool kept of engine ${lock.version} and of the older versions this plugin runs on is dropped`);
    return 0;
  }
  if (action === "install") {
    if (options.way !== undefined && !WAYS.includes(options.way)) throw new Error(`--way takes ${WAYS.join(", ")}: the way the project brings the engine in; not ${options.way}`);
    const result = await installEngine({ dir: options.dir ?? null, rewrite: options.rewrite === true, way: options.way ?? null });
    console.log(result.lines.join("\n"));
    return result.code;
  }
  throw new Error(`engine takes install [--way npm|cdn|offline] [--dir D] [--rewrite] or forget, and alone it says where the engine is; not ${action}`);
}

// the engine versions a plugin runs on, the one it follows with the Protocol and Plan it spoke
// when it was released and the older ones after it: two lines, said the same by `engine` and
// `doctor`
function followsLines(lock, plugin) {
  const older = lock.compatible ?? [];
  const lines = [`this plugin (${plugin}) follows engine ${lock.version} (Protocol ${lock.protocol} / Plan ${lock.plan})`];
  lines.push(older.length ? `and runs on it and on the older ${older.map((entry) => `${entry.version} (Protocol ${entry.protocol} / Plan ${entry.plan})`).join(", ")} — ${older.length + 1} of at most ${WINDOW} engine versions` : `and runs on it and on no older version — 1 of at most ${WINDOW} engine versions`);
  return lines;
}

// what this copy is and can reach, for the first minutes after an install: the version, the
// release of the engine it is bound to and what this project holds of the engine, where a tool
// loads the engine from, whether the page and the repository's tests are here, and the two
// variables a plugin client gives its subprocesses. Exit 0 when the engine loads: that is
// what every other command needs first
async function commandDoctor(options) {
  // the version is the plugin's own — the engine version it follows with its iteration — and
  // the engine's is the next lines': not one number, as identity() says
  const self = await identity();
  const lock = await bound();
  const older = lock.compatible ?? [];
  const report = {
    a3dfm: self.version,
    copy: self.where,
    plugin: await manifest(),
    node: process.version,
    follows: { engine: lock.version, runsOn: [lock.version, ...older.map((entry) => entry.version)], protocol: lock.protocol, plan: lock.plan },
  };
  const lines = [`a3dfm ${self.version}: ${self.where}`];
  lines.push(report.plugin ? `plugin: ${report.plugin.name} ${report.plugin.version} (plugin.json)` : "plugin: no plugin.json beside lib/ — not a plugin root");
  lines.push(`node ${process.version}${Number(process.versions.node.split(".")[0]) < 22 ? "  (Node 22 or newer is needed)" : ""}`);
  lines.push(...followsLines(lock, self.version));
  for (const line of projectLines(lock)) lines.push(line);
  report.page = HAS_PAGE;
  report.tests = existsSync(new URL("tests/", ROOT));
  lines.push(HAS_PAGE ? "page: built here, so sheet, visual and a criterion's pixel check run" : `page: not here — ${NO_PAGE}`);
  lines.push(report.tests ? "criteria: the repository's tests are here, so criteria run works" : "criteria: the repository's tests are not here — criteria list works, criteria run needs a checkout");
  report.pluginRoot = process.env.PLUGIN_ROOT ?? null;
  report.pluginData = process.env.PLUGIN_DATA ?? null;
  lines.push(process.env.PLUGIN_DATA ? `PLUGIN_DATA ${process.env.PLUGIN_DATA} (where what a page loads from an address is kept for the tools, and the hooks keep their memory)` : "PLUGIN_DATA not set: no plugin client started this, so a page's engine and the hooks' memory go to the system's temporary directory");
  try {
    const { engine, source } = await loadEngineFrom();
    report.engine = { from: source.from, version: source.release, wasm: fileURLToPath(source.wasm("wasm-gc")), runtime: fileURLToPath(source.runtime) };
    lines.push(`engine: ${source.from}`);
    report.engine.protocol = engine.exports.protocol_version();
    report.engine.plan = engine.exports.plan_version();
    // a released version is known by its files; the build of a checkout was let through by its ABI
    lines.push(`engine: Protocol ${report.engine.protocol} / Plan ${report.engine.plan}, loaded${source.release ? "" : ` — the ABI this plugin is written against (${lock.abi.protocol} / ${lock.abi.plan})`}`);
    lines.push("ok");
  } catch (error) {
    report.error = error.message;
    lines.push(`engine: cannot load it — ${error.message}`);
    lines.push("not ok");
  }
  if (options.json) console.log(JSON.stringify(report, null, 2));
  else console.log(lines.join("\n"));
  return report.error ? 1 : 0;
}

// the page's tiers as the plugin keeps them (`npm run tiers` writes plugin/lib/tiers.json):
// what a tool reads where the page was never built, and what tests/quality.test.mjs holds
// to the page's own table
async function commandTiers() {
  console.log(JSON.stringify(await loadTiers(), null, 1));
  return 0;
}

// the flow of a change to the engine, around the card in specs/<slug>/card.md (spec.mjs says
// every step); the project is the working directory, and a card other than the one open is
// named with --slug
async function commandSpec(options) {
  const [action = "status", word, slug] = options.positionals;
  const project = process.cwd();
  const named = options.slug ?? (["status", "close", "revise"].includes(action) ? word : null);
  let result;
  if (action === "open") result = await openSpec({ project, slug: slug ?? word ?? options.slug });
  else if (action === "status") result = specStatus({ project, slug: named });
  else if (action === "close") result = await closeSpec({ project, slug: named, summary: options.summary });
  else if (action === "revise") result = await reviseSpec({ project, slug: named, reason: options.reason, criteria: options.criteria, confirmedByUser: options["confirmed-by-user"] === true });
  else if (action === "round" && word === "start") result = await startRound({ project, slug: options.slug, layer: options.layer ?? "R1", direction: options.direction });
  else if (action === "round" && word === "end") result = await endRound({ project, slug: options.slug, gate: options.gate, receipt: options.receipt, worst: options.worst, changed: options.changed, before: options.before, after: options.after, summary: options.summary });
  else throw new Error(`spec takes open <slug>, status, round start, round end, revise or close; not ${options.positionals.join(" ") || "nothing"}`);
  console.log(result.lines.join("\n"));
  return result.code;
}

// what hooks.json runs: one event on stdin, the decision on stdout
async function commandHook(options) {
  if (options.format !== undefined && !["agent-plugins", "claude"].includes(options.format)) throw new Error("--format is agent-plugins or claude");
  return hookMain({ format: options.format ?? "agent-plugins" });
}

// whether the hooks decide in this project, and the switch: specs/.hooks-off, a person's to throw
async function commandHooks(options) {
  const [action = "status"] = options.positionals;
  const project = process.cwd();
  if (action === "off") console.log(setHooks(project, true) ? `the hooks are off for this project (${OFF}); delete the file to switch them on again` : "");
  else if (action === "on") console.log(setHooks(project, false) ? "the hooks are on again for this project" : "the hooks were on already");
  else if (action === "status") console.log(hooksOff(project) ? `the hooks are off for this project (${OFF})` : "the hooks are on for this project");
  else throw new Error("hooks takes status, off or on");
  return 0;
}

async function commandVersion(options) {
  // `a3dfm <the plugin's version>  follows engine <the engine version it binds>`: the plugin's
  // version is the engine version it follows with its own iteration after it, so the engine's is
  // read off it — and said apart, for a plugin release moves with the engine's latest (2026-12-23,
  // the user's rule)
  const self = await identity();
  const plugin = await manifest();
  const follows = `follows engine ${self.engine}`;
  if (options.json) console.log(JSON.stringify({ a3dfm: self.version, plugin, follows: { engine: self.engine, runsOn: [self.engine, ...self.older] } }, null, 2));
  else console.log(`a3dfm ${self.version}${plugin ? `  plugin ${plugin.name} ${plugin.version}` : ""}  ${follows}`);
  return 0;
}
