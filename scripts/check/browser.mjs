// Starts or stops the verification browser that gpu.mjs drives, in one of two
// environments. Neither belongs in `npm test`: both need a browser binary and
// the demo server (`npm run dev`) to be reachable from it.
//
//   node scripts/check/browser.mjs software    SwiftShader, the determinism reference (port 9333)
//   node scripts/check/browser.mjs hardware    this machine's real GPU (port 9334)
//   node scripts/check/browser.mjs vulkan     the real GPU with WebGL2 through ANGLE on Vulkan
//                                             too (port 9335): the shader path of Windows
//                                             and Android drivers, where Mesa's is the
//                                             exception on this machine
//   node scripts/check/browser.mjs <mode> --stop
//
// Start a mode, then point the checks at the port it printed:
//
//   node scripts/check/browser.mjs hardware
//   CDP_URL=http://127.0.0.1:9334 node scripts/check/gpu.mjs compare
//
// The browser is headless Chrome for Testing: the CHROME environment variable,
// else /tmp/zc-cft/chrome-linux64/chrome, else chromium, chromium-browser or
// google-chrome on PATH, else — on macOS — Google Chrome, Chromium or Canary
// where they are installed under /Applications, else a browser an installer
// put under the caches — puppeteer's Chrome for Testing or headless shell,
// Playwright's Chromium, in the layout of the system — the newest by the
// version it reports (2026-12-23: the zc-cft copy was gone and nothing was on
// PATH, so the launcher found no browser while two stood in the caches; the
// ready line names the one it took). A mode owns one throwaway profile
// directory under /tmp (recorded in /tmp/agentfield-browser-<mode>.dir);
// starting a mode that is already up replaces it, and --stop ends only the
// processes started with that directory and removes it. Each mode writes its
// stderr to /tmp/agentfield-browser-<mode>.log.
//
// The software mode forces ANGLE onto SwiftShader for both backends, so pixels
// are reproducible across runs; its digests are the reference for "the default
// frame is byte-identical". The unsafe-swiftshader flag is needed since Chrome
// stopped falling back to SwiftShader for WebGL by itself (2026): without it
// WebGL2 is blocklisted on this machine and the page has no backend at all. The hardware mode uses ANGLE on the desktop GL of
// the real GPU and Dawn's Vulkan backend; the vulkan mode takes ANGLE to Vulkan
// as well. Both need the user's display session (DISPLAY) on Linux and give
// different, GPU-specific digests. macOS has neither desktop GL nor Vulkan in
// Chrome: there the hardware mode takes the card as it comes, Metal under
// ANGLE and under Dawn, and the flags that ask for GL leave the browser with
// no backend at all (2026-12-25, Chrome 154 on macOS 27.4); the vulkan mode
// has no path there and refuses. Once a mode of the real GPU is up, the
// launcher asks the browser what GPU it has and what it may draw with, and a
// browser without one is not up: 2. Judge a change against the record of the
// environment it was measured in. None of the modes is D3D: what every device
// guarantees is asserted without a browser by tests/portability.test.mjs.
//
// Exit codes: 0 ready (or stopped), 1 bad usage, 2 the browser did not come up.

import { spawn, execFileSync } from "node:child_process";
import { closeSync, existsSync, mkdirSync, mkdtempSync, openSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";
import { pathToFileURL } from "node:url";

const REAL_GPU = ["--enable-unsafe-webgpu", "--ignore-gpu-blocklist"];
const PORTS = { software: 9333, hardware: 9334, vulkan: 9335 };

// what a mode asks of the browser, by system. The software mode is the same everywhere. The
// real GPU is reached the way a system has it: on Linux the desktop GL of the card, with
// Dawn's Vulkan beside it; macOS has only Metal, which is what Chrome uses when nothing is
// asked for — its flags for GL and Vulkan leave the browser with neither backend
export function flagsOf(mode, platform = process.platform) {
  if (!PORTS[mode]) throw new Error(`no mode ${mode}: software, hardware or vulkan`);
  if (mode === "software") return ["--enable-unsafe-webgpu", "--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader-webgl"];
  if (platform === "darwin") return [...REAL_GPU];
  return [...REAL_GPU, "--enable-features=Vulkan", ...(mode === "vulkan" ? ["--use-gl=angle", "--use-angle=vulkan"] : ["--use-angle=gl"])];
}

// why a mode cannot be run on a system, where it cannot
export function refusal(mode, platform = process.platform) {
  if (mode === "vulkan" && platform === "darwin") return "vulkan: Chrome has no Vulkan on macOS; the card is Metal here, and the hardware mode is the real GPU on this machine";
  return null;
}

const specOf = (mode) => ({ port: PORTS[mode], flags: flagsOf(mode) });

// the numbers in a text, as a version to compare: 158.0.8127.88, or 1148 in a Playwright
// directory's name, which is a build revision and not a browser's version
const versionOf = (text) => /\d+(?:\.\d+)*/.exec(text)?.[0].split(".").map(Number) ?? [];
const newestFirst = (left, right) => {
  const a = versionOf(left);
  const b = versionOf(right);
  for (let index = 0; index < Math.max(a.length, b.length); index += 1) {
    const by = (b[index] ?? 0) - (a[index] ?? 0);
    if (by) return by;
  }
  return 0;
};

// the browsers installers put under the caches: puppeteer's Chrome for Testing, Playwright's
// Chromium and puppeteer's headless shell — the newest of each cache, then all of them by the
// version each one reports (`--version`), the newest first, for a gate is judged against
// records made with a browser and CI takes the newest stable; on a tie a browser with a window
// comes before the headless shell. A Playwright directory is named by its build revision
// (chromium-1148 is Chromium 131), so the names alone do not say which is newest. Each cache
// is read in the layout of the system it is on: a directory named by system and version, and
// on macOS the executable inside an app bundle. All kinds start under the launcher's flags,
// --headless=new among them (2026-12-23)
export function cached() {
  const home = homedir();
  const testing = (architecture) => join(`chrome-mac-${architecture}`, "Google Chrome for Testing.app", "Contents", "MacOS", "Google Chrome for Testing");
  const found = [];
  for (const [cache, named, files, shell] of [
    [join(home, ".cache", "puppeteer", "chrome"), /^(?:linux|mac-(?:arm64|x64))-\d/, ["chrome-linux64/chrome", "google-chrome-for-testing.app/Contents/MacOS/Google Chrome for Testing"], false],
    [join(home, ".cache", "ms-playwright"), /^(?:linux|chromium)-\d/, ["chrome-linux/chrome"], false],
    [join(home, "Library", "Caches", "ms-playwright"), /^chromium-\d/, [testing("arm64"), testing("x64"), "chrome-mac/Chromium.app/Contents/MacOS/Chromium"], false],
    [join(home, ".cache", "puppeteer", "chrome-headless-shell"), /^(?:linux|mac-(?:arm64|x64))-\d/, ["chrome-headless-shell-linux64/chrome-headless-shell", join("chrome-headless-shell-mac-arm64", "Google Chrome for Testing.app", "Contents", "MacOS", "Google Chrome for Testing"), join("chrome-headless-shell-mac-x64", "Google Chrome for Testing.app", "Contents", "MacOS", "Google Chrome for Testing")], true],
  ]) {
    let installed = [];
    try {
      installed = readdirSync(cache);
    } catch {
      continue;
    }
    // the newest directory that holds a browser in one of the layouts
    const path = installed.filter((name) => named.test(name)).sort(newestFirst).flatMap((name) => files.map((file) => join(cache, name, file))).find((candidate) => existsSync(candidate));
    if (path) found.push({ path, shell });
  }
  return found
    .map((browser) => {
      let version = "";
      try {
        version = execFileSync(browser.path, ["--version"], { encoding: "utf8", timeout: 10_000 });
      } catch {
        // it says nothing: it sorts last
      }
      return { ...browser, version };
    })
    .sort((a, b) => newestFirst(a.version, b.version) || Number(a.shell) - Number(b.shell))
    .map((browser) => browser.path);
}

// where macOS keeps a browser its user installed, relative to /Applications
export const APPLICATIONS = ["Google Chrome.app/Contents/MacOS/Google Chrome", "Chromium.app/Contents/MacOS/Chromium", "Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary"];

// the browser a mode starts: CHROME when it is set, the copy an editor bundled, a name on PATH,
// the applications of a macOS, then the caches. A path is taken as it is or not at all
export function findChrome({ platform = process.platform, applications = "/Applications" } = {}) {
  const installed = platform === "darwin" ? APPLICATIONS.map((file) => join(applications, file)) : [];
  const candidates = [process.env.CHROME, "/tmp/zc-cft/chrome-linux64/chrome", "chromium", "chromium-browser", "google-chrome", ...installed, ...cached()].filter(Boolean);
  for (const candidate of candidates) {
    if (candidate.includes("/")) {
      if (existsSync(candidate)) return candidate;
      continue;
    }
    try {
      const path = execFileSync("sh", ["-c", `command -v ${candidate}`], { encoding: "utf8" }).trim();
      if (path) return path;
    } catch { /* not installed */ }
  }
  return null;
}

const sleepSync = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

function stop(mode) {
  const marker = `/tmp/agentfield-browser-${mode}.dir`;
  if (!existsSync(marker)) {
    console.log(`${mode}: not running`);
    return;
  }
  const dir = readFileSync(marker, "utf8").trim();
  if (!/^\/tmp\/agentfield-browser-[a-z]+-[A-Za-z0-9]+$/.test(dir)) {
    console.error(`${mode}: unexpected profile marker ${dir}; left alone`);
    process.exit(1);
  }
  let pids = [];
  try { pids = execFileSync("pgrep", ["-f", "--", `--user-data-dir=${dir}`], { encoding: "utf8" }).trim().split("\n").filter(Boolean).map(Number); } catch { /* none */ }
  for (const pid of pids) { try { process.kill(pid, "SIGTERM"); } catch { /* gone */ } }
  for (let attempt = 0; attempt < 20 && pids.some((pid) => { try { process.kill(pid, 0); return true; } catch { return false; } }); attempt += 1) sleepSync(100);
  for (const pid of pids) { try { process.kill(pid, "SIGKILL"); } catch { /* gone */ } }
  rmSync(dir, { recursive: true, force: true });
  rmSync(marker, { force: true });
  console.log(`${mode}: stopped (${pids.length} process${pids.length === 1 ? "" : "es"})`);
}

// what the browser that came up says of its GPU, asked over the DevTools socket once: its
// devices and what Chrome lets it draw with. The key of WebGL is `webgl`; there is none for
// WebGL2 alone
export async function graphics(url) {
  const { webSocketDebuggerUrl } = await (await fetch(`${url}/json/version`)).json();
  const socket = new WebSocket(webSocketDebuggerUrl);
  try {
    await new Promise((done, reject) => {
      socket.onopen = done;
      socket.onerror = () => reject(new Error("the DevTools socket did not open"));
    });
    const reply = new Promise((done) => {
      socket.onmessage = ({ data }) => {
        const message = JSON.parse(data);
        if (message.id === 1) done(message);
      };
      setTimeout(() => done({ error: { message: "no answer to SystemInfo.getInfo in 10 s" } }), 10_000).unref?.();
    });
    socket.send(JSON.stringify({ id: 1, method: "SystemInfo.getInfo" }));
    const message = await reply;
    if (message.error) throw new Error(message.error.message);
    return message.result.gpu;
  } finally {
    socket.close();
  }
}

// what the devices of a GPU are called, each as "vendor / device"
export const namedDevices = (gpu) => (gpu?.devices ?? []).map((device) => [device.vendorString, device.deviceString].filter(Boolean).join(" / ")).filter(Boolean);

async function start(mode) {
  const spec = specOf(mode);
  const refused = refusal(mode);
  if (refused) {
    console.error(refused);
    process.exit(2);
  }
  const chrome = findChrome();
  if (!chrome) {
    console.error("no browser: set CHROME or install Chrome for Testing / chromium");
    process.exit(2);
  }
  if (mode !== "software" && process.platform === "linux" && !process.env.DISPLAY) console.error("warning: DISPLAY is not set; ANGLE may fall back to software on the real GPU flags");
  stop(mode);
  mkdirSync("/tmp", { recursive: true });
  const dir = mkdtempSync(`/tmp/agentfield-browser-${mode}-`);
  writeFileSync(`/tmp/agentfield-browser-${mode}.dir`, dir);
  const log = openSync(`/tmp/agentfield-browser-${mode}.log`, "w");
  const args = [
    "--headless=new", "--no-sandbox", "--disable-dev-shm-usage", "--disable-gpu-sandbox",
    "--no-first-run", "--no-default-browser-check",
    `--remote-debugging-port=${spec.port}`, "--remote-allow-origins=*",
    `--user-data-dir=${dir}`, ...spec.flags, "--window-size=1380,1000", "about:blank",
  ];
  const child = spawn(chrome, args, { detached: true, stdio: ["ignore", log, log] });
  child.unref();
  closeSync(log);
  const url = `http://127.0.0.1:${spec.port}`;
  for (let attempt = 0; attempt < 60; attempt += 1) {
    try {
      const response = await fetch(`${url}/json/version`, { signal: AbortSignal.timeout(2000) });
      if (response.ok) {
        const info = await response.json();
        const gpu = await graphics(url).catch((error) => ({ failure: error.message }));
        const named = namedDevices(gpu);
        const webgl = gpu.featureStatus?.webgl ?? `not read (${gpu.failure})`;
        // a browser of the real GPU that has nothing to draw with has not come up: the page
        // would have neither backend, and the checks would say so of the engine
        if (mode !== "software" && (named.length === 0 || webgl !== "enabled")) {
          console.error(`${mode}: the browser came up with nothing to draw with — GPU ${named.join("; ") || "none named"}, WebGL ${webgl}; see /tmp/agentfield-browser-${mode}.log`);
          stop(mode);
          process.exit(2);
        }
        console.log(`gpu: ${named.join("; ") || "none named"}  WebGL ${webgl}`);
        console.log(`${mode}: ready  ${info.Browser ?? ""}  ${chrome}  profile ${dir}`);
        console.log(`CDP_URL=${url}`);
        return;
      }
    } catch { /* not up yet */ }
    await sleep(1000);
  }
  console.error(`${mode}: the browser did not come up on ${url} (started ${chrome}); see /tmp/agentfield-browser-${mode}.log`);
  process.exit(2);
}

// run as the launcher it is; imported (by its test) it only lends the lookup
if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const [mode, flag] = process.argv.slice(2);
  if (!mode || !PORTS[mode] || (flag && flag !== "--stop")) {
    console.error("usage: node scripts/check/browser.mjs <software|hardware|vulkan> [--stop]");
    process.exit(1);
  }
  if (flag === "--stop") stop(mode);
  else await start(mode);
}
