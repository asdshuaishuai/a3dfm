// Reproducible multi-hardware benchmark and digest stability collector (V2 work package 5.4 / D4).
//
// Usage:
//   node scripts/check/bench-hw.mjs [--cdp http://127.0.0.1:9334] [--demo http://127.0.0.1:4173/]
//     [--frames 30] [--stability 5] [--hd] [--out report.json] [--md report.md]
//
// Collects:
//   1. Hardware, browser, adapter (WebGPU adapterInfo + WebGL2 RENDERER/VENDOR), and build metadata.
//   2. 15-chapter completion-waited median frame time (ms) on both WebGPU and WebGL2 at default size.
//   3. Optional 1920x1080 frame time on representative chapters (--hd).
//   4. Multi-run pixel digest stability on both backends (--stability N, default 5) to verify
//      driver determinism (including `solar` on Intel UHD 730, AGT-3).
import { execSync } from "node:child_process";
import { writeFile } from "node:fs/promises";
import os from "node:os";
import { connect, toolUrl } from "../../plugin/lib/lib.mjs";

const args = process.argv.slice(2);
const flag = (name, fallback) => {
  const index = args.indexOf(name);
  return index >= 0 && index + 1 < args.length ? args[index + 1] : fallback;
};
const has = (name) => args.includes(name);

const CDP_URL = flag("--cdp", process.env.CDP_URL ?? "http://127.0.0.1:9334");
const DEMO_URL = flag("--demo", process.env.DEMO_URL ?? "http://127.0.0.1:4173/");
const FRAMES = Number(flag("--frames", "30"));
const STABILITY = Number(flag("--stability", "5"));
const RUN_HD = has("--hd");
const OUT_JSON = flag("--out", null);
const OUT_MD = flag("--md", null);

// every chapter the page lists, in its order (until 2026-12-21 the list stopped at the twelfth,
// so the harbour, the ash and the rain were never read here)
const CHAPTERS = ["studio", "lens", "forge", "gallery", "orrery", "physics", "atmosphere", "atrium", "solar", "assembly", "pelican", "blackhole", "city", "yggdrasil", "rain", "flange"];
const HD_CHAPTERS = ["studio", "gallery", "atrium", "pelican", "blackhole"];

function gitHead() {
  try { return execSync("git rev-parse --short HEAD", { encoding: "utf8" }).trim(); } catch { return "unknown"; }
}

async function waitPage(browser, url) {
  await browser.send("Page.navigate", { url });
  for (let i = 0; i < 160; i += 1) {
    await new Promise((r) => setTimeout(r, 250));
    const ready = await browser.evaluate(() => (
      typeof agentfield === "object" && agentfield &&
      Array.isArray(agentfield.scenes) && agentfield.scenes.length > 0 &&
      agentfield.renderer && agentfield.engine ? 1 : 0
    )).catch(() => 0);
    if (ready) return;
  }
  throw new Error(`Demo page at ${url} did not become ready`);
}

async function runBackend(webgl2) {
  const browser = await connect(CDP_URL);
  try {
    await browser.send("Page.enable");
    await browser.send("Network.enable");
    await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
    if (webgl2) {
      await browser.send("Page.addScriptToEvaluateOnNewDocument", {
        source: 'Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
      });
    }
    await waitPage(browser, toolUrl(DEMO_URL));
    const result = await browser.evaluate(async (cfg) => {
      const median = (arr) => { const s = [...arr].sort((a, b) => a - b); return s[Math.floor(s.length / 2)]; };
      const fnvHex = (bytes) => {
        let h = 0xcbf29ce484222325n;
        const p = 0x100000001b3n;
        const m = 0xffffffffffffffffn;
        for (let i = 0; i < bytes.length; i += 1) { h ^= BigInt(bytes[i]); h = (h * p) & m; }
        return h.toString(16).padStart(16, "0");
      };
      const renderer = agentfield.renderer;
      const engine = agentfield.engine;
      const backend = renderer.backend;
      const gl = renderer.gl ?? null;
      let adapter = null;
      if (gl) {
        const dbg = gl.getExtension("WEBGL_debug_renderer_info");
        adapter = {
          vendor: dbg ? gl.getParameter(dbg.UNMASKED_VENDOR_WEBGL) : gl.getParameter(gl.VENDOR),
          renderer: dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
        };
      } else {
        adapter = renderer.adapterInfo ?? null;
      }
      const protocol = engine.exports.protocol_version();
      const planVersion = engine.exports.plan_version();
      const scratch = new Uint8Array(4);
      const waitFrame = async () => {
        if (gl) gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, scratch);
        else await renderer.finish();
      };
      const readPixels = async () => {
        const canvas = document.querySelector("#viewport");
        const w = canvas.width;
        const h = canvas.height;
        if (gl) {
          const raw = new Uint8Array(w * h * 4);
          gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, raw);
          return raw;
        }
        // WebGPU: capture synchronously in the same task as draw() before the compositor
        // reclaims the swapchain texture, then wait for queue completion
        const off = document.createElement("canvas");
        off.width = w;
        off.height = h;
        const ctx = off.getContext("2d");
        ctx.drawImage(canvas, 0, 0);
        const data = new Uint8Array(ctx.getImageData(0, 0, w, h).data);
        await renderer.finish();
        return data;
      };
      const chapters = {};
      for (const id of cfg.chapters) {
        const meta = agentfield.scenes.find((s) => s.id === id);
        agentfield.loadScene(id);
        agentfield.pause();
        const tick = meta && meta.compareTick > 0 ? meta.compareTick : 0;
        agentfield.seek(tick);
        for (let w = 0; w < 6; w += 1) { agentfield.draw(false); await waitFrame(); }
        const times = [];
        for (let i = 0; i < cfg.frames; i += 1) {
          const t0 = performance.now();
          agentfield.draw(false);
          await waitFrame();
          times.push(performance.now() - t0);
        }
        const plan = engine.renderPlan();
        const digests = [];
        for (let r = 0; r < cfg.stability; r += 1) {
          agentfield.draw(false);
          const px = await readPixels();
          digests.push(fnvHex(px));
        }
        const unique = [...new Set(digests)];
        chapters[id] = {
          width: plan.width,
          height: plan.height,
          draws: plan.entityCount,
          triangles: plan.triangles,
          medianMs: +median(times).toFixed(2),
          minMs: +Math.min(...times).toFixed(2),
          maxMs: +Math.max(...times).toFixed(2),
          stable: unique.length === 1,
          uniqueDigests: unique.length,
          digest: digests[0],
        };
      }
      const hd = {};
      if (cfg.runHd) {
        for (const id of cfg.hdChapters) {
          const meta = agentfield.scenes.find((s) => s.id === id);
          agentfield.loadScene(id);
          agentfield.pause();
          const tick = meta && meta.compareTick > 0 ? meta.compareTick : 0;
          engine.frameSize(1920, 1080);
          agentfield.seek(tick);
          for (let w = 0; w < 4; w += 1) { agentfield.draw(false); await waitFrame(); }
          const times = [];
          for (let i = 0; i < Math.min(cfg.frames, 20); i += 1) {
            const t0 = performance.now();
            agentfield.draw(false);
            await waitFrame();
            times.push(performance.now() - t0);
          }
          hd[id] = { medianMs: +median(times).toFixed(2) };
          engine.frameSize(768, 480);
        }
      }
      return { backend, adapter, protocol, planVersion, chapters, hd };
    }, { chapters: CHAPTERS, hdChapters: HD_CHAPTERS, frames: FRAMES, stability: STABILITY, runHd: RUN_HD });
    await browser.send("Page.navigate", { url: "about:blank" });
    return result;
  } finally {
    await browser.close();
  }
}

const versionInfo = await (await fetch(`${CDP_URL}/json/version`)).json();
const webgl2 = await runBackend(true);
let webgpu = null;
try {
  webgpu = await runBackend(false);
  if (webgpu.backend !== "webgpu") webgpu = null;
} catch {
  webgpu = null;
}

const report = {
  timestamp: new Date().toISOString(),
  git: gitHead(),
  protocol: webgl2.protocol,
  planVersion: webgl2.planVersion,
  host: {
    platform: `${os.platform()} ${os.release()} ${os.arch()}`,
    cpu: os.cpus()[0]?.model ?? "unknown",
    node: process.version,
    browser: versionInfo.Browser ?? "unknown",
  },
  framesPerChapter: FRAMES,
  stabilityRuns: STABILITY,
  webgl2,
  webgpu,
};

const mdLines = [
  `# Multi-Hardware Benchmark Report (${report.git}, Protocol ${report.protocol} / Plan ${report.planVersion})`,
  "",
  `- Host: \`${report.host.platform}\`, CPU: \`${report.host.cpu}\`, Node \`${report.host.node}\`, Browser: \`${report.host.browser}\``,
  `- WebGL2: \`${JSON.stringify(webgl2.adapter)}\``,
  `- WebGPU: \`${webgpu ? JSON.stringify(webgpu.adapter) : "unavailable on canvas"}\``,
  "",
  `| Chapter | Size | WebGL2 ms (stable/${STABILITY}) | WebGPU ms (stable/${STABILITY}) |`,
  "| --- | --- | --- | --- |",
];
for (const id of CHAPTERS) {
  const gl = webgl2.chapters[id];
  const gp = webgpu?.chapters[id];
  const glCell = `${gl.medianMs.toFixed(2)} (${gl.stable ? "yes" : `${gl.uniqueDigests}x`})`;
  const gpCell = gp ? `${gp.medianMs.toFixed(2)} (${gp.stable ? "yes" : `${gp.uniqueDigests}x`})` : "n/a";
  mdLines.push(`| ${id} | ${gl.width}×${gl.height} | ${glCell} | ${gpCell} |`);
}
if (RUN_HD) {
  mdLines.push("", "| Chapter (1920×1080) | WebGL2 ms | WebGPU ms |", "| --- | --- | --- |");
  for (const id of HD_CHAPTERS) {
    const gl = webgl2.hd[id]?.medianMs?.toFixed(2) ?? "n/a";
    const gp = webgpu?.hd[id]?.medianMs?.toFixed(2) ?? "n/a";
    mdLines.push(`| ${id} | ${gl} | ${gp} |`);
  }
}
const markdown = `${mdLines.join("\n")}\n`;

if (OUT_JSON) await writeFile(OUT_JSON, JSON.stringify(report, null, 2));
if (OUT_MD) await writeFile(OUT_MD, markdown);
process.stdout.write(markdown);
