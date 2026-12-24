// The toolchain the repository builds with, named in one place. .toolchain-version holds the
// version the official installer takes (moonc's own tag, as `moon version --all` prints it
// without the v), CI installs exactly it — both workflows read the file — and the gate holds the
// machine to it (tests/toolchain.test.mjs). The three engine files are a version's bytes only
// for the compiler that made them: CI used to install whatever was the latest on the day of the
// run, so the day decided which compiler built the page, and a release cut with one compiler was
// gated on another (2026-12-24: the local toolchain had to be brought up to CI's by hand before
// the release's files could be compared). From here a compiler is moved by a commit that says so.
//
//   node scripts/check/toolchain.mjs            the moonc here against the version the repository names
//   node scripts/check/toolchain.mjs --version  print the version the repository names
//
// Exit codes: 0 the moonc here is the one named, 1 it is another, 2 usage, or no version named.
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const FILE = ".toolchain-version";
const INSTALLER = "curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s --";

// a version as the installer names a toolchain: moonc's tag — 1.0.0-rc3+59b6157b9 — a release
// with or without a pre-release tag, and the build after the plus
export const SPELLING = /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9a-f]+)?$/;

// the version the repository builds with: the one line of the file
export function pinned(root = ROOT) {
  let text;
  try {
    text = readFileSync(join(root, FILE), "utf8");
  } catch {
    throw new Error(`${FILE} is not there to read: it names the toolchain the repository builds with, the version the official installer takes`);
  }
  const version = text.trim();
  if (!SPELLING.test(version)) throw new Error(`${FILE} says ${JSON.stringify(version)}: the version the official installer takes, as moonc's tag without the v (1.0.0-rc3+59b6157b9)`);
  return version;
}

// `moon version --all`, a tool a line: the version of moon, of moonc and of moonrun, the v off
// moonc's. The lines carry the build's commit and date and the path each ran from
export function parse(text) {
  const found = {};
  for (const line of text.split("\n")) {
    const [tool, version] = line.trim().split(/\s+/);
    if (["moon", "moonc", "moonrun"].includes(tool) && version) found[tool] = version.replace(/^v/, "");
  }
  return ["moon", "moonc"].every((tool) => found[tool]) ? found : null;
}

// the toolchain on this machine, or null when no moon answers
export function installed() {
  const run = spawnSync("moon", ["version", "--all"], { encoding: "utf8", timeout: 20_000 });
  if (run.status !== 0) return null;
  return parse(run.stdout);
}

// what is wrong with the toolchain here against the version the repository names, or nothing.
// moonc is the compiler and is held; moon and moonrun are its bundle's and follow it
export function faults({ here, version }) {
  if (!here) return [`no toolchain here: ${INSTALLER} ${version} installs the one the repository builds with`];
  if (here.moonc === version) return [];
  return [
    `moonc here is v${here.moonc}, and the repository builds with ${version} (${FILE}): the engine's three files are the version's bytes only for the compiler that made them`,
    `to build what CI builds: ${INSTALLER} ${version}`,
    `to move the repository to the one here instead: change ${FILE}, and expect the build to differ from dist/ — that is a new engine version (docs/branches-and-releases.md 3.3)`,
  ];
}

const USAGE = "usage: node scripts/check/toolchain.mjs [--version]";

async function main(argv) {
  for (const flag of argv) {
    if (flag !== "--version") { console.error(USAGE); return 2; }
  }
  const version = pinned();
  if (argv.includes("--version")) {
    console.log(version);
    return 0;
  }
  const wrong = faults({ here: installed(), version });
  if (wrong.length) {
    for (const line of wrong) console.error(`toolchain: ${line}`);
    return 1;
  }
  console.log(`moonc here is ${version}, the toolchain the repository builds with`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exit(await main(process.argv.slice(2)));
  } catch (error) {
    console.error(`toolchain: ${error.message}`);
    process.exit(2);
  }
}
