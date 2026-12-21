// The 3DGS feasibility measurement (V2.1 work package 0.3 C0). It draws a
// deterministic cloud of camera-facing Gaussian splats through a real engine
// renderer and reports the sort, upload and frame cost, the instance bytes and
// an order hash, for WebGL2 and WebGPU. Nothing here belongs in `npm test`: it
// needs the demo server and a browser that exposes the APIs.
//
//   node scripts/check/gaussian-bench.mjs [--backend webgl2|webgpu|both]
//        [--counts 100000] [--seed 1] [--frames 3]
//
// Needs CDP_URL and DEMO_URL, like scripts/check/gpu.mjs. The first call of a
// backend pays the shader compile; `frames` timed frames follow one warm-up.
// Exit codes: 0 measured, 1 check failed, 2 environment unusable.

import { CDP_URL, DEMO_URL, connect, toolUrl } from "../../plugin/lib/lib.mjs";

function usage() {
  console.error("gaussian-bench: usage: node scripts/check/gaussian-bench.mjs [--backend webgl2|webgpu|both] [--counts 100000] [--seed 1] [--frames 3]");
}

function options(argv) {
  const parsed = { backend: "both", counts: [100000], seed: 1, frames: 3 };
  for (let index = 0; index < argv.length; index += 1) {
    const name = argv[index];
    const value = argv[index + 1];
    if (name === "--backend" && value) {
      if (!["webgl2", "webgpu", "both"].includes(value)) throw new Error(`unknown backend ${value}`);
      parsed.backend = value;
      index += 1;
    } else if (name === "--counts" && value) {
      parsed.counts = value.split(",").map((item) => Number(item)).filter((item) => Number.isInteger(item) && item > 0);
      if (parsed.counts.length === 0) throw new Error("--counts needs at least one positive integer");
      index += 1;
    } else if (name === "--seed" && value) {
      parsed.seed = Number(value);
      index += 1;
    } else if (name === "--frames" && value) {
      parsed.frames = Number(value);
      index += 1;
    } else {
      throw new Error(`unknown argument ${name}`);
    }
  }
  if (!Number.isInteger(parsed.seed) || !Number.isInteger(parsed.frames) || parsed.frames < 1 || parsed.frames > 8) throw new Error("seed and frames must be integers, frames 1..8");
  return parsed;
}

async function pageReady(browser) {
  const started = Date.now();
  while (Date.now() - started < 20000) {
    const ready = await browser.evaluate(() => typeof window.agentfield === "object" && window.agentfield !== null).catch(() => false);
    if (ready) return true;
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  return false;
}

async function measure(browser, backend, count, seed, frames) {
  return browser.evaluate(async ({ backend, count, seed, frames }) => {
    const runtime = await import(new URL("runtime.js", location.href).href);
    const canvas = document.createElement("canvas");
    canvas.width = 768;
    canvas.height = 480;
    canvas.style.display = "block";
    document.body.appendChild(canvas);
    try {
      let renderer;
      if (backend === "webgpu") {
        if (!navigator.gpu) return { code: -2, backend, count, error: "navigator.gpu is not available" };
        try {
          renderer = await runtime.create_webgpu_renderer(canvas);
        } catch (error) {
          return { code: -2, backend, count, error: String(error) };
        }
      } else {
        renderer = runtime.create_webgl2_renderer(canvas);
      }
      if (!renderer) return { code: -2, backend, count, error: "the renderer could not be created" };
      const result = await renderer.benchGaussians({ count, seed, frames });
      return result;
    } finally {
      canvas.remove();
    }
  }, { backend, count, seed, frames });
}

async function main() {
  let parsed;
  try {
    parsed = options(process.argv.slice(2));
  } catch (error) {
    usage();
    console.error(`gaussian-bench: ${error.message}`);
    process.exit(1);
  }
  let browser;
  try {
    browser = await connect(CDP_URL);
  } catch (error) {
    console.error(`gaussian-bench: ${error.message}`);
    process.exit(2);
  }
  try {
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    await browser.send("Page.navigate", { url: toolUrl(DEMO_URL) });
    if (!(await pageReady(browser))) {
      console.error(`gaussian-bench: the demo page at ${DEMO_URL} did not load agentfield`);
      process.exit(2);
    }
    const backends = parsed.backend === "both" ? ["webgl2", "webgpu"] : [parsed.backend];
    let failed = false;
    for (const backend of backends) {
      for (const count of parsed.counts) {
        const result = await measure(browser, backend, count, parsed.seed, parsed.frames);
        if (result.code !== 0) {
          failed = true;
          console.log(JSON.stringify({ backend, count, ...result }));
          continue;
        }
        console.log(JSON.stringify(result));
      }
    }
    process.exit(failed ? 1 : 0);
  } finally {
    await browser.close().catch(() => {});
  }
}

await main();
