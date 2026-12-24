// What a MoonBit project gets from the package registry, checked without the registry: the module
// as `moon package` makes it, laid under a project's `.mooncakes` the way `moon add` puts it there,
// with the project built the way a consumer builds it, and the engine's wasm package that comes out
// held against the repository's own build of the same package. Run it before every `moon publish`
// (tests/mooncakes.test.mjs runs it in the gate): a package that does not build the engine the
// repository builds is not the engine.
//
// The consumer's way, and the only one that works with this toolchain (moon 0.1.20261218, moonc
// 1.0.0-rc3): the project declares the module in `moon.mod`'s `import`, names the registry's copy a
// workspace member in a `moon.work` of its own — `members = [ ".", ".mooncakes/<name>" ]` — and runs
// `moon build --target wasm-gc --release` (or `--target wasm`); the engine is then the artifact
// `_build/<target>/release/build/<name>/packages/wasm/wasm.wasm`, a foreign library built as its own
// module with its link options (the memory layout, the exported memory). Without the `moon.work`
// the dependency is not built as an artifact at all, and linking the engine into a module of the
// project's own does not give the engine either: on wasm-gc its exports are dropped, on wasm the
// dependency's link options do not reach the final module (measured 2026-12-24: one page of memory
// where the engine's own build starts at 2562).
//
// What travels is said too. `.moonignore` at the root keeps the package to the engine's wasm
// packages (`packages/core` with `fixed`, `assets`, `ml`, and `packages/wasm`, which declares
// `wasm+wasm-gc`) and the texts beside them; the page and its runtime are built for the JavaScript
// backend and are had from the repository, as are the tools, the tests and the released files. The
// module cannot say `supported_targets` at its own level for the same reason: a package's backends
// are the intersection of the module's and its own, and the repository's JavaScript builds would
// have none left.
//
//   node scripts/check/native.mjs [--work tmp/native]
//
// Needs the release build (`npm run build`) and the toolchain `.toolchain-version` names. The
// consumer's build of the dependency is byte for byte the repository's `_build/<target>/release/
// build/packages/wasm/wasm.wasm`, which is what `demo/web/` publishes after a license section is
// added. Exit codes: 0 the same engine, 1 it differs or does not build, 2 usage or environment.
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { contentOf, readZip } from "./release.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const args = process.argv.slice(2);
if (args.length !== 0 && !(args.length === 2 && args[0] === "--work" && args[1])) {
  console.error("usage: node scripts/check/native.mjs [--work <dir>]");
  process.exit(2);
}
const work = resolve(args.length === 2 ? args[1] : join(ROOT, "tmp/native"));
const TARGETS = ["wasm-gc", "wasm"];

// what a package may hold: the engine's wasm packages and the texts beside them
const HELD = [/^packages\/core\//, /^packages\/wasm\//, /^moon\.mod$/, /^README\.md$/, /^LICENSE$/, /^NOTICE$/];

const field = (text, name) => new RegExp(`^${name}\\s*=\\s*"([^"]+)"`, "m").exec(text)?.[1] ?? null;
const digest = (file) => createHash("sha256").update(readFileSync(file)).digest("hex");

const checks = [];
const found = {
  add: (name, ok, told = "") => checks.push({ name, ok, told }),
};

const moon = (cwd, command) => {
  const run = spawnSync("moon", command, { cwd, encoding: "utf8" });
  return { status: run.status, out: run.stdout, said: run.stderr };
};

const manifest = readFileSync(join(ROOT, "moon.mod"), "utf8");
const name = field(manifest, "name");
const version = field(manifest, "version");
found.add("the module names itself and a version", /^[a-z0-9-]+\/[a-z0-9_-]+$/.test(name ?? "") && /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/.test(version ?? ""), `${name}@${version}`);

// the package, and what it holds
rmSync(work, { recursive: true, force: true });
const made = moon(ROOT, ["package"]);
const packed = /Package to (.+)/.exec(made.said)?.[1]?.trim();
found.add("`moon package` makes the package", made.status === 0 && !!packed, (made.said.trim().split("\n").at(-1) ?? "").slice(0, 160));
let entries = [];
if (packed) {
  entries = readZip(readFileSync(packed)).filter((entry) => !entry.name.endsWith("/"));
  const held = entries.filter((entry) => !HELD.some((pattern) => pattern.test(entry.name)));
  const has = (file) => entries.some((entry) => entry.name === file);
  found.add("the package holds the engine's wasm packages and the texts beside them, and nothing else", held.length === 0 && ["moon.mod", "packages/wasm/moon.pkg", "packages/wasm/engine.mbt", "packages/core/moon.pkg"].every(has), `${entries.length} files${held.length ? `; not the engine's: ${held.slice(0, 6).map((entry) => entry.name).join(", ")}` : ""}`);
  for (const entry of entries) {
    // where `moon add` would have put it: under the project's .mooncakes, by the module's name
    const file = join(work, "app", ".mooncakes", name, entry.name);
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(file, contentOf(entry));
  }
}

// a project of the consumer's own: the engine declared as its dependency, the registry's copy
// named a workspace member, and a main that calls into the engine as any consumer might
if (entries.length) {
  mkdirSync(join(work, "app"), { recursive: true });
  writeFileSync(join(work, "app/moon.work"), `members = [ ".", ".mooncakes/${name}" ]\n`);
  writeFileSync(join(work, "app/moon.mod"), `name = "smoke/app"\n\nversion = "0.1.0"\n\npreferred_target = "wasm"\n\nimport {\n  "${name}@${version}",\n}\n`);
  writeFileSync(join(work, "app/moon.pkg"), `pkgtype(kind: "executable")\n\nsupported_targets = "wasm+wasm-gc"\n\nimport {\n  "${name}/packages/wasm",\n}\n`);
  writeFileSync(join(work, "app/smoke.mbt"), '///|\nfn main() -> Unit {\n  println(@wasm.protocol_version())\n}\n');
}

// the engine built by the consumer, for each wasm backend, against the repository's own
for (const target of TARGETS) {
  const built = entries.length ? moon(join(work, "app"), ["build", "--target", target, "--release"]) : { status: 1, said: "no package to build from" };
  found.add(`a MoonBit project that depends on the package builds for ${target}, the registry's copy named a workspace member`, built.status === 0, built.said.trim().split("\n").filter((line) => /^Error|^warning|error:/i.test(line)).slice(0, 2).join(" | ").slice(0, 200));
  const theirs = join(work, "app", "_build", target, "release", "build", name, "packages/wasm/wasm.wasm");
  const ours = join(ROOT, "_build", target, "release", "build/packages/wasm/wasm.wasm");
  let same = "it was not built";
  try { same = digest(theirs) === digest(ours) ? "" : "another engine"; } catch { /* said below */ }
  found.add(`the engine it builds for ${target} is the repository's own, byte for byte`, same === "", same);
}

for (const check of checks) console.log(`${check.ok ? "ok   " : "FAIL "} ${check.name}${check.told ? `  — ${check.told}` : ""}`);
const failed = checks.filter((check) => !check.ok).length;
console.log(`${checks.length} checks, ${failed} failed`);
process.exit(failed ? 1 : 0);
