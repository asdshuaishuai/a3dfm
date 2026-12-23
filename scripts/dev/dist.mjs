// An engine version's files as its tag carries them: dist/ in the tree of the version's commit —
// the engine's three files and their SHA256SUMS — so that a CDN mirroring GitHub serves the
// version (https://cdn.jsdelivr.net/gh/<repository>@<version>/dist/) and any page imports it,
// with npm or without it. Written from the build into the working tree's dist/, and held to what
// the plugin follows, for the engine's tag and the plugin's travel together: every file must
// weigh what plugin/engine.json says for the engine version it names, and name as its source
// that version's tag — the tag is the version — so that building the tag gives these files back
// byte for byte (copy-wasm.mjs names the engine's tag on HEAD, or A3DFM_SOURCE_REF before the
// tag exists). The version's commit is made after this ran (`git add dist/`): the tag then
// carries the files, and a CDN serves them from `@<version>/dist/`.
//
//   node scripts/dev/dist.mjs                  write dist/ from the build (demo/web after `npm run build`)
//   node scripts/dev/dist.mjs --from <dir>     the three files from another directory
//   node scripts/dev/dist.mjs --check          judge dist/ as it stands: the lock's bytes, and its own sums
//   node scripts/dev/dist.mjs --out <dir>      dist/ somewhere else than the repository's root
//
// Exit codes: 0 written or holding, 1 a file is not what the lock says of the engine version it
// follows, names another source than that version's tag, or the sums do not hold, 2 usage.
import { createHash } from "node:crypto";
import { copyFile, mkdir, readFile, readdir, writeFile } from "node:fs/promises";
import { existsSync } from "node:fs";
import { join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { STAGES, addresses, engineVersion } from "../../plugin/lib/versions.mjs";
import { bannerOf, licenseOf } from "./copy-wasm.mjs";
import { repository } from "./licenses.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
export const DIST_FILES = ["engine-gc.wasm", "engine.wasm", "runtime.js"];
const SUMS = "SHA256SUMS";

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
// a directory as a message names it: its path from the repository's root, or its own path
const named = (dir) => { const from = relative(ROOT, dir); return from && !from.startsWith("..") ? from : dir; };
const readLock = async () => JSON.parse(await readFile(join(ROOT, "plugin", "engine.json"), "utf8"));
// the engine version a lock names — the one the plugin follows — or an error saying it names none
const versionOf = (lock) => {
  const version = engineVersion(lock?.version);
  if (!version) throw new Error(`plugin/engine.json names ${JSON.stringify(lock?.version)} as the engine version the plugin follows, which is not one (${STAGES.join("|")}.<YY>.<M>.<D>)`);
  return version.version;
};

// what a file's notice names as its source — the comment above a script, the custom section
// at a module's end — or null
async function namesSource(file) {
  const bytes = await readFile(file);
  const text = file.endsWith(".wasm") ? licenseOf(bytes)?.text : bannerOf(bytes.toString("utf8"));
  return /Corresponding source: (\S+)/.exec(text ?? "")?.[1] ?? null;
}

// the three files against the tag of the engine version the lock names — the source each names
// — so that building the tag gives them back: what is wrong, or nothing. The tag is the version,
// so the lock's CDN address mirrors that one and nothing else; a lock that names no address is
// not asked
async function wrongSource(dir, lock) {
  if (!lock.cdn) return [];
  const version = versionOf(lock);
  const tag = /@([^/]+)\/dist\/$/.exec(lock.cdn)?.[1];
  if (tag !== version) return [`plugin/engine.json's cdn address mirrors the tag ${tag ?? "none"}, and the tag of the engine ${version} is the version itself: ${addresses(version, repository).cdn}`];
  // a build of the tag is these bytes again, which a build naming a commit's hash cannot be (no
  // commit holds its own)
  const wanted = `${repository}/tree/${tag}`;
  const wrong = [];
  for (const file of DIST_FILES) {
    if (!existsSync(join(dir, file))) continue;
    const source = await namesSource(join(dir, file));
    if (source !== wanted) wrong.push(`${named(dir)}/${file} names ${source ?? "no source"}: a version's files name its tag, ${wanted}, so that building the tag gives them back (before the tag exists: A3DFM_SOURCE_REF=${tag} npm run build)`);
  }
  return wrong;
}

// a directory's three files against what the lock says of the engine version it names, the sums
// against the files and the source each names against that version's tag: what is wrong, or
// nothing
async function faults(dir, lock) {
  const version = versionOf(lock);
  const wrong = [];
  for (const file of DIST_FILES) {
    if (!existsSync(join(dir, file))) { wrong.push(`${named(dir)}/${file} is missing`); continue; }
    const digest = sha256(await readFile(join(dir, file)));
    if (digest !== lock.sha256[file]) wrong.push(`${named(dir)}/${file} is not the engine ${version} the plugin follows: SHA-256 ${digest}, plugin/engine.json says ${lock.sha256[file]} for engine ${version}`);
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

// dist/ as it stands: the bytes the lock says of the engine version it names, and sums that hold
export async function checkDist({ dir = resolve(ROOT, "dist"), lock = null } = {}) {
  const bound = lock ?? await readLock();
  const wrong = await faults(dir, bound);
  if (wrong.length) throw new Error(wrong.join("; "));
  return { version: versionOf(bound), dir, files: [...DIST_FILES, SUMS].sort() };
}

// dist/ written from the build, after every file was found to be the engine version the lock
// names: a build of another commit writes nothing
export async function stageDist({ from = resolve(ROOT, "demo/web"), out = resolve(ROOT, "dist"), lock = null } = {}) {
  const bound = lock ?? await readLock();
  const version = versionOf(bound);
  for (const file of DIST_FILES) {
    if (!existsSync(join(from, file))) throw new Error(`${named(from)}/${file} is missing: build first (npm run build), or name the directory with --from`);
    const digest = sha256(await readFile(join(from, file)));
    if (digest !== bound.sha256[file]) throw new Error(`${named(from)}/${file} is not the engine ${version} the plugin follows: SHA-256 ${digest}, plugin/engine.json says ${bound.sha256[file]} for engine ${version}. Bind the plugin to this engine version's files first, then run this again`);
  }
  const wrong = await wrongSource(from, bound);
  if (wrong.length) throw new Error(wrong.join("; "));
  await mkdir(out, { recursive: true });
  for (const file of DIST_FILES) await copyFile(join(from, file), join(out, file));
  await writeFile(join(out, SUMS), DIST_FILES.map((file) => `${bound.sha256[file]}  ${file}\n`).join(""));
  return { version, dir: out, files: DIST_FILES.length + 1 };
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
    console.log(`dist/ holds the three files of engine ${held.version}, the version the plugin follows`);
    return 0;
  }
  const staged = await stageDist(options);
  console.log(`dist/ holds the three files of engine ${staged.version}: add it to the version's commit, and the tag carries them for a CDN`);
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
