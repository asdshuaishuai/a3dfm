import test, { after } from "node:test";
import assert from "node:assert/strict";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";
import { APPLICATIONS, cached, findChrome, flagsOf, namedDevices, refusal } from "../scripts/check/browser.mjs";

// The launcher of the verification browser (scripts/check/browser.mjs) finds a browser without
// being told which: CHROME, the copy an editor bundles at a fixed path, a name on PATH, then the
// browsers installers put under ~/.cache, the newest by the version each one reports. The lookup
// is read here against a HOME and a PATH made for it, with browsers that answer --version and do
// nothing else: no browser starts and no port is taken. A test file is a process of its own, as
// every one is, so the variables it changes are this process's alone. The editor's copy is where
// it is on the machine or not at all, so what is expected of it follows that.
const made = [];
const scratch = () => {
  mkdirSync("tmp", { recursive: true });
  const dir = realpathSync(mkdtempSync(join("tmp", "a3dfm-launcher-")));
  made.push(dir);
  return dir;
};
after(() => {
  for (const dir of made) rmSync(dir, { recursive: true, force: true });
});

// a browser that says its version and nothing more, as the real ones answer --version
function says(directory, name, version) {
  mkdirSync(directory, { recursive: true });
  const file = join(directory, name);
  writeFileSync(file, `#!/bin/sh\necho "${version}"\n`);
  chmodSync(file, 0o755);
  return file;
}

const BUNDLED = "/tmp/zc-cft/chrome-linux64/chrome";
const home = scratch();
// a PATH of the test's own: sh, which a name is looked up through, and a browser only once the
// test puts one there
const bin = scratch();
symlinkSync("/bin/sh", join(bin, "sh"));
const cache = (path) => join(home, ".cache", path);
const shell = says(cache("puppeteer/chrome-headless-shell/linux-160.0.2.3/chrome-headless-shell-linux64"), "chrome-headless-shell", "Google Chrome for Testing 160.0.2.3");
const newest = says(cache("puppeteer/chrome/linux-158.0.8127.88/chrome-linux64"), "chrome", "Google Chrome for Testing 158.0.8127.88");
const older = says(cache("puppeteer/chrome/linux-120.0.4467.36/chrome-linux64"), "chrome", "Google Chrome for Testing 120.0.4467.36");
// a download that never finished: the newest directory, with no browser in it
mkdirSync(cache("puppeteer/chrome/linux-170.0.1.1/chrome-linux64"), { recursive: true });
// a Playwright directory is named by its build revision, and the greater revision is the older
// browser here on purpose: the names do not say which is newest, the versions do
const revision = says(cache("ms-playwright/chromium-9999/chrome-linux"), "chrome", "Chromium 131.0.6778.33");
says(cache("ms-playwright/chromium-1200/chrome-linux"), "chrome", "Chromium 130.0.6723.59");
mkdirSync(cache("ms-playwright/ffmpeg-1010"), { recursive: true });
const before = { HOME: process.env.HOME, PATH: process.env.PATH, CHROME: process.env.CHROME };
after(() => {
  for (const [name, value] of Object.entries(before)) {
    if (value === undefined) delete process.env[name];
    else process.env[name] = value;
  }
});
// what stands before the caches and after CHROME on this machine: the editor's copy when it is there
const bundled = existsSync(BUNDLED) ? BUNDLED : null;
const nothingOnPath = () => {
  delete process.env.CHROME;
  process.env.PATH = bin;
};
// a macOS whose applications hold no browser: nothing installed there comes before the caches
const noApplications = { applications: join(home, "no-applications") };

test("each cache gives its newest browser, and the caches are then ordered by the version each one reports, not by a directory's name", () => {
  process.env.HOME = home;
  // the puppeteer chrome cache holds 120 beside 158, and 170 with no browser in it: 158 is the
  // newest that is there, and 120 is not a candidate; the headless shell 160 is newer than all
  assert.deepEqual(cached(), [shell, newest, revision]);
  // nothing named and nothing on PATH: the editor's copy, else the newest of the caches
  nothingOnPath();
  assert.equal(findChrome(noApplications), bundled ?? shell);
});

test("CHROME is taken as it is said, a path that is not there is passed over, and a name on PATH comes before the caches", () => {
  process.env.HOME = home;
  nothingOnPath();
  assert.equal(findChrome(noApplications), bundled ?? shell);
  process.env.CHROME = older;
  assert.equal(findChrome(noApplications), older);
  process.env.CHROME = join(home, "nowhere", "chrome");
  assert.equal(findChrome(noApplications), bundled ?? shell);
  // a browser on PATH stands before the caches, and after the editor's copy
  const onPath = says(bin, "google-chrome", "Chromium 140.0.1.1");
  assert.equal(findChrome(noApplications), bundled ?? onPath);
});

test("on a macOS the applications are looked through once nothing is named and nothing is on PATH: after a name on PATH, before the caches", () => {
  process.env.HOME = home;
  const applications = scratch();
  // the platform is named: left to the host, the lookup would be a Linux's wherever the test runs
  const mac = { platform: "darwin", applications };
  // a PATH of this test's own, with nothing on it yet: the one above was given a browser
  const on = scratch();
  symlinkSync("/bin/sh", join(on, "sh"));
  delete process.env.CHROME;
  process.env.PATH = on;
  // none installed there yet: the caches answer
  assert.equal(findChrome(mac), bundled ?? shell);
  const installed = says(join(applications, "Google Chrome.app", "Contents", "MacOS"), "Google Chrome", "Google Chrome 154.0.8037.58");
  assert.equal(findChrome(mac), bundled ?? installed);
  // a name on PATH stands before an installed application
  const fromPath = says(on, "google-chrome", "Chromium 140.0.1.1");
  assert.equal(findChrome(mac), bundled ?? fromPath);
  // and a system that keeps no applications does not look there
  process.env.PATH = join(on, "no-such-directory");
  assert.equal(findChrome({ platform: "linux", applications }), bundled ?? shell);
  assert.equal(APPLICATIONS.length, 3);
});

test("the caches are read in the layout of macOS too: a directory named by system and version, the executable inside an app bundle, Playwright's under Library", () => {
  const mac = scratch();
  process.env.HOME = mac;
  // the executable of a Chrome for Testing bundle, by the architecture of its directory
  const bundle = (architecture) => join("chrome-mac-" + architecture, "Google Chrome for Testing.app", "Contents", "MacOS", "Google Chrome for Testing");
  const newest = says(join(mac, ".cache/puppeteer/chrome/mac-arm64-150.0.1.2/google-chrome-for-testing.app/Contents/MacOS"), "Google Chrome for Testing", "Google Chrome for Testing 150.0.1.2");
  // the older of two directories is not a candidate, whatever architecture it is for
  says(join(mac, ".cache/puppeteer/chrome/mac-x64-131.0.6778.204/google-chrome-for-testing.app/Contents/MacOS"), "Google Chrome for Testing", "Google Chrome for Testing 131.0.6778.204");
  const playwright = says(dirname(join(mac, "Library/Caches/ms-playwright/chromium-1200", bundle("arm64"))), basename(bundle("arm64")), "Google Chrome for Testing 149.0.7827.55");
  const shell = says(join(mac, ".cache/puppeteer/chrome-headless-shell/mac-arm64-151.0.7768.0/chrome-headless-shell-mac-arm64/Google Chrome for Testing.app/Contents/MacOS"), "Google Chrome for Testing", "Google Chrome for Testing 151.0.7768.0");
  assert.deepEqual(cached(), [shell, newest, playwright]);
});

test("a mode asks for the real GPU the way a system has it: GL and Vulkan on Linux, nothing asked on macOS, where the card is Metal and the vulkan mode refuses", () => {
  const software = ["--enable-unsafe-webgpu", "--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader-webgl"];
  assert.deepEqual(flagsOf("software", "linux"), software);
  assert.deepEqual(flagsOf("software", "darwin"), software);
  assert.deepEqual(flagsOf("hardware", "linux"), ["--enable-unsafe-webgpu", "--ignore-gpu-blocklist", "--enable-features=Vulkan", "--use-angle=gl"]);
  assert.deepEqual(flagsOf("vulkan", "linux"), ["--enable-unsafe-webgpu", "--ignore-gpu-blocklist", "--enable-features=Vulkan", "--use-gl=angle", "--use-angle=vulkan"]);
  // the flags that ask for GL and Vulkan leave a Chrome on macOS with no backend at all
  assert.deepEqual(flagsOf("hardware", "darwin"), ["--enable-unsafe-webgpu", "--ignore-gpu-blocklist"]);
  assert.match(refusal("vulkan", "darwin"), /no Vulkan on macOS.*hardware mode/);
  assert.equal(refusal("vulkan", "linux"), null);
  assert.equal(refusal("hardware", "darwin"), null);
  assert.equal(refusal("software", "darwin"), null);
  assert.throws(() => flagsOf("metal", "darwin"), /no mode metal/);
  // what the devices of a GPU are called: a browser with nothing to draw with names none
  assert.deepEqual(namedDevices({ devices: [{ vendorString: "", deviceString: "" }] }), []);
  assert.deepEqual(namedDevices({ devices: [{ vendorString: "Google Inc. (Apple)", deviceString: "ANGLE (Apple, ANGLE Metal Renderer: Apple M4, Version 27.4)" }] }), ["Google Inc. (Apple) / ANGLE (Apple, ANGLE Metal Renderer: Apple M4, Version 27.4)"]);
  assert.deepEqual(namedDevices({}), []);
  assert.deepEqual(namedDevices(null), []);
});

test("with nothing anywhere the launcher finds no browser, and says so by null", () => {
  if (bundled) return;
  process.env.HOME = scratch();
  process.env.PATH = join(bin, "no-such-directory");
  assert.deepEqual(cached(), []);
  assert.equal(findChrome(noApplications), null);
});
