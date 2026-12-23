// The agent plugin as the package a release attaches: the committed files of plugin/ under one
// directory named for the plugin, the SHA-256 of each, and the zip of it. The plugin is only
// the agent suite — its command line, the MCP server, the skills, the hooks, the criteria and
// the example scenes — and carries no engine: it follows one engine version and runs on the four
// before it (plugin/engine.json), and a tool loads the engine where a page loads it from
// (plugin/lib/engine.mjs), the way three.js is loaded.
//
//   node scripts/dev/pack.mjs [--out tmp/pack] [--no-zip] [--allow-dirty]
//
// Writes <out>/a3dfm/ and, unless --no-zip, <out>/a3dfm-plugin-<version>.zip with its SHA-256 in
// a .sha256 file beside it, and prints the digest. The version is the plugin's tag on HEAD — the
// engine version it follows with its own iteration after it, alpha.26.12.23.ver1
// (plugin/lib/versions.mjs) — else `v` and the plugin's own version (plugin/plugin.json): a
// package that is not a release. The package is what a commit holds: the tracked files of
// plugin/, each with its time and its mode as the commit records them, so that packing one
// commit gives the same bytes on every machine and in every time zone (a release's with its
// version's date on every file, and the archiver told the world's clock); a tree with changes in
// it is refused unless
// --allow-dirty is given, for a package is a release and names one commit — and given it (a
// package that is not a release), the files never committed under plugin/ travel too. A commit
// that carries the plugin's tag is a release, and is held to what its tag says of it
// (releaseFaults): the tag is its version, in one spelling.
//
// Exit codes: 0 written, 1 the tree is dirty, the commit does not say what its tag says, or
// something went wrong, 2 usage or environment.
import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { chmod, copyFile, mkdir, readFile, readdir, rm, stat, utimes, writeFile } from "node:fs/promises";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { releaseFaults as engineReleaseFaults } from "../../plugin/lib/engine.mjs";
import { compareEngine, midnight, pluginVersion, tagKind } from "../../plugin/lib/versions.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const PLUGIN = "plugin";
// the zip's one top-level directory: the plugin's name
const NAME = "a3dfm";
// the time a file gets when no commit says one (a copy outside any repository): 2000-01-01,
// in milliseconds as git's commit time is read
const NO_TIME = 946684800000;
// a release's package carries the version's own date (that day at midnight, UTC), a package that
// is not a release the commit's time; both in seconds, which is what utimes takes of a number
const stampOf = (source, followed) => (followed ? midnight(followed) : Math.floor((source?.time ?? NO_TIME) / 1000));
// The environment the archiver runs in. A zip entry names its file's time as the machine's clock
// shows it — the time a zip carries is a local one — so the same commit packed in three time
// zones was three archives (2026-12-24, one commit in UTC, Asia/Shanghai and America/New_York).
// The archiver is given the world's clock, and an instant is the same bytes everywhere
export const ZIPPED_IN = { ...process.env, TZ: "UTC" };

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");

// what git says about the tree, or null off a repository: the commit, the time of the commit,
// and the files of the plugin the package holds — the ones it tracks, as the working tree has
// them. A file under the plugin that was never committed is a change: it would travel and
// belong to no commit (an untracked path elsewhere is not a change — a node_modules symlink a
// worktree was given shows as one), so a release refuses it; a package that is not a release
// (--allow-dirty) holds it too, as the refusal says it would — dropped, the package would lack
// a file a tracked one imports
function git(allowDirty, root) {
  let run;
  try {
    run = (args) => execFileSync("git", args, { cwd: root, encoding: "utf8", maxBuffer: 64 * 1024 * 1024 });
  } catch {
    return null;
  }
  const lines = (text) => text.split("\n").filter(Boolean);
  const tracked = run(["ls-files", "-z", "--", PLUGIN]).split("\0").filter(Boolean);
  if (!tracked.length) return null;
  const untracked = lines(run(["ls-files", "--others", "--exclude-standard", "--", PLUGIN]));
  const changes = [
    ...lines(run(["status", "--porcelain", "--untracked-files=no"])).map((line) => line.slice(3)),
    ...untracked,
  ];
  if (changes.length && !allowDirty) throw new Error(`the tree has changes in it${changes.length <= 3 ? ` (${changes.join(", ")})` : ""}: a package names one commit (commit first, or --allow-dirty for a package that is not a release)`);
  // the mode the commit records for each file, 100644 or 100755: the package is the commit's
  // and not the checkout's. A umask of 002 gives bin/a3dfm.mjs 775 on this machine where CI
  // gives it 755, and the zip kept the difference (2026-12-23: one commit, two digests)
  const modes = new Map();
  for (const entry of run(["ls-files", "-s", "-z", "--", PLUGIN]).split("\0").filter(Boolean)) {
    const [meta, path] = entry.split("\t");
    const recorded = Number.parseInt(meta.split(" ")[0], 8);
    if (recorded === 0o100644 || recorded === 0o100755) modes.set(path, recorded & 0o777);
  }
  return {
    commit: run(["rev-parse", "HEAD"]).trim(),
    time: Number(run(["show", "-s", "--format=%ct", "HEAD"]).trim()) * 1000,
    files: allowDirty ? [...tracked, ...untracked] : tracked,
    modes,
    run,
  };
}

// a commit that carries the plugin's tag is a release of the plugin, and is held to what its tag
// says of it — the tag is the version, in one spelling. Both manifests (plugin.json, and the one
// under .claude-plugin) name it as their version; the engine version it names is the one
// engine.json says the plugin follows, and the plugin is written against that version's ABI
// (engine.mjs); that engine version is released, which is to say its tag exists, for the
// plugin's addresses lead to it; and the commit's tree carries its three files under dist/. What
// is wrong, or nothing. `run` runs git in the repository and `root` is it
export function releaseFaults(run, root, tag) {
  const wrong = [];
  const read = (file) => {
    try {
      return JSON.parse(readFileSync(join(root, file), "utf8"));
    } catch {
      return null;
    }
  };
  for (const file of ["plugin.json", ".claude-plugin/plugin.json"]) {
    const version = read(`${PLUGIN}/${file}`)?.version;
    if (version !== tag) wrong.push(`${PLUGIN}/${file} says ${JSON.stringify(version)} and the tag says ${tag}: the tag is the version, in one spelling`);
  }
  const lock = read(`${PLUGIN}/engine.json`);
  if (!lock) wrong.push(`${PLUGIN}/engine.json is not there to read`);
  else wrong.push(...engineReleaseFaults(lock, tag));
  const engine = pluginVersion(tag)?.engine;
  if (engine) {
    if (run(["tag", "--list", engine]).trim() !== engine) wrong.push(`engine ${engine}, which this release's name says the plugin follows, has no tag: an engine version is released by its tag, and the plugin's addresses lead to it`);
    try {
      const sums = new Map(run(["show", "HEAD:dist/SHA256SUMS"]).split("\n").filter(Boolean).map((line) => line.split("  ").reverse()));
      for (const [file, digest] of Object.entries(lock?.sha256 ?? {})) {
        if (sums.get(file) !== digest) wrong.push(`dist/${file} in the commit's tree is not the engine ${engine} the plugin follows: the tree says ${sums.get(file) ?? "nothing"}, plugin/engine.json says ${digest} (node scripts/dev/dist.mjs writes dist/ from the version's build)`);
      }
    } catch {
      wrong.push("the commit's tree carries no dist/SHA256SUMS: the engine version the plugin follows is had from the tag's tree (node scripts/dev/dist.mjs writes dist/)");
    }
  }
  return wrong;
}

// off a repository: every file under the plugin, as it stands
async function walked(root, prefix = `${PLUGIN}/`) {
  const found = [];
  for (const entry of await readdir(resolve(root, prefix), { withFileTypes: true })) {
    if (entry.isDirectory()) found.push(...await walked(root, `${prefix}${entry.name}/`));
    else found.push(`${prefix}${entry.name}`);
  }
  return found.sort();
}

// the plugin's tag on the commit the package is made from, or null: the release line is tagged
// before the package is made, and the tag is the plugin's version (the engine's tag on the same
// commit is not it). Were a commit to carry two of the plugin's tags, the newer names the package
export function releaseName(root = ROOT) {
  try {
    const tags = execFileSync("git", ["tag", "--points-at", "HEAD"], { cwd: root, encoding: "utf8" }).trim().split("\n").filter(Boolean).filter((tag) => tagKind(tag) === "plugin");
    const byAge = (left, right) => {
      const a = pluginVersion(left);
      const b = pluginVersion(right);
      return compareEngine(b.engine, a.engine) || b.iteration - a.iteration;
    };
    return tags.sort(byAge)[0] ?? null;
  } catch {
    return null;
  }
}

// `out` is resolved first: the zip is written with the output directory as its working one, so
// a relative archive path would be looked up inside it
// `root` is the repository the package is made from, this one unless a test says another
export async function pack({ out = resolve(ROOT, "tmp/pack"), zip = true, allowDirty = false, release = null, root = ROOT } = {}) {
  out = resolve(out);
  const source = git(allowDirty, root);
  // the plugin's version (plugin.json) names a package that is not a release; a release is named
  // by its tag, and a commit that carries one says of itself what the tag says
  const { version } = JSON.parse(await readFile(join(root, PLUGIN, "plugin.json"), "utf8"));
  const tagged = release === null ? releaseName(root) : null;
  if (source && tagged) {
    const wrong = releaseFaults(source.run, root, tagged);
    if (wrong.length) throw new Error(`${tagged} does not say of this commit what a release of the plugin is:\n  ${wrong.join("\n  ")}`);
  }
  const files = source ? source.files.slice() : await walked(root);
  const tag = release ?? tagged ?? `v${version}`;
  // A release's package (the plugin's tag on the commit) carries the version's own date, so that
  // the zip's bytes depend on what the plugin is and not on when its commit was made: the record
  // inside the release commit can hold the zip's digest, and the package on the release page is
  // what the tag packs. utimes takes a number as seconds: given the commit's milliseconds it set
  // the year 2062, and every zip the plugin shipped carried it (found while cutting the release of
  // 2026-12-23)
  const stamp = stampOf(source, tagKind(tag) === "plugin" ? pluginVersion(tag).engine : null);
  const target = join(out, NAME);
  await rm(target, { recursive: true, force: true });
  // every file of the plugin, by its name inside the package, with its digest
  const packed = [];
  for (const file of files) {
    const from = join(root, file);
    const to = join(target, file.slice(PLUGIN.length + 1));
    await mkdir(dirname(to), { recursive: true });
    await copyFile(from, to);
    // the mode and the time are the commit's, not this machine's; off a repository a file is
    // executable or not, and nothing more
    await chmod(to, source?.modes.get(file) ?? ((await stat(from)).mode & 0o111 ? 0o755 : 0o644));
    await utimes(to, stamp, stamp);
    packed.push([relative(target, to), sha256(await readFile(to))]);
  }
  packed.sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
  await writeFile(join(target, "SHA256SUMS"), `${packed.map(([file, digest]) => `${digest}  ${file}`).join("\n")}\n`);
  await utimes(join(target, "SHA256SUMS"), stamp, stamp);
  let archive = null;
  if (zip) {
    archive = join(out, `${NAME}-plugin-${tag}.zip`);
    // the entries are named in sorted order and carry no directory entries, and the archiver
    // runs by the world's clock (ZIPPED_IN), so the archive of one commit is the same bytes every
    // time, on every machine and in every time zone
    const entries = [...packed.map(([file]) => file), "SHA256SUMS"].sort().map((file) => `${NAME}/${file}`);
    execFileSync("zip", ["-q", "-X", "-D", archive, "-@"], { cwd: out, input: `${entries.join("\n")}\n`, env: ZIPPED_IN });
    await writeFile(`${archive}.sha256`, `${sha256(await readFile(archive))}  ${NAME}-plugin-${tag}.zip\n`);
  }
  return { name: NAME, release: tag, target, archive, files: packed.length + 1 };
}

async function main(argv) {
  const options = { out: resolve(ROOT, "tmp/pack"), zip: true, allowDirty: false };
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === "--out" && argv[index + 1]) { options.out = resolve(argv[index + 1]); index += 1; }
    else if (argv[index] === "--no-zip") options.zip = false;
    else if (argv[index] === "--allow-dirty") options.allowDirty = true;
    else { console.error("usage: node scripts/dev/pack.mjs [--out tmp/pack] [--no-zip] [--allow-dirty]"); return 2; }
  }
  const packed = await pack(options);
  console.log(`${relative(process.cwd(), packed.target)}/  ${packed.files} files`);
  if (packed.archive) console.log(`${relative(process.cwd(), packed.archive)}  ${(await readFile(`${packed.archive}.sha256`, "utf8")).split("  ")[0]}`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exit(await main(process.argv.slice(2)));
  } catch (error) {
    console.error(`pack: ${error.message}`);
    process.exit(1);
  }
}
