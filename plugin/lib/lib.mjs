// What the agent tools share: loading the engine headlessly, replaying a scene,
// the API reference text (llms.txt and inspect(topic) are written by the same
// functions), the worked examples, the contact sheet that runs inside the demo
// page, and the DevTools connection that drives it. cli.mjs (the command line behind
// bin/a3dfm.mjs) and mcp.mjs (the MCP server) both import it. Nothing here writes to
// stdout or exits, so a server can call it. The engine itself is not here: engine.mjs
// says where it is loaded from.
import { existsSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { resolve } from "node:path";
import { pathToFileURL } from "node:url";

import { BUILT_RUNTIME, bound, checkAbi, engineBytes, locateEngine } from "./engine.mjs";

import { criteriaReference } from "./criteria/run.mjs";

// the repository's root (a checkout) and the plugin's root (this directory's parent)
export const ROOT = new URL("../../", import.meta.url);
export const PLUGIN = new URL("../", import.meta.url);

// what this copy says about itself. The version is the plugin's own (plugin.json): the engine
// version it follows with its iteration after it, and it moves with every release of the plugin.
// `engine` is the engine version it follows (engine.json) — the newest of the versions it runs
// on, `older` the rest, newest first — in a checkout as in a package; `where` tells the two
// apart, for in a checkout a tool runs on the build beside it and not on a released version
export async function identity() {
  const { version } = JSON.parse(await readFile(new URL("plugin.json", PLUGIN), "utf8"));
  const lock = await bound();
  const checkout = existsSync(new URL("package.json", ROOT)) && existsSync(new URL("packages/core", ROOT));
  return { version, engine: lock.version, older: (lock.compatible ?? []).map((entry) => entry.version), where: checkout ? "a checkout of the repository" : "the plugin on its own" };
}

// Where the runtime is loaded from: the release build of a checkout that was built, or the
// engine a tool finds when it is not in one (engine.mjs says where: the project's own package,
// its files, or the address its page loads). RUNTIME is the build's, for what only ever runs in a checkout
// (the tests); a tool asks runtimeUrl()
export const RUNTIME = BUILT_RUNTIME;
export async function runtimeUrl() {
  return (await locateEngine()).runtime;
}
// the page's own module: its quality tiers are the page's, not the engine's
export const PAGE = new URL("../../_build/js/release/build/demo/src/src.js", import.meta.url);
// what needs the showcase page (a contact sheet, a pixel criterion) runs where the page's module
// was built: a checkout after `npm run build`, never the plugin's package
export const HAS_PAGE = existsSync(PAGE);
export const NO_PAGE = "the showcase page is not here: this needs a checkout of the repository built with `npm run build`, its demo server (`npm run dev`) and a browser with a DevTools port (CDP_URL)";
// the page's tiers as the plugin carries them: generated from the page's own table (`npm run
// tiers`), and what a tool reads where the page was never built
const PACKED_TIERS = new URL("./tiers.json", import.meta.url);
export const CDP_URL = process.env.CDP_URL ?? "http://127.0.0.1:9333";
export const DEMO_URL = process.env.DEMO_URL ?? "http://127.0.0.1:4173/";
// The page takes its internal resolution from the visitor's canvas. A tool measures and
// compares at the page's own 768x480 frame, which the address's `frame=` pins.
export const toolUrl = (url) => `${url}${url.includes("?") ? "&" : "?"}frame=768x480`;

// the order the topics are shown in; the topics themselves come from the schema
// table (every CommandSchema row carries one)
export const TOPICS = [
  { name: "scene", about: "entities: shapes, transforms, parents, labels, colliders" },
  { name: "camera", about: "where the scene is seen from" },
  { name: "material", about: "surfaces: PBR parameters, opacity, maps, parallax" },
  { name: "light", about: "key light, lamps, environment (exposure, grading, sky, haze, stars, lens)" },
  { name: "time", about: "tracks, emitters, stateful simulation: motion as structure" },
  { name: "volume", about: "scatter fields: clouds, plumes, fog" },
  { name: "spacetime", about: "gravitational lensing and accretion disks" },
  { name: "mesh", about: "procedural meshes, baking, vertex colours, skinning, paint" },
  { name: "authoring", about: "batches, the compact observation, stills, frame size, improvement runs (rsi)" },
  { name: "diffusion", about: "the ML diffusion network" },
];

export const EXTRA_TOPICS = [
  { name: "examples", about: "worked scenes as applyScene ops, and common diagnostics with their fix" },
  { name: "diagnostics", about: "what each AF code means" },
  { name: "lint", about: "framing and physics findings of the current scene" },
  { name: "criteria", about: "the numbered criteria of the four baselines and how to run them" },
  { name: "field", about: "the opcodes of a bakeTexture program" },
  { name: "quality", about: "the renderer's quality statement: every lever, and the page's tiers a sheet draws with" },
];

export function parse(argv) {
  const [command, ...rest] = argv;
  const options = { positionals: [], ticks: [] };
  for (let index = 0; index < rest.length; index += 1) {
    const token = rest[index];
    if (!token.startsWith("--")) { options.positionals.push(token); continue; }
    const key = token.slice(2);
    const next = rest[index + 1];
    if (next === undefined || next.startsWith("--")) options[key] = true;
    else { options[key] = next; index += 1; }
  }
  if (options.ticks) options.ticks = String(options.ticks).split(",").map(Number);
  if (options.actions) options.actions = JSON.parse(options.actions);
  if (options.watch) options.watch = String(options.watch).split(",").map(Number);
  return { command, options };
}

// the engine a tool runs on, and where it was found. Where it was found already says whether
// this plugin runs on it (locateEngine refuses the engine versions it does not, and says what to
// upgrade); the build of a checkout is no released version, so it is asked, once it is loaded,
// whether it still speaks the Protocol and Plan the plugin is written against (checkAbi) — the
// reminder a breaking change of the engine owes the agent who develops it with the plugin
export async function loadEngineFrom() {
  const source = await locateEngine();
  const runtime = await import(source.runtime.href);
  const engine = runtime.create_agent_field(await engineBytes());
  const fault = await checkAbi(engine, source);
  if (fault) throw new Error(fault);
  return { engine, source };
}

export async function loadEngine() {
  return (await loadEngineFrom()).engine;
}

// every lever a quality statement names, from the table the reference is written from
export async function loadLevers() {
  const runtime = await import((await runtimeUrl()).href);
  return runtime.quality_levers();
}

// the page's tiers, cheapest first: the statement each sends to the renderer and
// the internal resolution it shades at
export const TIERS = ["interactive", "preview", "final"];
export async function loadTiers() {
  if (!HAS_PAGE) return JSON.parse(await readFile(PACKED_TIERS, "utf8"));
  const page = await import(PAGE.href);
  return TIERS.map((name) => ({ name, scale: page.quality_tier_resolution(name), config: page.quality_tier_config(name) }));
}

export async function loadScene(path) {
  const module = await import(pathToFileURL(resolve(path)).href);
  if (typeof module.default !== "function") {
    throw new Error(`${path} must default-export one function of the engine`);
  }
  return module.default;
}

// the body of a scene file as a function body: `export default (engine) => {`
// becomes `return (engine) => {`, which is what pageSheet evaluates
export async function sceneSource(path) {
  return (await readFile(path, "utf8")).replace(/export\s+default\s+/, "return ");
}

// every command result that carries diagnostics is remembered with its method
export function observed(engine) {
  const log = [];
  const proxy = new Proxy(engine, {
    get(target, key) {
      const value = target[key];
      if (typeof value !== "function") return value;
      return (...args) => {
        const result = value(...args);
        if (result && typeof result === "object" && Array.isArray(result.diagnostics) && result.diagnostics.length) {
          log.push({ method: key, diagnostics: result.diagnostics });
        }
        return result;
      };
    },
  });
  return { proxy, log };
}

// the plan of a tick, reached in slices when one call's budget does not afford
// the jump: state time (colliding particles, a field that carries) steps what the
// budget allows per call, renderAt says AF206 when a jump needs more, and warming
// takes the rest tick by tick. A scene that is not state time never warms
export function renderAt(engine, tick) {
  try {
    return engine.renderAt(tick);
  } catch (error) {
    if (!/AF206/.test(String(error))) throw error;
    for (;;) {
      const warmed = engine.warmSimulation(tick);
      if (warmed.code !== 0 || warmed.done) break;
    }
    return engine.renderAt(tick);
  }
}

export function observe(engine, tick, watch, lintConfig) {
  const plan = renderAt(engine, tick);
  const state = engine.observe();
  // the plan says the same of every entity whether the frame draws it or leaves it out of the picture
  const posed = (drawn) => (draw) => ({
    id: draw.id,
    label: draw.label ?? "",
    shape: draw.shape,
    position: [draw.position.x, draw.position.y, draw.position.z],
    scale: [draw.scale.x, draw.scale.y, draw.scale.z],
    rotation: [draw.rotation.x, draw.rotation.y, draw.rotation.z],
    particles: draw.particleCount ?? 0,
    drawn,
  });
  const draws = [...plan.draws.map(posed(true)), ...(plan.culled ?? []).map(posed(false))];
  const watched = watch && watch.length ? draws.filter((draw) => watch.includes(draw.id)) : draws.slice(0, 16);
  return {
    tick,
    hashes: { state: state.stateHashHex, install: plan.installHashHex, plan: plan.hashHex },
    replayEnvelope: {
      timeMode: plan.timeMode,
      simVersion: plan.simVersion,
      simDigestHex: plan.simDigestHex,
      externalFeedDigest: plan.externalFeedDigest,
    },
    entities: draws.length,
    triangles: plan.triangles,
    watched,
    tracks: engine.sampleTracks(tick).map((track) => ({ id: track.id, target: track.target, property: track.property, kind: track.kind, relative: track.relative, value: track.value, velocity: track.velocity })),
    // lintConfig reaches `lint`: `{ readiness: true, stretchBudget }` asks for the nine rulers
    // of readiness and holds the uv one to a stretch budget
    lint: engine.lint(lintConfig),
    physics: engine.checkPhysics(),
  };
}

// `compact` takes the compact baseline right before the last step, so the text
// it returns is that step's own delta; without `project` lint and physics are
// not run.
export async function replay(session, watch, { compact = false, project = true, lintConfig } = {}) {
  const engine = await loadEngine();
  const { proxy, log } = observed(engine);
  const build = await loadScene(session.scene);
  build(proxy);
  let tick = 0;
  for (const [index, step] of session.steps.entries()) {
    if (compact && index === session.steps.length - 1) engine.observeText();
    for (const action of step.actions ?? []) {
      if (typeof engine[action.method] !== "function") throw new Error(`no engine method ${action.method}`);
      proxy[action.method](...(action.args ?? []));
    }
    tick += step.ticks ?? 0;
    const plan = renderAt(engine, tick);
    if (step.expectedFeedDigest !== undefined && plan.externalFeedDigest !== step.expectedFeedDigest) {
      log.push({
        method: "replay",
        diagnostics: [{
          code: "AF205",
          severity: "error",
          command: "replay",
          param: "externalFeedDigest",
          message: `external feed digest mismatch at tick ${tick}: expected ${step.expectedFeedDigest}, got ${plan.externalFeedDigest}`,
        }],
      });
    } else if (step.expectedFeedDigest === undefined && plan.externalFeedDigest !== null) {
      step.expectedFeedDigest = plan.externalFeedDigest;
    }
  }
  return {
    engine,
    log,
    observation: project ? observe(engine, tick, watch, lintConfig) : undefined,
    compact: compact ? engine.observeText() : undefined,
  };
}

// an improvement run as text: what stopped it, the baseline and the best score
// with their metrics, one line per candidate (the first few) and the diagnostics
export function rsiLines(result, listed = 32) {
  const four = (value) => Math.abs(value) < 1e-9 ? "0" : value.toFixed(4).replace(/\.?0+$/, "");
  // a frame's cost by the model's account is named beside the metrics, in milliseconds on each backend
  const score = (label, item) => `${label.padEnd(8)} ${item.score}: ${item.metrics.map((metric) => `${metric.name} ${four(metric.value)}${metric.read !== undefined ? ` (reads ${four(metric.read)})` : ""}${metric.goal ? ` (goal ${four(metric.goal / 1000)})` : ""}`).join(", ")}${item.cost ? `; frame ${four(item.cost.webgl2)} / ${four(item.cost.webgpu)} ms` : ""}`;
  const lines = [`rsi ${result.stopped}: ${result.candidates} candidates, ${result.accepted} accepted, ${result.rounds} round(s), ${Math.round(result.ms)} ms`];
  if (result.code === 0) {
    lines.push(score("baseline", result.baseline), score("best", result.best));
    result.history.slice(0, listed).forEach((entry) => lines.push(`${String(entry.index).padStart(3)} ${entry.op}${entry.step ? ` step ${entry.step}` : ""} ${entry.accepted ? "accepted" : `rejected (${entry.rejected})`}${entry.score !== undefined ? ` ${entry.score}` : ""}${entry.message ? `: ${entry.message}` : ""}`));
    if (result.history.length > listed) lines.push(`... ${result.history.length - listed} more`);
  }
  for (const item of result.diagnostics ?? []) lines.push(`${item.severity} ${item.code} rsi${item.param ? ` ${item.param}` : ""}: ${item.message}`);
  return lines;
}

// a value as JSON text can carry it: typed arrays become lists, a 64-bit hash
// its hex digits, a function or an undefined nothing
export function plain(value) {
  if (value === null || typeof value !== "object") return typeof value === "bigint" ? value.toString(16).padStart(16, "0") : value;
  if (ArrayBuffer.isView(value)) return Array.from(value, plain);
  if (Array.isArray(value)) return value.map(plain);
  const out = {};
  for (const [key, item] of Object.entries(value)) {
    if (item !== undefined && typeof item !== "function") out[key] = plain(item);
  }
  return out;
}

export function failures(report) {
  const lint = (report.lint ? report.lint.findings : []).filter((finding) => finding.severity === "error").map((finding) => `${finding.code} ${finding.message}`);
  const diagnostics = report.diagnostics.filter((entry) => entry.diagnostics.some((item) => item.severity === "error")).map((entry) => `${entry.method}: ${entry.diagnostics.filter((item) => item.severity === "error").map((item) => item.message).join("; ")}`);
  return [...lint, ...diagnostics];
}

const INTRO_BASE = "Every command returns an observation with `lastError` (0 on success) and `diagnostics`: `{ code, severity, command, param, message }`. Positions and scales are `[x, y, z]`; angles are radians; colours are 0xRRGGBB; ticks run at 60 per second; positions reach ±2^30 units, and what moves or interacts (tracks, emitters, colliders, lamps, fields) stays within -16..16 of the anchor.";
const INTRO = `${INTRO_BASE} A command takes one config object with the keys listed (\`Keys:\`), or the positional arguments its summary names. Through applyScene, patchScene and the MCP applyScene tool the same commands are ops \`{ method, args }\`: the config is the one argument, positional arguments follow in order.`;

// a bound the engine keeps in single precision, as the shortest decimal that is still that
// Float32: read as a double, 0.001 prints 0.0010000000474974513 and looks like a typo
function shortFloat(value) {
  if (!Number.isFinite(value)) return String(value);
  for (let digits = 1; digits <= 9; digits += 1) {
    const text = Number(value.toPrecision(digits));
    if (Math.fround(text) === value) return String(text);
  }
  return String(value);
}

function renderParam(param) {
  if (param.choices) return `${param.name}: ${param.choices.join(" | ")}`;
  if (param.list) return `${param.name}: a list of ${param.low === param.high ? "exactly " : ""}${param.low === param.high ? param.low : `${param.low} to ${param.high}`} ${param.list}`;
  if (param.low === undefined) return param.whole ? `${param.name}: integer` : param.name;
  const span = `${param.openLow ? "(" : "["}${shortFloat(param.low)}, ${shortFloat(param.high)}${param.openHigh ? ")" : "]"}`;
  return `${param.name}${param.vector ? ": [x, y, z]" : ""}${param.whole ? ": integer" : ": number"} ${span}`;
}

function entryLines(entry) {
  const lines = [entry.params.length ? `### engine.${entry.name}({ ... })` : `### engine.${entry.name}(…)`, "", entry.summary + "."];
  const args = entry.params.map(renderParam);
  if (args.length) lines.push("Keys: " + args.join("; ") + ".");
  if (entry.rule) lines.push(entry.rule + ".");
  // the keys that depend on the kind, one line per kind
  for (const kind of entry.kinds ?? []) lines.push(`- ${kind.name}: ` + kind.params.map(renderParam).join("; ") + ".");
  lines.push("");
  return lines;
}

function diagnosticLines(codes) {
  const lines = ["## Diagnostics", ""];
  for (const code of codes) lines.push(`- ${code.code} (${code.severity}): ${code.meaning}`);
  lines.push("");
  return lines;
}

// three scenes that each teach one thing; every one of them is applied by a
// test, so they cannot drift from the engine
export const SCENES = [
  {
    title: "A framed stage",
    about: "A ground plane, a pedestal and an orb on it, the camera and the key light: the smallest scene that passes `inspect lint`. A built-in shape is two units wide, so the cylinder scaled 0.75 tall stands on y = 0.75.",
    ops: [
      { method: "buildMesh", args: [{ kind: "plane", width: 12, depth: 12 }] },
      { method: "spawnMesh", args: [{ meshId: 1, color: 0x26344a }] },
      { method: "spawn", args: [{ shape: "cylinder", position: [0, 0.75, 0], scale: [0.6, 0.75, 0.6], color: 0x8a93a6 }] },
      { method: "spawn", args: [{ shape: "orb", position: [0, 2.2, 0], scale: [0.7, 0.7, 0.7], color: 0xff8552 }] },
      { method: "material", args: [3, { metallic: 0.8, roughness: 0.25 }] },
      { method: "label", args: [3, "hero"] },
      { method: "camera", args: [[6, 4, 8], [0, 1.2, 0]] },
      { method: "light", args: [[-6, 9, 5], 0xfff1d6] },
    ],
  },
  {
    title: "An orbit in time",
    about: "Motion is a track bound to an entity and sampled at a tick; nothing moves per frame. `mode: loop` keeps the orbit going after its length; `phase` counts ticks (a quarter of the period is a quarter turn), not radians.",
    ops: [
      { method: "spawn", args: [{ shape: "orb", position: [0, 1, 0], scale: [0.8, 0.8, 0.8], color: 0xffc65c }] },
      { method: "spawn", args: [{ shape: "orb", position: [3, 1, 0], scale: [0.35, 0.35, 0.35], color: 0x6fb7ff }] },
      { method: "track", args: [{ id: 1, target: 2, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [3, 3], period: 240 }] },
      { method: "camera", args: [[0, 3.5, 6], [0, 1, 0]] },
      { method: "light", args: [[5, 8, 4], 0xffffff] },
    ],
  },
  {
    title: "A plume",
    about: "A scatter field is a volume built from an emitter's particles. The field is a pure function of the tick; `gym` steps time and `observe` reports what moved. One over a still closed-form emitter like this repeats with the emitter's period — `sampleScatter` says so in `repeats` — and the engine remembers it phase by phase; one whose emitter moves (a track on it or on anything it hangs from) or collides is worked out on every tick.",
    ops: [
      { method: "buildMesh", args: [{ kind: "plane", width: 10, depth: 10 }] },
      { method: "spawnMesh", args: [{ meshId: 1, color: 0x20242c }] },
      { method: "spawn", args: [{ shape: "cylinder", position: [0, 0.3, 0], scale: [0.15, 0.3, 0.15], color: 0x444a55 }] },
      { method: "emitter", args: [{ target: 2, count: 48, speed: 2.5, spread: 0.15, tilt: 0, gravity: 0.4, life: 90, period: 90, seed: 7, floor: 0 }] },
      { method: "scatter", args: [{ target: 2, resolution: 8, iterations: 6, diffusivity: 0.5, centre: [0, 1.5, 0], halfExtent: [1.5, 1.8, 1.5] }] },
      { method: "camera", args: [[5, 3.5, 6], [0, 1.2, 0]] },
      { method: "light", args: [[-4, 8, 6], 0xffe2b8] },
    ],
  },
];

// what a rejected call looks like and the call that works. `seen` is the
// diagnostic the agent reads, `code` what the engine answers; a test runs the
// broken call, expects that answer, then runs the fixed one.
export const REPAIRS = [
  {
    seen: "AF202 lamp: intensity must be from 0 to 8; got 9",
    lesson: "a parameter out of range: the message names the parameter and the range. Use at most 8; for more light add lamps (at most 3) or move the key light.",
    setup: [{ method: "spawn", args: [{ shape: "orb" }] }],
    broken: { method: "lamp", args: [{ target: 1, color: 0xffffff, intensity: 9 }] },
    code: "AF202",
    fixed: { method: "lamp", args: [{ target: 1, color: 0xffffff, intensity: 2 }] },
  },
  {
    seen: "AF204 material: there is no entity or resource with that id",
    lesson: "an id that does not exist. After a replace the entity ids run 1, 2, ... in spawn order and a patch reports each spawn in `created`; read them instead of guessing.",
    setup: [{ method: "spawn", args: [{ shape: "orb" }] }],
    broken: { method: "material", args: [7, { roughness: 0.2 }] },
    code: "AF204",
    fixed: { method: "material", args: [1, { roughness: 0.2 }] },
  },
  {
    seen: "AF202 track: length is missing: it must be an integer from 1 to 5184000",
    lesson: "every track needs length, even an orbit: how many ticks it spans. mode loop repeats it. An orbit's phase is ticks, not radians: a quarter turn is a quarter of the period.",
    setup: [{ method: "spawn", args: [{ shape: "orb" }] }],
    broken: { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "orbit", mode: "loop", centre: [0, 1, 0], radii: [3, 3], period: 240 }] },
    code: "AF202",
    fixed: { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [3, 3], period: 240 }] },
  },
  {
    seen: "AF202 track: phase must be an integer; got 1.5707964",
    lesson: "a fraction where the table says integer: nothing is cut to a whole number, the command is refused and names the parameter. An orbit's phase counts ticks, not radians: a quarter turn is a quarter of the period.",
    setup: [{ method: "spawn", args: [{ shape: "orb" }] }],
    broken: { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [3, 3], period: 240, phase: Math.PI / 2 }] },
    code: "AF202",
    fixed: { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [3, 3], period: 240, phase: 60 }] },
  },
  {
    seen: "AF101 track: kind must be one of keys, orbit, spring, noise; got obit; did you mean orbit?",
    lesson: "a misspelt key or value: the message offers the name it knows.",
    setup: [{ method: "spawn", args: [{ shape: "orb" }] }],
    broken: { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "obit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [3, 3], period: 240 }] },
    code: "AF101",
    fixed: { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [3, 3], period: 240 }] },
  },
  {
    seen: "error patchScene op 0 (delete) (code -7)",
    lesson: "code -7 is busy: the entity still carries a track, lamp, emitter, collider or skin. Clear them first, then delete.",
    setup: [{ method: "spawn", args: [{ shape: "orb" }] }, { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 0, 0], radii: [3, 3], period: 240 }] }],
    broken: { method: "delete", args: [1] },
    code: -7,
    fixed: { method: "clearTrack", args: [1] },
    then: { method: "delete", args: [1] },
  },
  {
    seen: "AF314 nothing in view",
    lesson: "the scene is fine and the camera looks the wrong way: camera takes position, then target, both world positions within -1073741824..1073741824. Run inspect lint after placing the camera.",
    setup: [{ method: "spawn", args: [{ shape: "orb", position: [0, 1, 0] }] }],
    broken: { method: "camera", args: [[0, 1, 8], [8, 1, 8]] },
    lint: "AF314",
    fixed: { method: "camera", args: [[0, 1, 8], [0, 1, 0]] },
  },
];

function opsText(ops) {
  return "[\n" + ops.map((op) => "  " + JSON.stringify(op)).join(",\n") + ",\n]";
}

export function scenesText() {
  const lines = ["## Worked scenes", "", "Each is one applyScene call: `{ ops }` in mode replace. Entity ids after a replace run 1, 2, ... in spawn order. A fresh engine numbers meshes and textures from 1 as well; in a longer session they keep growing, so read the id the answer reports (`created`) and spawn it in a patch.", ""];
  for (const scene of SCENES) {
    lines.push(`### ${scene.title}`, "", scene.about, "", "```js", opsText(scene.ops), "```", "");
  }
  return lines;
}

export function repairsText() {
  const lines = ["## Self-repair", "", "A rejected command changes nothing, so fix it and send the batch again. The diagnostic names the parameter and the range. The common ones, each with the call that works:", ""];
  for (const repair of REPAIRS) {
    lines.push(`- \`${repair.seen}\``, `  ${repair.lesson}`, `  \`${JSON.stringify(repair.fixed)}\`${repair.then ? ` then \`${JSON.stringify(repair.then)}\`` : ""}`);
  }
  lines.push("");
  return lines;
}

export function examplesText() {
  return [...scenesText(), ...repairsText()].join("\n").trimEnd();
}

// the whole reference: llms.txt is this, written to a file
// the opcodes of a field program as the engine numbers them, and what each takes after it:
// a node is its opcode word and then its operands, and an operand that names a node is
// the index of an earlier one
export function fieldOpcodesText(opcodes) {
  if (!opcodes) return [];
  const lines = [
    "## Field opcodes: the nodes of a bakeTexture program",
    "",
    "A program is a flat array of words. Each node is its opcode and then the words it takes; a node's value is kept, and a later node names an earlier one by its index (the first node is 0), so what two nodes share is written once. A word that is a number is the bits of a single-precision value. The last four nodes are red, green, blue and alpha in 0..1, each cut to that range and rounded to a byte. Everything is single precision in the order written, so the same program is the same texture everywhere.",
    "",
    "- CONST value — a constant",
    "- U, V — the texel's centre over the unit square, (across + 0.5) / width and (along + 0.5) / height; ACROSS, ALONG — its integer place",
    "- ADD, SUB, MUL, DIV, MOD, MIN, MAX, POW, ATAN2, STEP (a: the edge, b: the value), LT, GT — a b",
    "- NEG, ABS, FLOOR, CEIL, FRACT, SQRT, SIN, COS, EXP, SMOOTH (a smooth step of 0..1), CLAMP01 — a",
    "- MIX (a, b, by t), CLAMP (the value, the low, the high), SSTEP (from, to, the value: a smooth step between them), SELECT (the choice: under one half a, else b) — a b c",
    "- NOISE a b cells seed hash blend — value noise in 0..1 that tiles over the unit square, over the coordinates a and b: HASH_WRAP (0), HASH_UNSIGNED (1) or HASH_SINE (2) at the lattice points, put together row by row (BLEND_ROWS, 0) or as four terms (BLEND_TERMS, 1); cells is one or more",
    "- FBM a b cells seed octaves hash blend — that noise in octaves (1 to 8), each twice as fine and half as loud, its seed seventeen on",
    "- PLATE a b across along seed channel — cellular plates on an across by along lattice (1 to 256 each): channel 0 the distance to the nearest plate's point, 1 the gap to the second, 2 a number that belongs to the nearest plate",
    "- SINHASH a b c — a hash of three numbers as a fraction in [0, 1)",
    "",
    ...Object.entries(opcodes).sort((left, right) => left[1] - right[1]).map(([name, code]) => `- ${name} = ${code}`),
    "",
  ];
  return lines;
}

export function schemaText(schema, codes, opcodes, levers, tiers) {
  const lines = ["# a3dfm engine API", "", INTRO, ""];
  for (const topic of TOPICS) {
    lines.push(`## ${topic.name}: ${topic.about}`, "");
    for (const entry of schema.filter((item) => item.topic === topic.name)) lines.push(...entryLines(entry));
  }
  lines.push(...diagnosticLines(codes));
  lines.push(scenesText().join("\n").trimEnd(), "");
  lines.push(repairsText().join("\n").trimEnd(), "");
  lines.push(criteriaReference());
  lines.push(...fieldOpcodesText(opcodes));
  lines.push(qualityText(levers, tiers));
  return lines.join("\n");
}

// the quality statement of the renderers, from the lever table and the page's tiers
export function qualityText(levers, tiers) {
  const kinds = { flag: "flag: on unless the statement says false", "opt-in": "opt-in: off unless the statement says true", level: "level: a number, left where it was unless the statement names one" };
  const lines = [
    "## quality: the renderer's statement, `renderer.setQuality({...})`",
    "",
    "A statement is renderer state, not scene state: it is in no hash and `engine.reset` keeps it. It is whole: a lever it does not name is left on when it is a flag and turned off when it is an opt-in, so a run sends every lever it relies on. What a lever came to is in `renderer.features`, under the key named with it.",
    "",
  ];
  for (const lever of levers) lines.push(`- ${lever.name} (${kinds[lever.kind]}): ${lever.about}${lever.feature ? `; features.${lever.feature}` : ""}`);
  lines.push("", "The page's tiers (`agentfield.setQuality(name)`, and `quality` on a sheet):", "");
  for (const tier of tiers) {
    const switched = levers.filter((lever) => lever.kind !== "level");
    const on = switched.filter((lever) => tier.config[lever.name] === true).map((lever) => lever.name);
    const off = switched.filter((lever) => tier.config[lever.name] === false).map((lever) => lever.name);
    lines.push(`- ${tier.name}: internal resolution ${tier.scale}, anisotropy ${tier.config.anisotropy}, fields at ${tier.config.volumeResolution} resolution in ${tier.config.volumeSteps} steps; on ${on.join(", ")}; off ${off.join(", ")}`);
  }
  lines.push("", "A tier that shades under the base size shows the base size: its frames are rebuilt there from the declared history (`temporalUp`). The first frame of a film keeps nothing of the frames before it and is always the same frame; the ones after it converge, keeping at most fifteen sixteenths of what stood before. A seek, another installation or another size starts a film over; a still keeps its own accumulation.", "");
  return lines.join("\n");
}

// the reference as one flat list, the shape it had before the topics and the
// worked examples: the benchmark's control surface puts all of it in the context
export function flatReference(schema, codes, skip = []) {
  const lines = ["# a3dfm engine API", "", INTRO_BASE, "", "## Commands", ""];
  for (const entry of schema.filter((item) => !skip.includes(item.name))) lines.push(...entryLines(entry));
  lines.push(...diagnosticLines(codes));
  return lines.join("\n").trimEnd();
}

export function diagnosticsText(codes) {
  return diagnosticLines(codes).join("\n").trimEnd();
}

// one topic of the reference, as inspect(topic) returns it
export function topicText(schema, codes, topic, opcodes, levers, tiers) {
  if (topic === "examples") return examplesText();
  if (topic === "field") return fieldOpcodesText(opcodes).join("\n").trimEnd();
  if (topic === "diagnostics") return diagnosticsText(codes);
  if (topic === "criteria") return criteriaReference().trimEnd();
  if (topic === "quality") return qualityText(levers, tiers).trimEnd();
  const known = TOPICS.find((item) => item.name === topic);
  if (!known) return undefined;
  const lines = [`## ${known.name}: ${known.about}`, ""];
  for (const entry of schema.filter((item) => item.topic === topic)) lines.push(...entryLines(entry));
  return lines.join("\n").trimEnd();
}

// the first level of disclosure: what there is to ask for
export function indexText(schema) {
  const lines = ["API by topic. inspect({ topic }) returns one: every command of it with its keys, ranges and rules. Read the topic before guessing a parameter.", ""];
  for (const topic of [...TOPICS, ...EXTRA_TOPICS]) {
    const names = schema.filter((item) => item.topic === topic.name).map((item) => item.name);
    lines.push(`- ${topic.name}: ${topic.about}${names.length ? ` (${names.join(", ")})` : ""}`);
  }
  lines.push("", "Calling: a config-taking command takes one object with the keys listed; a positional one takes its arguments in order. In applyScene every command is an op `{ method, args }`.", "");
  return lines.join("\n");
}

// Runs inside the demo page: builds the scene from its source text, replays
// the session steps, renders the requested ticks on one backend and returns a
// contact sheet as a PNG data URL. It is serialised with toString(), so it
// must stay self-contained: no import, no module-level name.
export async function pageSheet(config) {
  const runtime = await import(`./runtime.js?sheet=${Date.now()}`);
  // the build the page would load on this device, or the one ENGINE_TARGET names
  const plain = `./engine.wasm?sheet=${Date.now()}`;
  const engineBytes = new Uint8Array(await runtime.engine_bytes(config.engine === "wasm" ? plain : `./engine-gc.wasm?sheet=${Date.now()}`, plain));
  const engine = runtime.create_agent_field(engineBytes);
  const gpuErrors = [];
  const standin = { width: 0, height: 0, clientWidth: config.width, clientHeight: config.height, addEventListener() {} };
  let configuration = null;
  let current = null;
  const context = {
    configure(descriptor) { configuration = descriptor; },
    getCurrentTexture() {
      if (!current) {
        current = configuration.device.createTexture({ size: [standin.width, standin.height], format: configuration.format, usage: (configuration.usage ?? 0) | GPUTextureUsage.COPY_SRC });
      }
      return current;
    },
    getCanvas() { return standin; },
  };
  standin.getContext = (kind) => (kind === "webgpu" ? context : null);
  const gpu = config.backend === "webgpu" ? await runtime.create_webgpu_renderer(standin) : null;
  if (config.backend === "webgpu" && !gpu) return { fatal: "requestAdapter() returned null, so WebGPU cannot be exercised" };
  if (gpu) gpu.device.addEventListener("uncapturederror", (event) => gpuErrors.push(String(event.error?.message ?? event.error)));
  const glRenderer = config.backend === "webgl2" ? runtime.create_webgl2_renderer(document.createElement("canvas")) : null;
  let width = 0;
  let height = 0;
  const readGpu = async () => {
    await gpu.device.queue.onSubmittedWorkDone();
    const rowBytes = 256 * Math.ceil(width * 4 / 256);
    const buffer = gpu.device.createBuffer({ size: rowBytes * height, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ });
    const encoder = gpu.device.createCommandEncoder();
    encoder.copyTextureToBuffer({ texture: current }, { buffer, bytesPerRow: rowBytes }, [width, height]);
    gpu.device.queue.submit([encoder.finish()]);
    await gpu.device.queue.onSubmittedWorkDone();
    await buffer.mapAsync(GPUMapMode.READ);
    const raw = new Uint8Array(buffer.getMappedRange());
    const swap = String(configuration.format).startsWith("bgra");
    const pixels = new Uint8Array(width * height * 4);
    for (let pixel = 0; pixel < width * height; pixel += 1) {
      const source = Math.floor(pixel / width) * rowBytes + (pixel % width) * 4;
      pixels[pixel * 4] = raw[source + (swap ? 2 : 0)];
      pixels[pixel * 4 + 1] = raw[source + 1];
      pixels[pixel * 4 + 2] = raw[source + (swap ? 0 : 2)];
      pixels[pixel * 4 + 3] = 255;
    }
    current = null;
    return pixels;
  };
  const frames = [];
  const diagnostics = [];
  const guarded = new Proxy(engine, {
    get(target, key) {
      const value = target[key];
      if (typeof value !== "function") return value;
      return (...args) => {
        const result = value(...args);
        if (result && typeof result === "object" && Array.isArray(result.diagnostics) && result.diagnostics.length) diagnostics.push({ method: key, diagnostics: result.diagnostics });
        return result;
      };
    },
  });
  const build = (0, eval)(`(function () { ${config.source} })()`);
  build(guarded);
  // the schedule is tick 0, every session step's resulting tick, and the requested ticks, in order;
  // exact asks for the requested ticks alone
  const schedule = config.exact ? [] : [{ tick: 0, actions: 0 }];
  let tick = 0;
  let applied = 0;
  for (const step of config.steps) {
    for (const action of step.actions ?? []) guarded[action.method](...(action.args ?? []));
    applied += (step.actions ?? []).length;
    tick += step.ticks ?? 0;
    schedule.push({ tick, actions: applied });
  }
  for (const at of config.ticks) {
    if (!schedule.some((entry) => entry.tick === at)) schedule.push({ tick: at, actions: applied });
  }
  schedule.sort((left, right) => left.tick - right.tick);
  // the statement of a page tier, as the page applies it: a tier that shades under the
  // base size shows the base size, and the frame is laid out for the size it shades at
  const tier = config.quality ?? "final";
  const page = await import(`./demo.js?sheet=${Date.now()}`);
  const renderer = config.backend === "webgl2" ? glRenderer : gpu;
  // the tier's own statement, with the stride the page gives the scene's probe on most of its chapters
  const statement = { ...page.quality_tier_config(tier), sceneIndirectStride: 6 };
  renderer.setQuality(statement);
  const scale = page.quality_tier_resolution(tier);
  const four = (value) => Math.max(64, Math.round(value / 4) * 4);
  engine.frameSize(four(config.width * scale), four(config.height * scale));
  renderer.setOutputSize(scale < 1 ? config.width : 0, scale < 1 ? config.height : 0);
  const quality = { tier, scale, temporalUp: renderer.features.temporalUp === "taa-upsample", statement };
  const sheet = document.createElement("canvas");
  const columns = Math.min(config.columns, schedule.length);
  sheet.width = columns * config.width;
  sheet.height = Math.ceil(schedule.length / columns) * (config.height + 28);
  const ctx = sheet.getContext("2d");
  ctx.fillStyle = "#0b0f14";
  ctx.fillRect(0, 0, sheet.width, sheet.height);
  let cursor = 0;
  for (const entry of schedule) {
    const at = entry.tick;
    const actions = entry.actions;
    // the renderer is bound before the plan is evaluated: that is when the
    // installation reaches it, and a custom mesh is uploaded
    engine.setRenderer(config.backend === "webgl2" ? glRenderer : gpu);
    let plan;
    try {
      plan = engine.renderAt(at);
    } catch (error) {
      // state time that one call's budget does not reach is warmed in slices
      if (!/AF206/.test(String(error))) throw error;
      for (;;) {
        const warmed = engine.warmSimulation(at);
        if (warmed.code !== 0 || warmed.done) break;
      }
      plan = engine.renderAt(at);
    }
    const lint = engine.lint();
    if (config.backend === "webgl2") {
      const gl = glRenderer.gl;
      glRenderer.render(plan, runtime.build_render_graph(plan));
      width = gl.drawingBufferWidth;
      height = gl.drawingBufferHeight;
      const raw = new Uint8Array(width * height * 4);
      gl.readPixels(0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, raw);
      const pixels = new Uint8Array(width * height * 4);
      for (let row = 0; row < height; row += 1) pixels.set(raw.subarray((height - 1 - row) * width * 4, (height - row) * width * 4), row * width * 4);
      frames.push({ tick: at, pixels, lint, history: renderer.historyFrames() });
    } else {
      gpu.render(plan, runtime.build_render_graph(plan));
      width = standin.width;
      height = standin.height;
      frames.push({ tick: at, pixels: await readGpu(), lint, history: renderer.historyFrames() });
    }
    const frame = frames[frames.length - 1];
    const left = (cursor % columns) * config.width;
    const top = Math.floor(cursor / columns) * (config.height + 28);
    const image = ctx.createImageData(width, height);
    image.data.set(frame.pixels);
    const tile = document.createElement("canvas");
    tile.width = width;
    tile.height = height;
    tile.getContext("2d").putImageData(image, 0, 0);
    ctx.drawImage(tile, left, top + 28);
    const findings = frame.lint.findings.map((finding) => finding.code).join(" ");
    ctx.fillStyle = "#9fb3c8";
    ctx.font = "16px monospace";
    ctx.fillText(`tick ${at}  entities ${frame.lint.entities}  in view ${frame.lint.inView}  ${(100 * frame.lint.coverage).toFixed(0)}%  ${findings}${actions ? `  +${actions} actions` : ""}`, left + 8, top + 19);
    if (config.grid) {
      ctx.strokeStyle = "rgba(127, 127, 127, 0.35)";
      ctx.beginPath();
      for (let line = 1; line < 4; line += 1) {
        ctx.moveTo(left + (line * config.width) / 4, top + 28);
        ctx.lineTo(left + (line * config.width) / 4, top + 28 + config.height);
        ctx.moveTo(left, top + 28 + (line * config.height) / 4);
        ctx.lineTo(left + config.width, top + 28 + (line * config.height) / 4);
      }
      ctx.stroke();
    }
    cursor += 1;
  }
  return { png: sheet.toDataURL("image/png"), frames: frames.map((frame) => ({ tick: frame.tick, lint: frame.lint, history: frame.history })), diagnostics, gpuErrors, quality };
}

// one tab of a browser with a DevTools port, over the protocol
export async function connect(url = CDP_URL) {
  let info;
  try {
    info = await (await fetch(`${url}/json/new?about:blank`, { method: "PUT" })).json();
  } catch (error) {
    throw new Error(`no browser at ${url}: ${error.message}`);
  }
  const socket = new WebSocket(info.webSocketDebuggerUrl);
  await new Promise((resolveOpen, reject) => {
    socket.onopen = resolveOpen;
    socket.onerror = () => reject(new Error(`cannot talk to the browser at ${url}`));
  });
  let sequence = 0;
  const pending = new Map();
  socket.onmessage = (event) => {
    const message = JSON.parse(event.data);
    const entry = pending.get(message.id);
    if (!entry) return;
    pending.delete(message.id);
    if (message.error) entry.reject(new Error(message.error.message));
    else entry.resolve(message.result);
  };
  const send = (method, params = {}) => {
    const id = ++sequence;
    return new Promise((resolveSend, reject) => {
      pending.set(id, { resolve: resolveSend, reject });
      socket.send(JSON.stringify({ id, method, params }));
    });
  };
  const evaluate = async (pageFunction, argument) => {
    const result = await send("Runtime.evaluate", {
      expression: `(${pageFunction.toString()})(${JSON.stringify(argument ?? null)})`,
      awaitPromise: true,
      returnByValue: true,
    });
    if (result.exceptionDetails) throw new Error(`page: ${result.exceptionDetails.exception?.description ?? result.exceptionDetails.text}`);
    return result.result.value;
  };
  const close = async () => {
    try { await fetch(`${url}/json/close/${info.id}`); } catch { /* the tab is gone already */ }
    socket.close();
  };
  return { send, evaluate, close };
}

// true when something answers at the URL (a browser's DevTools port or the
// demo server); any status counts, only a connection failure does not
export async function answering(url) {
  try {
    await fetch(url, { signal: AbortSignal.timeout(1500) });
    return true;
  } catch {
    return false;
  }
}

// Opens the demo page in a fresh tab and lets pageSheet run there. The demo
// page would take WebGPU for its own canvas, and a software adapter cannot
// serve two instances, so the page starts on WebGL2 and WebGPU is handed back
// once the page is up.
export async function renderSheet(config, url = CDP_URL) {
  if (!HAS_PAGE) throw new Error(NO_PAGE);
  const browser = await connect(url);
  try {
    await browser.send("Runtime.enable");
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: toolUrl(DEMO_URL) });
    await new Promise((resolveWait) => setTimeout(resolveWait, 900));
    await browser.evaluate(() => {
      Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor);
      return "ok";
    });
    const frame = await browser.evaluate(pageSheet, { ...config, engine: process.env.ENGINE_TARGET ?? null });
    if (frame.fatal) throw new Error(frame.fatal);
    return frame;
  } finally {
    await browser.close();
  }
}
