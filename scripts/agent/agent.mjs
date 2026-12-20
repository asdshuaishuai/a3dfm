// Agent-facing tools for AgentField-min, in the spirit of a closed authoring
// loop: the engine describes its own API, explains every rejected command,
// lints a scene, and lets an agent step through time deterministically.
//
//   node scripts/agent/agent.mjs schema [--json]        API reference (llms.txt style) or JSON
//   node scripts/agent/agent.mjs lint scene.mjs [--tick N] [--readiness] [--stretch-budget N] [--json]
//   node scripts/agent/agent.mjs observe scene.mjs [--tick N] [--json]
//   node scripts/agent/agent.mjs gym reset scene.mjs --session ep.json [--ticks N] [--watch id,id] [--compact]
//   node scripts/agent/agent.mjs gym step --session ep.json --ticks N [--actions '<json>'] [--watch id,id] [--compact]
//   node scripts/agent/agent.mjs rsi scene.mjs --spec spec.json [--target N] [--tick N] [--tier interactive|preview|final] [--json]
//                                        run one controlled improvement; the spec is a JSON file or inline JSON
//   node scripts/agent/agent.mjs sheet scene.mjs --ticks 0,30,60 [--out file.png]
//                                        [--backend webgl2|webgpu] [--session ep.json]
//                                        [--quality final|preview|interactive]
//                                        [--width 768] [--height 480] [--columns 3]; the sheet goes to tmp/sheet.png
//                                        (drawn with the statement of a page tier, final by default)
//   node scripts/agent/agent.mjs diff actual.png reference.png [--out diff.png]
//                                        [--max-mean N] [--min-ssim N] [--min-iou N] [--min-edge-iou N] [--json]
//   node scripts/agent/agent.mjs visual scene.mjs --ref reference.png [--tick N] [--backend webgl2|webgpu]
//                                        [--out frame.png] [--diff-out diff.png]
//                                        [--max-mean N] [--min-ssim N] [--min-iou N] [--min-edge-iou N] [--json]
//   node scripts/agent/agent.mjs repair scene.mjs [--tick N] [--max-rounds N] [--json]
//   node scripts/agent/agent.mjs criteria list [TM|PH|MO|CC] [--status 现有] [--json]
//                                        the criteria of the four baselines (docs/baselines-and-repair-workflow.md)
//   node scripts/agent/agent.mjs criteria run <id|TM|PH|MO|CC|all> [...] [--status 现有] [--browser] [--json]
//                                        the tests and oracles behind them; a pixel criterion needs --browser
//                                        and the verification browser (CDP_URL, DEMO_URL); exit 1 on a failure
//   node scripts/agent/agent.mjs criteria receipt [--out file.json] [--browser]
//                                        what a run of all of them read: commit, tree, environment, every result
//   node scripts/agent/agent.mjs criteria doc
//                                        the four tables the baselines document carries, printed from the register
//
// A scene file default-exports one function of the engine:
//
//   export default (engine) => {
//     engine.reset(7);
//     const orb = engine.spawn({ shape: "orb", position: [0, 0.5, 0] }).lastSpawned;
//     engine.camera([4, 3, 6], [0, 0.5, 0]);
//   };
//
// schema, lint, observe and gym need Node and a release build (`npm run build`)
// and no browser. sheet also needs the demo server and a browser with a DevTools
// port (CDP_URL, DEMO_URL, as for scripts/check/gpu.mjs). The same engine is an
// MCP server (scripts/agent/mcp.mjs); what both share is in scripts/agent/lib.mjs. A gym step applies its
// actions (`[{ method, args }]`) and then advances; every call replays the scene
// and the logged steps from tick 0, so the same session always gives the same
// observation. `--compact` prints the step as engine.observeText() text (what
// changed since the previous step) instead of the full projection, and `observe`
// prints the scene as one compact listing. `rsi` is the improvement loop of
// design doc §11 without a page: the scene is replayed to --tick (default 0),
// then engine.rsi runs the objective spec (target entity id, metrics, hard
// constraints, mutations, budget, acceptance; see `agent.mjs schema`) and the
// answer is printed: what stopped the run, the baseline and the best score, one
// line per candidate. --target overrides spec.target; it needs no browser.
//
// Exit codes: 0 ok, 1 error findings or a failed scene, 2 environment unusable.
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { failures, loadEngine, loadLevers, loadTiers, parse, plain, replay, renderSheet, rsiLines, sceneSource, schemaText, TIERS } from "./lib.mjs";
import { CRITERIA, FAMILIES, select, tables } from "./criteria/registry.mjs";
import { listText, makeReceipt, runCriteria, runText } from "./criteria/run.mjs";
import { autoRepairScene, compareImages, decodePng, encodePng, formatVisualSummary, gateVisual, renderDiffImage } from "./visual.mjs";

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

const commands = { schema: commandSchema, lint: commandLint, observe: commandObserve, gym: commandGym, rsi: commandRsi, sheet: commandSheet, diff: commandDiff, visual: commandVisual, repair: commandRepair, criteria: commandCriteria };

const { command, options } = parse(process.argv.slice(2));
if (!commands[command]) {
  console.error("usage: node scripts/agent/agent.mjs <schema|lint|observe|gym|rsi|sheet|diff|visual|repair|criteria> ... (see the header of this file)");
  process.exit(2);
}
try {
  process.exit(await commands[command](options));
} catch (error) {
  console.error(`error: ${error.message}`);
  process.exit(1);
}
