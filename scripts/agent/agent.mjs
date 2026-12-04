// Agent-facing tools for AgentField-min, in the spirit of a closed authoring
// loop: the engine describes its own API, explains every rejected command,
// lints a scene, and lets an agent step through time deterministically.
//
//   node scripts/agent/agent.mjs schema [--json]        API reference (llms.txt style) or JSON
//   node scripts/agent/agent.mjs lint scene.mjs [--tick N] [--json]
//   node scripts/agent/agent.mjs observe scene.mjs [--tick N] [--json]
//   node scripts/agent/agent.mjs gym reset scene.mjs --session ep.json [--ticks N] [--watch id,id] [--compact]
//   node scripts/agent/agent.mjs gym step --session ep.json --ticks N [--actions '<json>'] [--watch id,id] [--compact]
//   node scripts/agent/agent.mjs sheet scene.mjs --ticks 0,30,60 --out sheet.png
//                                        [--backend webgl2|webgpu] [--session ep.json]
//                                        [--width 768] [--height 480] [--columns 3]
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
// port (CDP_URL, DEMO_URL, as for scripts/check/gpu.mjs). A gym step applies its
// actions (`[{ method, args }]`) and then advances; every call replays the scene
// and the logged steps from tick 0, so the same session always gives the same
// observation. `--compact` prints the step as engine.observeText() text (what
// changed since the previous step) instead of the full projection, and `observe`
// prints the scene as one compact listing.
//
// Exit codes: 0 ok, 1 error findings or a failed scene, 2 environment unusable.
import { readFile, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
import { pathToFileURL } from "node:url";

const RUNTIME = new URL("../../_build/js/release/build/packages/runtime/runtime.js", import.meta.url);
const WASM = new URL("../../_build/wasm/release/build/packages/wasm/wasm.wasm", import.meta.url);
const CDP_URL = process.env.CDP_URL ?? "http://127.0.0.1:9333";
const DEMO_URL = process.env.DEMO_URL ?? "http://127.0.0.1:4173/";

function parse(argv) {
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

async function loadEngine() {
  const runtime = await import(RUNTIME.href);
  const bytes = new Uint8Array(await readFile(WASM));
  return runtime.create_agent_field(bytes);
}

async function loadScene(path) {
  const module = await import(pathToFileURL(resolve(path)).href);
  if (typeof module.default !== "function") {
    throw new Error(`${path} must default-export one function of the engine`);
  }
  return module.default;
}

// every command result that carries diagnostics is remembered with its method
function observed(engine) {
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

function observe(engine, tick, watch) {
  const plan = engine.renderAt(tick);
  const state = engine.observe();
  const draws = plan.draws.map((draw) => ({
    id: draw.id,
    label: draw.label ?? "",
    shape: draw.shape,
    position: [draw.position.x, draw.position.y, draw.position.z],
    scale: [draw.scale.x, draw.scale.y, draw.scale.z],
    rotation: [draw.rotation.x, draw.rotation.y, draw.rotation.z],
    particles: draw.particleCount ?? 0,
  }));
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
    lint: engine.lint(),
    physics: engine.checkPhysics(),
  };
}

// `compact` takes the compact baseline right before the last step, so the text
// it returns is that step's own delta; without `project` lint and physics are
// not run.
async function replay(session, watch, { compact = false, project = true } = {}) {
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
    const plan = engine.renderAt(tick);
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
    observation: project ? observe(engine, tick, watch) : undefined,
    compact: compact ? engine.observeText() : undefined,
  };
}

function failures(report) {
  const lint = (report.lint ? report.lint.findings : []).filter((finding) => finding.severity === "error").map((finding) => `${finding.code} ${finding.message}`);
  const diagnostics = report.diagnostics.filter((entry) => entry.diagnostics.some((item) => item.severity === "error")).map((entry) => `${entry.method}: ${entry.diagnostics.filter((item) => item.severity === "error").map((item) => item.message).join("; ")}`);
  return [...lint, ...diagnostics];
}

function schemaText(schema, codes) {
  const lines = ["# AgentField-min engine API", "", "Every command returns an observation with `lastError` (0 on success) and `diagnostics`: `{ code, severity, command, param, message }`. Positions and scales are `[x, y, z]`; angles are radians; colours are 0xRRGGBB; ticks run at 60 per second.", "", "## Commands", ""];
  for (const entry of schema) {
    lines.push(entry.params.length ? `### engine.${entry.name}({ ... })` : `### engine.${entry.name}(…)`);
    lines.push("");
    lines.push(entry.summary + ".");
    const args = entry.params.map((param) => {
      if (param.choices) return `${param.name}: ${param.choices.join(" | ")}`;
      if (param.low === undefined) return param.name;
      const span = param.openLow ? `(${param.low}, ${param.high}]` : `[${param.low}, ${param.high}]`;
      return `${param.name}${param.vector ? ": [x, y, z]" : ""}${param.whole ? ": integer" : ": number"} ${span}`;
    });
    if (args.length) lines.push("Keys: " + args.join("; ") + ".");
    if (entry.rule) lines.push(entry.rule + ".");
    lines.push("");
  }
  lines.push("## Diagnostics", "");
  for (const code of codes) lines.push(`- ${code.code} (${code.severity}): ${code.meaning}`);
  lines.push("");
  return lines.join("\n");
}

async function commandSchema(options) {
  const engine = await loadEngine();
  const schema = engine.apiSchema();
  const codes = engine.diagnosticCodes();
  if (options.json) console.log(JSON.stringify({ commands: schema, diagnostics: codes }, null, 2));
  else process.stdout.write(schemaText(schema, codes));
  return 0;
}

async function commandLint(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("lint needs a scene file");
  const { log, observation } = await replay({ scene: resolve(path), steps: [{ ticks: Number(options.tick ?? 0), actions: [] }] }, []);
  const report = { ...observation, diagnostics: log };
  const problems = failures(report);
  if (options.json) console.log(JSON.stringify({ ...report, failures: problems }, null, 2));
  else {
    console.log(`tick ${report.tick}: ${report.entities} entities, ${report.inView ?? report.lint.inView} in view, frame coverage ${(100 * report.lint.coverage).toFixed(1)}%`);
    for (const entry of report.diagnostics) for (const item of entry.diagnostics) console.log(`${item.severity} ${item.code} ${entry.method}: ${item.message}`);
    for (const finding of report.lint.findings) console.log(`${finding.severity} ${finding.code} ${finding.message}${finding.entities?.length ? ` [${finding.entities.join(", ")}]` : ""}`);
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

// Runs inside the demo page: builds the scene from its source text, replays
// the session steps, renders the requested ticks on one backend and returns a
// contact sheet as a PNG data URL.
async function pageSheet(config) {
  const runtime = await import(`./runtime.js?sheet=${Date.now()}`);
  const engineBytes = new Uint8Array(await (await fetch(`./engine.wasm?sheet=${Date.now()}`)).arrayBuffer());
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
  // the schedule is tick 0, every session step's resulting tick, and the requested ticks, in order
  const schedule = [{ tick: 0, actions: 0 }];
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
    const plan = engine.renderAt(at);
    const lint = engine.lint();
    if (config.backend === "webgl2") {
      engine.setRenderer(glRenderer);
      const gl = glRenderer.gl;
      glRenderer.render(plan, runtime.build_render_graph(plan));
      width = gl.drawingBufferWidth;
      height = gl.drawingBufferHeight;
      const raw = new Uint8Array(width * height * 4);
      gl.readPixels(0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, raw);
      const pixels = new Uint8Array(width * height * 4);
      for (let row = 0; row < height; row += 1) pixels.set(raw.subarray((height - 1 - row) * width * 4, (height - row) * width * 4), row * width * 4);
      frames.push({ tick: at, pixels, lint });
    } else {
      engine.setRenderer(gpu);
      gpu.render(plan, runtime.build_render_graph(plan));
      width = standin.width;
      height = standin.height;
      frames.push({ tick: at, pixels: await readGpu(), lint });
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
  return { png: sheet.toDataURL("image/png"), frames: frames.map((frame) => ({ tick: frame.tick, lint: frame.lint })), diagnostics, gpuErrors };
}

async function connect() {
  let info;
  try {
    info = await (await fetch(`${CDP_URL}/json/new?about:blank`, { method: "PUT" })).json();
  } catch (error) {
    throw new Error(`no browser at ${CDP_URL}: ${error.message}`);
  }
  const socket = new WebSocket(info.webSocketDebuggerUrl);
  await new Promise((resolveOpen, reject) => {
    socket.onopen = resolveOpen;
    socket.onerror = () => reject(new Error(`cannot talk to the browser at ${CDP_URL}`));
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
    try { await fetch(`${CDP_URL}/json/close/${info.id}`); } catch { /* the tab is gone already */ }
    socket.close();
  };
  return { send, evaluate, close };
}

async function commandSheet(options) {
  const [path] = options.positionals;
  if (!path) throw new Error("sheet needs a scene file");
  const source = (await readFile(path, "utf8")).replace(/export\s+default\s+/, "return ");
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
  };
  let browser;
  try {
    browser = await connect();
    await browser.send("Runtime.enable");
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    // the demo page would take WebGPU for its own canvas, and a software adapter
    // cannot serve two instances, so the page starts on WebGL2 and WebGPU is
    // handed back once the page is up
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: DEMO_URL });
    await new Promise((resolveWait) => setTimeout(resolveWait, 900));
    await browser.evaluate(() => {
      Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor);
      return "ok";
    });
    const frame = await browser.evaluate(pageSheet, config);
    if (frame.fatal) throw new Error(frame.fatal);
    await writeFile(options.out ?? "sheet.png", Buffer.from(frame.png.split(",")[1], "base64"));
    for (const entry of frame.diagnostics) for (const item of entry.diagnostics) console.log(`${item.severity} ${item.code} ${entry.method}: ${item.message}`);
    for (const item of frame.frames) console.log(`tick ${item.tick}: ${item.lint.entities} entities, ${item.lint.inView} in view, coverage ${(100 * item.lint.coverage).toFixed(0)}%${item.lint.findings.length ? ` ${item.lint.findings.map((finding) => finding.code).join(" ")}` : ""}`);
    if (frame.gpuErrors.length) console.log(`WebGPU errors: ${frame.gpuErrors.join(" | ")}`);
    return 0;
  } catch (error) {
    console.error(`environment: ${error.message}`);
    return 2;
  } finally {
    if (browser) await browser.close();
  }
}

const commands = { schema: commandSchema, lint: commandLint, observe: commandObserve, gym: commandGym, sheet: commandSheet };

const { command, options } = parse(process.argv.slice(2));
if (!commands[command]) {
  console.error("usage: node scripts/agent/agent.mjs <schema|lint|observe|gym|sheet> ... (see the header of this file)");
  process.exit(2);
}
try {
  process.exit(await commands[command](options));
} catch (error) {
  console.error(`error: ${error.message}`);
  process.exit(1);
}
