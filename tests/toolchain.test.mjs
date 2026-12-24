import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { SPELLING, faults, installed, parse, pinned } from "../scripts/check/toolchain.mjs";

// The toolchain the repository builds with (scripts/check/toolchain.mjs, .toolchain-version):
// the gate holds the machine to the compiler that made the engine's released files, since three
// files are a version's bytes only for it — CI used to install the latest on the day of a run
// (2026-12-24), so the day decided which compiler built what.
const SCRIPT = resolve("scripts/check/toolchain.mjs");
const run = (...flags) => spawnSync(process.execPath, [SCRIPT, ...flags], { encoding: "utf8" });
const HERE = { moon: "0.1.20261218", moonc: "1.0.0-rc3+59b6157b9" };
const NAMED = "1.0.0-rc3+59b6157b9";

test("the repository names one toolchain, the way the installer takes it", () => {
  const version = pinned();
  assert.match(version, SPELLING);
  // the build after the plus is the commit the compiler was built from: two builds of one tag are told apart
  assert.match(version, /\+[0-9a-f]{7,}$/);
  assert.equal(readFileSync(".toolchain-version", "utf8"), `${version}\n`);
});

test("what moon says of itself is read a tool a line, the v off moonc's", () => {
  const said = parse("moon 0.1.20261218 (6ec65ea 2026-12-18) /home/u/.moon/bin/moon\nmoonc v1.0.0-rc3+59b6157b9 (2026-12-22) /home/u/.moon/bin/moonc\nmoonrun 0.1.20261218 (6ec65ea 2026-12-18) /home/u/.moon/bin/moonrun\n");
  assert.deepEqual(said, { moon: "0.1.20261218", moonc: "1.0.0-rc3+59b6157b9", moonrun: "0.1.20261218" });
  assert.equal(parse("moon 0.1.20261218\n"), null, "a text that names no moonc names no toolchain");
  assert.equal(parse(""), null);
});

test("another compiler is named, with both ways out of it", () => {
  assert.deepEqual(faults({ here: HERE, version: NAMED }), []);
  const ahead = faults({ here: { ...HERE, moonc: "1.0.0-rc4+abcdef123" }, version: NAMED });
  assert.equal(ahead.length, 3);
  assert.match(ahead[0], /moonc here is v1\.0\.0-rc4\+abcdef123.*1\.0\.0-rc3\+59b6157b9.*\.toolchain-version/);
  // to build what CI builds
  assert.match(ahead[1], /install\/unix\.sh \| bash -s -- 1\.0\.0-rc3\+59b6157b9$/);
  // or to move the repository, knowing the bytes move with it
  assert.match(ahead[2], /change \.toolchain-version.*dist\/.*new engine version/);
  // moon and moonrun are the compiler's bundle and follow it
  assert.deepEqual(faults({ here: { ...HERE, moon: "0.1.20270101" }, version: NAMED }), []);
  const none = faults({ here: null, version: NAMED });
  assert.equal(none.length, 1);
  assert.match(none[0], /no toolchain here.*bash -s -- 1\.0\.0-rc3\+59b6157b9 installs/);
});

test("the toolchain here is the one the repository builds with", () => {
  // said before a file is built that would not be the version's
  const wrong = faults({ here: installed(), version: pinned() });
  assert.deepEqual(wrong, [], wrong.join("\n"));
});

test("as a command: 0 the same, the version on --version, 2 a flag it does not take", () => {
  const same = run();
  assert.equal(same.status, 0, same.stderr);
  assert.match(same.stdout, /^moonc here is .* the toolchain the repository builds with\n$/);
  assert.equal(run("--version").stdout, `${pinned()}\n`);
  for (const flags of [["--bogus"], ["1.0.0"], ["--version", "--bogus"]]) {
    const refused = run(...flags);
    assert.equal(refused.status, 2, flags.join(" "));
    assert.equal(refused.stdout, "", flags.join(" "));
  }
});
