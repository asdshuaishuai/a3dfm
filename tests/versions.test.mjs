import test from "node:test";
import assert from "node:assert/strict";
import { STAGES, WINDOW, addresses, compareEngine, engineVersion, fromNpm, midnight, nextIteration, npmVersion, pluginVersion, tagKind } from "../plugin/lib/versions.mjs";

// The names a release goes by (plugin/lib/versions.mjs), as the user set them on 2026-12-23: an
// engine is released by its date, and its version is its name, `<stage>.<YY>.<M>.<D>` — the tag,
// and the name of its page on GitHub; a second release of the engine on one day adds its number
// after a dot. The plugin follows the engine: its version is the engine version it binds with its
// own iteration, `<engine version>.ver<N>`. npm reads a version as semver, which this is not
// until `0.0.0-` stands before it. One date, one spelling: a month, a day and an iteration are
// written without a leading zero, so that no two names are one version.

test("an engine's version is its date with its stage before it: a real date, in one spelling", () => {
  assert.deepEqual(engineVersion("alpha.26.12.23"), { version: "alpha.26.12.23", stage: "alpha", stageAt: 0, year: 26, month: 12, day: 23, again: 0 });
  assert.equal(engineVersion("beta.27.1.5")?.stageAt, 1);
  assert.equal(engineVersion("rc.27.3.1")?.stage, "rc");
  // a second release on one day adds its number after a dot, and the first needs none: .1 is no
  // spelling, for the version without a number is the first
  assert.equal(engineVersion("alpha.26.12.23.2")?.again, 2);
  assert.equal(engineVersion("alpha.26.12.23.10")?.again, 10);
  for (const wrong of ["alpha.26.12.23.1", "alpha.26.12.23.ver1", "alpha.26.12.23.02", "Alpha.26.12.23", "alpha.2026.12.23", "alpha.26.12", "alpha.26.12.23.", "alpha.26.0.1", "alpha.26.13.1", "alpha.26.12.32", "alpha.26.2.30", "alpha.26.02.05", "alpha.26.12.05", "alpha.26.12.23 ", " alpha.26.12.23", "alpha.26.12.23\n", "alpha.26.12.23/engine", "dev", "alpha-2026.12.23-engine", "alpha.26.12.23-engine", "", null, undefined, 26]) {
    assert.equal(engineVersion(wrong), null, `${JSON.stringify(wrong)} is not an engine's version`);
  }
  // the date is a real one in its own year: February 29 in 2028 and in 2000, not in 2026 or 2027
  for (const real of ["alpha.28.2.29", "alpha.00.2.29", "alpha.26.1.31", "alpha.26.12.31", "alpha.26.11.30", "alpha.26.4.30", "alpha.26.6.30"]) assert.ok(engineVersion(real), real);
  for (const unreal of ["alpha.26.2.29", "alpha.27.2.29", "alpha.26.4.31", "alpha.26.9.31", "alpha.26.11.31", "alpha.26.12.32", "alpha.26.6.31"]) assert.equal(engineVersion(unreal), null, unreal);
});

test("a plugin's version is the engine version it follows with its iteration, which counts from 1", () => {
  assert.deepEqual(pluginVersion("alpha.26.12.23.ver1"), { version: "alpha.26.12.23.ver1", engine: "alpha.26.12.23", iteration: 1 });
  assert.deepEqual(pluginVersion("alpha.26.12.23.ver12"), { version: "alpha.26.12.23.ver12", engine: "alpha.26.12.23", iteration: 12 });
  // a day's second engine version starts the plugin again at its first iteration
  assert.deepEqual(pluginVersion("alpha.26.12.23.2.ver1"), { version: "alpha.26.12.23.2.ver1", engine: "alpha.26.12.23.2", iteration: 1 });
  for (const wrong of ["alpha.26.12.23.ver0", "alpha.26.12.23.ver01", "alpha.26.12.23.ver", "alpha.26.12.23.ver1.", "alpha.26.12.23.1.ver1", "alpha.26.12.ver1", "alpha.26.02.05.ver1", "alpha.26.12.32.ver1", "alpha.26.12.23.ver1.ver2", "alpha.26.12.23-1", "alpha.26.12.23.1", "0.1.1", "a3dfm alpha.26.12.23", "", null, 1]) {
    assert.equal(pluginVersion(wrong), null, `${JSON.stringify(wrong)} is not a plugin's version`);
  }
});

test("a tag is an engine's version or a plugin's, and nothing else names a release", () => {
  assert.equal(tagKind("alpha.26.12.23"), "engine");
  assert.equal(tagKind("alpha.26.12.23.ver1"), "plugin");
  assert.equal(tagKind("rc.27.3.1.2"), "engine");
  assert.equal(tagKind("rc.27.3.1.2.ver3"), "plugin");
  // the names releases went by before 2026-12-23, and the branches
  for (const other of ["alpha-0.1", "alpha-0.1-dist", "alpha-2026.12.23-engine", "alpha-2026.12.23-plugin", "alpha-2026.12.23.2-plugin", "v0.1.0", "main", "dev", "alpha-2", "", null]) assert.equal(tagKind(other), null, `${other}`);
});

test("npm reads an engine's version as `0.0.0-` before it, the only spelling it takes, and orders those as the dates", () => {
  assert.equal(npmVersion("alpha.26.12.23"), "0.0.0-alpha.26.12.23");
  assert.equal(npmVersion("alpha.26.12.23.2"), "0.0.0-alpha.26.12.23.2");
  assert.equal(fromNpm("0.0.0-alpha.26.12.23"), "alpha.26.12.23");
  assert.equal(fromNpm("0.0.0-beta.27.1.5"), "beta.27.1.5");
  for (const wrong of ["alpha.26.12.23", "0.1.0", "1.0.0-alpha.26.12.23", "0.0.1-alpha.26.12.23", "0.0.0-alpha.26.12.23.ver1", "0.0.0-alpha.26.12.23-beta", "0.0.0-alpha.26.12.23.1", "0.0.0-alpha.26.02.23", "^0.0.0-alpha.26.12.23", "", null]) assert.equal(fromNpm(wrong), null, `${wrong}`);
  // every prerelease identifier after the hyphen is compared in turn — alpha before beta before rc
  // as text, then the numbers as numbers, and a longer list after a shorter one — which is the
  // order compareEngine gives the versions themselves; a package manager that sorts what it
  // installs sorts them by age
  const ordered = ["alpha.26.12.23", "alpha.26.12.23.2", "alpha.26.12.24", "alpha.27.1.1", "beta.26.1.1", "rc.26.1.1"];
  for (let index = 1; index < ordered.length; index += 1) assert.ok(compareEngine(ordered[index - 1], ordered[index]) < 0, `${ordered[index - 1]} before ${ordered[index]}`);
  assert.equal(fromNpm(npmVersion("alpha.26.12.23.2")), "alpha.26.12.23.2", "the spelling comes back whole");
});

test("two engine versions by age: the stage first, then the date, then a day's number", () => {
  assert.ok(compareEngine("alpha.26.12.23", "alpha.26.12.24") < 0);
  assert.ok(compareEngine("alpha.26.12.23", "alpha.26.12.23.2") < 0);
  assert.ok(compareEngine("alpha.26.12.23.2", "alpha.26.12.23.10") < 0);
  assert.ok(compareEngine("alpha.26.12.23.10", "alpha.26.12.24") < 0);
  assert.ok(compareEngine("alpha.26.12.23", "alpha.26.12.3") > 0, "3 and 23 are numbers, not text");
  assert.ok(compareEngine("alpha.26.12.23", "alpha.27.1.1") < 0);
  assert.ok(compareEngine("alpha.27.1.1", "beta.26.1.1") < 0, "a beta of an earlier date is after every alpha");
  assert.ok(compareEngine("beta.26.1.1", "rc.26.1.1") < 0);
  assert.ok(compareEngine("alpha.26.12.23.10", "alpha.26.12.23.9") > 0);
  assert.equal(compareEngine("alpha.26.12.23", "alpha.26.12.23"), 0);
  assert.throws(() => compareEngine("alpha.26.12.23", "dev"), /compareEngine takes two engine versions, not alpha\.26\.12\.23 and dev/);
  assert.throws(() => compareEngine("alpha.26.12.23.ver1", "alpha.26.12.23"), /compareEngine takes two engine versions/);
});

test("the addresses an engine version is had by are its tag's, and the plugin's next release is its next iteration", () => {
  const repository = "https://github.com/asdshuaishuai/a3dfm";
  assert.deepEqual(addresses("alpha.26.12.23", repository), {
    npm: "https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.23.tar.gz",
    cdn: "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.23/dist/",
    github: "https://github.com/asdshuaishuai/a3dfm/releases/download/alpha.26.12.23/",
  });
  assert.deepEqual(addresses("alpha.26.12.23", `${repository}/`), addresses("alpha.26.12.23", repository), "a trailing slash on the repository is nothing");
  assert.equal(nextIteration("alpha.26.12.23.ver1"), "alpha.26.12.23.ver2");
  assert.equal(nextIteration("alpha.26.12.23.ver9"), "alpha.26.12.23.ver10");
  assert.equal(nextIteration("alpha.26.12.23.2.ver3"), "alpha.26.12.23.2.ver4");
  assert.throws(() => nextIteration("alpha.26.12.23"), /nextIteration takes a plugin's version, not alpha\.26\.12\.23/);
  assert.throws(() => nextIteration("alpha.26.12.23.ver0"), /nextIteration takes a plugin's version/);
  // a version's date at midnight, by the world's clock, in seconds: what a file of its package
  // carries, one instant wherever the package is packed
  assert.equal(midnight("alpha.26.12.23"), Date.UTC(2026, 11, 23) / 1000);
  assert.equal(midnight("alpha.26.12.23.2"), midnight("alpha.26.12.23"), "a day's second release is that day");
  assert.equal(midnight("rc.27.2.3"), Date.UTC(2027, 1, 3) / 1000);
  assert.throws(() => midnight("alpha.26.02.05"), /midnight takes an engine version, not alpha\.26\.02\.05/);
  // the stages a version names, and the most engine versions a plugin runs on: the one it follows
  // and the four before it
  assert.deepEqual(STAGES, ["alpha", "beta", "rc"]);
  assert.equal(WINDOW, 5);
});
