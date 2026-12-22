// A release's files as its tag carries them: dist/ in the tree of the release's commit — the
// engine's three files and their SHA256SUMS — so that a CDN mirroring GitHub serves the release
// (https://cdn.jsdelivr.net/gh/<repository>@<tag>/dist/) and any page imports it, with npm or
// without it. Written from the build into the working tree's dist/, and held to what the plugin
// is bound to, for the tag and the plugin travel together: every file must weigh what
// plugin/engine.json says and name as its source the engine's tag the plugin's CDN address
// mirrors (`<release>-engine`), so that building the tag gives these files back byte for byte
// (copy-wasm.mjs names the tag on HEAD, or A3DFM_SOURCE_REF before the tag exists). A release's
// commit is made after this ran (`git add dist/`): the tag then carries the files, and a CDN
// serves them from `@<tag>/dist/`.
//
//   node scripts/dev/dist.mjs                  write dist/ from the build (demo/web after `npm run build`)
//   node scripts/dev/dist.mjs --from <dir>     the three files from another directory
//   node scripts/dev/dist.mjs --check          judge dist/ as it stands: the lock's bytes, and its own sums
//   node scripts/dev/dist.mjs --out <dir>      dist/ somewhere else than the repository's root
//
// alpha-0.1 predates this: its tag's tree has no dist/, so a second tag, alpha-0.1-dist, was
// made on 2026-12-21 on alpha-0.1's tree with dist/ added, and the plugin's CDN address names it.
//
// Exit codes: 0 written or holding, 1 a file is not what the lock binds, names another source
// than the engine's tag, or the sums do not hold, 2 usage.
import { createHash } from "node:crypto";
import { copyFile, mkdir, readFile, readdir, writeFile } from "node:fs/promises";
import { existsSync } from "node:fs";
import { join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { bannerOf, licenseOf } from "./copy-wasm.mjs";
import { repository } from "./licenses.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
export const DIST_FILES = ["engine-gc.wasm", "engine.wasm", "runtime.js"];
const SUMS = "SHA256SUMS";

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
// a directory as a message names it: its path from the repository's root, or its own path
const named = (dir) => { const from = relative(ROOT, dir); return from && !from.startsWith("..") ? from : dir; };
const readLock = async () => JSON.parse(await readFile(join(ROOT, "plugin", "engine.json"), "utf8"));

// what a file's notice names as its source — the comment above a script, the custom section
// at a module's end — or null
async function namesSource(file) {
  const bytes = await readFile(file);
  const text = file.endsWith(".wasm") ? licenseOf(bytes)?.text : bannerOf(bytes.toString("utf8"));
  return /Corresponding source: (\S+)/.exec(text ?? "")?.[1] ?? null;
}

// the three files against the engine's tag the plugin's CDN address mirrors — the source each
// names — so that building the tag gives them back: what is wrong, or nothing. A lock that
// names no address is not asked
async function wrongSource(dir, lock) {
  // a build of the tag is these bytes again, which a build naming a commit's hash cannot be (no
  // commit holds its own)
  const tag = /@([^/]+)\/dist\/$/.exec(lock.cdn ?? "")?.[1];
  if (!tag) return [];
  const wanted = `${repository}/tree/${tag}`;
  const wrong = [];
  for (const file of DIST_FILES) {
    if (!existsSync(join(dir, file))) continue;
    const source = await namesSource(join(dir, file));
    if (source !== wanted) wrong.push(`${named(dir)}/${file} names ${source ?? "no source"}: a release's files name their tag, ${wanted}, so that building the tag gives them back (before the tag exists: A3DFM_SOURCE_REF=${tag} npm run build)`);
  }
  return wrong;
}

// a directory's three files against what the lock binds, the sums against the files and the
// source each names against the engine's tag: what is wrong, or nothing
async function faults(dir, lock) {
  const wrong = [];
  for (const file of DIST_FILES) {
    if (!existsSync(join(dir, file))) { wrong.push(`${named(dir)}/${file} is missing`); continue; }
    const digest = sha256(await readFile(join(dir, file)));
    if (digest !== lock.sha256[file]) wrong.push(`${named(dir)}/${file} is not what the plugin is bound to: SHA-256 ${digest}, plugin/engine.json says ${lock.sha256[file]} for ${lock.release}`);
  }
  wrong.push(...await wrongSource(dir, lock));
  const names = existsSync(dir) ? (await readdir(dir)).sort() : [];
  if (names.join() !== [...DIST_FILES, SUMS].sort().join()) wrong.push(`${named(dir)}/ holds ${names.join(", ") || "nothing"}: the three files and ${SUMS}, and nothing else`);
  if (names.includes(SUMS)) {
    const lines = (await readFile(join(dir, SUMS), "utf8")).split("\n").filter(Boolean).map((line) => /^([0-9a-f]{64})  (\S+)$/.exec(line));
    if (lines.some((line) => !line) || lines.map((line) => line?.[2]).sort().join() !== DIST_FILES.join()) {
      wrong.push(`${named(dir)}/${SUMS} lists the three files by name, one line each`);
    } else {
      for (const [, digest, file] of lines) {
        if (existsSync(join(dir, file)) && sha256(await readFile(join(dir, file))) !== digest) wrong.push(`${named(dir)}/${SUMS} says ${digest} of ${file}, which is not what the file is`);
      }
    }
  }
  return wrong;
}

// dist/ as it stands: the bytes the plugin is bound to, and sums that hold
export async function checkDist({ dir = resolve(ROOT, "dist"), lock = null } = {}) {
  const bound = lock ?? await readLock();
  const wrong = await faults(dir, bound);
  if (wrong.length) throw new Error(wrong.join("; "));
  return { release: bound.release, dir, files: [...DIST_FILES, SUMS].sort() };
}

// dist/ written from the build, after every file was found to be what the plugin binds: a
// build of another commit writes nothing
export async function stageDist({ from = resolve(ROOT, "demo/web"), out = resolve(ROOT, "dist"), lock = null } = {}) {
  const bound = lock ?? await readLock();
  for (const file of DIST_FILES) {
    if (!existsSync(join(from, file))) throw new Error(`${named(from)}/${file} is missing: build first (npm run build), or name the directory with --from`);
    const digest = sha256(await readFile(join(from, file)));
    if (digest !== bound.sha256[file]) throw new Error(`${named(from)}/${file} is not what the plugin is bound to: SHA-256 ${digest}, plugin/engine.json says ${bound.sha256[file]} for ${bound.release}. Bind the plugin to this release's files first, then run this again`);
  }
  const wrong = await wrongSource(from, bound);
  if (wrong.length) throw new Error(wrong.join("; "));
  await mkdir(out, { recursive: true });
  for (const file of DIST_FILES) await copyFile(join(from, file), join(out, file));
  await writeFile(join(out, SUMS), DIST_FILES.map((file) => `${bound.sha256[file]}  ${file}\n`).join(""));
  return { release: bound.release, dir: out, files: DIST_FILES.length + 1 };
}

const USAGE = "usage: node scripts/dev/dist.mjs [--from <dir>] [--check] [--out <dir>]";

async function main(argv) {
  const options = { from: resolve(ROOT, "demo/web"), out: resolve(ROOT, "dist"), check: false };
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === "--from" && argv[index + 1]) { options.from = resolve(argv[index + 1]); index += 1; }
    else if (argv[index] === "--out" && argv[index + 1]) { options.out = resolve(argv[index + 1]); index += 1; }
    else if (argv[index] === "--check") options.check = true;
    else { console.error(USAGE); return 2; }
  }
  if (options.check) {
    const held = await checkDist({ dir: options.out });
    console.log(`dist/ holds ${held.release}'s three files, as the plugin is bound to them`);
    return 0;
  }
  const staged = await stageDist(options);
  console.log(`dist/ holds ${staged.release}'s three files: add it to the release's commit, and the tag carries them for a CDN`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exit(await main(process.argv.slice(2)));
  } catch (error) {
    console.error(`dist: ${error.message}`);
    process.exit(1);
  }
}
