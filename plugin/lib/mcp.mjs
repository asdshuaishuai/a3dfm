// The engine as an MCP server over stdio: a Node process that runs the headless
// runtime (runtime.js + engine.wasm, no browser) and exposes nine tools. Zero
// dependencies: JSON-RPC 2.0, one message per line.
//
// It is the `mcp` command of the plugin's command line (bin/a3dfm.mjs):
//
//   plugin/bin/a3dfm.mjs mcp [--log session.jsonl]    serve a client on stdin/stdout
//   plugin/bin/a3dfm.mjs mcp --replay session.jsonl    replay a logged session and check its hashes
//   plugin/bin/a3dfm.mjs mcp --tools                   print the tool list and its token estimate
//
// A client finds it through the plugin: one that loads Agent Plugins reads mcp.json
// ("./bin/a3dfm.mjs" with the argument mcp), one of the Claude family reads .mcp.json, and
// any MCP client can be told by hand (`<plugin>` is the plugin's directory: plugin/ in a
// checkout, or a3dfm/ where the zip was unpacked):
//
//   { "mcpServers": { "a3dfm": { "command": "node", "args": ["<plugin>/bin/a3dfm.mjs", "mcp"] } } }
//
// In a checkout it loads the engine from the release build (`npm run build`); anywhere else it
// loads it online the first time it runs, the way a page loads three.js (lib/engine.mjs). The
// tools: applyScene (build or
// edit the scene atomically), observe (the compact delta), inspect (the API by
// topic, worked examples, lint), tx (stage, then commit or rollback), gym (move
// time), rsi (one controlled improvement run of a spec) and sheet (a contact
// sheet; it starts the verification browser and the demo server when they are
// not up) and criteria (the numbered criteria of the four baselines: listed, run,
// or written up as a receipt). `sheet` and a criterion's checks are the checkout's
// (the showcase page, the tests and the oracles): outside a checkout they say so.
//
// Protocol revisions. The server is dual-era (MCP 2026-07-28): a request that
// carries params._meta["io.modelcontextprotocol/protocolVersion"] is served
// statelessly by that revision; server/discover answers before anything else
// and an unknown version answers -32022. A request without it is a 2025-11-25
// (or earlier) client: initialize opens the legacy era for this process, then
// tools/list and tools/call work without _meta. A modern request for another
// revision, a request with neither _meta nor initialize, a method the revision
// does not have, and a tool that is not there are JSON-RPC errors; a tool that
// runs and is refused (by the engine, or by its environment) answers
// isError: true with the diagnostic, which is what a model can repair from.
//
// --log writes one JSON object per tool call (arguments, code, tick, staged,
// the three hashes) to a new file: an existing one is refused. --replay feeds
// the logged calls that change something into a fresh engine and fails on the
// first call whose answer differs.
//
// Exit codes: 0 ok (or replay identical), 1 a failed replay, 2 bad usage, a
// log that exists or a log that cannot be read.
import { spawn } from "node:child_process";
import { createWriteStream } from "node:fs";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, isAbsolute } from "node:path";
import { createInterface } from "node:readline";
import { fileURLToPath } from "node:url";
import { setTimeout as sleep } from "node:timers/promises";
import { CDP_URL, DEMO_URL, EXTRA_TOPICS, HAS_PAGE, NO_PAGE, TOPICS, answering, identity, indexText, loadEngine, loadLevers, loadTiers, renderSheet, rsiLines, topicText } from "./lib.mjs";
import { CRITERIA, byId, select } from "./criteria/registry.mjs";
import { listText, makeReceipt, runCriteria, runText } from "./criteria/run.mjs";
import { autoRepairScene, compareImages, composeSideBySide, decodePng, encodePng, formatVisualSummary, gateVisual, renderDiffImage, resizeImage } from "./visual.mjs";
import { closeSpec, endRound, openSpec, reviseSpec, specStatus, startRound } from "./spec.mjs";

const MODERN = "2026-07-28";
const LEGACY = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"];
const SUPPORTED = [MODERN, ...LEGACY];
const VERSION_KEY = "io.modelcontextprotocol/protocolVersion";
const ROOT = new URL("../../", import.meta.url);
// what the server calls itself: the checkout's version, or on its own the release it was
// published with: the release of the engine it is bound to (engine.json)
const self = await identity();
const SERVER = { name: "a3dfm", version: self.release ?? self.version };
const MAX_TICK = 5_184_000;
const INSTRUCTIONS = "You author deterministic 3D scenes in AgentField-min. Loop: inspect() to see the topics, inspect({ topic }) for the ones you need, then send the whole scene in one applyScene call (ops are { method, args }), read its answer (the delta and what each op created), then inspect({ topic: \"lint\" }). Motion is time structure: a track bound to an entity and sampled at a tick, stepped with gym; never an edit per tick. A rejected op changes nothing and its diagnostic names the parameter and the range. sheet is slow: use it to check framing and light, not after every edit. When a goal can be stated as metrics (frame a subject, bring a material to given values), rsi searches for you: write the spec instead of looping by hand.";

class RpcError extends Error {
  constructor(code, message, data) {
    super(message);
    this.code = code;
    this.data = data;
  }
}

// a tool that cannot even start, because its arguments are wrong. The engine
// refusing a command is not this: that is a result with isError true.
class ToolError extends Error {}

const op = { type: "object", properties: { method: { type: "string" }, args: { type: "array" } }, required: ["method"] };

// the whole list stays within 1,200 tokens (bytes / 4): the reference itself is
// reached through inspect(topic), never spelled out here
const TOOL_LIST = [
  { name: "applyScene", description: "Build or edit the scene atomically. Each op is { method, args }: an engine command and its arguments as inspect(topic) documents them. mode replace (default) resets first and starts at tick 0; patch edits the current scene. The first rejected op rolls everything back and is named. The answer is the observation delta plus what each op created; canonical: true adds the SHA-256 digests of a receipt.", inputSchema: { type: "object", properties: { ops: { type: "array", items: op }, mode: { type: "string", enum: ["replace", "patch"] }, seed: { type: "integer" }, canonical: { type: "boolean" } }, required: ["ops"] } },
  { name: "observe", description: "The scene as a delta since the previous observe: changed entities and fields at four decimals, camera, light, environment, hashes, tick. all: true lists everything. mesh: a mesh id lists its vertex positions, for skin weights. Changes nothing.", inputSchema: { type: "object", properties: { all: { type: "boolean" }, mesh: { type: "integer" } }, additionalProperties: false } },
  { name: "inspect", description: "Progressive disclosure. No topic: what there is to ask. One topic: that part of the API (keys, ranges, rules); read it before guessing a parameter. examples: worked scenes and repairs. lint: framing and physics findings of the scene.", inputSchema: { type: "object", properties: { topic: { type: "string" } }, additionalProperties: false } },
  { name: "tx", description: "Stage before publishing: begin, then applyScene calls (they join the open revision; observe shows the staged scene), then commit or rollback. A rejected batch rolls the whole open revision back.", inputSchema: { type: "object", properties: { action: { type: "string", enum: ["begin", "commit", "rollback"] } }, required: ["action"] } },
  { name: "gym", description: "Move time: step advances ticks (negative seeks back) and reports what moved; reset empties the scene at tick 0. Motion comes from tracks, never from moving entities per tick.", inputSchema: { type: "object", properties: { action: { type: "string", enum: ["step", "reset"] }, ticks: { type: "integer" }, seed: { type: "integer" } }, required: ["action"] } },
  { name: "rsi", description: "One controlled improvement run. Pass spec (target, metrics, mutations, budget, acceptance; see inspect({ topic: \"authoring\" })) or autoRepair: true to fix framing and physics findings automatically on staged revisions.", inputSchema: { type: "object", properties: { spec: { type: "object" }, autoRepair: { type: "boolean" }, maxRounds: { type: "integer" } }, additionalProperties: false } },
  { name: "sheet", description: "Contact sheet at the given ticks (default: now) on the verification browser. Slow: seconds a frame. Optional ref PNG runs pixel comparison (PSNR, SSIM, silhouette/edge IoU, edge density, tone distribution), gate checks, and a side-by-side render|reference image. Drawn with a page tier's statement (quality; final by default), which the answer names.", inputSchema: { type: "object", properties: { ticks: { type: "array", items: { type: "integer" } }, out: { type: "string" }, image: { type: "boolean" }, backend: { type: "string", enum: ["webgl2", "webgpu"] }, quality: { type: "string", enum: ["final", "preview", "interactive"] }, ref: { type: "string" }, sideBySide: { type: "string" }, diffOut: { type: "string" }, gate: { type: "object" } }, additionalProperties: false } },
  { name: "spec", description: "The spec card and rounds of a change to the engine (baselines doc section 4): open, status, round start and end (a pass carries a criteria receipt), revise, close. project is the repository; the hooks read the same card.", inputSchema: { type: "object", properties: { action: { type: "string", enum: ["open", "status", "start", "end", "revise", "close"] }, project: { type: "string" }, slug: { type: "string" }, options: { type: "object", description: "layer, direction, gate, receipt, worst, changed, before, after, reason, criteria, confirmedByUser, summary" } }, required: ["project"], additionalProperties: false } },
  { name: "criteria", description: "The numbered criteria of the four baselines: TM time structure, PH physics, MO motion, CC contact and collision. list: ids and states, by ids, prefix or status. run: the tests and oracles behind them, each pass, fail, todo (red on purpose) or absent; a pixel criterion needs the verification browser. receipt: all of them with the commit, the tree and the environment.", inputSchema: { type: "object", properties: { action: { type: "string", enum: ["list", "run", "receipt"] }, ids: { type: "array", items: { type: "string" } }, prefix: { type: "string" }, status: { type: "string" } }, additionalProperties: false } },
];

const MUTATING = new Set(["applyScene", "tx", "gym", "rsi"]);
const MESH_LISTED = 512;

export { INSTRUCTIONS, TOOL_LIST, TOOLS };
const COMPARED = ["ok", "code", "failedOp", "tick", "staged", "stateHash", "planHash", "installHash", "canonical"];

export function createSession(record) {
  return { engine: loadEngine(), legacy: null, tx: null, history: [], seq: 0, record };
}

function integer(value, name) {
  if (!Number.isInteger(value)) throw new ToolError(`${name} must be an integer; got ${JSON.stringify(value) ?? "nothing"}`);
  return value;
}

// the compact delta with the plan of the current revision on record first, so
// its sync line stays silent: nothing is rendered in this process
function delta(engine, all = false) {
  engine.renderPlan();
  return engine.observeText(all ? { all: true } : {});
}

// the hashes and the tick without touching the compact observation's baseline
function snapshot(engine) {
  const active = engine.observeActive();
  const plan = engine.renderPlan();
  return { tick: active.tick, staged: active.staged, stateHash: active.stateHashHex, planHash: plan.hashHex, installHash: plan.installHashHex };
}

function createdText(created) {
  if (!created.length) return "";
  const resource = (method) => (method === "buildMesh" || method === "uploadMesh" ? "mesh " : ["uploadTexture", "uploadProceduralTexture", "paint", "bakeTexture"].includes(method) ? "texture " : "e");
  return `\ncreated: ${created.map((entry) => `${resource(entry.method)}${entry.id}(op ${entry.op})`).join(" ")}`;
}

// one batch, inside or outside an open revision. The text is the observation
// delta of what it did; a refused batch is a result with isError true.
function batchOutcome(session, engine, call, config) {
  const batch = engine[call.method](config);
  if (batch.code === 0) {
    if (batch.joined) session.tx.calls.push(call);
    else session.history.push(call);
  } else if (batch.joined) {
    // the engine rolled the whole revision back, so nothing is staged any more
    session.tx = null;
  }
  const tail = batch.joined && batch.code === 0
    ? "\nrevision still open: tx commit publishes it, tx rollback discards it"
    : batch.joined ? "\nthe whole open revision was rolled back" : "";
  const structured = {
    code: batch.code,
    joined: batch.joined,
    failedOp: batch.failedOp,
    failedMethod: batch.failedMethod,
    error: batch.error ?? null,
    created: batch.created,
    diagnostics: batch.diagnostics,
    // the digests without the time they took, so a replay can compare them
    canonical: batch.canonical ? { version: batch.canonical.version, staged: batch.canonical.staged, tick: batch.canonical.tick, code: batch.canonical.code, world: batch.canonical.worldSha256, install: batch.canonical.installSha256, plan: batch.canonical.planSha256 } : null,
  };
  // a plan that did not render leaves a digest over the header only: the line says so
  const canonicalText = structured.canonical ? `\ncanonical sha256: world ${structured.canonical.world} install ${structured.canonical.install} plan ${structured.canonical.plan}${structured.canonical.code < 0 ? " (the plan did not render: code " + structured.canonical.code + ", its digest covers the header only)" : ""}` : "";
  return { text: delta(engine).text + createdText(batch.created) + canonicalText + tail, structured, failed: batch.code < 0 };
}

function diagnosticLines(diagnostics) {
  return diagnostics.map((item) => `  ${item.code} ${item.command}${item.op !== undefined ? ` (op ${item.op})` : ""}: ${item.message}`).join("\n");
}

const TOOLS = {
  async applyScene(session, args) {
    if (!Array.isArray(args.ops)) throw new ToolError("ops must be an array of { method, args }");
    const mode = args.mode ?? "replace";
    if (mode !== "replace" && mode !== "patch") throw new ToolError(`mode must be replace or patch; got ${JSON.stringify(mode)}`);
    if (args.seed !== undefined) integer(args.seed, "seed");
    const config = { ops: args.ops };
    if (args.seed !== undefined) config.seed = args.seed;
    if (args.canonical !== undefined && typeof args.canonical !== "boolean") throw new ToolError("canonical must be a boolean");
    if (args.canonical) config.canonical = true;
    const engine = await session.engine;
    return batchOutcome(session, engine, { method: mode === "replace" ? "applyScene" : "patchScene", args: [config] }, config);
  },

  async observe(session, args) {
    if (args.mesh !== undefined) {
      const id = integer(args.mesh, "mesh");
      const engine = await session.engine;
      const mesh = engine.installManifest().meshes.find((item) => item.id === id);
      if (!mesh) throw new ToolError(`mesh ${id} is not in the scene: the manifest lists the meshes an entity draws, so spawnMesh it first`);
      // the positions only (eight floats per vertex in the manifest), capped: a skin is bound to a small mesh
      const vertices = [];
      const bounds = [Infinity, Infinity, Infinity, -Infinity, -Infinity, -Infinity];
      for (let index = 0; index < mesh.vertexCount; index += 1) {
        const at = index * 8;
        for (let axis = 0; axis < 3; axis += 1) {
          bounds[axis] = Math.min(bounds[axis], mesh.vertices[at + axis]);
          bounds[axis + 3] = Math.max(bounds[axis + 3], mesh.vertices[at + axis]);
        }
        if (index < MESH_LISTED) vertices.push([0, 1, 2].map((axis) => +mesh.vertices[at + axis].toFixed(4)));
      }
      const listed = vertices.length;
      const lines = [`mesh ${id}: ${mesh.vertexCount} vertices, ${mesh.indexCount} indices, bounds ${bounds.map((value) => +value.toFixed(4)).join(" ")}, skin ${mesh.bones ? `bound to bones ${mesh.bones.join(" ")}` : "none"}`];
      vertices.forEach((vertex, index) => lines.push(`v${index} ${vertex.join(" ")}`));
      if (mesh.vertexCount > listed) lines.push(`... ${mesh.vertexCount - listed} more`);
      return { text: lines.join("\n"), structured: { code: 0, mesh: { id, vertexCount: mesh.vertexCount, indexCount: mesh.indexCount, bounds, vertices, bones: mesh.bones } }, failed: false };
    }
    const engine = await session.engine;
    const result = delta(engine, args.all === true);
    const structured = { code: result.lastError, diagnostics: result.diagnostics, changed: result.changed, added: result.added, removed: result.removed, unchanged: result.unchanged };
    return { text: result.text, structured, failed: false };
  },

  async inspect(session, args) {
    if (args.topic !== undefined && typeof args.topic !== "string") throw new ToolError("topic must be a string");
    const engine = await session.engine;
    if (args.topic === "lint") {
      const lint = engine.lint();
      const raw = engine.checkPhysics();
      const physics = Array.isArray(raw) ? raw : (raw?.findings ?? []);
      const lines = [`lint tick=${engine.tick()} entities=${lint.entities} inView=${lint.inView} coverage=${(100 * lint.coverage).toFixed(1)}%`];
      for (const finding of lint.findings) lines.push(`${finding.severity} ${finding.code} ${finding.message}${finding.entities?.length ? ` [${finding.entities.join(", ")}]` : ""}`);
      for (const finding of physics) lines.push(`physics ${JSON.stringify(finding)}`);
      return { text: lines.join("\n"), structured: { code: 0, lint, physics }, failed: false };
    }
    if (args.topic === undefined) {
      const topics = [...TOPICS, ...EXTRA_TOPICS].map((topic) => topic.name);
      return { text: indexText(engine.apiSchema()), structured: { code: 0, topics }, failed: false };
    }
    const text = topicText(engine.apiSchema(), engine.diagnosticCodes(), args.topic, engine.fieldOpcodes?.(), await loadLevers(), await loadTiers());
    if (text === undefined) throw new ToolError(`unknown topic "${args.topic}"; inspect() lists them`);
    return { text, structured: { code: 0, topic: args.topic }, failed: false };
  },

  async tx(session, args) {
    if (!["begin", "commit", "rollback"].includes(args.action)) throw new ToolError("action must be begin, commit or rollback");
    const engine = await session.engine;
    let note;
    if (args.action === "begin") {
      if (session.tx) throw new ToolError("a revision is already open: tx commit or tx rollback first");
      const code = engine.beginRevision();
      if (code !== 0) throw new ToolError(`beginRevision answered ${code}`);
      session.tx = { calls: [] };
      note = "revision open: applyScene calls join it until tx commit or tx rollback";
    } else if (!session.tx) {
      throw new ToolError("no revision is open: tx begin first");
    } else if (args.action === "commit") {
      const published = engine.commitRevision();
      if (typeof published !== "object") throw new ToolError(`commitRevision answered ${published}; the revision stays open`);
      session.history.push({ method: "beginRevision", args: [] }, ...session.tx.calls, { method: "commitRevision", args: [] });
      session.tx = null;
      note = "committed";
    } else {
      const code = engine.rollbackRevision();
      if (code !== 0) throw new ToolError(`rollbackRevision answered ${code}; the revision stays open`);
      session.tx = null;
      note = "rolled back";
    }
    const result = delta(engine);
    return { text: `${result.text}\n${note}`, structured: { code: 0, diagnostics: result.diagnostics }, failed: false };
  },

  async gym(session, args) {
    if (!["step", "reset"].includes(args.action)) throw new ToolError("action must be step or reset");
    const engine = await session.engine;
    if (args.action === "reset") {
      const seed = args.seed === undefined ? 1 : integer(args.seed, "seed");
      const result = engine.reset(seed);
      if (result.lastError < 0) return { text: `error reset (code ${result.lastError})\n${diagnosticLines(result.diagnostics)}`, structured: { code: result.lastError, diagnostics: result.diagnostics }, failed: true };
      session.history.push({ method: "reset", args: [seed] });
      const observed = delta(engine, true);
      return { text: `${observed.text}\nreset: empty scene at tick 0 (seed ${seed})`, structured: { code: 0, diagnostics: observed.diagnostics }, failed: false };
    }
    const ticks = args.ticks === undefined ? 0 : integer(args.ticks, "ticks");
    const target = engine.tick() + ticks;
    if (target < 0 || target > MAX_TICK) throw new ToolError(`tick ${target} is outside 0..${MAX_TICK}`);
    try {
      engine.renderAt(target);
    } catch (error) {
      // state time (colliding particles, a field that carries) is stepped by what
      // the budget affords a call: the rest of the jump is warmed in slices, and
      // the session keeps them, so a sheet replays the same road
      if (!/AF206/.test(String(error.message))) {
        return { text: `error gym step to tick ${target}: ${error.message}`, structured: { code: -8 }, failed: true };
      }
      let reached = false;
      for (;;) {
        const warmed = engine.warmSimulation(target);
        session.history.push({ method: "warmSimulation", args: [target] });
        if (warmed.code !== 0) break;
        if (warmed.done) { reached = true; break; }
      }
      if (!reached) return { text: `error gym step to tick ${target}: ${error.message}`, structured: { code: -8 }, failed: true };
      try {
        engine.renderAt(target);
      } catch (again) {
        return { text: `error gym step to tick ${target}: ${again.message}`, structured: { code: -8 }, failed: true };
      }
    }
    session.history.push({ method: "renderAt", args: [target] });
    const result = delta(engine);
    return { text: `${result.text}\ntick ${target}`, structured: { code: 0, diagnostics: result.diagnostics }, failed: false };
  },

  // one improvement run. The scene it leaves is the engine's own work, so the
  // run itself is what the session replays, with the spec it was given
  async rsi(session, args) {
    if (session.tx) throw new ToolError("a revision is open: tx commit or tx rollback first, a run owns its revisions");
    const engine = await session.engine;
    if (args.autoRepair === true) {
      const maxRounds = args.maxRounds === undefined ? 4 : integer(args.maxRounds, "maxRounds");
      const result = autoRepairScene(engine, { maxRounds });
      for (const step of result.applied) {
        for (const op of step.ops) session.history.push(op);
      }
      const lines = [`autoRepair: ${result.rounds} step(s), issues ${result.before.totalIssues} -> ${result.after.totalIssues} (lintErrors ${result.before.lintErrors} -> ${result.after.lintErrors}, physics ${result.before.physicsCount} -> ${result.after.physicsCount})`];
      for (const step of result.applied) lines.push(`round ${step.round}: ${step.reason}`);
      return { text: lines.join("\n"), structured: { code: 0, ...result }, failed: false };
    }
    const spec = args.spec;
    if (!spec || typeof spec !== "object" || Array.isArray(spec)) throw new ToolError("spec must be the objective spec, an object: target, metrics and mutations, with hard, budget and acceptance as needed; or pass autoRepair: true");
    const result = engine.rsi(spec);
    const structured = { code: result.code, stopped: result.stopped, candidates: result.candidates, accepted: result.accepted, rounds: result.rounds, baseline: result.baseline, best: result.best, history: result.history, diagnostics: result.diagnostics, ms: result.ms };
    if (result.code < 0) return { text: rsiLines(result).join("\n"), structured, failed: true };
    session.history.push({ method: "rsi", args: [spec] });
    return { text: rsiLines(result).join("\n"), structured, failed: false };
  },

  // the session replayed in the demo page: the published calls, then the open
  // revision with its own. Each sheet goes to its own file unless `out` names one.
  async sheet(session, args) {
    const engine = await session.engine;
    const ticks = args.ticks === undefined ? [engine.tick()] : args.ticks;
    if (!Array.isArray(ticks) || ticks.some((tick) => !Number.isInteger(tick))) throw new ToolError("ticks must be an array of integers");
    if (!ticks.length) throw new ToolError("ticks needs at least one tick");
    if (args.out !== undefined && typeof args.out !== "string") throw new ToolError("out must be a file name");
    // under tmp/ unless a file is named, so the working directory stays clean
    const out = args.out ?? `tmp/sheet-${session.seq + 1}.png`;
    const backend = args.backend ?? "webgl2";
    if (!["webgl2", "webgpu"].includes(backend)) throw new ToolError("backend must be webgl2 or webgpu");
    const quality = args.quality ?? "final";
    if (!["final", "preview", "interactive"].includes(quality)) throw new ToolError("quality must be final, preview or interactive");
    const actions = [...session.history, ...(session.tx ? [{ method: "beginRevision", args: [] }, ...session.tx.calls] : [])];
    const config = { source: "return (engine) => {}", steps: [{ ticks: 0, actions }], ticks: [...new Set(ticks)].sort((left, right) => left - right), backend, quality, width: 768, height: 480, columns: Math.min(3, new Set(ticks).size), grid: false, exact: true };
    const started = performance.now();
    const server = await ensureDemoServer();
    const browser = await ensureBrowser();
    const frame = await renderSheet(config);
    const png = Buffer.from(frame.png.split(",")[1], "base64");
    await mkdir(dirname(out), { recursive: true });
    await writeFile(out, png);
    const lines = [`sheet ${out} (${server}, ${browser}, ${Math.round(performance.now() - started)} ms)`];
    lines.push(`quality ${frame.quality.tier}: internal resolution ${frame.quality.scale}, temporalUp ${frame.quality.temporalUp}`);
    for (const item of frame.frames) lines.push(`tick ${item.tick}: ${item.lint.entities} entities, ${item.lint.inView} in view, coverage ${(100 * item.lint.coverage).toFixed(0)}%, history ${item.history}${item.lint.findings.length ? ` ${item.lint.findings.map((finding) => finding.code).join(" ")}` : ""}`);
    for (const entry of frame.diagnostics) for (const item of entry.diagnostics) lines.push(`${item.severity} ${item.code} ${entry.method}: ${item.message}`);
    if (frame.gpuErrors.length) lines.push(`WebGPU errors: ${frame.gpuErrors.join(" | ")}`);
    let visual = null;
    let failed = false;
    if (args.ref !== undefined) {
      if (typeof args.ref !== "string") throw new ToolError("ref must be a PNG file path");
      const actualImg = decodePng(png);
      const refImg = decodePng(await readFile(args.ref));
      if (args.sideBySide !== undefined && typeof args.sideBySide !== "string") throw new ToolError("sideBySide must be a PNG file path");
      const refForCompare = typeof args.sideBySide === "string" ? resizeImage(refImg, actualImg.width, actualImg.height) : refImg;
      if (typeof args.sideBySide === "string") await writeFile(args.sideBySide, encodePng(composeSideBySide(actualImg, refForCompare)));
      const metrics = compareImages(actualImg, refForCompare);
      const gate = args.gate && typeof args.gate === "object" ? gateVisual(metrics, args.gate) : null;
      if (typeof args.diffOut === "string") await writeFile(args.diffOut, encodePng(renderDiffImage(actualImg, refForCompare)));
      lines.push(formatVisualSummary(metrics, gate));
      visual = { ...metrics, psnr: Number.isFinite(metrics.psnr) ? metrics.psnr : null, gate };
      if (gate && !gate.pass) failed = true;
    }
    return {
      text: lines.join("\n"),
      structured: { code: failed ? -1 : 0, out, ticks: frame.frames.map((item) => item.tick), lint: frame.frames.map((item) => item.lint), gpuErrors: frame.gpuErrors, ...(visual ? { visual } : {}) },
      failed,
      image: args.image === true ? { type: "image", data: png.toString("base64"), mimeType: "image/png" } : undefined,
    };
  },
  // the criteria of the four baselines by ids, by family prefix or by state: listed,
  // run, or run in full and written up as a receipt; nothing here changes the scene
  async criteria(session, args) {
    const action = args.action ?? "list";
    if (!["list", "run", "receipt"].includes(action)) throw new ToolError("action is list, run or receipt");
    const ids = args.ids === undefined ? [] : args.ids;
    if (!Array.isArray(ids) || ids.some((id) => typeof id !== "string")) throw new ToolError("ids is an array of criterion ids");
    for (const id of ids) if (!byId(id)) throw new ToolError(`there is no criterion ${id}`);
    for (const key of ["prefix", "status"]) if (args[key] !== undefined && typeof args[key] !== "string") throw new ToolError(`${key} is a string`);
    const chosen = select({ ids, prefix: args.prefix, status: args.status, all: action === "receipt" });
    const selection = CRITERIA.filter((criterion) => chosen.includes(criterion));
    if (action === "list") return { text: listText(selection), structured: { action, listed: selection.length }, failed: false };
    if (!selection.length) throw new ToolError("name criteria by ids, by a family prefix (TM, PH, MO, CC) or by status");
    const outcome = await runCriteria(selection, { browser: Boolean(process.env.CDP_URL) });
    if (action === "receipt") {
      const receipt = await makeReceipt(outcome);
      return { text: JSON.stringify(receipt, null, 1), structured: receipt, failed: outcome.summary.fail > 0 };
    }
    return {
      text: runText(outcome),
      structured: { action, summary: outcome.summary, results: outcome.results.map(({ id, result, ms, reason }) => ({ id, result, ms: Math.round(ms), ...(reason ? { reason } : {}) })) },
      failed: outcome.summary.fail > 0,
    };
  },

  // the spec card and the rounds of a change to the engine (spec.mjs): the same as
  // `a3dfm spec`, with the repository named, for a server's working directory is the
  // plugin's and not the project's
  async spec(session, args) {
    const action = args.action ?? "status";
    if (!["open", "status", "start", "end", "revise", "close"].includes(action)) throw new ToolError("action is open, status, start, end, revise or close");
    if (typeof args.project !== "string" || !isAbsolute(args.project)) throw new ToolError("project is the repository's directory, an absolute path (the server's working directory is the plugin's, so a relative one would not reach it)");
    const project = args.project;
    if (args.slug !== undefined && typeof args.slug !== "string") throw new ToolError("slug is a string");
    const slug = args.slug ?? null;
    const options = args.options ?? {};
    if (typeof options !== "object" || Array.isArray(options)) throw new ToolError("options is an object");
    const result = await (({
      open: () => openSpec({ project, slug: slug ?? options.slug }),
      status: () => Promise.resolve(specStatus({ project, slug })),
      close: () => closeSpec({ project, slug, summary: options.summary }),
      revise: () => reviseSpec({ project, slug, reason: options.reason, criteria: options.criteria, confirmedByUser: options.confirmedByUser === true }),
    })[action]?.() ?? (action === "start"
      ? startRound({ project, slug, layer: options.layer ?? "R1", direction: options.direction })
      : endRound({ project, slug, gate: options.gate, receipt: options.receipt, worst: options.worst, changed: options.changed, before: options.before, after: options.after, summary: options.summary })));
    return { text: result.lines.join("\n"), structured: { action, code: result.code, lines: result.lines }, failed: result.code !== 0 };
  },
};

// what this process started itself is stopped again when it ends
const owned = [];
let startedBrowser = false;

async function ensureDemoServer() {
  if (!HAS_PAGE) throw new ToolError(NO_PAGE);
  if (await answering(DEMO_URL)) return "demo server running";
  const child = spawn(process.execPath, [fileURLToPath(new URL("scripts/dev/serve.mjs", ROOT))], { detached: true, stdio: "ignore" });
  child.unref();
  owned.push(() => child.kill());
  for (let attempt = 0; attempt < 50 && !(await answering(DEMO_URL)); attempt += 1) await sleep(100);
  if (!(await answering(DEMO_URL))) throw new ToolError(`the demo server did not come up at ${DEMO_URL} (node scripts/dev/serve.mjs)`);
  return "demo server started";
}

async function ensureBrowser() {
  if (await answering(`${CDP_URL}/json/version`)) return "browser running";
  const launched = await new Promise((resolve) => {
    const child = spawn(process.execPath, [fileURLToPath(new URL("scripts/check/browser.mjs", ROOT)), "software"], { stdio: ["ignore", "pipe", "pipe"] });
    let output = "";
    child.stdout.on("data", (chunk) => { output += chunk; });
    child.stderr.on("data", (chunk) => { output += chunk; });
    child.on("exit", (code) => resolve({ code, output }));
  });
  if (launched.code !== 0) throw new ToolError(`the verification browser did not start: ${launched.output.trim()}`);
  startedBrowser = true;
  return "browser started";
}

function shutdown() {
  for (const stop of owned) stop();
  if (startedBrowser) {
    // the launcher detaches the browser, so only its own --stop finds it again
    const child = spawn(process.execPath, [fileURLToPath(new URL("scripts/check/browser.mjs", ROOT)), "software", "--stop"], { stdio: "ignore" });
    child.on("exit", () => process.exit(0));
  }
}

function toolResult(call, era) {
  const structured = era === "2024-11-05" || era === "2025-03-26" ? {} : { structuredContent: call.structured };
  return { content: call.content, isError: call.isError, ...structured };
}

// runs one tool. Everything a tool throws is reported inside the result, since
// a model can act on it; only an unknown tool or unusable arguments are a
// JSON-RPC error, raised before this is called.
export async function callTool(session, params, era) {
  const name = params?.name;
  if (typeof name !== "string" || !TOOLS[name]) throw new RpcError(-32602, `Unknown tool: ${String(name)}`);
  const args = params.arguments;
  if (args !== undefined && (args === null || typeof args !== "object" || Array.isArray(args))) throw new RpcError(-32602, "Invalid arguments: an object holding the tool's parameters");
  const started = performance.now();
  let outcome;
  try {
    const value = await TOOLS[name](session, args ?? {});
    outcome = { ...value, ok: !value.failed };
  } catch (error) {
    // what a tool throws is why it could not start; what it answers with
    // failed: true is the engine refusing a command, and carries its own text
    outcome = { ok: false, thrown: true, error: error instanceof ToolError ? error.message : `${error.name}: ${error.message}` };
  }
  const engine = await session.engine;
  const state = snapshot(engine);
  session.seq += 1;
  const entry = { seq: session.seq, tool: name, args: args ?? {}, ok: outcome.ok, code: outcome.structured?.code ?? null, failedOp: outcome.structured?.failedOp ?? null, canonical: outcome.structured?.canonical ?? null, ...state, ms: Math.round(performance.now() - started) };
  session.record?.(entry);
  const structured = { ...outcome.structured, tick: state.tick, staged: state.staged, stateHash: state.stateHash, planHash: state.planHash, installHash: state.installHash };
  if (outcome.thrown) structured.error = outcome.error;
  const content = [];
  if (outcome.image) content.push(outcome.image);
  content.push({ type: "text", text: outcome.thrown ? `error ${name}: ${outcome.error}` : outcome.text });
  return toolResult({ content, isError: !outcome.ok, structured }, era);
}

// one request or notification: the result, null for a notification, or an
// RpcError. The era is decided per request.
async function handle(session, message) {
  if (message === null || typeof message !== "object" || Array.isArray(message)) throw new RpcError(-32600, "Invalid Request: one JSON-RPC object per line, batches included");
  const { id, method, params } = message;
  if (method !== undefined && typeof method !== "string") throw new RpcError(-32600, "Invalid Request: method must be a string");
  if (params !== undefined && (params === null || typeof params !== "object" || Array.isArray(params))) throw new RpcError(-32602, "Invalid params: an object");
  if (method === undefined) return null;
  const version = params?._meta?.[VERSION_KEY];
  if (version !== undefined && typeof version !== "string") throw new RpcError(-32602, `Invalid params: _meta["${VERSION_KEY}"] must be a string`);
  if (typeof version === "string" && version !== MODERN) {
    throw new RpcError(-32022, "Unsupported protocol version", { supported: SUPPORTED, requested: version });
  }
  const meta = { _meta: { "io.modelcontextprotocol/serverInfo": SERVER } };
  if (typeof version === "string") {
    if (method === "ping") return { resultType: "complete", ...meta };
    if (method === "server/discover") return { resultType: "complete", supportedVersions: SUPPORTED, capabilities: { tools: {} }, ...meta, instructions: INSTRUCTIONS };
    if (method === "tools/list") return { resultType: "complete", tools: TOOL_LIST, ...meta };
    if (method === "tools/call") return { resultType: "complete", ...(await callTool(session, params, MODERN)), ...meta };
    if (method.startsWith("notifications/")) return null;
    if (method === "initialize") throw new RpcError(-32601, `Method not found: initialize (${MODERN} has no handshake: call the tools directly)`);
    throw new RpcError(-32601, `Method not found: ${method}`);
  }
  if (method === "initialize") {
    // the handshake only speaks for legacy revisions; an unknown version is
    // answered with the latest legacy one there is
    const requested = params?.protocolVersion;
    const chosen = LEGACY.includes(requested) ? requested : LEGACY[0];
    session.legacy = chosen;
    return { protocolVersion: chosen, capabilities: { tools: {} }, serverInfo: SERVER, instructions: INSTRUCTIONS };
  }
  if (method === "ping") return {};
  if (method.startsWith("notifications/")) return null;
  if (!session.legacy) {
    // not a modern error: a dual-era client probing for one falls back to initialize
    if (method === "server/discover") throw new RpcError(-32601, "Method not found: server/discover");
    if (method === "tools/list" || method === "tools/call") {
      throw new RpcError(-32002, `Server not initialized: a ${LEGACY[0]} client sends initialize first; a ${MODERN} client sends params._meta["${VERSION_KEY}"] on every request`);
    }
    throw new RpcError(-32601, `Method not found: ${method}`);
  }
  if (method === "tools/list") return { tools: TOOL_LIST };
  if (method === "tools/call") return callTool(session, params, session.legacy);
  throw new RpcError(-32601, `Method not found: ${method}`);
}

const errorObject = (error) => (error instanceof RpcError
  ? { code: error.code, message: error.message, ...(error.data ? { data: error.data } : {}) }
  : { code: -32603, message: `Internal error: ${error.message}` });

// one file is one session: an existing log is never appended to or replaced
async function openLog(path) {
  const log = createWriteStream(path, { flags: "wx" });
  await new Promise((resolve, reject) => {
    log.once("ready", resolve);
    log.once("error", reject);
  });
  return log;
}

// the stdio server: stdout carries nothing but responses, in the order the
// requests came, one at a time so the engine sees them in that order
async function serve(log) {
  const session = createSession(log ? (entry) => log.write(JSON.stringify(entry) + "\n") : undefined);
  const write = (message) => new Promise((resolve, reject) => {
    process.stdout.write(`${JSON.stringify(message)}\n`, (error) => (error ? reject(error) : resolve()));
  });
  process.on("SIGINT", () => { shutdown(); process.exit(0); });
  process.on("SIGTERM", () => { shutdown(); process.exit(0); });
  process.stdout.on("error", (error) => { if (error.code === "EPIPE") process.exit(0); });
  const lines = createInterface({ input: process.stdin, crlfDelay: Infinity });
  try {
    for await (const line of lines) {
      if (!line.trim()) continue;
      let request;
      try {
        request = JSON.parse(line);
      } catch {
        await write({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error: each line is one JSON-RPC message" } });
        continue;
      }
      const object = request !== null && typeof request === "object" && !Array.isArray(request);
      if (!object) {
        // null, a number, a string or a batch: there is no id to answer
        await write({ jsonrpc: "2.0", id: null, error: { code: -32600, message: "Invalid Request: one JSON-RPC object per line, batches included" } });
        continue;
      }
      const id = request.id;
      if (id === undefined) {
        // a notification, or a response to a request this server never sends
        try {
          await handle(session, request);
        } catch {
          // a broken notification is dropped: there is no id to answer
        }
        continue;
      }
      try {
        const result = await handle(session, request);
        if (result !== null) await write({ jsonrpc: "2.0", id: id === null || typeof id === "string" || typeof id === "number" ? id : null, result });
      } catch (error) {
        if (!(error instanceof RpcError)) console.error(`internal: ${error.stack ?? error.message}`);
        await write({ jsonrpc: "2.0", id: id === null || typeof id === "string" || typeof id === "number" ? id : null, error: errorObject(error) });
      }
    }
  } finally {
    if (log) await new Promise((resolve) => log.end(resolve));
    shutdown();
  }
}

// --replay: every logged call that changes something, into a fresh engine; the
// first call whose answer differs from the log ends it
async function replay(path) {
  const session = createSession();
  const entries = (await readFile(path, "utf8")).split("\n").filter((line) => line.trim()).map((line) => JSON.parse(line));
  const changing = entries.filter((entry) => MUTATING.has(entry.tool));
  for (const entry of changing) {
    const call = await callTool(session, { name: entry.tool, arguments: entry.args }, MODERN);
    const actual = { ok: !call.isError };
    for (const key of COMPARED.slice(1)) actual[key] = call.structuredContent[key] ?? null;
    const differs = COMPARED.filter((key) => JSON.stringify(actual[key]) !== JSON.stringify(entry[key]));
    if (differs.length) {
      console.log(`${path}: call ${entry.seq} (${entry.tool}) answers differently after replay`);
      for (const key of differs) console.log(`  ${key}: logged ${JSON.stringify(entry[key])}, replayed ${JSON.stringify(actual[key])}`);
      return 1;
    }
  }
  console.log(`${path}: ${changing.length} call${changing.length === 1 ? "" : "s"} replayed into a fresh engine, every code and hash identical`);
  return 0;
}

// the `mcp` command: --tools prints the list, --replay checks a logged session, and
// anything else serves a client on stdin/stdout (--log recording the calls)
export async function serveMain(options) {
  if (options.tools) {
    const bytes = Buffer.byteLength(JSON.stringify(TOOL_LIST));
    console.log(`${TOOL_LIST.length} tools, ${bytes} bytes, about ${Math.ceil(bytes / 4)} tokens (bytes / 4)`);
    console.log(JSON.stringify(TOOL_LIST, null, 1));
    return 0;
  }
  if (options.replay) {
    try {
      return await replay(String(options.replay));
    } catch (error) {
      console.error(`cannot replay ${options.replay}: ${error.message}`);
      return 2;
    }
  }
  if (options.log === true) {
    console.error("usage: a3dfm mcp [--log session.jsonl] | --replay session.jsonl | --tools");
    return 2;
  }
  try {
    await serve(options.log ? await openLog(String(options.log)) : null);
  } catch (error) {
    console.error(`cannot start: ${error.message}`);
    return 2;
  }
  return 0;
}
