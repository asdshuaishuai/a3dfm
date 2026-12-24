// What travels to the package registry, and what a MoonBit project gets from it: the module as
// `moon package` makes it builds the engine the repository builds, for both wasm backends.
import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";

const read = (path) => readFileSync(new URL(`../${path}`, import.meta.url), "utf8");

test("the module's version is the engine's, in the spelling the registry and npm share", () => {
  const version = /^version\s*=\s*"([^"]+)"/m.exec(read("moon.mod"))[1];
  const engine = JSON.parse(read("plugin/engine.json")).version;
  assert.equal(version, `0.0.0-${engine}`);
  assert.equal(version, JSON.parse(read("package.json")).version);
});

test("the package holds the engine's wasm packages alone, and a MoonBit project built on it gets the repository's own engine", () => {
  // the compiler writes the module's version into both wasm files' name section, so the release
  // build has to be made after the version is written: this needs the build the gate has made
  const checked = spawnSync("node", ["scripts/check/native.mjs", "--work", "tmp/native-test"], { encoding: "utf8" });
  assert.equal(checked.status, 0, `${checked.stdout}${checked.stderr}`);
  assert.match(checked.stdout, /the package holds the engine's wasm packages and the texts beside them, and nothing else/);
  assert.match(checked.stdout, /the engine it builds for wasm-gc is the repository's own, byte for byte/);
  assert.match(checked.stdout, /the engine it builds for wasm is the repository's own, byte for byte/);
});
