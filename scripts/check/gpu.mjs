// Real-GPU checks for the WebGPU backend, driven through a browser's DevTools
// protocol. Neither belongs in `npm test`: both need a browser that exposes
// WebGPU and a demo server that browser can reach.
//
//   node scripts/check/gpu.mjs physics   render a hundred and eleven analytic oracles on
//                                        both backends: light falloff, Lambert's
//                                        cosine law, tone-curve level,
//                                        perspective size, penumbra growth, a hard
//                                        shadow edge, lamp level, lamp falloff,
//                                        multi-light superposition, a Fresnel-weighted
//                                        mirror reflection (opaque and alpha quad),
//                                        a control point the mirror must not move,
//                                        scatter-volume opacity against a reference
//                                        marcher and its occlusion, ambient
//                                        view-independence under the sky and
//                                        hemisphere models, irradiance rising with
//                                        the normal, SSR replacing only the
//                                        specular share and blurring with
//                                        roughness, lamp shadows (occluded and
//                                        unoccluded points), the occlusion
//                                        contract (direct light untouched, indirect
//                                        diffuse darkened at a corner), the specular
//                                        level, the cutout opacity mode,
//                                        the frame of a normal map (a slope rising
//                                        toward the light reads darker by
//                                        Lambert's law, on both backends),
//                                        anisotropic filtering, static accumulation
//                                        (slanted-edge coverage, the depth-of-field
//                                        blur disc, repeatability and preserved
//                                        level), the occlusion map capping the
//                                        screen occlusion, the parallax lookup shift
//                                        of a height map and, with the lever on,
//                                        the ray's root in a ridge and a pit's
//                                        self-shadow, refraction through a slab's
//                                        two interfaces with what it scatters,
//                                        scene indirect light (a uniform glowing
//                                        room, red ceiling over blue floor, and a
//                                        probe that moves out of a centred cube),
//                                        additive blending, the
//                                        material-scatter law, the aerial-perspective
//                                        law, the baked occlusion map, the lens
//                                        in playback (the blur disc of one frame
//                                        against the closed form), volume light
//                                        marching and phase, the column's shadow
//                                        under an 8-degree light (grazingSun), the
//                                        noise-source field (light, haze, half
//                                        resolution), the space-time structure
//                                        (shadow radius against Synge's closed
//                                        form at three distances, the disk against
//                                        an orbit-equation reference, the sky
//                                        through it being the scene's own), and
//                                        skinning (a square carried by its bones,
//                                        a skinned caster's shadow, vertex
//                                        colours), the render origin and the sky
//                                        table's reference (the same scene a
//                                        million units apart, the sky table read
//                                        by the light's azimuth as the camera
//                                        sees it), and the frame's visibility
//                                        (what it leaves out moves no byte, a
//                                        shadow caster out of the frame stays),
//                                        the shadow box fitted to what the frame
//                                        shows (a row of patches wider than the
//                                        box shades its middle one alone; up
//                                        close the texel is less than half),
//                                        and the declared entity budget (a world
//                                        raised past sixty-four draws its last
//                                        entity the same on both backends), and
//                                        built-in orb silhouette roundness against
//                                        an exact perspective sphere, and grazing-
//                                        angle shell attenuation with back-hemisphere
//                                        culling (soft edge, Fresnel rim, and limb shell),
//                                        and deterministic single-frame auto-exposure
//                                        (log-average luminance key, EV compensation, blend, clamp),
//                                        and a scatter field that carries a share of itself from tick to tick
//                                        (carryDecay: four ticks after a burst is gone, the opacity along
//                                        the centre ray against the marcher over each tick's own texture,
//                                        and the mass the plan carries falling by the share),
//                                        the blocks of a mesh's index buffer that a pass
//                                        draws (clusterCulling: a floor of merged tiles,
//                                        a block each, read with the blocks on and
//                                        switched off, the same frame byte for byte,
//                                        and the plan saying which tiles the camera
//                                        leaves out, which the light, and that a caster
//                                        out of the frame is none of the camera's and
//                                        whole of the light's), and what the temporal
//                                        upscaler's history does to what moves
//                                        (temporalMotion: bright slabs carried by
//                                        tracks across a dark frame, the scene shaded
//                                        at half and at three quarters of the size
//                                        with the history on and every tick of the
//                                        travel drawn, against the frame the full
//                                        size makes without it: the trail behind a
//                                        slab, the ramp ahead of its leading edge,
//                                        how far its place is off, and a dark seam
//                                        between two of them keeping its depth; each
//                                        film follows a full-size frame, so the
//                                        groups a post pass cached for a size are
//                                        used again after the scene's textures were
//                                        made anew, which is how a view of a
//                                        destroyed texture was caught)
//   node scripts/check/gpu.mjs wgsl      compile every WGSL module the WebGPU renderer creates (its own list) with Tint
//   node scripts/check/gpu.mjs compare   render the fifteen showcase scenes (studio
//                                        through rain, each at its compareTick)
//                                        with WebGL2 and WebGPU, compare pixels and
//                                        print a digest per frame
//                                        (the second of two per backend: the
//                                        WebGPU stand-in lives for the whole run,
//                                        and on a software adapter the run fails
//                                        when a chapter's first frame differs
//                                        from its second by more than eight
//                                        pixels, or when the chapters drawn
//                                        again in the opposite order do: "repeat
//                                        and order". A real GPU does not promise
//                                        the same pixels for the same commands —
//                                        a frame there differs from its
//                                        neighbours now and then while every
//                                        call the page made on the device is
//                                        the same, and a chapter's first frames,
//                                        drawn with freshly made pipelines, differ
//                                        more often than not (design doc §20.1,
//                                        2026-12-27) — so on a real GPU the
//                                        two readings are printed and not
//                                        judged, and parity between the
//                                        backends is; --judge-repeat judges
//                                        them there all the same, for an
//                                        environment its reader knows to keep
//                                        the promise (Intel UHD 730 on Mesa
//                                        has: 64/64) — the tool still decides
//                                        nothing on an adapter's name, the one
//                                        who runs it says the environment is
//                                        one of those. A tie within the eight
//                                        prints the pixels it was in: x, y and
//                                        rgb before -> after, rows from the
//                                        top, so that one read in a log can be
//                                        looked at afterwards); --levers-off
//                                        first takes the four E6 levers out of
//                                        the page's tier and reads both sides off
//                                        renderers that never drew with them (the
//                                        tier the page had before 5.6d), so the
//                                        digests are the record those levers kept
//                                        byte-identical, whatever the page starts
//                                        on, and the WebGL2 side's first frame of
//                                        a chapter is seen, as the stand-in's is
//                                        second); --only <id,id> compares those
//                                        chapters alone, once each; --hook "<js>"
//                                        with it runs statements in the page once
//                                        each chapter is loaded and neutralized,
//                                        before it is drawn: take one thing out of
//                                        the chapter there and return its name,
//                                        and the report says what that did to
//                                        the gap between the backends
//   node scripts/check/gpu.mjs cost      what one frame of the reference scene
//                                        costs at each shadow softness (--soft
//                                        0,0.8), on both backends, measured after
//                                        completion; --limit webgl2=3.9,webgpu=5.3
//                                        fails the last softness over those; with
//                                        --scene <id> a showcase chapter at its
//                                        compareTick instead, and first what the
//                                        page itself spends on a tick; a chapter's
//                                        frame is read in two, the call that submits
//                                        it (the CPU's share) and the wait for the
//                                        GPU, over two plans of the scene by turns
//                                        (what only a changed scene draws would be
//                                        left out of a plan repeated), and against
//                                        what the cost model estimates it at from
//                                        the plan alone, pass by pass; --model
//                                        fails a chapter whose estimate is outside
//                                        ±25% of the measured frame, as the frame
//                                        is or as it stands over the lightest
//                                        frame of the session (read first, for
//                                        what such a frame costs is the machine's
//                                        state as much as the GPU's); --scale
//                                        0.5,0.75,1 reads a chapter at
//                                        each size of its frame and prints the line
//                                        over megapixels (the fixed part and the
//                                        slope); --json <file> keeps everything the
//                                        page read, every size and pass, for the cost
//                                        model's fit; --calibrate builds the
//                                        scenes of cost_scenes.mjs instead, each
//                                        with one thing varied, and reads them the
//                                        same way (with --scale, default 0.5,1,
//                                        the probe on a stride of one, and over
//                                        the scene and a hair's move of it by
//                                        turns, and the lightest scene once more
//                                        at the end, `bare-again`: cost_fit.mjs
//                                        refuses a calibration whose two readings
//                                        are more than a sixth apart; --only a,b
//                                        reads those scenes alone); --ablate with
//                                        --scene then switches each environment
//                                        feature off in turn and prints what that
//                                        saves in a frame, per backend; --hook
//                                        "<js>" with --scene runs statements in
//                                        the page once the chapter stands at its
//                                        tick, before its plans are read: take one
//                                        thing out of the chapter there and return
//                                        its name, and the reading says what that
//                                        did to the frame;
//                                        `--scene all` reads every showcase chapter
//                                        against the frames recorded for it in
//                                        plugin/lib/criteria/cost-budget.json
//                                        (`--environment <name>`; `--record` writes
//                                        them), the lightest frame before and
//                                        after: a chapter is over its budget when
//                                        its frame is dearer than a tenth over
//                                        what was recorded both as it is and as it
//                                        stands over the lightest frame
//   node scripts/check/gpu.mjs paired <before URL> <after URL> [--frames 30]
//                                        [--rounds 3] [--scenes a,b] [--pass volume]
//                                        [--limit 10] [--webgl2 | --standin]
//                                        the page's own frame time of one build
//                                        against another's, the same chapters
//                                        alternating round by round; --pass sums
//                                        the passes a name matches, --limit fails
//                                        a ratio above 1 + so many percent.
//                                        --webgl2 starts the page on WebGL2 and
//                                        --standin measures through an offscreen
//                                        WebGPU standin: on a software adapter
//                                        the page must not try to present WebGPU,
//                                        so pass one of the two there (and take
//                                        few frames); serve the builds on two ports
//   node scripts/check/gpu.mjs fallback  the page's way down from WebGPU: with
//                                        every submit of a frame refused by the
//                                        device (a script that runs before the
//                                        page's own breaks each command buffer
//                                        the page finishes), once when a
//                                        chapter is switched to after the page
//                                        came up on WebGPU and once from the
//                                        page's first frame on, the page must
//                                        stand on its WebGL2 renderer, its
//                                        canvas drawn, and say why in its
//                                        status; a page that is not on WebGPU
//                                        when it comes up is not measured
//
// Parity is judged on what both backends declare: features one backend lacks
// are switched off before comparing, and textured scenes get a wider tolerance
// because the backends round mip levels differently when minifying. Whichever
// the tolerance, few pixels may be far apart between the two frames (more than
// 48 levels): that is a class of geometry one backend leaves out or draws
// another way, which a mean over the whole frame hides as long as the class is
// thin. The share a chapter may have is a ratchet (`farCeilings` by checkCompare):
// a chapter not listed gets 0.5%, and a listed ceiling is only ever lowered,
// when what causes that chapter's share is fixed (the open causes are listed as
// REN-19 in the next-version design doc).
//
// Environment:
//   Start the browser with scripts/check/browser.mjs first: `software` is the
//   SwiftShader reference on port 9333 (the default below), `hardware` is this
//   machine's real GPU on port 9334. Pixel digests differ between the two; judge
//   a change against the record of the environment it runs in. `compare` reads
//   the adapter its stand-in was given and says which of the two it is: on a
//   software one a frame that is not the same frame drawn twice is the engine's
//   doing and fails the run; on a real GPU the same commands do not give the
//   same pixels, so repeat and order are readings there and parity is judged —
//   unless `compare --judge-repeat` is run, which judges them on an environment
//   known to keep the promise.
//   CDP_URL   DevTools endpoint of the browser   (default http://127.0.0.1:9333)
//   DEMO_URL  demo page as seen by that browser  (default http://127.0.0.1:4173/)
//   DUMP       with physics: prefix for labelled WebGPU frames written as raw rgba
//              (DUMP_BACKEND, DUMP_LABELS narrow it); their submissions run in a
//              validation scope and the trace lines report it
//   ENGINE_TARGET=wasm   run against the engine's other build, the one for a device
//              without WasmGC; by default the engine is the build the page takes
//              on this device (plugin/lib/engine.mjs)
//
// Exit codes: 0 pass, 1 check failed, 2 environment unusable.
import { writeFile } from "node:fs/promises";

import { runPhysics } from "./gpu_oracles.mjs";
import { CALIBRATION, calibrationScene } from "./cost_scenes.mjs";
import { BACKENDS, COST_TOLERANCE, measuredPasses } from "./cost_fit.mjs";
import { BUDGETS, TOLERANCE as BUDGET_TOLERANCE, readBudgets } from "./cost_budget.mjs";
const CDP_URL = process.env.CDP_URL ?? "http://127.0.0.1:9333";
// The page takes its internal resolution from the visitor's canvas; the address's `frame=` pins
// the 768x480 base, and a chapter may scale it (rain uses 1.25x, so its checks read 960x600).
const pinnedFrame = (url) => `${url}${url.includes("?") ? "&" : "?"}frame=768x480`;
const DEMO_URL = pinnedFrame(process.env.DEMO_URL ?? "http://127.0.0.1:4173/");
const MODE = process.argv[2];

async function connect() {
  let info;
  try {
    info = await (await fetch(`${CDP_URL}/json/new?about:blank`, { method: "PUT" })).json();
  } catch (error) {
    throw new Error(`no browser at ${CDP_URL}: ${error.message}`);
  }
  const socket = new WebSocket(info.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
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
    return new Promise((resolve, reject) => {
      pending.set(id, { resolve, reject });
      socket.send(JSON.stringify({ id, method, params }));
    });
  };
  const evaluate = async (pageFunction, argument) => {
    const result = await send("Runtime.evaluate", {
      expression: `(${pageFunction.toString()})(${JSON.stringify(argument ?? null)})`,
      awaitPromise: true,
      returnByValue: true,
    });
    if (result.exceptionDetails) {
      throw new Error(`page: ${result.exceptionDetails.exception?.description ?? result.exceptionDetails.text}`);
    }
    return result.result.value;
  };
  const close = async () => {
    try { await fetch(`${CDP_URL}/json/close/${info.id}`); } catch { /* the tab is gone already */ }
    socket.close();
  };
  return { send, evaluate, close };
}

// ---------------------------------------------------------------- wgsl

// Runs inside the page. The modules as the WebGPU renderer hands them over: a module is
// not always a literal (the struct of the uniform block is generated from its table), so
// the check compiles what will be created, not what a line of source says.
async function pageShaderList() {
  const runtime = await import(`./runtime.js?wgsl=${Date.now()}`);
  return runtime.wgsl_shaders();
}

async function pageCompileShaders(shaders) {
  if (!navigator.gpu) return { fatal: "navigator.gpu is missing on this origin" };
  const adapter = await navigator.gpu.requestAdapter();
  if (!adapter) return { fatal: "requestAdapter() returned null" };
  const device = await adapter.requestDevice();
  const results = {};
  for (const [name, code] of Object.entries(shaders)) {
    device.pushErrorScope("validation");
    const module = device.createShaderModule({ code });
    const scope = await device.popErrorScope();
    const messages = (await module.getCompilationInfo()).messages.map((entry) => `${entry.type} ${entry.lineNum}:${entry.linePos} ${entry.message}`);
    results[name] = { error: scope ? scope.message : null, messages };
  }
  return { results };
}

// The page is up when its `agentfield` is. A fixed wait of 900 ms was too short on a loaded
// machine: a cold profile took three seconds to come up, and the cost reading that followed
// failed on "agentfield is not defined" (2026-12-21, at a load of 36)
async function waitForPage(browser, tries = 80) {
  for (let attempt = 0; attempt < tries; attempt += 1) {
    const up = await browser.evaluate(() => typeof agentfield === "object" && agentfield !== null).catch(() => false);
    if (up) return true;
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  return false;
}

async function checkWgsl() {
  const browser = await connect();
  try {
    await browser.send("Page.enable");
    // Same reason as in compare: the page must not try to present WebGPU to
    // its own canvas on a software adapter, or it loses its WebGPU instance.
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: DEMO_URL });
    await waitForPage(browser);
    await browser.evaluate(() => { Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor); });
    const shaders = await browser.evaluate(pageShaderList);
    const names = Object.keys(shaders).filter((name) => /@(vertex|fragment)/.test(shaders[name]));
    if (names.length === 0) {
      console.error("the WebGPU renderer lists no module with a vertex or a fragment stage");
      return 2;
    }
    const outcome = await browser.evaluate(pageCompileShaders, Object.fromEntries(names.map((name) => [name, shaders[name]])));
    if (outcome.fatal) {
      console.error(`environment: ${outcome.fatal}`);
      return 2;
    }
    let failed = false;
    for (const name of names) {
      const entry = outcome.results[name];
      const problems = entry.messages.filter((message) => !message.startsWith("info") || !/no errors|compilation succeeded/i.test(message));
      const errors = entry.messages.filter((message) => message.startsWith("error"));
      console.log(`${name}: ${errors.length === 0 && !entry.error ? "valid" : "INVALID"} (${shaders[name].split("\n").length} lines)`);
      for (const message of entry.error ? [entry.error, ...entry.messages] : problems) console.log(`  ${message}`);
      if (errors.length > 0 || entry.error) failed = true;
    }
    return failed ? 1 : 0;
  } finally {
    await browser.close();
  }
}

// ---------------------------------------------------------------- compare

// Runs inside the page. WebGL2 draws into a detached canvas; WebGPU draws into
// an offscreen texture, because a headless software adapter cannot present to
// a canvas swapchain.
async function pageCompare(config) {
  const runtime = await import(`./runtime.js?check=${Date.now()}`);
  // the build the page would load on this device, or the one ENGINE_TARGET names
  const plain = `./engine.wasm?check=${Date.now()}`;
  const engineBytes = new Uint8Array(await runtime.engine_bytes(config.engine === "wasm" ? plain : `./engine-gc.wasm?check=${Date.now()}`, plain));
  const scene = (engine) => {
    engine.reset(9);
    engine.spawn({ shape: "cube", position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a });
    for (let index = 0; index < 12; index += 1) {
      const angle = index * Math.PI * 2 / 12;
      engine.spawn({ shape: "orb", position: [Math.cos(angle) * 3.5, 0.5, Math.sin(angle) * 3.5], scale: [0.5, 0.5, 0.5], color: 0x55ddff });
    }
    engine.spawn({ shape: "cube", position: [0, 1.4, 0], scale: [1.2, 1.2, 1.2], color: 0xffa94d });
    engine.spawn({ shape: "orb", position: [-2, 1.5, 1], scale: [0.7, 0.7, 0.7], color: 0xff6f91 });
    engine.spawn({ shape: "cube", position: [2, 1.8, -1], scale: [0.65, 0.65, 0.65], color: 0x9cf27d });
    engine.camera([8, 6, 10], [0, 0.5, 0]);
    engine.light([-4, 8, 5], 0xfff1d6);
  };
  // One stand-in lives for the whole run, as the page's own renderer lives for
  // the whole session: a frame may depend on what its renderer drew before it,
  // and a stand-in made anew for every chapter cannot show that.
  const makeStandin = async (runtime) => {
    const standin = { width: 0, height: 0, clientWidth: 768, clientHeight: 480, addEventListener() {} };
    let configuration = null;
    let current = null;
    const context = {
      configure(descriptor) { configuration = descriptor; },
      getCurrentTexture() {
        if (!current) {
          current = configuration.device.createTexture({
            size: [standin.width, standin.height],
            format: configuration.format,
            usage: (configuration.usage ?? 0) | GPUTextureUsage.COPY_SRC,
          });
        }
        return current;
      },
      getCanvas() { return standin; },
    };
    standin.getContext = (kind) => (kind === "webgpu" ? context : null);
    const gpu = await runtime.create_webgpu_renderer(standin);
    if (!gpu) return { fatal: "requestAdapter() returned null, so WebGPU cannot be exercised" };
    // what the stand-in was given, in the adapter's own words: the report says by
    // them whether repeat and order are judged here
    const info = gpu.adapterInfo ?? {};
    const adapter = [info.vendor, info.architecture, info.description].filter((part) => typeof part === "string" && part !== "").join(" · ");
    const errors = [];
    gpu.device.addEventListener("uncapturederror", (event) => errors.push(String(event.error?.message ?? event.error)));
    let deviceState = "alive";
    gpu.device.lost.then((info) => { deviceState = `${info.reason}: ${info.message}`; });
    const readGpu = async () => {
      await gpu.device.queue.onSubmittedWorkDone();
      const width = standin.width;
      const height = standin.height;
      const rowBytes = 256 * Math.ceil((width * 4) / 256);
      const buffer = gpu.device.createBuffer({ size: rowBytes * height, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ });
      const encoder = gpu.device.createCommandEncoder();
      encoder.copyTextureToBuffer({ texture: current }, { buffer, bytesPerRow: rowBytes }, [width, height]);
      gpu.device.queue.submit([encoder.finish()]);
      await gpu.device.queue.onSubmittedWorkDone();
      await buffer.mapAsync(GPUMapMode.READ);
      const raw = new Uint8Array(buffer.getMappedRange());
      const swapRedBlue = String(configuration.format).startsWith("bgra");
      const pixels = new Uint8Array(width * height * 4);
      for (let pixel = 0; pixel < width * height; pixel += 1) {
        const source = Math.floor(pixel / width) * rowBytes + (pixel % width) * 4;
        pixels[pixel * 4] = raw[source + (swapRedBlue ? 2 : 0)];
        pixels[pixel * 4 + 1] = raw[source + 1];
        pixels[pixel * 4 + 2] = raw[source + (swapRedBlue ? 0 : 2)];
        pixels[pixel * 4 + 3] = 255;
      }
      return pixels;
    };
    return { gpu, readGpu, errors, adapter, begin() { current = null; }, state() { return deviceState; } };
  };
  const kit = window.__compareKit ?? await makeStandin(runtime);
  if (kit.fatal) return { fatal: kit.fatal };
  window.__compareKit = kit;
  const { gpu, readGpu, begin, adapter } = kit;
  const gpuErrors = kit.errors;
  // A frame's identity, for before/after evidence: two FNV-1a lanes over the
  // bytes, so a digest printed by an earlier run can be compared by eye.
  const pixelsApart = (left, right) => {
    let count = 0;
    for (let index = 0; index < left.length; index += 4) {
      if (left[index] !== right[index] || left[index + 1] !== right[index + 1] || left[index + 2] !== right[index + 2]) count += 1;
    }
    return count;
  };
  // The pixels two frames differ in, when they are few: where an edge that falls
  // on a sample point settled one way in one frame and the other way in the
  // next. Rows count from the top, as both backends' frames are read
  const tiePixels = (left, right, width, limit = 8) => {
    const found = [];
    for (let index = 0; index < left.length && found.length < limit; index += 4) {
      if (left[index] !== right[index] || left[index + 1] !== right[index + 1] || left[index + 2] !== right[index + 2]) {
        const at = index / 4;
        found.push(`(${at % width},${Math.floor(at / width)}) ${left[index]},${left[index + 1]},${left[index + 2]} -> ${right[index]},${right[index + 1]},${right[index + 2]}`);
      }
    }
    return found;
  };
  const digestPixels = (pixels) => {
    let first = 0x811c9dc5;
    let second = 0x01000193;
    for (let index = 0; index < pixels.length; index += 1) {
      first = Math.imul((first ^ pixels[index]) >>> 0, 0x01000193) >>> 0;
      second = Math.imul((second ^ (pixels[index] + (index & 255))) >>> 0, 0x01000193) >>> 0;
    }
    return first.toString(16).padStart(8, "0") + second.toString(16).padStart(8, "0");
  };
  // the page applies its final tier at start-up (16x anisotropy and, since 5.6d, its filters) to
  // its own WebGL2 renderer, which is the one captured below; the WebGPU standin follows it so
  // both sides filter alike.
  // --levers-off takes the four E6 levers out of that tier on both renderers instead: the
  // statement is the page's tier as it stood before 5.6d, whose 48 digests are the record every
  // one of those levers kept byte-identical. Both sides then render on renderers that never
  // drew with the levers (the WebGL2 side on a fresh one, made below)
  let leversOff = null;
  if (config.leversOff) {
    const tier = agentfield.renderer.features;
    leversOff = {
      anisotropy: tier.anisotropy ?? 1,
      volumeResolution: tier.volumeResolution ?? 1,
      volumeSteps: tier.volumeSteps ?? 48,
      parallaxOcclusion: (tier.parallaxOcclusion ?? "off") !== "off",
      refraction: (tier.refraction ?? "off") !== "off",
      sceneIndirect: (tier.sceneIndirect ?? "off") !== "off",
      antialias: false,
      ssrDenoise: false,
      aoBilateral: false,
      volumeDenoise: false,
    };
    gpu.setQuality(leversOff);
  } else if (typeof agentfield !== "undefined" && agentfield.renderer) {
    gpu.setQuality({
      anisotropy: agentfield.renderer.features.anisotropy ?? 1,
      volumeResolution: agentfield.renderer.features.volumeResolution ?? 1,
      volumeSteps: agentfield.renderer.features.volumeSteps ?? 48,
      parallaxOcclusion: (agentfield.renderer.features.parallaxOcclusion ?? "off") !== "off",
      refraction: (agentfield.renderer.features.refraction ?? "off") !== "off",
      sceneIndirect: (agentfield.renderer.features.sceneIndirect ?? "off") !== "off",
      antialias: (agentfield.renderer.features.antialias ?? "off") !== "off",
      ssrDenoise: (agentfield.renderer.features.ssrDenoise ?? "off") !== "off",
      aoBilateral: (agentfield.renderer.features.aoFilter ?? "blur-linear") !== "blur-linear",
      volumeDenoise: (agentfield.renderer.features.volumeDenoise ?? "off") !== "off",
    });
  }
  if (config.scene !== "reference") {
    if (typeof agentfield === "undefined") return { fatal: "the demo did not start" };
    const meta = (agentfield.scenes ?? []).find((item) => item.id === config.scene);
    agentfield.loadScene(config.scene);
    agentfield.pause();
    if (meta && meta.compareTick > 0) agentfield.seek(meta.compareTick);
    // Parity is only defined for features both backends declare: turn the
    // rest off before comparing, and say so in the report.
    const declared = agentfield.renderer.features;
    const neutralized = Object.keys(declared).filter((key) => gpu.features[key] !== declared[key]);
    // the features this comparison really takes out of the scene; the rest of the
    // differing ones are only reported, since nothing here can switch them
    const switched = [];
    if (neutralized.includes("absorption")) {
      let absorbed = false;
      for (const entity of agentfield.engine.observe().entities) {
        if (entity.absorption > 0) {
          agentfield.engine.absorption(entity.id, 0);
          absorbed = true;
        }
      }
      if (absorbed) switched.push("absorption");
    }
    const environment = agentfield.engine.renderPlan().environment;
    if (neutralized.includes("ssao") && environment.aoStrength > 0) {
      agentfield.engine.environment({ aoStrength: 0 });
      switched.push("ssao");
    }
    if (neutralized.includes("bloom") && environment.bloomStrength > 0) {
      agentfield.engine.environment({ bloomStrength: 0 });
      switched.push("bloom");
    }
    if (neutralized.includes("grading") && (environment.gradeSaturation !== 1 || environment.gradeContrast !== 1 || environment.gradeVignette !== 0 || environment.gradeLift !== 0 || environment.gradeGamma !== 1 || environment.gradeGain !== 1 || environment.gradeTone !== 0)) {
      agentfield.engine.environment({ gradeSaturation: 1, gradeContrast: 1, gradeVignette: 0, gradeLift: 0, gradeGamma: 1, gradeGain: 1, gradeTone: 0 });
      switched.push("grading");
    }
    // --hook: one thing taken out of the chapter after the harness' own switching, so
    // the report names it and reads the gap without it
    let hook = null;
    if (config.hook) hook = await (0, eval)(`(async () => { ${config.hook} })()`);
    // --levers-off reads the WebGL2 side off a fresh renderer that never drew with the levers,
    // as the stand-in never did. The page's own renderer starts with its tier, levers on, and on
    // the real GPU it then reads a few hundred pixels one level away from a renderer that did
    // not (studio 138, assembly 741, pelican 2901; the same pixels whether the levers were on
    // for a frame or only named), which a digest cannot absorb. Switching the levers off after
    // they were on does restore the levers-off picture exactly (0 pixels apart)
    const glSide = leversOff
      ? (window.__compareKit.glOff ??= runtime.create_webgl2_renderer(document.createElement("canvas")))
      : agentfield.renderer;
    if (leversOff) glSide.setQuality(leversOff);
    const gl = glSide.gl;
    const readPage = () => {
      if (leversOff) {
        agentfield.engine.setRenderer(glSide);
        const pagePlan = agentfield.engine.renderPlan();
        glSide.render(pagePlan, runtime.build_render_graph(pagePlan));
      } else {
        agentfield.draw(false);
      }
      // the size is taken after the draw: a fresh canvas only takes the plan's frame size on
      // its first render
      const width = gl.drawingBufferWidth;
      const height = gl.drawingBufferHeight;
      const raw = new Uint8Array(width * height * 4);
      gl.readPixels(0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, raw);
      const pixels = new Uint8Array(width * height * 4);
      for (let row = 0; row < height; row += 1) pixels.set(raw.subarray((height - 1 - row) * width * 4, (height - row) * width * 4), row * width * 4);
      return { pixels, width, height };
    };
    // each renderer draws the chapter twice: a frame that differs from its own
    // repeat depends on what was drawn before it. The second frame is the one
    // compared, the one a page shows
    const webgl2First = readPage().pixels;
    const glError = glSide.getError();
    const second = readPage();
    const webgl2 = second.pixels;
    const width = second.width;
    const height = second.height;
    agentfield.engine.setRenderer(gpu);
    const plan = agentfield.engine.renderPlan();
    const graph = runtime.build_render_graph(plan);
    begin();
    gpu.render(plan, graph);
    const webgpuFirst = await readGpu();
    begin();
    gpu.render(plan, graph);
    const webgpu = await readGpu();
    agentfield.engine.setRenderer(agentfield.renderer);
    // the chapter's second frames stay in the page for the pass that draws the
    // chapters in the opposite order
    const earlier = window.__compareFrames?.[config.scene] ?? null;
    window.__compareFrames = { ...(window.__compareFrames ?? {}), [config.scene]: { webgl2, webgpu } };
    const textured = plan.draws.some((draw) => [draw.textureId, draw.normalTextureId, draw.roughnessTextureId, draw.emissiveTextureId, draw.metallicTextureId].some((id) => id > 0));
    return {
      name: `${config.scene} scene${hook ? `, ${hook}` : ""}`,
      adapter,
      neutralized,
      switched,
      textured,
      width,
      height,
      webgl2,
      webgpu,
      glError,
      gpuErrors,
      deviceState: kit.state(),
      draws: [plan.draws.length, plan.draws.length],
      triangles: [plan.triangles, plan.triangles],
      digests: [digestPixels(webgl2), digestPixels(webgpu)],
      firstDigests: [digestPixels(webgl2First), digestPixels(webgpuFirst)],
      repeatPixels: [pixelsApart(webgl2First, webgl2), pixelsApart(webgpuFirst, webgpu)],
      repeatTies: [tiePixels(webgl2First, webgl2, width), tiePixels(webgpuFirst, webgpu, width)],
      orderTies: earlier ? [tiePixels(earlier.webgl2, webgl2, width), tiePixels(earlier.webgpu, webgpu, width)] : null,
      orderPixels: earlier ? [pixelsApart(earlier.webgl2, webgl2), pixelsApart(earlier.webgpu, webgpu)] : null,
    };
  }
  const glRenderer = runtime.create_webgl2_renderer(document.createElement("canvas"));
  const glEngine = runtime.create_agent_field(engineBytes);
  scene(glEngine);
  glEngine.setRenderer(glRenderer);
  const glPlan = glEngine.renderPlan();
  glRenderer.render(glPlan, runtime.build_render_graph(glPlan));
  const gl = glRenderer.gl;
  const width = gl.drawingBufferWidth;
  const height = gl.drawingBufferHeight;
  const raw = new Uint8Array(width * height * 4);
  gl.readPixels(0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, raw);
  const webgl2 = new Uint8Array(width * height * 4);
  for (let row = 0; row < height; row += 1) webgl2.set(raw.subarray((height - 1 - row) * width * 4, (height - row) * width * 4), row * width * 4);
  const gpuEngine = runtime.create_agent_field(engineBytes);
  scene(gpuEngine);
  gpuEngine.setRenderer(gpu);
  const gpuPlan = gpuEngine.renderPlan();
  begin();
  gpu.render(gpuPlan, runtime.build_render_graph(gpuPlan));
  const webgpu = await readGpu();
  return {
    name: "reference scene",
    adapter,
    width,
    height,
    webgl2,
    webgpu,
    glError: glRenderer.getError(),
    gpuErrors,
    deviceState: kit.state(),
    draws: [glPlan.draws.length, gpuPlan.draws.length],
    triangles: [glPlan.triangles, gpuPlan.triangles],
    hashes: [glEngine.observe().stateHashHex, gpuEngine.observe().stateHashHex],
    digests: [digestPixels(webgl2), digestPixels(webgpu)],
  };
}

// Runs inside the page. Analytic oracles: small scenes whose linear
// radiance or projected size is known in closed form, rendered on both
// backends. Pixels are taken back through sRGB and the engine's tone curve
// before they are compared, so the check is about the physics, not the look.
function pageSummarize(frame) {
  if (frame.fatal) return { fatal: frame.fatal };
  const total = frame.width * frame.height;
  let sum = 0;
  let max = 0;
  let within = 0;
  let lit = 0;
  // A pixel the two backends see more than this many levels apart. Filtering and
  // rounding disagree by a few levels; a whole class of geometry that one backend
  // does not draw disagrees by its own brightness, on every pixel of it.
  const farLevel = 48;
  let far = 0;
  for (let pixel = 0; pixel < total; pixel += 1) {
    let difference = 0;
    for (let channel = 0; channel < 3; channel += 1) {
      difference = Math.max(difference, Math.abs(frame.webgl2[pixel * 4 + channel] - frame.webgpu[pixel * 4 + channel]));
    }
    sum += difference;
    if (difference > max) max = difference;
    if (difference <= 16) within += 1;
    if (difference > farLevel) far += 1;
    if (frame.webgl2[pixel * 4] + frame.webgl2[pixel * 4 + 1] + frame.webgl2[pixel * 4 + 2] > 60) lit += 1;
  }
  return {
    name: frame.name,
    adapter: frame.adapter ?? "",
    size: `${frame.width}x${frame.height}`,
    draws: frame.draws,
    triangles: frame.triangles,
    hashes: frame.hashes,
    digests: frame.digests,
    firstDigests: frame.firstDigests ?? frame.digests,
    repeatPixels: frame.repeatPixels ?? null,
    repeatTies: frame.repeatTies ?? null,
    orderPixels: frame.orderPixels ?? null,
    orderTies: frame.orderTies ?? null,
    neutralized: frame.neutralized ?? [],
    switched: frame.switched ?? [],
    textured: frame.textured ?? false,
    glError: frame.glError,
    gpuErrors: frame.gpuErrors,
    deviceState: frame.deviceState,
    meanAbsDiff: sum / total,
    maxDiff: max,
    pctWithin16: (100 * within) / total,
    pctFar: (100 * far) / total,
    litPixels: lit,
  };
}

async function checkPhysics() {
  return runPhysics(connect, DEMO_URL);
}

// The share of pixels more than 48 levels apart that each chapter still shows
// between the backends, in percent. Recorded 2026-12-09 after the additive discard was fixed
// (SwiftShader / real GPU): forge 0.81 / 0.77, gallery 0.57 / 0.57, atrium 3.38 / 3.39,
// pelican 2.01 / 2.07; the harbour was added on 2026-12-14 at 1.86 / 1.78 and the ash the
// same day at 1.10 / 1.13. Lowered on 2026-12-14, when the WebGL2 tangent frame of a normal map
// was found mirrored on both axes (it had lit every relief inside out on that backend, and the
// two backends disagreed wherever a normal map had a slope): forge 0.01 / 0.01, atrium 0.28 /
// 0.26, city 0.09 / 0.09, yggdrasil 0.02 / 0.03. Two chapters keep a share with its cause still
// open (REN-19): gallery 0.46 / 0.46, nearly all its screen-space reflection (0.07 with SSR
// off), and pelican 1.61 / 1.66, the silhouettes of fine geometry, where the two backends put
// their MSAA samples differently and WebGPU draws a non-opaque group single-sample. The rain
// chapter keeps 0.28 / 0.27 (hardware / SwiftShader) at tick 1500 after the articulated shadow,
// smoke, impact, follow-camera, per-shot lens and weather pass, with 98.61% / 98.58% of pixels
// within 16 levels; the remaining far share is fine facade windows, transparent assassins,
// smoke, rain and volume edges. Lower one when its cause is fixed.
const farCeilings = {
  forge: 0.1,
  gallery: 0.6,
  atrium: 0.4,
  pelican: 1.9,
  city: 0.15,
  yggdrasil: 0.1,
  rain: 0.3,
};

// The share of pixels within 16 levels of each other that a textured chapter may fall to,
// in percent, where every other chapter keeps 88. The harbour sat at 88.0–88.2 and went to
// 87.96 under SwiftShader on 2026-12-14, and was listed at 87.5; with the WebGL2 tangent frame
// of a normal map set right the same day its water's normals agree with WebGPU's and it reads
// 99.22 / 99.18 (hardware / SwiftShader), so the floor is 98.5. A ratchet like the ceilings
// above: a floor is only ever raised, when what causes that chapter's share is fixed (REN-19).
const withinFloors = { city: 98.5 };

async function checkCompare() {
  const browser = await connect();
  const results = [];
  const again = [];
  // --judge-repeat: on a real GPU the two readings are judged all the same, for an
  // environment its reader knows keeps the promise; it is the reader who says so
  const judgeRepeat = process.argv.includes("--judge-repeat");
  try {
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    // A software adapter cannot present to a canvas: letting the page try
    // WebGPU on its own canvas kills the page's WebGPU instance. Start the
    // page on WebGL2 and hand WebGPU back once it is up.
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: DEMO_URL });
    let started = false;
    for (let attempt = 0; attempt < 60 && !started; attempt += 1) {
      await new Promise((resolve) => setTimeout(resolve, 250));
      started = await browser.evaluate(() => typeof agentfield === "object" && agentfield !== null).catch(() => false);
    }
    if (!started) {
      console.error(`environment: the demo at ${DEMO_URL} did not start`);
      return 2;
    }
    await browser.evaluate(() => { Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor); });
    const scenes = ["studio", "lens", "forge", "gallery", "orrery", "physics", "atmosphere", "atrium", "solar", "assembly", "pelican", "blackhole", "city", "yggdrasil", "rain", "flange"];
    const leversOff = process.argv.includes("--levers-off");
    const flagValue = (flag) => { const at = process.argv.indexOf(flag); return at < 0 ? undefined : process.argv[at + 1]; };
    const only = flagValue("--only");
    const hook = flagValue("--hook");
    if (leversOff) console.log("levers off: both sides are read off renderers that never drew with the levers, at the page's tier without its four E6 levers (the tier the page had before 5.6d)");
    const render = (scene) => browser.evaluate(async ({ scene, leversOff, hook, compareSource, summarizeSource }) => {
      const frame = await (0, eval)(`(${compareSource})`)({ scene, leversOff, hook });
      return (0, eval)(`(${summarizeSource})`)(frame);
    }, { scene, leversOff, hook, engine: process.env.ENGINE_TARGET ?? null, compareSource: pageCompare.toString(), summarizeSource: pageSummarize.toString() });
    // --only names the chapters to read: they are drawn once each, since carry-over from
    // another chapter is what the whole list is for
    const chapters = only ? only.split(",").filter((id) => scenes.includes(id)) : scenes;
    if (only && chapters.length === 0) { console.error(`environment: --only names no chapter of ${scenes.join(", ")}`); return 2; }
    for (const scene of chapters) results.push(await render(scene));
    // The same chapters once more, in the opposite order, on the renderers that
    // have just drawn all of them: a chapter that then shows another picture
    // depends on what was drawn before it.
    if (!only) for (const scene of [...chapters].reverse()) again.push(await render(scene));
  } finally {
    await browser.close();
  }
  let failed = false;
  for (const outcome of [...results, ...again]) {
    if (outcome.fatal) {
      console.error(`environment: ${outcome.fatal}`);
      return 2;
    }
  }
  const backends = ["webgl2", "webgpu"];
  let carriedCount = 0;
  let unrepeatCount = 0;
  // Two draws of one plan may part on a few pixels where a sub-pixel edge falls
  // on a sample point: a real GPU settles those by rounding from one frame to
  // the next (the solar chapter's innermost guide does it on one pixel). On a
  // software adapter anything larger is state carried from one frame into the
  // next.
  const tieAllowance = 8;
  // The repeat and order rules promise that the same commands give the same
  // pixels. A software adapter keeps the promise, and there a frame that is not
  // the same frame drawn twice is the engine's doing. A real GPU does not: on it
  // a frame differs from its neighbours by a few dozen to a few hundred pixels
  // now and then while every call the page made on the device is the same, line
  // for line, and a chapter's first frames, drawn with freshly made pipelines,
  // differ more often than not (Apple M4 over Metal, 2026-12-27; design doc
  // §20.1). The two readings are printed there and not judged; parity between
  // the backends is judged everywhere. An adapter not known to be a real GPU is
  // judged as a software one.
  const softwareAdapter = /swiftshader|llvmpipe|softpipe|lavapipe|software|mesa offscreen/i;
  const adapters = [...new Set([...results, ...again].map((outcome) => outcome.adapter))];
  const realGpu = adapters.length > 0 && adapters.every((adapter) => adapter !== "" && !softwareAdapter.test(adapter));
  const judged = !realGpu || judgeRepeat;
  console.log(`adapter: ${adapters.join(" | ") || "not named"} — repeat and order ${!realGpu ? "are judged here (a software adapter gives the same pixels for the same commands)" : judged ? "are judged here as asked (--judge-repeat: this environment is known to give the same pixels for the same commands)" : "are read here and not judged (a real GPU does not give the same pixels for the same commands)"}`);
  const repeatOf = (outcome) => outcome.repeatPixels ?? backends.map((_, index) => (outcome.firstDigests[index] !== outcome.digests[index] ? Infinity : 0));
  // what a backend's first and second frame, or its two passes, differ by, in pixels
  const apart = (counts) => backends.map((backend, index) => ` ${backend} ${counts[index]}`).join(",");
  // what a tie was in, pixel by pixel (x,y and rgb before -> after), so that one seen in a log can be read afterwards
  const tieLines = (ties) => backends.flatMap((backend, index) => (ties?.[index]?.length ? [`    ${backend}: ${ties[index].join("; ")}`] : []));
  const unrepeated = (outcome) => backends.filter((_, index) => repeatOf(outcome)[index] > tieAllowance);
  const notJudged = judged ? "" : " — read, not judged on a real GPU";
  for (const outcome of again) {
    const repeat = unrepeated(outcome);
    unrepeatCount += repeat.length;
    failed ||= judged && repeat.length > 0;
    if (repeat.length > 0) console.log(`${outcome.name} drawn in the opposite order: its first frame differs from the second on ${repeat.join(", ")}${apart(repeatOf(outcome))} pixels${notJudged}`);
    else if (repeatOf(outcome).some((count) => count > 0)) {
      console.log(`${outcome.name} drawn in the opposite order, its two frames are${apart(repeatOf(outcome))} pixels apart (within ${tieAllowance}: a rasterization tie)`);
      for (const line of tieLines(outcome.repeatTies)) console.log(line);
    }
  }
  const afterAll = new Map(again.map((outcome) => [outcome.name, outcome]));
  for (const outcome of results) {
    // Untextured scenes must agree closely. Sampled textures narrow the
    // agreement: the two backends round mip levels differently when a texture
    // is minified, so textured scenes get their own, stated tolerance. Either
    // way almost no pixel may be far apart: that is a class of geometry one of
    // them leaves out, which the mean hides when the class is thin (the solar
    // chapter's orbit guides sat inside the textured tolerance until 2026-12-09).
    const [meanLimit, withinLimit] = outcome.textured ? [8, 88] : [0.5, 99];
    const farLimit = farCeilings[outcome.name.split(" ")[0]] ?? 0.5;
    const withinFloor = withinFloors[outcome.name.split(" ")[0]] ?? withinLimit;
    const same = outcome.glError === 0 && outcome.gpuErrors.length === 0 && outcome.deviceState === "alive" && outcome.litPixels > 1000 && outcome.meanAbsDiff <= meanLimit && outcome.pctWithin16 >= withinFloor && outcome.pctFar <= farLimit;
    const repeat = unrepeated(outcome);
    unrepeatCount += repeat.length;
    const other = afterAll.get(outcome.name);
    const order = other?.orderPixels ?? backends.map(() => 0);
    const carried = other ? backends.filter((_, index) => order[index] > tieAllowance) : [];
    carriedCount += carried.length;
    failed ||= !same || (judged && (repeat.length > 0 || carried.length > 0));
    const clean = same && (!judged || (repeat.length === 0 && carried.length === 0));
    console.log(`${outcome.name}: ${clean ? "match" : "MISMATCH"} (${outcome.textured ? "textured" : "untextured"} tolerance: mean <= ${meanLimit}, ${withinFloor}% within 16; at most ${farLimit}% of the pixels over 48 levels apart)`);
    if (repeat.length > 0) console.log(`  drawn again, the first frame differs from the second on: ${repeat.join(", ")}${apart(repeatOf(outcome))} pixels (first webgl2/webgpu ${outcome.firstDigests.join(" / ")})${notJudged}`);
    else if (repeatOf(outcome).some((count) => count > 0)) {
      console.log(`  drawn again, its two frames are${apart(repeatOf(outcome))} pixels apart (within ${tieAllowance}: a rasterization tie)`);
      for (const line of tieLines(outcome.repeatTies)) console.log(line);
    }
    if (carried.length > 0) {
      console.log(`  differs once the other chapters were drawn, on: ${carried.join(", ")}${apart(order)} pixels (then webgl2/webgpu ${other.digests.join(" / ")})${notJudged}`);
      // what the harness itself did to the chapter in each pass, to tell its own doing from a
      // renderer's (on 2026-12-14 both said none, and the harbour's white ground on its return was
      // the page's: a cached "coloured" marker that outlived its mesh)
      console.log(`  features taken out of the scene: first pass ${outcome.switched.join(", ") || "none"}, opposite pass ${other.switched.join(", ") || "none"}; differing between the backends: first pass ${outcome.neutralized.join(", ") || "none"}, opposite pass ${other.neutralized.join(", ") || "none"}`);
    }
    else if (other && order.some((count) => count > 0)) {
      console.log(`  after the other chapters,${apart(order)} pixels apart (within ${tieAllowance}: a rasterization tie)`);
      for (const line of tieLines(other.orderTies)) console.log(line);
    }
    console.log(`  ${outcome.size}, draws webgl2/webgpu ${outcome.draws.join("/")}, triangles ${outcome.triangles.join("/")}, state hash ${outcome.hashes ? outcome.hashes.join(" / ") : "n/a"}`);
    console.log(`  mean abs pixel difference ${outcome.meanAbsDiff.toFixed(3)}, ${outcome.pctWithin16.toFixed(2)}% of pixels within 16, ${outcome.pctFar.toFixed(2)}% over 48 levels apart, max ${outcome.maxDiff}, ${outcome.litPixels} lit pixels`);
    console.log(`  pixel digest webgl2/webgpu ${outcome.digests.join(" / ")}`);
    console.log(`  GL error ${outcome.glError}, WebGPU errors ${outcome.gpuErrors.length}, WebGPU device ${outcome.deviceState}`);
    if (outcome.switched.length > 0) console.log(`  declared on one backend only, switched off for both: ${outcome.switched.join(", ")}`);
    const merelyDifferent = outcome.neutralized.filter((key) => !outcome.switched.includes(key));
    if (merelyDifferent.length > 0) console.log(`  features whose values differ between the backends (reported, not switched): ${merelyDifferent.join(", ")}`);
    for (const message of outcome.gpuErrors.slice(0, 5)) console.log(`  ${message}`);
  }
  console.log(`repeat and order${notJudged}: ${results.length * 4 - carriedCount - unrepeatCount} of ${results.length * 4} backend pictures (${results.length} chapters, two backends, two passes) are the same frame drawn twice and the same after every other chapter`);
  return failed ? 1 : 0;
}

// ---------------------------------------------------------------- cost

// Runs inside the page. What one frame costs at each shadow softness: the
// reference scene (floor, twelve orbs, three shapes; no SSR, AO or bloom), a
// detached canvas for WebGL2 and an offscreen texture for WebGPU, one fixed
// plan per softness. With a scene the chapter is the page's own, loaded and
// seeked like compare does, at the tier the page applies; the page's share of
// a tick is timed around its seek over ticks that differ, submitted and not
// waited for. A frame is measured after completion (WebGL2 by reading
// one pixel, because its finish() only waits for a frame callback; WebGPU by
// finish), never at submission, and is reported as the median of the measured
// frames and as the fastest one: this machine's GPU is shared with the user's
// desktop, so the median moves with whatever else is running and the fastest
// frame is the number to compare between builds. The per-pass numbers come
// from each backend's own profile, whose syncs make them a ruler of their
// own: compare them with each other, not with the frame time.
async function pageCost(config) {
  const runtime = await import(`./runtime.js?check=${Date.now()}`);
  // the build the page would load on this device, or the one ENGINE_TARGET names
  const plain = `./engine.wasm?check=${Date.now()}`;
  const engineBytes = new Uint8Array(await runtime.engine_bytes(config.engine === "wasm" ? plain : `./engine-gc.wasm?check=${Date.now()}`, plain));
  const scene = (engine) => {
    engine.reset(9);
    engine.spawn({ shape: "cube", position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a });
    for (let index = 0; index < 12; index += 1) {
      const angle = index * Math.PI * 2 / 12;
      engine.spawn({ shape: "orb", position: [Math.cos(angle) * 3.5, 0.5, Math.sin(angle) * 3.5], scale: [0.5, 0.5, 0.5], color: 0x55ddff });
    }
    engine.spawn({ shape: "cube", position: [0, 1.4, 0], scale: [1.2, 1.2, 1.2], color: 0xffa94d });
    engine.spawn({ shape: "orb", position: [-2, 1.5, 1], scale: [0.7, 0.7, 0.7], color: 0xff6f91 });
    engine.spawn({ shape: "cube", position: [2, 1.8, -1], scale: [0.65, 0.65, 0.65], color: 0x9cf27d });
    engine.camera([8, 6, 10], [0, 0.5, 0]);
    engine.light([-4, 8, 5], 0xfff1d6);
  };
  const frames = config.frames;
  const median = (values) => {
    const sorted = [...values].sort((a, b) => a - b);
    return sorted[Math.floor(sorted.length / 2)];
  };
  // the plan is fixed, so every frame submits the same work
  const measure = async (draw) => {
    for (let frame = 0; frame < 8; frame += 1) await draw();
    const times = [];
    for (let frame = 0; frame < frames; frame += 1) {
      const started = performance.now();
      await draw();
      times.push(performance.now() - started);
    }
    return { median: median(times), fastest: Math.min(...times) };
  };
  // A frame alone, and in a run. Alone: the call that submits it, which is the CPU's share
  // (the bridge and the per-draw calls), and the wait for the GPU that follows it; the wait
  // comes after the frame, so a slow call is not the GPU throttling it. In a run: RUN frames
  // submitted one after the other and waited for once, the time divided by RUN, which is what
  // a frame costs while the page keeps the GPU busy; of these the work is the cleanest
  // quarter. `draw` is told the frame's number, so that two plans can take turns
  const RUN = 8;
  const measureRun = async (draw, wait) => {
    for (let frame = 0; frame < 2 * RUN; frame += 1) {
      draw(frame);
      await wait();
    }
    const alone = [];
    for (let frame = 0; frame < 10; frame += 1) {
      const started = performance.now();
      draw(frame);
      await wait();
      alone.push(performance.now() - started);
    }
    const runs = [];
    const calls = [];
    const samples = Math.max(4, Math.min(frames, 30));
    for (let sample = 0; sample < samples; sample += 1) {
      const started = performance.now();
      for (let frame = 0; frame < RUN; frame += 1) draw(sample * RUN + frame);
      const sent = performance.now();
      await wait();
      runs.push((performance.now() - started) / RUN);
      calls.push((sent - started) / RUN);
    }
    // the work is the mean of the fastest quarter of the runs: another user of the GPU (a
    // desktop, another browser) can only make a run slower, so the fastest are the cleanest
    const ordered = [...runs].sort((a, b) => a - b);
    const cleanest = ordered.slice(0, Math.max(1, Math.floor(ordered.length / 4)));
    return { run: median(runs), fastest: ordered[0], work: cleanest.reduce((sum, value) => sum + value, 0) / cleanest.length, median: median(alone), call: median(calls) };
  };
  const gpuErrors = [];
  const standin = { width: 0, height: 0, clientWidth: 768, clientHeight: 480, addEventListener() {} };
  let configuration = null;
  let current = null;
  let currentSize = "";
  const context = {
    configure(descriptor) { configuration = descriptor; },
    // a canvas gives a new texture every frame; the stand-in keeps one for as long as the
    // frame's size stands, and makes another when it changes
    getCurrentTexture() {
      const size = `${standin.width}x${standin.height}`;
      if (!current || currentSize !== size) {
        currentSize = size;
        current = configuration.device.createTexture({
          size: [standin.width, standin.height],
          format: configuration.format,
          usage: (configuration.usage ?? 0) | GPUTextureUsage.COPY_SRC,
        });
      }
      return current;
    },
    getCanvas() { return standin; },
  };
  standin.getContext = (kind) => (kind === "webgpu" ? context : null);
  const gpu = await runtime.create_webgpu_renderer(standin);
  if (!gpu) return { fatal: "requestAdapter() returned null, so WebGPU cannot be exercised" };
  gpu.device.addEventListener("uncapturederror", (event) => gpuErrors.push(String(event.error?.message ?? event.error)));
  let deviceState = "alive";
  gpu.device.lost.then((info) => { deviceState = `${info.reason}: ${info.message}`; });
  // A frame of `plan` and, when there is one, of `other` by turns. What a frame draws for a
  // scene that changed (the probe, the scene's table) is drawn only when the snapshot does,
  // so a frame read over one plan repeated leaves it out: two plans are alternated, as the
  // ticks of a scene that plays are
  const gpuFrame = async (plan, other) => {
    const graph = runtime.build_render_graph(plan);
    const otherGraph = other ? runtime.build_render_graph(other) : undefined;
    const frame = await measureRun((index) => {
      const second = index % 2 === 1 && other;
      gpu.render(second ? other : plan, second ? otherGraph : graph);
    }, () => gpu.finish());
    // the first profile of a page warms the caches, so it is run once before it is read
    await gpu.profilePasses(plan, graph, 2, other, otherGraph);
    // the profile only shares the frame out, and a heavy chapter pays its whole frame for
    // every frame of every prefix: sixteen are enough
    const profiled = await gpu.profilePasses(plan, graph, Math.min(frames, 16), other, otherGraph);
    // the profiler's own frame is not the page's; it says how the page's is shared
    return { ...frame, profiled: profiled.frameMs, baseline: profiled.baseline, passes: profiled.passes };
  };
  if (config.scene) {
    if (typeof agentfield === "undefined") return { fatal: "the demo did not start" };
    const meta = (agentfield.scenes ?? []).find((item) => item.id === config.scene);
    agentfield.loadScene(config.scene);
    agentfield.pause();
    const tick = meta && meta.compareTick > 0 ? meta.compareTick : 0;
    for (let step = 0; step < 8; step += 1) agentfield.seek((tick + 1 + step) % 720);
    const ticks = [];
    for (let frame = 0; frame < frames; frame += 1) {
      const started = performance.now();
      agentfield.seek((tick + 1 + frame * 37) % 720);
      ticks.push(performance.now() - started);
    }
    agentfield.seek(tick);
    // --hook "<js>": statements run in the page once the chapter stands at its tick and
    // before its plans are read: take one thing out of the chapter there and return its
    // name, and the reading says what that did to the frame's cost
    const hooked = config.hook
      ? await (0, eval)(`(async () => { ${config.hook} })()`)
      : null;
    const engine = agentfield.engine;
    const page = agentfield.renderer;
    const tier = { anisotropy: page.features.anisotropy ?? 1, volumeResolution: page.features.volumeResolution ?? 1, volumeSteps: page.features.volumeSteps ?? 48, parallaxOcclusion: (page.features.parallaxOcclusion ?? "off") !== "off", refraction: (page.features.refraction ?? "off") !== "off", sceneIndirect: (page.features.sceneIndirect ?? "off") !== "off", antialias: (page.features.antialias ?? "off") !== "off", ssrDenoise: (page.features.ssrDenoise ?? "off") !== "off", aoBilateral: (page.features.aoFilter ?? "blur-linear") !== "blur-linear", volumeDenoise: (page.features.volumeDenoise ?? "off") !== "off", sceneIndirectStride: agentfield.quality?.().sceneIndirectStride ?? 1 };
    // both stand-ins get the page's whole tier: until 2026-12-05 the WebGL2 one was
    // given the anisotropy alone, so its volume ran at full resolution with 48
    // steps while the WebGPU one ran at the page's half resolution with 64
    const glRenderer = runtime.create_webgl2_renderer(document.createElement("canvas"));
    glRenderer.setQuality(tier);
    const gl = glRenderer.gl;
    const scratch = new Uint8Array(4);
    // --scale reads the chapter at each of these sizes of its own frame: what does not move
    // with the pixels is the frame's fixed part (the draws, the vertices, each pass's own
    // cost), what moves with their square is the pixel work
    const authored = [engine.renderPlan().width, engine.renderPlan().height];
    // The chapter's second plan: the first tick after this one whose scene differs, and
    // where the chapter never moves, this scene with its first entity moved a hair (and put
    // back once the plan is read)
    const hash = engine.renderPlan().snapshotHashHex;
    const first = engine.observe().entities[0];
    const place = first ? [first.position.x, first.position.y, first.position.z] : null;
    let nextTick = -1;
    for (let step = 1; step <= 720; step += 1) {
      if (engine.renderAt(tick + step).snapshotHashHex !== hash) { nextTick = tick + step; break; }
    }
    const second = () => {
      if (nextTick >= 0) return engine.renderAt(nextTick);
      const plan = engine.renderPlan();
      engine.move(first.id, [place[0] + 0.01, place[1], place[2]]);
      const other = engine.renderPlan();
      engine.move(first.id, place);
      if (other.snapshotHashHex === plan.snapshotHashHex) throw new Error(`${config.scene}: the hair's move did not change the scene`);
      return other;
    };
    // a frame's profile in two: the plan and its second, by turns, summed where a name comes
    // more than once over a frame (each resolve, each lamp's shadow)
    const glProfile = async (plan, other) => {
      const graph = runtime.build_render_graph(plan);
      const otherGraph = runtime.build_render_graph(other);
      const draw = (index) => {
        if (index % 2 === 1) glRenderer.render(other, otherGraph);
        else glRenderer.render(plan, graph);
      };
      const frame = await measureRun(draw, () => { gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch); });
      glRenderer.setProfile(true);
      const samples = new Map();
      for (let count = 0; count < Math.min(frames, 16); count += 1) {
        draw(count);
        const sums = new Map();
        for (const mark of glRenderer.profileReport()) sums.set(mark.name, (sums.get(mark.name) ?? 0) + mark.ms);
        for (const [name, ms] of sums) {
          if (!samples.has(name)) samples.set(name, []);
          samples.get(name).push(ms);
        }
      }
      glRenderer.setProfile(false);
      gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch);
      return { frame, passes: [...samples].map(([name, times]) => ({ name, ms: median(times) })) };
    };
    const atSize = async (scale) => {
      const width = Math.max(64, Math.min(1920, Math.round(authored[0] * scale / 4) * 4));
      const height = Math.max(64, Math.min(1080, Math.round(authored[1] * scale / 4) * 4));
      engine.frameSize(width, height);
      engine.setRenderer(glRenderer);
      const glPlan = engine.renderAt(tick);
      const glNext = second();
      // what the frame asks for in the cost model's units, read off the plan and the tier alone
      const cost = runtime.frame_cost(glPlan, engine.installManifest(), tier);
      const { frame: glFrame, passes } = await glProfile(glPlan, glNext);
      const webgl2 = { ...glFrame, passes, error: glRenderer.getError() };
      const size = [gl.drawingBufferWidth, gl.drawingBufferHeight];
      const count = [glPlan.draws.length, glPlan.triangles];
      engine.setRenderer(gpu);
      gpu.setQuality(tier);
      const webgpu = await gpuFrame(engine.renderAt(tick), second());
      return { scale, size, count, cost, webgl2, webgpu };
    };
    const scales = config.scales ?? [1];
    const sizes = [];
    for (const scale of scales) sizes.push(await atSize(scale));
    engine.renderAt(tick);
    if (sizes[sizes.length - 1].scale !== 1) {
      engine.frameSize(authored[0], authored[1]);
      engine.setRenderer(glRenderer);
      engine.renderPlan();
    }
    const { size, count, cost, webgl2, webgpu } = sizes[sizes.length - 1];
    let ablation = null;
    if (config.ablate) {
      // What each environment feature costs in the frame: the chapter with one
      // feature switched off at a time, and with all of them off, against the
      // chapter as authored. Only the frame time is taken, with the same
      // completion sync as above, so the numbers add up roughly to the frame.
      const colour = (value) => (typeof value === "string" ? Number.parseInt(value.slice(1), 16) : value);
      const settings = { ...engine.observe().environment };
      for (const key of Object.keys(settings)) if (typeof settings[key] === "string" && settings[key].startsWith("#")) settings[key] = colour(settings[key]);
      const off = { ssrStrength: 0, aoStrength: 0, bloomStrength: 0, haze: 0, skyBackground: 0, shadowSoftness: 0, lampShadows: 0, gradeVignette: 0, gradeSaturation: 1, gradeContrast: 1 };
      const active = Object.keys(off).filter((key) => Math.abs(settings[key] - off[key]) > 1e-6);
      const variants = Object.fromEntries(active.map((key) => [key, { [key]: off[key] }]));
      variants.all = Object.fromEntries(active.map((key) => [key, off[key]]));
      ablation = { webgl2: {}, webgpu: {} };
      const withChange = (change) => { engine.environment({ ...settings, ...change }); return engine.renderPlan(); };
      engine.setRenderer(glRenderer);
      for (const [name, change] of Object.entries(variants)) {
        const plan = withChange(change);
        const graph = runtime.build_render_graph(plan);
        ablation.webgl2[name] = (await measure(() => { glRenderer.render(plan, graph); gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch); })).fastest;
      }
      engine.setRenderer(gpu);
      for (const [name, change] of Object.entries(variants)) {
        ablation.webgpu[name] = (await gpuFrame(withChange(change))).fastest;
      }
      engine.environment(settings);
    }
    engine.setRenderer(page);
    return { scene: config.scene, hooked, tick, nextTick, size, count, cost, page: { median: median(ticks), fastest: Math.min(...ticks) }, webgl2, webgpu, sizes, ablation, gpuErrors, deviceState };
  }
  const glRenderer = runtime.create_webgl2_renderer(document.createElement("canvas"));
  const glEngine = runtime.create_agent_field(engineBytes);
  scene(glEngine);
  glEngine.setRenderer(glRenderer);
  const gl = glRenderer.gl;
  const scratch = new Uint8Array(4);
  const webgl2 = [];
  let size = null;
  let count = null;
  for (const softness of config.softness) {
    glEngine.environment({ shadowSoftness: softness });
    const plan = glEngine.renderPlan();
    const graph = runtime.build_render_graph(plan);
    size = [gl.drawingBufferWidth, gl.drawingBufferHeight];
    count = [plan.draws.length, plan.triangles];
    const frame = await measure(() => {
      glRenderer.render(plan, graph);
      gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch);
    });
    glRenderer.setProfile(true);
    const samples = new Map();
    for (let frame = 0; frame < frames; frame += 1) {
      glRenderer.render(plan, graph);
      for (const mark of glRenderer.profileReport()) {
        if (!samples.has(mark.name)) samples.set(mark.name, []);
        samples.get(mark.name).push(mark.ms);
      }
    }
    glRenderer.setProfile(false);
    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch);
    webgl2.push({ softness, ...frame, passes: [...samples].map(([name, times]) => ({ name, ms: median(times) })), error: glRenderer.getError() });
  }
  const gpuEngine = runtime.create_agent_field(engineBytes);
  scene(gpuEngine);
  gpuEngine.setRenderer(gpu);
  const webgpu = [];
  for (const softness of config.softness) {
    gpuEngine.environment({ shadowSoftness: softness });
    webgpu.push({ softness, ...(await gpuFrame(gpuEngine.renderPlan())) });
  }
  return { size, count, webgl2, webgpu, gpuErrors, deviceState };
}

// Runs inside the page. The cost model's calibration: every scene of cost_scenes.mjs built on
// a fresh engine and read on both backends at each frame size, with its passes. A scene that
// does not build is reported by name and the run goes on.
async function pageCalibrate(config) {
  const runtime = await import(`./runtime.js?check=${Date.now()}`);
  // the build the page would load on this device, or the one ENGINE_TARGET names
  const plain = `./engine.wasm?check=${Date.now()}`;
  const engineBytes = new Uint8Array(await runtime.engine_bytes(config.engine === "wasm" ? plain : `./engine-gc.wasm?check=${Date.now()}`, plain));
  const build = (0, eval)(`(${config.scenesSource})`);
  const frames = config.frames;
  const median = (values) => {
    const sorted = [...values].sort((a, b) => a - b);
    return sorted[Math.floor(sorted.length / 2)];
  };
  // a frame alone and in a run of RUN frames closed by one wait, as pageCost reads it: the
  // cleanest quarter of the runs is the frame's work (draw is told the frame's number, so
  // two plans take turns)
  const RUN = 8;
  const measureRun = async (draw, wait) => {
    for (let frame = 0; frame < 2 * RUN; frame += 1) {
      draw(frame);
      await wait();
    }
    const alone = [];
    for (let frame = 0; frame < 10; frame += 1) {
      const started = performance.now();
      draw(frame);
      await wait();
      alone.push(performance.now() - started);
    }
    const runs = [];
    const calls = [];
    const samples = Math.max(4, Math.min(frames, 30));
    for (let sample = 0; sample < samples; sample += 1) {
      const started = performance.now();
      for (let frame = 0; frame < RUN; frame += 1) draw(sample * RUN + frame);
      const sent = performance.now();
      await wait();
      runs.push((performance.now() - started) / RUN);
      calls.push((sent - started) / RUN);
    }
    // the work is the mean of the fastest quarter of the runs: another user of the GPU (a
    // desktop, another browser) can only make a run slower, so the fastest are the cleanest
    const ordered = [...runs].sort((a, b) => a - b);
    const cleanest = ordered.slice(0, Math.max(1, Math.floor(ordered.length / 4)));
    return { run: median(runs), fastest: ordered[0], work: cleanest.reduce((sum, value) => sum + value, 0) / cleanest.length, median: median(alone), call: median(calls) };
  };
  const gpuErrors = [];
  const standin = { width: 0, height: 0, clientWidth: 768, clientHeight: 480, addEventListener() {} };
  let configuration = null;
  let current = null;
  let currentSize = "";
  const context = {
    configure(descriptor) { configuration = descriptor; },
    // a canvas gives a new texture every frame; the stand-in keeps one for as long as the
    // frame's size stands, and makes another when it changes
    getCurrentTexture() {
      const size = `${standin.width}x${standin.height}`;
      if (!current || currentSize !== size) {
        currentSize = size;
        current = configuration.device.createTexture({
          size: [standin.width, standin.height],
          format: configuration.format,
          usage: (configuration.usage ?? 0) | GPUTextureUsage.COPY_SRC,
        });
      }
      return current;
    },
    getCanvas() { return standin; },
  };
  standin.getContext = (kind) => (kind === "webgpu" ? context : null);
  const gpu = await runtime.create_webgpu_renderer(standin);
  if (!gpu) return { fatal: "requestAdapter() returned null, so WebGPU cannot be exercised" };
  gpu.device.addEventListener("uncapturederror", (event) => gpuErrors.push(String(event.error?.message ?? event.error)));
  let deviceState = "alive";
  gpu.device.lost.then((info) => { deviceState = `${info.reason}: ${info.message}`; });
  const page = agentfield.renderer;
  const tier = { anisotropy: page.features.anisotropy ?? 1, volumeResolution: page.features.volumeResolution ?? 1, volumeSteps: page.features.volumeSteps ?? 48, parallaxOcclusion: (page.features.parallaxOcclusion ?? "off") !== "off", refraction: (page.features.refraction ?? "off") !== "off", sceneIndirect: (page.features.sceneIndirect ?? "off") !== "off", antialias: (page.features.antialias ?? "off") !== "off", ssrDenoise: (page.features.ssrDenoise ?? "off") !== "off", aoBilateral: (page.features.aoFilter ?? "blur-linear") !== "blur-linear", volumeDenoise: (page.features.volumeDenoise ?? "off") !== "off", sceneIndirectStride: agentfield.quality?.().sceneIndirectStride ?? 1 };
  const glRenderer = runtime.create_webgl2_renderer(document.createElement("canvas"));
  const gl = glRenderer.gl;
  const scratch = new Uint8Array(4);
  // The scene's second plan: the same scene with its first entity moved a hair, read and put
  // back. What a frame draws for a scene that changed (the probe, the scene's table) is drawn
  // only when the snapshot does, so a frame read over one plan repeated leaves it out: the
  // two are alternated, as the ticks of a scene that plays are
  const second = (engine) => {
    const plan = engine.renderPlan();
    const first = engine.observe().entities[0];
    engine.move(first.id, [first.position.x + 0.01, first.position.y, first.position.z]);
    const other = engine.renderPlan();
    engine.move(first.id, [first.position.x, first.position.y, first.position.z]);
    if (other.snapshotHashHex === plan.snapshotHashHex) throw new Error("the hair's move did not change the scene");
    return other;
  };
  const read = async (engine, sceneTier) => {
    glRenderer.setQuality(sceneTier);
    engine.setRenderer(glRenderer);
    const plan = engine.renderPlan();
    // what the frame asks for in the cost model's units, read off the plan and the tier alone
    const cost = runtime.frame_cost(plan, engine.installManifest(), sceneTier);
    const glNext = second(engine);
    const glGraph = runtime.build_render_graph(plan);
    const glNextGraph = runtime.build_render_graph(glNext);
    const draw = (index) => {
      if (index % 2 === 1) glRenderer.render(glNext, glNextGraph);
      else glRenderer.render(plan, glGraph);
    };
    const glFrame = await measureRun(draw, () => { gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch); });
    glRenderer.setProfile(true);
    const samples = new Map();
    for (let frame = 0; frame < frames; frame += 1) {
      draw();
      // a name the frame leaves more than once (each resolve, each lamp's shadow) is summed over the frame
      const sums = new Map();
      for (const mark of glRenderer.profileReport()) sums.set(mark.name, (sums.get(mark.name) ?? 0) + mark.ms);
      for (const [name, ms] of sums) {
        if (!samples.has(name)) samples.set(name, []);
        samples.get(name).push(ms);
      }
    }
    glRenderer.setProfile(false);
    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch);
    const webgl2 = { ...glFrame, passes: [...samples].map(([name, times]) => ({ name, ms: median(times) })), error: glRenderer.getError() };
    const size = [gl.drawingBufferWidth, gl.drawingBufferHeight];
    const count = [plan.draws.length, plan.triangles];
    engine.setRenderer(gpu);
    gpu.setQuality(sceneTier);
    // the renderer was swapped under the plan: asking the engine for the plan again is what
    // brings the new renderer's installation up to date, as it does for a chapter in pageCost
    const swapped = engine.renderPlan();
    const graph = runtime.build_render_graph(swapped);
    const swappedNext = second(engine);
    const nextGraph = runtime.build_render_graph(swappedNext);
    const frame = await measureRun((index) => {
      if (index % 2 === 1) gpu.render(swappedNext, nextGraph);
      else gpu.render(swapped, graph);
    }, () => gpu.finish());
    // the first profile of a page warms the caches, so it is run once before it is read
    await gpu.profilePasses(swapped, graph, 2, swappedNext, nextGraph);
    const profiled = await gpu.profilePasses(swapped, graph, Math.min(frames, 60), swappedNext, nextGraph);
    const webgpu = { ...frame, profiled: profiled.frameMs, baseline: profiled.baseline, passes: profiled.passes };
    return { size, count, cost, webgl2, webgpu };
  };
  const scenes = [];
  for (const scene of config.scenes) {
    const sizes = [];
    for (const scale of config.scales) {
      const engine = runtime.create_agent_field(engineBytes);
      // a calibration scene is read with the probe on a stride of one, so that a changed scene
      // draws all six faces and the cost of a face is read with the most signal there is; a
      // chapter's own stride is a lever the model reads
      const sceneTier = { ...tier, sceneIndirectStride: 1, ...(scene.tier ?? {}) };
      try {
        build(engine, scene.name);
        engine.frameSize(Math.max(64, Math.round(768 * scale / 4) * 4), Math.max(64, Math.round(480 * scale / 4) * 4));
        sizes.push({ scale, ...(await read(engine, sceneTier)) });
      } catch (error) {
        sizes.push({ scale, error: `${String(error?.message ?? error)} | ${String(error?.stack ?? "").split("\n").slice(1, 5).join(" / ")}` });
        break;
      }
    }
    scenes.push({ name: scene.as ?? scene.name, about: scene.about, tier: scene.tier ?? null, sizes });
  }
  // the statement the units were counted against travels with the measurements, so a fit
  // never needs a build
  return { tier, frames, model: runtime.cost_statement(), scenes, gpuErrors, deviceState };
}

// The session's own reading of the lightest frame, as the calibration reads it: what a frame
// with nothing in it but the passes costs here and now, and what the model says it costs. What
// such a frame costs is the machine's state as much as the GPU's (on the machine the model was
// calibrated on it read 2.46 ms in one session and 4.55 in another, a day apart, with the
// heavy frames the same in both), so a chapter is read twice: as it is, and as it stands over
// this frame; the second reading is what does not move with the machine's state
async function readReference(browser, frames) {
  const outcome = await browser.evaluate(pageCalibrate, { frames, scales: [1], scenes: [{ name: "bare", about: "", tier: null }], scenesSource: calibrationScene.toString(), engine: process.env.ENGINE_TARGET ?? null });
  const size = outcome.scenes?.[0]?.sizes?.[0];
  if (outcome.fatal || !size || size.error) return null;
  return {
    webgl2: size.webgl2.work,
    webgpu: size.webgpu.work,
    model: { webgl2: size.cost.webgl2.total, webgpu: size.cost.webgpu.total },
  };
}

// what a chapter's frame is allowed over what was recorded of it without being a regression:
// a tenth, and the scatter of the readings themselves
const FRAMES_NOISE = 0.5;

// what a chapter's frame stands over the session's lightest one, on both backends
function standsOver(outcome, reference) {
  if (!reference) return null;
  return { webgl2: outcome.webgl2.work - reference.webgl2, webgpu: outcome.webgpu.work - reference.webgpu };
}

// Every chapter's frame in one page, against the budgets: `cost --scene all` reads each chapter
// as `--scene <id>` does and holds the measured frame of each backend to what was recorded for
// the environment (`--environment`, hardware unless named; the browser is CDP_URL's), with
// `--record` writing that record instead of reading it. The lines at the end are one per
// chapter and backend, for the criteria runner to read
async function checkFrames({ frames, json, environment, record }) {
  const browser = await connect();
  const outcomes = [];
  let opening = null;
  let closing = null;
  try {
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    // the page must not try to present WebGPU to its own canvas: on a software adapter it
    // loses its WebGPU instance, and on any other it competes with the stand-ins
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: DEMO_URL });
    await waitForPage(browser);
    await browser.evaluate(() => { Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor); });
    await browser.evaluate(() => {
      if (typeof agentfield === "object" && agentfield !== null) agentfield.pause();
    });
    const ids = await browser.evaluate(() => (agentfield.scenes ?? []).filter((item) => !item.hidden).map((item) => item.id));
    if (ids.length === 0) return { fatal: "the demo did not start" };
    // the lightest frame opens and closes the run
    opening = await readReference(browser, frames);
    for (const scene of ids) {
      outcomes.push(await browser.evaluate(pageCost, { softness: [0, 0.8], frames, scene, ablate: false, scales: null, engine: process.env.ENGINE_TARGET ?? null }));
    }
    closing = await readReference(browser, frames);
  } finally {
    await browser.close();
  }
  const fatal = outcomes.find((outcome) => outcome.fatal);
  if (fatal) {
    console.error(`environment: ${fatal.fatal}`);
    return 2;
  }
  const budgets = await readBudgets();
  if (!budgets) return 2;
  if (record) {
    budgets.measuredAt ??= {};
    budgets.measuredAt[environment] = new Date().toISOString();
    if (opening && closing) {
      budgets.reference ??= {};
      budgets.reference[environment] = { ...opening, closing: { webgl2: closing.webgl2, webgpu: closing.webgpu } };
    }
    for (const outcome of outcomes) {
      budgets.chapters[outcome.scene] ??= {};
      budgets.chapters[outcome.scene].measured ??= {};
      budgets.chapters[outcome.scene].measured[environment] = { at: outcome.nextTick, size: outcome.size, webgl2: outcome.webgl2.work, webgpu: outcome.webgpu.work, over: standsOver(outcome, opening), alone: { webgl2: outcome.webgl2.median, webgpu: outcome.webgpu.median } };
    }
    await writeFile(BUDGETS, `${JSON.stringify(budgets, null, 1)}\n`);
  }
  if (json) await writeFile(json, `${JSON.stringify({ at: new Date().toISOString(), cdp: CDP_URL, demo: DEMO_URL, environment, frames, scenes: outcomes }, null, 1)}\n`);
  console.log(`frames: ${environment} at ${CDP_URL}, ${outcomes.length} chapters, ${frames} frames after completion (median ms), ${record ? "recorded in" : "against"} ${BUDGETS.pathname}${!record && budgets.measuredAt?.[environment] ? ` (recorded ${budgets.measuredAt[environment]})` : ""}`);
  if (opening && closing) {
    const drift = BACKENDS.map((backend) => `${backend} ${opening[backend].toFixed(2)} → ${closing[backend].toFixed(2)} ms`).join(", ");
    console.log(`  the lightest frame opened and closed the run: ${drift}${opening.model ? ` (the model says ${opening.model.webgl2.toFixed(2)} / ${opening.model.webgpu.toFixed(2)})` : ""}`);
  }
  const reference = budgets.reference?.[environment];
  let failed = false;
  const readings = [];
  for (const outcome of outcomes) {
    const cells = [];
    for (const backend of BACKENDS) {
      const entry = outcome[backend];
      const model = outcome.cost?.[backend].total;
      const budget = budgets.chapters[outcome.scene]?.measured?.[environment];
      // dearer than recorded only if the frame is so as it is and as it stands over the
      // session's lightest frame: the first reading moves with the machine's state on a light
      // frame, the second on a heavy one, and neither hides work the chapter itself gained
      const asItIs = Number.isFinite(budget?.[backend]) ? entry.work - budget[backend] * BUDGET_TOLERANCE : null;
      const stood = Number.isFinite(budget?.over?.[backend]) && Number.isFinite(reference?.[backend]) && opening ? entry.work - opening[backend] - budget.over[backend] * BUDGET_TOLERANCE : null;
      const over = record || asItIs === null ? null : asItIs > FRAMES_NOISE && stood !== null && stood > FRAMES_NOISE;
      const share = Number.isFinite(asItIs) ? `, ${Math.round((entry.work / budget[backend] - 1) * 100) >= 0 ? "+" : ""}${Math.round((entry.work / budget[backend] - 1) * 100)}% of ${budget[backend].toFixed(2)}${stood === null ? "" : `; ${Math.round((stood + budget.over[backend] * BUDGET_TOLERANCE) / Math.max(budget.over[backend], 0.01) * 100)}% of ${budget.over[backend].toFixed(2)} over the lightest frame`}` : "";
      const verdict = over === null ? "pass" : over ? "FAIL" : "pass";
      failed ||= over === true;
      cells.push(`${backend} ${entry.work.toFixed(2)} ms in a run, ${entry.median.toFixed(2)} ms alone${Number.isFinite(model) ? ` (model ${model.toFixed(2)})` : ""}${share} ${verdict}`);
      readings.push(`  frames ${outcome.scene} ${backend} ${verdict}`);
    }
    failed ||= outcome.gpuErrors.length > 0 || outcome.deviceState !== "alive";
    console.log(`  ${outcome.scene.padEnd(10)} tick ${outcome.tick} then ${outcome.nextTick}, ${outcome.size.join("x")}   ${cells.join("   ")}`);
    for (const message of outcome.gpuErrors.slice(0, 3)) console.log(`    ${message}`);
  }
  for (const reading of readings) console.log(reading);
  for (const message of outcomes.flatMap((outcome) => outcome.gpuErrors).slice(0, 5)) console.log(`  ${message}`);
  return failed ? 1 : 0;
}

async function checkCost() {
  const usage = "usage: node scripts/check/gpu.mjs cost [--soft 0,0.8] [--frames 40] [--limit webgl2=3.9,webgpu=5.3] [--scene <id>|all [--hook \"<js>\"] [--ablate] [--model] [--environment hardware] [--record]] [--calibrate [--only a,b]] [--scale 0.5,0.75,1] [--json <file>]";
  let softness = [0, 0.8];
  let frames = 40;
  let scene = null;
  let ablate = false;
  let model = false;
  let environment = "hardware";
  let record = false;
  let scales = null;
  let json = null;
  let calibrate = false;
  let only = null;
  let hook = null;
  const limits = {};
  for (let index = 3; index < process.argv.length; index += 2) {
    const flag = process.argv[index];
    const value = process.argv[index + 1];
    if (flag === "--soft" && value) {
      softness = value.split(",").map(Number);
    } else if (flag === "--frames" && value) {
      frames = Number(value);
    } else if (flag === "--limit" && value) {
      for (const entry of value.split(",")) {
        const [backend, ms] = entry.split("=");
        limits[backend] = Number(ms);
      }
    } else if (flag === "--scene" && value) {
      scene = value;
    } else if (flag === "--scale" && value) {
      scales = value.split(",").map(Number);
    } else if (flag === "--json" && value) {
      json = value;
    } else if (flag === "--only" && value) {
      only = value;
    } else if (flag === "--hook" && value) {
      hook = value;
    } else if (flag === "--calibrate") {
      // a flag without a value
      calibrate = true;
      index -= 1;
    } else if (flag === "--ablate") {
      // a flag without a value
      ablate = true;
      index -= 1;
    } else if (flag === "--model") {
      // a flag without a value
      model = true;
      index -= 1;
    } else if (flag === "--record") {
      // a flag without a value
      record = true;
      index -= 1;
    } else if (flag === "--environment" && value) {
      environment = value;
    } else {
      console.error(usage);
      return 2;
    }
  }
  if (softness.length === 0 || softness.some((value) => !Number.isFinite(value) || value < 0 || value > 1) || !Number.isInteger(frames) || frames < 1 || (scales !== null && (scales.length === 0 || scales.some((value) => !Number.isFinite(value) || value <= 0 || value > 4)))) {
    console.error(usage);
    return 2;
  }
  if (calibrate) return checkCalibrate({ frames, scales: scales ?? [0.5, 1], json, only });
  if (scene === "all") return checkFrames({ frames, json, environment, record });
  const browser = await connect();
  let outcome;
  let reference = null;
  try {
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    // Same reason as in compare: the page must not try to present WebGPU to
    // its own canvas on a software adapter, or it loses its WebGPU instance.
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: DEMO_URL });
    await waitForPage(browser);
    await browser.evaluate(() => { Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor); });
    // the page's own demo must not compete for the GPU while the cost is measured
    await browser.evaluate(() => {
      if (typeof agentfield === "object" && agentfield !== null) agentfield.pause();
    });
    // with --model the lightest frame is read first, as the criterion reads a chapter twice
    reference = model ? await readReference(browser, frames) : null;
    outcome = await browser.evaluate(pageCost, { softness, frames, scene, ablate, scales, hook, engine: process.env.ENGINE_TARGET ?? null });
  } finally {
    await browser.close();
  }
  if (outcome.fatal) {
    console.error(`environment: ${outcome.fatal}`);
    return 2;
  }
  // --json keeps what the page read, every size and every pass, for a fit of the cost model
  if (json) await writeFile(json, `${JSON.stringify({ at: new Date().toISOString(), cdp: CDP_URL, demo: DEMO_URL, frames, ...outcome }, null, 1)}\n`);
  const passes = (list) => list.length === 0 ? "" : `   ${list.map((entry) => `${entry.name} ${entry.ms.toFixed(2)}`).join("  ")}`;
  let failed = outcome.gpuErrors.length > 0 || outcome.deviceState !== "alive";
  if (outcome.scene) {
    console.log(`cost: ${outcome.scene} scene${outcome.hooked ? `, ${outcome.hooked}` : ""} at tick ${outcome.tick}, ${outcome.size.join("x")}, ${outcome.count[0]} draws, ${outcome.count[1]} triangles, ${frames} frames after completion (median, fastest)`);
    console.log(`  page    the page's own share of a tick, submitted and not waited for   ${outcome.page.median.toFixed(2)} ms, fastest ${outcome.page.fastest.toFixed(2)}`);
    for (const [backend, entry] of [["webgl2", outcome.webgl2], ["webgpu", outcome.webgpu]]) {
      const error = entry.error > 0 ? `   GL error ${entry.error}` : "";
      const split = Number.isFinite(entry.call) ? `, the call ${entry.call.toFixed(2)} and the wait ${(entry.median - entry.call).toFixed(2)}` : "";
      console.log(`  ${backend.padEnd(6)} frame ${entry.median.toFixed(2)} ms alone${split}, ${entry.run.toFixed(2)} ms in a run of 8 (the frame's work), fastest ${entry.fastest.toFixed(2)}${error}${passes(entry.passes)}`);
      failed ||= entry.error > 0;
    }
    // what the cost model says the frame costs, read off the plan and the tier alone with
    // the table the build froze, against what was measured: the frame, and pass by pass
    // (a pass the backend's profiler does not name is given alone)
    if (outcome.cost) {
      const closing = { shadow: "shadowed", lampShadow: "lampShadowed", volume: "volumes" };
      for (const backend of BACKENDS) {
        const estimate = outcome.cost[backend];
        const entry = outcome[backend];
        const measured = measuredPasses(entry);
        const share = (estimate.total - entry.work) / entry.work;
        // within a quarter of the frame as it is, or of what it stands over the session's
        // lightest frame: the machine's state is in the first reading, on a light frame
        let within = Math.abs(share) <= COST_TOLERANCE;
        if (!within && reference) {
          const stood = entry.work - reference[backend];
          const said = estimate.total - reference.model[backend];
          within = Math.abs(said - stood) <= COST_TOLERANCE * Math.abs(stood) + FRAMES_NOISE;
        }
        const byPass = estimate.passes.map((pass) => {
          const found = measured.get(backend === "webgl2" ? (closing[pass.name] ?? pass.name) : pass.name);
          return `${pass.name} ${pass.ms.toFixed(2)}${found === undefined ? "" : `/${found.toFixed(2)}`}`;
        });
        console.log(`  ${backend.padEnd(6)} model ${estimate.total.toFixed(2)} ms from the plan alone against ${entry.work.toFixed(2)} of work (${share >= 0 ? "+" : ""}${Math.round(share * 100)}%, ${within ? "within" : "OUTSIDE"} ±${Math.round(COST_TOLERANCE * 100)}%): ${byPass.join("  ")}`);
        if (model) failed ||= !within;
      }
    }
    if (outcome.sizes.length > 1) {
      console.log("  by the frame's size (webgl2 / webgpu, ms a frame in a run of 8): " + outcome.sizes.map((entry) => `${entry.scale.toFixed(2)}x ${entry.size.join("x")} ${entry.webgl2.run.toFixed(2)} / ${entry.webgpu.run.toFixed(2)}`).join("; "));
      for (const [backend, pick] of [["webgl2", (entry) => entry.webgl2.run], ["webgpu", (entry) => entry.webgpu.run]]) {
        const points = outcome.sizes.map((entry) => [entry.size[0] * entry.size[1] / 1e6, pick(entry)]);
        const meanX = points.reduce((sum, point) => sum + point[0], 0) / points.length;
        const meanY = points.reduce((sum, point) => sum + point[1], 0) / points.length;
        const slope = points.reduce((sum, point) => sum + (point[0] - meanX) * (point[1] - meanY), 0) / Math.max(1e-9, points.reduce((sum, point) => sum + (point[0] - meanX) ** 2, 0));
        console.log(`  ${backend.padEnd(6)} a least-squares line over megapixels: ${(meanY - slope * meanX).toFixed(2)} ms fixed and ${slope.toFixed(1)} ms per megapixel`);
      }
    }
    if (outcome.ablation) {
      console.log("  what switching one environment feature off saves in the fastest frame (all of them off at the end):");
      for (const [backend, entry] of [["webgl2", outcome.webgl2], ["webgpu", outcome.webgpu]]) {
        const found = outcome.ablation[backend];
        const names = Object.keys(found).filter((name) => name !== "all").sort((a, b) => (entry.fastest - found[a]) - (entry.fastest - found[b]));
        console.log(`    ${backend.padEnd(6)} ${entry.fastest.toFixed(2)} ms as authored, ${found.all.toFixed(2)} ms with all off | ${names.map((name) => `${name} ${(entry.fastest - found[name]).toFixed(2)}`).join(", ")}`);
      }
    }
    for (const message of outcome.gpuErrors.slice(0, 5)) console.log(`  ${message}`);
    if (outcome.deviceState !== "alive") console.log(`  WebGPU device ${outcome.deviceState}`);
    return failed ? 1 : 0;
  }
  console.log(`cost: reference scene at ${outcome.size.join("x")}, ${outcome.count[0]} draws, ${outcome.count[1]} triangles, ${frames} frames after completion (median, fastest)`);
  for (const [backend, results] of [["webgl2", outcome.webgl2], ["webgpu", outcome.webgpu]]) {
    for (const entry of results) {
      const limit = limits[backend];
      const over = entry === results[results.length - 1] && limit !== undefined && entry.median > limit;
      failed ||= over;
      const error = entry.error > 0 ? `   GL error ${entry.error}` : "";
      console.log(`  ${backend.padEnd(6)} softness ${entry.softness.toFixed(1)}   frame ${entry.median.toFixed(2)} ms, fastest ${entry.fastest.toFixed(2)}${limit !== undefined && entry === results[results.length - 1] ? ` (limit ${limit})` : ""}${over ? "   OVER THE LIMIT" : ""}${error}${passes(entry.passes)}`);
      failed ||= entry.error > 0;
    }
    const first = results[0];
    const last = results[results.length - 1];
    if (first !== last) {
      const added = last.median - first.median;
      const gained = last.fastest - first.fastest;
      console.log(`  ${backend.padEnd(6)} softness ${last.softness.toFixed(1)} against ${first.softness.toFixed(1)}: median ${added >= 0 ? "+" : ""}${added.toFixed(2)} ms, fastest ${gained >= 0 ? "+" : ""}${gained.toFixed(2)} ms (${added >= 0 ? "+" : ""}${(added / first.median * 100).toFixed(0)}%)`);
    }
  }
  for (const message of outcome.gpuErrors.slice(0, 5)) console.log(`  ${message}`);
  if (outcome.deviceState !== "alive") console.log(`  WebGPU device ${outcome.deviceState}`);
  const opening = outcome.scenes.find((scene) => scene.name === "bare");
  const closing = outcome.scenes.find((scene) => scene.name === "bare-again");
  if (opening && closing && !opening.sizes.at(-1).error && !closing.sizes.at(-1).error) {
    const readings = ["webgl2", "webgpu"].map((backend) => {
      const first = opening.sizes.at(-1)[backend].work;
      const last = closing.sizes.at(-1)[backend].work;
      return `${backend} ${first.toFixed(2)} → ${last.toFixed(2)} ms (${last >= first ? "+" : ""}${Math.round((last / first - 1) * 100)}%)`;
    });
    console.log(`  the bare frame opened and closed the run: ${readings.join(", ")}`);
  }
  return failed ? 1 : 0;
}

// The calibration run: the scenes are built in the page (the engine there is the page's
// build) and read as `cost --scene` reads a chapter, on the same stand-ins and at the page's
// tier. What each scene adds is read as a difference in the fit, not here.
async function checkCalibrate({ frames, scales, json, only }) {
  const browser = await connect();
  let outcome;
  try {
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: DEMO_URL });
    await waitForPage(browser);
    await browser.evaluate(() => { Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor); });
    await browser.evaluate(() => {
      if (typeof agentfield === "object" && agentfield !== null) agentfield.pause();
    });
    const selected = CALIBRATION.filter((scene) => !only || only.split(",").includes(scene.name));
    // the lightest frame closes the run as it opened it: a frame with nothing in it but the
    // passes is where a change in the machine's state shows whole, and the fit holds the two
    // readings against each other before it trusts anything between them
    const opening = selected.find((scene) => scene.name === "bare");
    const scenes = opening ? [...selected, { ...opening, as: "bare-again" }] : selected;
    outcome = await browser.evaluate(pageCalibrate, { frames, scales, scenes, scenesSource: calibrationScene.toString(), engine: process.env.ENGINE_TARGET ?? null });
  } finally {
    await browser.close();
  }
  if (outcome.fatal) {
    console.error(`environment: ${outcome.fatal}`);
    return 2;
  }
  // the record is kept whole and unindented: it is the evidence a fit and the test that repeats
  // it read, every size's statement and both backends' readings, and it changes whole each time
  if (json) await writeFile(json, `${JSON.stringify({ at: new Date().toISOString(), cdp: CDP_URL, demo: DEMO_URL, ...outcome })}\n`);
  console.log(`calibration: ${outcome.scenes.length} scenes at ${scales.map((scale) => `${scale.toFixed(2)}x`).join(", ")} of 768x480, ${frames} frames after completion (median ms)`);
  console.log(`  tier ${JSON.stringify(outcome.tier)}`);
  let failed = outcome.gpuErrors.length > 0 || outcome.deviceState !== "alive";
  for (const scene of outcome.scenes) {
    const last = scene.sizes[scene.sizes.length - 1];
    if (last.error) {
      console.log(`  ${scene.name.padEnd(16)} did not build: ${last.error.slice(0, 400)}`);
      failed = true;
      continue;
    }
    const cell = (backend) => scene.sizes.map((size) => `${size[backend].run.toFixed(2)}`).join(" → ").padStart(15);
    const call = (backend) => `${last[backend].call.toFixed(2)}`;
    for (const size of scene.sizes) for (const backend of ["webgl2", "webgpu"]) if (size[backend].error > 0) failed = true;
    console.log(`  ${scene.name.padEnd(16)} webgl2 ${cell("webgl2")} (call ${call("webgl2")})   webgpu ${cell("webgpu")} (call ${call("webgpu")})   ${scene.about}`);
    if (outcome.scenes.length <= 6) {
      for (const backend of ["webgl2", "webgpu"]) console.log(`      ${backend.padEnd(6)} ${last[backend].passes.map((entry) => `${entry.name} ${entry.ms.toFixed(2)}`).join("  ")}`);
    }
  }
  for (const message of outcome.gpuErrors.slice(0, 5)) console.log(`  ${message}`);
  if (outcome.deviceState !== "alive") console.log(`  WebGPU device ${outcome.deviceState}`);
  return failed ? 1 : 0;
}

// ---------------------------------------------------------------- paired

// What the default path costs is read here. The same chapter of two builds,
// the pages alternating round by round so that the machine's drift cancels.
// A real GPU showed nothing when an optional branch with texture reads sat in
// the volume march loop unexecuted; SwiftShader ran that pass 3.65 times
// slower, which is what this mode is for.
async function pageProfile(args) {
  agentfield.loadScene(args.scene);
  agentfield.pause();
  agentfield.engine.renderPlan();
  const result = await agentfield.profile(args.frames);
  const matched = result.passes.filter((pass) => new RegExp(args.pattern, "i").test(pass.name));
  return { frameMs: result.frameMs, passMs: matched.reduce((total, pass) => total + pass.ms, 0), method: result.method };
}

// The same through an offscreen WebGPU standin: the page has started on
// WebGL2 and the standin draws the plan of the chapter the page just loaded.
async function standinProfile(args) {
  const runtime = await import(`./runtime.js?paired=${Date.now()}`);
  const standin = { width: 0, height: 0, clientWidth: 768, clientHeight: 480, addEventListener() {} };
  let configuration = null;
  const context = {
    configure(descriptor) { configuration = descriptor; },
    getCurrentTexture() {
      return configuration.device.createTexture({ size: [standin.width, standin.height], format: configuration.format, usage: (configuration.usage ?? 0) | GPUTextureUsage.COPY_SRC });
    },
    getCanvas() { return standin; },
  };
  standin.getContext = (kind) => (kind === "webgpu" ? context : null);
  const gpu = await runtime.create_webgpu_renderer(standin);
  if (!gpu) throw new Error("requestAdapter() returned null, so the WebGPU standin cannot be built");
  const page = agentfield.renderer.features;
  gpu.setQuality({ anisotropy: page.anisotropy ?? 1, volumeResolution: page.volumeResolution ?? 1, volumeSteps: page.volumeSteps ?? 48, parallaxOcclusion: (page.parallaxOcclusion ?? "off") !== "off", refraction: (page.refraction ?? "off") !== "off", sceneIndirect: (page.sceneIndirect ?? "off") !== "off", antialias: (page.antialias ?? "off") !== "off", ssrDenoise: (page.ssrDenoise ?? "off") !== "off", aoBilateral: (page.aoBilateral ?? false) === true, volumeDenoise: (page.volumeDenoise ?? false) === true });
  agentfield.loadScene(args.scene);
  agentfield.pause();
  agentfield.engine.setRenderer(gpu);
  try {
    const plan = agentfield.engine.renderPlan();
    const graph = runtime.build_render_graph(plan);
    const profiled = await gpu.profilePasses(plan, graph, args.frames);
    const passes = profiled.passes ?? profiled;
    const matched = passes.filter((pass) => new RegExp(args.pattern, "i").test(pass.name));
    return { frameMs: profiled.frameMs, passMs: matched.reduce((total, pass) => total + pass.ms, 0), method: profiled.method ?? "prefix" };
  } finally {
    agentfield.engine.setRenderer(agentfield.renderer);
  }
}

async function checkPaired() {
  const usage = "usage: node scripts/check/gpu.mjs paired <before URL> <after URL> [--frames 30] [--rounds 3] [--scenes a,b] [--pass volume] [--limit 10] [--webgl2 | --standin]";
  const urls = [];
  let frames = 30;
  let rounds = 3;
  let scenes = null;
  let pattern = null;
  let limit = null;
  let standin = false;
  let webgl2 = false;
  for (let index = 3; index < process.argv.length; index += 1) {
    const flag = process.argv[index];
    const value = process.argv[index + 1];
    if (!flag.startsWith("--") && urls.length < 2) {
      urls.push(flag);
    } else if (flag === "--frames" && value) {
      frames = Number(value);
      index += 1;
    } else if (flag === "--rounds" && value) {
      rounds = Number(value);
      index += 1;
    } else if (flag === "--scenes" && value) {
      scenes = value.split(",");
      index += 1;
    } else if (flag === "--pass" && value) {
      pattern = value;
      index += 1;
    } else if (flag === "--limit" && value) {
      limit = Number(value);
      index += 1;
    } else if (flag === "--standin") {
      standin = true;
    } else if (flag === "--webgl2") {
      webgl2 = true;
    } else {
      console.error(usage);
      return 2;
    }
  }
  if (urls.length !== 2 || !Number.isInteger(frames) || frames < 1 || !Number.isInteger(rounds) || rounds < 1 || (limit !== null && !(limit >= 0)) || (standin && webgl2)) {
    console.error(usage);
    return 2;
  }
  const open = async (url) => {
    const page = await connect();
    await page.send("Page.enable");
    await page.send("Network.enable");
    await page.send("Network.setCacheDisabled", { cacheDisabled: true });
    if (standin || webgl2) {
      // the page must not try to present WebGPU to its own canvas on a software
      // adapter, or it loses the instance the standin needs; --webgl2 keeps it
      // hidden, so the page stays on the path a visitor without WebGPU gets
      await page.send("Page.addScriptToEvaluateOnNewDocument", {
        source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
      });
    }
    await page.send("Page.navigate", { url: pinnedFrame(url) });
    let ready = false;
    let last = "";
    for (let attempt = 0; attempt < 120 && !ready; attempt += 1) {
      await new Promise((resolve) => setTimeout(resolve, 500));
      ready = await page.evaluate((hide) => typeof agentfield === "object" && agentfield !== null && Array.isArray(agentfield.scenes) && typeof agentfield.profile === "function" && (!hide || typeof window.__gpuDescriptor === "object"), standin || webgl2).catch((error) => { last = error.message; return false; });
    }
    if (!ready) {
      await page.close();
      throw new Error(`the demo at ${url} did not start${last ? `: ${last.slice(0, 300)}` : ""}`);
    }
    if (standin) await page.evaluate(() => { Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor); });
    return page;
  };
  const table = new Map();
  for (let round = 0; round < rounds; round += 1) {
    for (const name of round % 2 ? ["after", "before"] : ["before", "after"]) {
      const page = await open(urls[name === "before" ? 0 : 1]);
      try {
        const listed = await page.evaluate(() => agentfield.scenes.map((item) => item.id));
        for (const scene of listed) {
          if (scenes && !scenes.includes(scene)) continue;
          const row = await page.evaluate(standin ? standinProfile : pageProfile, { scene, frames, pattern: pattern ?? "^$" });
          if (!table.has(scene)) table.set(scene, { before: [], after: [] });
          table.get(scene)[name].push(row);
        }
      } finally {
        await page.close();
      }
    }
  }
  const median = (list) => { const sorted = [...list].sort((a, b) => a - b); return sorted[Math.floor(sorted.length / 2)]; };
  const first = [...table.values()][0]?.after[0];
  console.log(`paired: ${first?.method === "prefix" ? "WebGPU" : "WebGL2"} frame time, before ${urls[0]} against after ${urls[1]}; the median of ${frames} frames per page, the median of ${rounds} rounds (ms)`);
  console.log(`chapter      frame before / after${pattern ? `      ${pattern} before / after` : ""}`);
  let failed = false;
  for (const [scene, rows] of table) {
    const frame = (side) => median(rows[side].map((row) => row.frameMs));
    let line = `${scene.padEnd(12)}  ${frame("before").toFixed(2).padStart(8)} / ${frame("after").toFixed(2).padStart(8)}`;
    if (pattern) line += `      ${median(rows.before.map((row) => row.passMs)).toFixed(2).padStart(8)} / ${median(rows.after.map((row) => row.passMs)).toFixed(2).padStart(8)}`;
    if (limit !== null) {
      const watched = pattern ? rows.before.map((row) => row.passMs) : null;
      const ratio = pattern
        ? median(rows.after.map((row) => row.passMs)) / Math.max(median(watched), 1e-9)
        : frame("after") / Math.max(frame("before"), 1e-9);
      const over = ratio > 1 + limit / 100;
      failed ||= over;
      line += `   ratio ${ratio.toFixed(2)}${over ? `  FAIL (above ${1 + limit / 100})` : ""}`;
    }
    console.log(line);
  }
  return failed ? 1 : 0;
}

// ---------------------------------------------------------------- fallback

// Runs before the page's own script, in every document of the tab. While window.__a3dfmBreak is
// true, each command buffer the page finishes first takes a render pass whose depth attachment is
// a colour view: the device refuses it, so every submit of the frame is turned down the way one
// a device cannot execute is, and nothing of that frame reaches the canvas.
const BREAK_SOURCE = `(() => {
  window.__a3dfmBreak = false;
  const createEncoder = GPUDevice.prototype.createCommandEncoder;
  GPUDevice.prototype.createCommandEncoder = function (...rest) {
    window.__a3dfmDevice = this;
    return createEncoder.apply(this, rest);
  };
  const finish = GPUCommandEncoder.prototype.finish;
  GPUCommandEncoder.prototype.finish = function (...rest) {
    if (window.__a3dfmBreak && window.__a3dfmDevice) {
      const colour = window.__a3dfmDevice.createTexture({ size: [4, 4], format: "rgba8unorm", usage: GPUTextureUsage.RENDER_ATTACHMENT });
      const view = colour.createView();
      this.beginRenderPass({ colorAttachments: [{ view, loadOp: "clear", storeOp: "store" }], depthStencilAttachment: { view, depthClearValue: 1, depthLoadOp: "clear", depthStoreOp: "store" } }).end();
    }
    return finish.apply(this, rest);
  };
})();`;

// Runs inside the page: which renderer it stands on
async function pageBackend() {
  return agentfield?.renderer?.backend ?? null;
}

// Runs inside the page: what it says of its backend
async function pageStatus() {
  const text = (id) => document.getElementById(id)?.textContent ?? "";
  return { backend: text("backend"), state: text("render-state"), adapter: text("adapter"), renderer: agentfield?.renderer?.backend ?? null };
}

// Runs inside the page: a frame drawn now, and how many of the canvas's pixels have anything on
// them (the picture is read in the same task as the draw: a WebGL2 canvas keeps its frame only
// until the task ends)
async function pageDrawLit() {
  agentfield.pause();
  agentfield.draw(false);
  const picture = new Image();
  picture.src = document.getElementById("viewport").toDataURL();
  await picture.decode();
  const canvas = document.createElement("canvas");
  canvas.width = picture.width;
  canvas.height = picture.height;
  const context = canvas.getContext("2d");
  context.drawImage(picture, 0, 0);
  const data = context.getImageData(0, 0, canvas.width, canvas.height).data;
  let lit = 0;
  for (let index = 0; index < data.length; index += 4) {
    if (data[index] + data[index + 1] + data[index + 2] > 24) lit += 1;
  }
  return { lit, total: canvas.width * canvas.height };
}

async function waitBackend(browser, want, tries = 80) {
  for (let attempt = 0; attempt < tries; attempt += 1) {
    const backend = await browser.evaluate(pageBackend).catch(() => null);
    if (backend === want) return true;
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  return false;
}

async function checkFallback() {
  const outcomes = [];
  // a frame the device refuses when a chapter is switched to, after the page came up on WebGPU
  {
    const browser = await connect();
    try {
      await browser.send("Page.enable");
      await browser.send("Page.addScriptToEvaluateOnNewDocument", { source: BREAK_SOURCE });
      await browser.send("Page.navigate", { url: DEMO_URL });
      if (!(await waitForPage(browser))) throw new Error("the demo did not start");
      // the first frames of the page as it came up are left alone: they are the other reading's
      await new Promise((resolve) => setTimeout(resolve, 2000));
      const before = await browser.evaluate(pageBackend);
      // the way down is measured only where there is a way down: a page that presents no WebGPU
      // frame before any fault is injected (an adapter that loses the device at the first frame
      // takes the page's WebGL2 with it) has none here
      const presenting = before === "webgpu" &&
        (await browser.evaluate(pageDrawLit).then((reading) => reading.lit > 0, () => false));
      if (!presenting) {
        const why = before === "webgpu" ? "delivers no WebGPU frame" : `comes up on ${before ?? "no backend"}`;
        console.log(`fallback: not measured on this adapter — before any fault the page ${why}, so there is no way down to WebGL2 here; run it on the hardware browser`);
        return 2;
      }
      await browser.evaluate(() => { window.__a3dfmBreak = true; agentfield.loadScene("studio"); });
      const switched = await waitBackend(browser, "webgl2");
      // what the page draws while every WebGPU submit is still refused, then with the refusal gone
      const refused = await browser.evaluate(pageDrawLit);
      await browser.evaluate(() => { window.__a3dfmBreak = false; });
      outcomes.push({ name: "a chapter switched to", switched, refused, settled: await browser.evaluate(pageDrawLit), ...(await browser.evaluate(pageStatus)) });
    } finally {
      await browser.close();
    }
  }
  // frames the device refuses from the page's first one on
  {
    const browser = await connect();
    try {
      await browser.send("Page.enable");
      await browser.send("Page.addScriptToEvaluateOnNewDocument", { source: `${BREAK_SOURCE}\nwindow.__a3dfmBreak = true;` });
      await browser.send("Page.navigate", { url: DEMO_URL });
      if (!(await waitForPage(browser))) throw new Error("the demo did not start");
      const switched = await waitBackend(browser, "webgl2");
      const refused = await browser.evaluate(pageDrawLit);
      await browser.evaluate(() => { window.__a3dfmBreak = false; });
      outcomes.push({ name: "the page's first frame", switched, refused, settled: await browser.evaluate(pageDrawLit), ...(await browser.evaluate(pageStatus)) });
    } finally {
      await browser.close();
    }
  }
  // the page stands on its WebGL2 renderer because its own check sent it there: the status says so
  // in the check's words, and not because the machine gave no WebGPU adapter at all
  const selfCheck = /WebGPU fallback: (第一帧没有交出来|交得出第一帧之后校验错误)/;
  const standing = (outcome) => outcome.switched && outcome.renderer === "webgl2" && outcome.refused?.lit > 0 && selfCheck.test(outcome.adapter);
  let failed = false;
  for (const outcome of outcomes) {
    const ok = standing(outcome);
    failed ||= !ok;
    console.log(`fallback · ${outcome.name}: ${ok ? "ok" : "FAIL"} · ${outcome.backend} · ${outcome.renderer ?? "no renderer"} · while WebGPU is refused ${outcome.refused?.lit} of ${outcome.refused?.total} pixels lit, after ${outcome.settled?.lit} · ${outcome.state} · ${outcome.adapter}`);
  }
  console.log(`fallback: ${outcomes.filter(standing).length} of ${outcomes.length} readings`);
  return failed ? 1 : 0;
}

// ---------------------------------------------------------------- entry

const modes = { wgsl: checkWgsl, compare: checkCompare, physics: checkPhysics, cost: checkCost, paired: checkPaired, fallback: checkFallback };
if (!modes[MODE]) {
  console.error("usage: node scripts/check/gpu.mjs <wgsl|compare|physics|cost|paired|fallback>");
  process.exit(2);
}
try {
  process.exit(await modes[MODE]());
} catch (error) {
  console.error(`environment: ${error.message}`);
  process.exit(2);
}
