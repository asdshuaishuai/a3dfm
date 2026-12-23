// The agent plugin as the package a release attaches: the committed files of plugin/ under one
// directory named for the plugin, the SHA-256 of each, and the zip of it. The plugin is only
// the agent suite — its command line, the MCP server, the skills, the hooks, the criteria and
// the example scenes — and carries no engine: a tool loads the engine where a page loads it
// from (plugin/lib/engine.mjs), the way three.js is loaded.
//
//   node scripts/dev/pack.mjs [--out tmp/pack] [--no-zip] [--allow-dirty]
//
// Writes <out>/a3dfm/ and, unless --no-zip, <out>/a3dfm-plugin-<release>.zip with its SHA-256
// in a .sha256 file beside it, and prints the digest. The release is named by the plugin's tag
// on HEAD — a release has two tags named by date, `<release>-engine` and `<release>-plugin`, or
// the plugin's alone when only it is released again — else `v` and the plugin's own version
// (plugin/plugin.json, apart from the engine's in package.json). The package is what a commit
// holds: the tracked files of plugin/, each with its time and its mode as the commit records
// them, so that packing one commit gives the same bytes on every machine; a tree with changes
// in it is refused unless --allow-dirty is given, for a package is a release and names one
// commit — and given it (a package that is not a release), the files never committed under
// plugin/ travel too. A release is also a new version of the plugin: on a commit that carries
// the plugin's tag, a version an earlier plugin tag already released is refused.
//
// Exit codes: 0 written, 1 the tree is dirty, the version was released before, or something
// went wrong, 2 usage or environment.
import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { chmod, copyFile, mkdir, readFile, readdir, rm, stat, utimes, writeFile } from "node:fs/promises";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const PLUGIN = "plugin";
// the zip's one top-level directory: the plugin's name
const NAME = "a3dfm";
// the time a file gets when no commit says one (a copy outside any repository): 2000-01-01
const NO_TIME = 946684800000;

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

// a release is a new version of the plugin. When the commit carries the plugin's tag (the
// package is a release) and an earlier plugin tag exists, the version plugin.json names must
// not be one an earlier tag released: the plugin's version is its own line, apart from the
// engine's, and moves with every release of it (the user, 2026-12-23); alpha-2026.12.23.2 had
// shipped as 0.1.0 again before the rule was set. Nothing holds a commit without the tag, nor
// the first release; a tag that holds no plugin.json is not one of the plugin's
export function releasedBefore(run) {
  const head = run(["rev-parse", "HEAD"]).trim();
  const tags = run(["tag", "--list", "*-plugin", "--format=%(refname:short) %(objectname) %(*objectname)"]).split("\n").filter(Boolean).map((line) => {
    const [name, object, peeled] = line.split(" ");
    return { name, commit: peeled || object };
  });
  if (!tags.some((tag) => tag.commit === head)) return [];
  return tags.filter((tag) => tag.commit !== head).flatMap((tag) => {
    try {
      return [{ tag: tag.name, version: JSON.parse(run(["show", `${tag.name}:${PLUGIN}/plugin.json`])).version }];
    } catch {
      return [];
    }
  });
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

// the release the package belongs to: the plugin's tag on the commit it is made from, without
// its `-plugin` (a release has two tags named by date, the engine's and the plugin's, and the
// release line is tagged before the package is made; a day's second release adds its number
// after a dot, alpha-2026.12.23.2, and when only the plugin is released again the plugin's tag
// is the only one); a commit tagged the first way round gives that tag; else null and
// package.json's version stands in
export function releaseName(root = ROOT) {
  try {
    const tags = execFileSync("git", ["tag", "--points-at", "HEAD"], { cwd: root, encoding: "utf8" }).trim().split("\n").filter(Boolean);
    const plugin = tags.find((tag) => tag.endsWith("-plugin"));
    if (plugin) return plugin.slice(0, -"-plugin".length);
    return tags.find((tag) => /^alpha-/.test(tag)) ?? tags[0] ?? null;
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
  // the plugin's version is its own (plugin.json), apart from the engine's in package.json: it
  // names a package that is not a release, and a release may not repeat one already released
  const { version } = JSON.parse(await readFile(join(root, PLUGIN, "plugin.json"), "utf8"));
  if (source) {
    const again = releasedBefore(source.run).find((released) => released.version === version);
    if (again) throw new Error(`the plugin's version ${version} is the one ${again.tag} already released: a release is a new version of the plugin, whose line is apart from the engine's — bump "version" in plugin/plugin.json and plugin/.claude-plugin/plugin.json`);
  }
  const files = source ? source.files.slice() : await walked(root);
  const stamp = source?.time ?? NO_TIME;
  const tag = release ?? releaseName(root) ?? `v${version}`;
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
    // the entries are named in sorted order and carry no directory entries, so the archive
    // of one commit is the same bytes every time
    const entries = [...packed.map(([file]) => file), "SHA256SUMS"].sort().map((file) => `${NAME}/${file}`);
    execFileSync("zip", ["-q", "-X", "-D", archive, "-@"], { cwd: out, input: `${entries.join("\n")}\n` });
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
