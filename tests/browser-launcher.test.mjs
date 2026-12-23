import test, { after } from "node:test";
import assert from "node:assert/strict";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { cached, findChrome } from "../scripts/check/browser.mjs";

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

test("each cache gives its newest browser, and the caches are then ordered by the version each one reports, not by a directory's name", () => {
  process.env.HOME = home;
  // the puppeteer chrome cache holds 120 beside 158, and 170 with no browser in it: 158 is the
  // newest that is there, and 120 is not a candidate; the headless shell 160 is newer than all
  assert.deepEqual(cached(), [shell, newest, revision]);
  // nothing named and nothing on PATH: the editor's copy, else the newest of the caches
  nothingOnPath();
  assert.equal(findChrome(), bundled ?? shell);
});

test("CHROME is taken as it is said, a path that is not there is passed over, and a name on PATH comes before the caches", () => {
  process.env.HOME = home;
  nothingOnPath();
  assert.equal(findChrome(), bundled ?? shell);
  process.env.CHROME = older;
  assert.equal(findChrome(), older);
  process.env.CHROME = join(home, "nowhere", "chrome");
  assert.equal(findChrome(), bundled ?? shell);
  // a browser on PATH stands before the caches, and after the editor's copy
  const onPath = says(bin, "google-chrome", "Chromium 140.0.1.1");
  assert.equal(findChrome(), bundled ?? onPath);
});

test("with nothing anywhere the launcher finds no browser, and says so by null", () => {
  if (bundled) return;
  process.env.HOME = scratch();
  process.env.PATH = join(bin, "no-such-directory");
  assert.deepEqual(cached(), []);
  assert.equal(findChrome(), null);
});
