// What a release is checked by, at every place it reaches — the same checks at every release,
// kept in the repository. Until 2026-12-24 they were three scripts written anew for each
// release and deleted with tmp/: the attachments downloaded back, the public addresses, the live
// showcase. The procedure is docs/releases.md, section 8; this is what its steps 7, 10,
// 11 and 12 run. None of it belongs in `npm test`: `build` runs the build, `pack` writes
// packages, and `assets`, `public` and `live` want the network or a browser.
//
//   build    the commit's build is the version. In a checkout of the release commit: the toolchain
//            is the one the repository names (.toolchain-version), `npm run build` gives dist/'s
//            three files back byte for byte, and dist/ is what plugin/engine.json says of the
//            version the plugin follows. Prints what the engine's page carries
//   pack     the packages. The plugin's zip packed twice is one package (the tag on the commit
//            says what it must hold — pack.mjs refuses otherwise), and quickstart.zip made twice
//            is one zip. Prints what each page carries
//   npm     the engine as an npm package, a release page's attachment (npm-pack.mjs): packed twice
//            is one tgz; it holds the version's three files and sums, the engine in one file
//            (embed.mjs), the licence texts and its manifest, and nothing else; installed into an
//            empty project with nothing fetched (`--offline`), it brings the version's. Prints what
//            the engine's page carries with it
//   assets   the pages' attachments, downloaded back into empty directories. The engine's nine:
//            the three files and their sums are the tag's, llms.txt and the licence texts are the
//            tree's, NOTICE is the one the build wrote (demo/web/NOTICE — not the reference copy
//            at the root, which is what was uploaded on 2026-12-24), quickstart.zip is four flat
//            files carrying the version's date. The plugin's three: the zip is what the commit
//            packs, every entry a file of plugin/ as the commit tracks it, its sums hold, its
//            entry point is executable. Then the unpacked plugin, given nothing but what a plugin
//            client gives a subprocess, runs against the downloaded engine: its command line, its
//            hooks, and a server that answers nine closed tools as the commit's own server does
//   public   the public addresses, with the downloaded plugin: the CDN serves the version's three
//            files with the sums plugin/engine.json carries; a tool loads the engine from the
//            address a page names; `engine install --way cdn` gives a page its lines and writes
//            nothing; in an empty npm project `engine install` really runs the npm install of the
//            tag's archive, and the package it brought is the version's. With --gone: the CDN
//            answers 404 for every version named, which were deleted — a purge of
//            purge.jsdelivr.net clears what an edge kept only once the CDN's own index of
//            versions has dropped the name (2026-12-24: two deleted tags answered 200 for hours
//            after their purge, because the index still listed them)
//   live     the showcase as a visitor gets it, through a browser's debugging port (CDP_URL: the
//            DevTools protocol for a Chromium, WebDriver BiDi for a Firefox): every chapter the
//            page lists is baked, the site was built with the toolchain the repository names, and
//            at each place asked for (the bare page and ?scene=<id>) the chapter opens, plays, and
//            at the tick asked for shows a state hash and its plan a hash, with no error in the
//            console, no exception, no failed request; where a page names a CDN, the engine is
//            had from the tag's dist/ and nowhere else. `--reading` keeps the readings; `--against`
//            holds them to a reading kept before (the same command on the release commit's own
//            demo server), which is how "what is live is what was released" is said — the backend
//            is the browser's to choose, and is kept but not compared
//   quickstart the quickstart an engine page carries, as a visitor opens it: unzipped and served,
//            the guide's own page runs the guide's scene on the zip's own three files — on both
//            backends and both builds (WebGL2 by hiding navigator.gpu before the page runs, the
//            plain build by not serving engine-gc.wasm, which the loader falls back from). Read:
//            one orb, and the state hash the same files give in Node on the page's own command
//            lines. The page is not rewritten for it: after its last line it hands what it made
//            to the window. The picture is not read — nothing in a renderer's surface gives a
//            pixel back
//
//   node scripts/check/release.mjs build [--tree <dir>] [--no-build]
//   node scripts/check/release.mjs pack [--tree <dir>] [--out tmp/release]
//   node scripts/check/release.mjs assets <tree> <out> <engine assets> <plugin assets> [--work tmp/release/work]
//   node scripts/check/release.mjs public <plugin assets> [--work tmp/release/public] [--gone <version>,<version>]
//   node scripts/check/release.mjs live <site> [--scenes studio,rain,solar,city] [--tick 120] [--against <json>] [--reading tmp/release/live.json]
//   node scripts/check/release.mjs quickstart <quickstart.zip> [--work tmp/release/quickstart]
//
// `<tree>` is a checkout of the release commit that is git's own (`git worktree add --detach
// tmp/release/src <commit>`), built (`build`) and packed (`pack`) — and, for the reading `live`
// keeps before the push, baked (`npm run bake`) and served by its own `npm run dev`; `<out>` is
// where `pack` wrote.
// `<engine assets>` and `<plugin assets>` are the two directories the pages' attachments were
// downloaded into, each empty before. `<site>` is the showcase's root, a deployed one or the demo
// server of the release commit's checkout. Exit codes: 0 every check holds, 1 one failed (each
// failure is printed with what was read), 2 usage, or the environment cannot be used.
import { createHash } from "node:crypto";
import { execFileSync, spawn, spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { mkdir, readdir, readFile, rm, writeFile } from "node:fs/promises";
import { createServer } from "node:http";
import { dirname, extname, join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { crc32, inflateRawSync } from "node:zlib";
import { engineVersion, midnight, npmVersion } from "../../plugin/lib/versions.mjs";
import { bannerOf, licenseOf } from "../dev/copy-wasm.mjs";
import { checkDist, DIST_FILES } from "../dev/dist.mjs";
import { repository } from "../dev/licenses.mjs";
import { pack as packPlugin } from "../dev/pack.mjs";
import { quickstart, quickstartPage } from "../dev/quickstart.mjs";
import { installedFaults, npmPack, packageFaults, packageName } from "../dev/npm-pack.mjs";
import { faults as toolchainFaults, installed as toolchainHere, pinned as toolchainPinned } from "./toolchain.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const CDP_URL = process.env.CDP_URL ?? "http://127.0.0.1:9333";
const NAME = "a3dfm";
// the page the guide shows a visitor first, and the places read by default: the bare page and three chapters
const PLACES = ["studio", "rain", "solar", "city"];
const TICK = 120;

// the places `live` reads for the chapters asked for: the bare page, which opens the chapter the
// page opens by itself — the first of the guide's, whatever chapters were asked for — and each
// chapter by its address
export const placesOf = (scenes) => [{ query: "", wanted: PLACES[0] }, ...scenes.map((scene) => ({ query: `?scene=${scene}`, wanted: scene }))];

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
const pluginZip = (plugin) => `${NAME}-plugin-${plugin}.zip`;
const named = (dir) => relative(process.cwd(), dir) || ".";
const list = (items) => items.join(", ") || "nothing";

// two byte arrays against each other, never through an assertion's diff: what differs, or ""
function same(left, right) {
  if (!left) return "it is missing";
  if (!right) return "what it is held against is missing";
  if (left.length !== right.length) return `lengths ${left.length} and ${right.length}`;
  for (let index = 0; index < left.length; index += 1) if (left[index] !== right[index]) return `first apart at byte ${index}`;
  return "";
}

// A zip read whole, in JavaScript: every entry with its name, its unix mode, the time it carries
// (in seconds, by the archiver's clock — pack.mjs gives it the world's) and its bytes
export function readZip(bytes) {
  let end = -1;
  for (let at = bytes.length - 22; at >= Math.max(0, bytes.length - 22 - 65_535); at -= 1) {
    if (bytes.readUInt32LE(at) === 0x0605_4b50) { end = at; break; }
  }
  if (end < 0) throw new Error("not a zip: it has no end of central directory");
  const entries = [];
  let at = bytes.readUInt32LE(end + 16);
  for (let index = 0, count = bytes.readUInt16LE(end + 10); index < count; index += 1) {
    if (bytes.readUInt32LE(at) !== 0x0201_4b50) throw new Error("not a zip: its central directory is not where its end says");
    const time = bytes.readUInt16LE(at + 12);
    const date = bytes.readUInt16LE(at + 14);
    const local = bytes.readUInt32LE(at + 42);
    const start = local + 30 + bytes.readUInt16LE(local + 26) + bytes.readUInt16LE(local + 28);
    entries.push({
      name: bytes.subarray(at + 46, at + 46 + bytes.readUInt16LE(at + 28)).toString("utf8"),
      // the high half of the external attributes is the unix mode: a file's is 100644 or 100755, a directory entry's starts with 4
      mode: bytes.readUInt32LE(at + 38) >>> 16,
      time: Date.UTC(1980 + (date >>> 9), ((date >>> 5) & 15) - 1, date & 31, time >>> 11, (time >>> 5) & 63, (time & 31) * 2) / 1000,
      crc: bytes.readUInt32LE(at + 16),
      method: bytes.readUInt16LE(at + 10),
      size: bytes.readUInt32LE(at + 24),
      at: start,
      data: bytes.subarray(start, start + bytes.readUInt32LE(at + 20)),
    });
    at += 46 + bytes.readUInt16LE(at + 28) + bytes.readUInt16LE(at + 30) + bytes.readUInt16LE(at + 32);
  }
  return entries;
}

// an entry's content, held to the size and the CRC-32 its zip carries for it
export function contentOf(entry) {
  const bytes = entry.method === 0 ? entry.data : inflateRawSync(entry.data);
  if (bytes.length !== entry.size || crc32(bytes) !== entry.crc) throw new Error(`${entry.name} in the zip is not what the zip says it is: its size or its CRC-32 differs`);
  return bytes;
}

// what a stage found: every check by name, a failed one with what was read. Run as a command each
// is printed as it is made — `live` takes minutes — and nothing is printed under a test
let telling = false;
const began = Date.now();
function findings() {
  const checks = [];
  return {
    checks,
    add: (name, ok, told = "") => {
      const check = ok ? { name, ok: true } : { name, ok: false, told };
      checks.push(check);
      if (telling) console.log(`${ok ? "ok  " : "FAIL"}  ${name}${ok ? "" : `\n      read: ${told}`}\n     [${((Date.now() - began) / 1000).toFixed(1)} s]`);
    },
  };
}
const failed = (found) => found.checks.filter((check) => !check.ok);

const readJson = async (file) => JSON.parse(await readFile(file, "utf8"));
const versions = (lock, manifest) => {
  const version = engineVersion(lock?.version)?.version;
  if (!version) throw new Error(`engine.json names ${JSON.stringify(lock?.version)} as the engine version the plugin follows, which is not one`);
  return { lock, version, plugin: manifest?.version };
};
// the engine version the plugin of a tree follows, and the plugin's own version
const versionOf = (tree) => Promise.all([readJson(join(tree, "plugin", "engine.json")), readJson(join(tree, "plugin", "plugin.json"))]).then(([lock, manifest]) => versions(lock, manifest));
// … of a package unpacked from its zip, where the two files lie at its root
const packageVersions = (root) => Promise.all([readJson(join(root, "engine.json")), readJson(join(root, "plugin.json"))]).then(([lock, manifest]) => versions(lock, manifest));

// the toolchain a tree builds with: the one it names, else — a commit from before the file — the one this repository names
const pinOf = (tree) => {
  try {
    return toolchainPinned(tree);
  } catch {
    return toolchainPinned();
  }
};

// the engine's page carries the version's three files and their sums, the reference, the licence
// texts and the notice the build wrote; where the tree holds each
const enginePage = (tree) => [
  ...DIST_FILES.map((file) => [file, join(tree, "dist", file)]),
  ["SHA256SUMS", join(tree, "dist", "SHA256SUMS")],
  ["llms.txt", join(tree, "llms.txt")],
  ["LICENSE", join(tree, "LICENSE")],
  ["Apache-2.0.txt", join(tree, "licenses", "Apache-2.0.txt")],
  ["NOTICE", join(tree, "demo", "web", "NOTICE")],
];

// **build.** The commit's build is the version: what is wrong, or nothing
export async function build({ tree = ROOT, make = true, environment = process.env } = {}) {
  const { lock, version } = await versionOf(tree);
  const found = findings();
  const wrong = toolchainFaults({ here: toolchainHere(), version: pinOf(tree) });
  found.add("the toolchain here is the one the repository builds with", !wrong.length, wrong.join(" | "));
  if (make) {
    const run = spawnSync("npm", ["run", "build"], { cwd: tree, stdio: "inherit", env: environment });
    found.add("npm run build finishes", run.status === 0, `exit ${run.status} in ${named(tree)}`);
  }
  if (failed(found).length) return found;
  for (const file of DIST_FILES) {
    const built = await readFile(join(tree, "demo", "web", file)).catch(() => null);
    const told = built ? same(built, await readFile(join(tree, "dist", file)).catch(() => null)) : `demo/web/${file} is not there`;
    found.add(`${file}, built here, is dist/'s`, told === "", `the build is not the version: ${told}. The three files are the version's only for the compiler that made them and the source they name — before the tag exists, A3DFM_SOURCE_REF=${version} npm run build`);
  }
  let said = "";
  try {
    await checkDist({ dir: join(tree, "dist"), lock });
  } catch (error) {
    said = error.message;
  }
  found.add("dist/ is what plugin/engine.json says of the version the plugin follows", !said, said);
  return { ...found, version, carries: enginePage(tree).map(([file, from]) => ["engine", file, from]) };
}

// **pack.** The packages a release page carries, made from the release commit
export async function pack({ tree = ROOT, out = resolve(ROOT, "tmp/release") } = {}) {
  const { plugin } = await versionOf(tree);
  const found = findings();
  const zip = pluginZip(plugin);
  const first = await packPlugin({ out, root: tree });
  const again = await packPlugin({ out: join(out, "again"), root: tree });
  found.add(`HEAD of ${named(tree)} carries the plugin's tag, ${plugin}`, first.release === plugin, `the package is named for ${first.release}: tag the commit first, locally`);
  const alike = first.archive ? same(await readFile(first.archive), await readFile(again.archive)) : "pack wrote no zip";
  found.add("the plugin's zip, packed twice, is one package", !alike, alike);
  const page = await quickstart({ out, root: tree });
  const onceMore = await quickstart({ out: join(out, "again"), root: tree });
  found.add("quickstart.zip, made twice, is one zip", page.digest === onceMore.digest, `${page.digest} and ${onceMore.digest}`);
  if (failed(found).length) return found;
  const pluginPage = [[zip, first.archive], [`${zip}.sha256`, `${first.archive}.sha256`], ["llms.txt", join(tree, "llms.txt")]];
  return { ...found, plugin, carries: [["engine", "quickstart.zip", page.archive], ...pluginPage.map(([file, from]) => ["plugin", file, from])] };
}

// **npm.** The engine as an npm package, a release page's attachment: packed twice is one tgz, it
// holds the version's files and nothing else, and installed into an empty project with nothing
// fetched it brings the version's
export async function npmPackage({ tree = ROOT, out = resolve(ROOT, "tmp/release") } = {}) {
  const { lock, version } = await versionOf(tree);
  const found = findings();
  const first = await npmPack({ tree, out });
  const again = await npmPack({ tree, out: join(out, "again") });
  found.add("the package, packed twice, is one tgz", first.digest === again.digest, `${first.digest} and ${again.digest}`);
  const wrong = await packageFaults({ archive: first.archive, version, lock, work: join(out, "npm"), tree });
  found.add("the package holds the version's files, its one file and its manifest, and nothing else", !wrong.length, wrong.join(" | "));
  const brought = await installedFaults({ archive: first.archive, lock, work: join(out, "npm") });
  found.add("installed into an empty project with nothing fetched, the package brings the version's", !brought.length, brought.join(" | "));
  if (failed(found).length) return found;
  const name = packageName(version);
  return { ...found, version, carries: [["engine", name, first.archive], ["engine", `${name}.sha256`, `${first.archive}.sha256`]] };
}

// **assets, the engine's page.** Nine files, each the tag's — and, when the page carries them, the
// engine's npm package with its sums
export async function judgeEngine({ tree, out, dir, version }) {
  const found = findings();
  const stamp = midnight(version);
  const held = (await readdir(dir)).sort();
  const names = [...DIST_FILES, "SHA256SUMS", "llms.txt", "LICENSE", "Apache-2.0.txt", "NOTICE", "quickstart.zip"].sort();
  // the engine's npm package and its sums ride the page since 2026-12-25 (npm-pack.mjs): waited for when the page carries them
  const packed = packageName(version);
  const riding = [packed, `${packed}.sha256`];
  found.add("the engine's page holds its nine files", held.filter((file) => !riding.includes(file)).join() === names.join(), `${list(held)}: ${list(names)} are waited for`);
  for (const [file, from] of enginePage(tree)) {
    if (!held.includes(file)) continue;
    const told = same(await readFile(join(dir, file)), await readFile(from).catch(() => null));
    found.add(`${file} is the tree's ${relative(tree, from)}`, !told, told);
  }
  if (held.includes("NOTICE")) {
    const notice = await readFile(join(dir, "NOTICE"), "utf8");
    const reference = readFileSync(join(tree, "NOTICE"), "utf8");
    if (notice === reference) found.add("NOTICE is the one the build wrote, not the reference copy at the root", false, "it is the reference copy: the build writes its own under demo/web/, and that is the one a page carries");
    // the third-party part is the same text in both; only the lines around it differ
    const body = (text) => text.slice(text.indexOf("----- BEGIN NOTICE"), text.lastIndexOf("--------") + 8);
    found.add("NOTICE carries the notices of the reference copy", body(notice) === body(reference), "the third-party notices differ from NOTICE at the root");
  }
  if (held.includes("SHA256SUMS")) {
    const lines = (await readFile(join(dir, "SHA256SUMS"), "utf8")).split("\n").filter(Boolean).map((line) => /^([0-9a-f]{64})  (\S+)$/.exec(line));
    const listed = lines.every(Boolean) && lines.map((line) => line[2]).sort().join() === DIST_FILES.join();
    const holds = listed && (await Promise.all(lines.map(async ([, digest, file]) => sha256(await readFile(join(dir, file))) === digest))).every(Boolean);
    found.add("SHA256SUMS lists the three files and holds for each", holds, listed ? "a digest in it is not what the file is" : "it does not list the three files, one line each");
  }
  // the source each engine file names is the version's tag, so that building the tag gives them back
  const wanted = `Corresponding source: ${repository}/tree/${version}`;
  for (const file of DIST_FILES) {
    const bytes = await readFile(join(dir, file)).catch(() => null);
    if (!bytes) continue;
    const text = file.endsWith(".wasm") ? licenseOf(bytes)?.text : bannerOf(bytes.toString("utf8"));
    found.add(`${file} names the version's tag as its source and the core library it carries`, !!text && text.includes(wanted) && text.includes("MoonBit core library"), text ? `it names ${/Corresponding source: (\S+)/.exec(text)?.[1] ?? "no source"}` : "it carries no licence notice");
  }
  if (held.includes(packed)) {
    const bytes = await readFile(join(dir, packed));
    const made = await readFile(join(out, "npm", packed)).catch(() => null);
    found.add("the package is the one npm made", !!made && !same(bytes, made), made ? same(bytes, made) : "nothing was packed in this checkout's tmp/release");
    const sums = held.includes(`${packed}.sha256`) ? await readFile(join(dir, `${packed}.sha256`), "utf8") : "";
    found.add("the package's .sha256 says what it is", sums === `${sha256(bytes)}  ${packed}\n`, sums || "it is not on the page");
    const { lock } = await versionOf(tree);
    const wrong = await packageFaults({ archive: join(dir, packed), version, lock, work: join(out, "work"), tree });
    found.add("the package holds the version's files, its one file and its manifest, and nothing else", !wrong.length, wrong.join(" | "));
  }
  if (held.includes("quickstart.zip")) {
    const zip = await readFile(join(dir, "quickstart.zip"));
    let entries = null;
    let told = "";
    try {
      entries = readZip(zip);
    } catch (error) {
      told = error.message;
    }
    const flat = ["engine-gc.wasm", "engine.wasm", "index.html", "runtime.js"];
    const apart = entries ? entries.filter((entry) => (entry.mode & 0o170000) === 0o040000 || entry.name.includes("/")) : [];
    found.add("quickstart.zip is four flat files", entries && entries.map((entry) => entry.name).sort().join() === flat.join() && !apart.length, told || list((entries ?? []).map((entry) => entry.name)));
    if (entries && !apart.length && entries.length === flat.length) {
      const of = Object.fromEntries(entries.map((entry) => [entry.name, contentOf(entry)]));
      const differs = [];
      for (const file of DIST_FILES) if (same(of[file], await readFile(join(tree, "dist", file)))) differs.push(file);
      found.add("quickstart's three files are the tag's", !differs.length, list(differs));
      found.add("quickstart's page is the guide's", of["index.html"].toString("utf8") === await quickstartPage(tree), "index.html differs from the html block of docs/usage.md's section 2.1");
      found.add("every file in quickstart.zip carries the version's date", entries.every((entry) => entry.time === stamp), entries.filter((entry) => entry.time !== stamp).map((entry) => `${entry.name} at ${new Date(entry.time * 1000).toISOString()}`).join(", "));
      const local = await readFile(join(out, "quickstart.zip")).catch(() => null);
      found.add("quickstart.zip is the one pack made", !same(zip, local), same(zip, local));
    }
  }
  return found;
}

// **assets, the plugin's page.** Three files; the zip is what the commit packs. Its entries come
// back for the plugin to be unpacked from
export async function judgePlugin({ tree, out, dir, version, plugin, tracked = null }) {
  const found = findings();
  const stamp = midnight(version);
  const zip = pluginZip(plugin);
  const names = [zip, `${zip}.sha256`, "llms.txt"].sort();
  const held = (await readdir(dir)).sort();
  found.add("the plugin's page holds its three files", held.join() === names.join(), `${list(held)}: ${list(names)} are waited for`);
  const llms = held.includes("llms.txt") ? same(await readFile(join(dir, "llms.txt")), await readFile(join(tree, "llms.txt"))) : "llms.txt is missing";
  found.add("llms.txt is the tag's", !llms, llms);
  if (!held.includes(zip)) return { ...found, entries: [] };
  const bytes = await readFile(join(dir, zip));
  const sum = await readFile(join(dir, `${zip}.sha256`), "utf8").catch(() => "");
  found.add("the .sha256 names the zip and holds", sum === `${sha256(bytes)}  ${zip}\n`, JSON.stringify(sum.slice(0, 96)));
  const packed = await Promise.all([join(out, zip), join(out, "again", zip)].map((file) => readFile(file).catch(() => null)));
  found.add("the zip is what the commit packs, twice", !packed.some((local) => same(bytes, local)), packed.map((local) => same(bytes, local)).find(Boolean) ?? "");
  let entries = null;
  let told = "";
  try {
    entries = readZip(bytes);
  } catch (error) {
    told = error.message;
  }
  if (!entries) {
    found.add("the zip opens", false, told);
    return { ...found, entries: [] };
  }
  const under = `${NAME}/`;
  const stray = entries.filter((entry) => !entry.name.startsWith(under) || (entry.mode & 0o170000) === 0o040000 || entry.name.includes("/../"));
  found.add("the zip unpacks under a3dfm/ alone, files only", !stray.length, list(stray.map((entry) => entry.name)));
  const listed = entries.map((entry) => entry.name.slice(under.length)).sort();
  // the files the commit tracks under plugin/, as the tree has them
  const committed = (tracked ?? execFileSync("git", ["ls-files", "-z", "--", "plugin"], { cwd: tree, encoding: "utf8" }).split("\0").filter(Boolean).map((file) => file.slice("plugin/".length))).sort();
  found.add("the package is the commit's plugin/ and its SHA256SUMS, and nothing else", listed.join() === [...committed, "SHA256SUMS"].sort().join(), `in the zip and not the commit: ${list(listed.filter((file) => !committed.includes(file) && file !== "SHA256SUMS"))}; in the commit and not the zip: ${list(committed.filter((file) => !listed.includes(file)))}`);
  const files = Object.fromEntries(entries.filter((entry) => entry.name !== `${under}SHA256SUMS`).map((entry) => [entry.name.slice(under.length), contentOf(entry)]));
  const differs = [];
  for (const file of committed) if (same(files[file], readFileSync(join(tree, "plugin", file)))) differs.push(file);
  found.add("every file in the zip is the commit's", !differs.length, list(differs));
  let holds = true;
  const sums = entries.find((entry) => entry.name === `${under}SHA256SUMS`);
  if (!sums) holds = false;
  else {
    const lines = contentOf(sums).toString("utf8").split("\n").filter(Boolean).map((line) => /^([0-9a-f]{64})  (\S+)$/.exec(line));
    holds = lines.every(Boolean) && lines.map((line) => line[2]).sort().join() === Object.keys(files).sort().join() && lines.every(([, digest, file]) => sha256(files[file]) === digest);
  }
  found.add("the package's SHA256SUMS lists its files and holds for each", holds, "it does not list every other file, one line each that holds");
  const entry = entries.find((item) => item.name === `${under}bin/a3dfm.mjs`);
  found.add("bin/a3dfm.mjs is executable, and the other files are not", (entry?.mode & 0o777) === 0o755 && entries.every((item) => item === entry || (item.mode & 0o111) === 0), entry ? `mode ${(entry.mode & 0o777).toString(8)}` : "there is no bin/a3dfm.mjs in it");
  found.add("every file in the zip carries the version's date", entries.every((item) => item.time === stamp), entries.filter((item) => item.time !== stamp).map((item) => `${item.name} at ${new Date(item.time * 1000).toISOString()}`).join(", "));
  const read = (file) => JSON.parse(files[file]?.toString("utf8") ?? "null");
  const said = [read("plugin.json")?.version, read(".claude-plugin/plugin.json")?.version];
  found.add("both manifests name the plugin's version", said.every((item) => item === plugin), `${list(said)}: ${plugin}`);
  found.add("engine.json names the engine version the plugin follows", read("engine.json")?.version === version, String(read("engine.json")?.version));
  return { ...found, entries };
}

// **assets, the unpacked plugin.** Written out of the zip, it runs against the downloaded engine
// with nothing but what a plugin client gives a subprocess
export async function runs({ tree, entries, engineDir, work }) {
  const found = findings();
  await rm(work, { recursive: true, force: true });
  const root = join(work, NAME);
  for (const entry of entries) {
    const to = join(work, entry.name);
    await mkdir(dirname(to), { recursive: true });
    await writeFile(to, contentOf(entry), { mode: (entry.mode & 0o777) || 0o644 });
  }
  const cwd = join(work, "cwd");
  await mkdir(cwd, { recursive: true });
  const env = { PATH: process.env.PATH, PLUGIN_ROOT: root, PLUGIN_DATA: join(work, "data"), A3DFM_ENGINE_HOME: engineDir };
  const bin = join(root, "bin", "a3dfm.mjs");
  const run = (...args) => spawnSync(process.execPath, [bin, ...args], { cwd: root, env, encoding: "utf8", timeout: 180_000 });
  const { lock, version, plugin } = await packageVersions(root);
  const pair = `Protocol ${lock.protocol} / Plan ${lock.plan}`;

  const versioned = run("version");
  found.add("version says the plugin and the engine it follows", versioned.status === 0 && versioned.stdout === `a3dfm ${plugin}  plugin a3dfm ${plugin}  follows engine ${version}\n`, `${versioned.stdout.trim()} ${versioned.stderr.trim()} (exit ${versioned.status})`);
  const asJson = run("version", "--json");
  let json = null;
  try { json = JSON.parse(asJson.stdout); } catch { /* said below */ }
  found.add("version --json says the same", asJson.status === 0 && json?.a3dfm === plugin && json?.follows?.engine === version, asJson.stdout.slice(0, 200));

  const doctor = run("doctor");
  found.add("doctor loads the downloaded engine", doctor.status === 0 && doctor.stdout.includes(`follows engine ${version} (${pair})`) && doctor.stdout.includes(`engine: ${pair}, loaded`) && doctor.stdout.trimEnd().endsWith("ok"), `${doctor.stdout.trimEnd().split("\n").slice(-3).join(" | ")} ${doctor.stderr.trim()} (exit ${doctor.status})`);
  const examined = run("doctor", "--json");
  let seen = null;
  try { seen = JSON.parse(examined.stdout); } catch { /* said below */ }
  found.add("doctor --json says where the engine came from and what it is", examined.status === 0 && seen?.engine?.from === "A3DFM_ENGINE_HOME" && seen?.engine?.version === version && seen?.follows?.protocol === lock.protocol && seen?.follows?.plan === lock.plan, examined.stdout.slice(0, 200) || examined.stderr.slice(0, 200));

  const help = run("help", "lint");
  const usage = run("lint", "--help");
  found.add("help <command> is the command's own --help", help.status === 0 && usage.status === 0 && help.stdout === usage.stdout, `${help.status}/${usage.status}: ${help.stdout.slice(0, 80)} against ${usage.stdout.slice(0, 80)}`);
  const unknown = run("help", "bogus");
  // a usage mistake is said on stderr
  found.add("a command that does not exist is refused, exit 2", unknown.status === 2 && unknown.stderr.includes(`no command "bogus"`), `${unknown.stderr.slice(0, 80)} (exit ${unknown.status})`);
  const misspelt = run("lint", "x.mjs", "--tickk", "5");
  found.add("a flag a command does not take is refused with the one meant", misspelt.status === 2 && misspelt.stderr.includes("no flag --tickk (did you mean --tick?)"), `${misspelt.stderr.slice(0, 80)} (exit ${misspelt.status})`);
  const linted = run("lint", "scenes/orbital.mjs", "--tick", "60");
  found.add("lint runs a scene of the package on the engine, and finds no error", linted.status === 0 && linted.stdout.trimEnd().endsWith("no errors"), `${linted.stdout.trimEnd().split("\n").slice(-2).join(" | ")} ${linted.stderr.trim()} (exit ${linted.status})`);
  const schema = run("schema");
  found.add("schema prints the tag's llms.txt", schema.status === 0 && same(Buffer.from(schema.stdout), readFileSync(join(tree, "llms.txt"))) === "", `exit ${schema.status}`);
  const hooks = run("hooks", "status");
  found.add("hooks status answers", hooks.status === 0 && /the hooks are (on|off)/.test(hooks.stdout), `${hooks.stdout.trim()} (exit ${hooks.status})`);

  // one hook event on stdin, its decision on stdout: no opinion where there is nothing to judge, a denial under packages/ of the engine's own repository with no spec card open
  const event = (project, extra) => JSON.stringify({ hook_event_name: "PreToolUse", session_id: "s-1", cwd: project, tool_use_id: "t-1", ...extra });
  const edit = (project, path) => event(project, { tool_name: "Edit", tool_input: { file_path: path }, tool_profile: { name: "file.modify", input: { operations: [{ kind: "edit", path }] } } });
  const quiet = spawnSync(process.execPath, [bin, "hook"], { cwd, env, encoding: "utf8", input: edit(cwd, join(cwd, "index.html")) });
  found.add("a hook with nothing to judge says nothing, exit 0", quiet.status === 0 && quiet.stdout === "" && quiet.stderr === "", `${quiet.stdout.slice(0, 80)} ${quiet.stderr.slice(0, 80)} (exit ${quiet.status})`);
  const engineRepo = join(work, "engine-repo");
  await mkdir(join(engineRepo, "packages", "core"), { recursive: true });
  await mkdir(join(engineRepo, "packages", "wasm"), { recursive: true });
  const denied = spawnSync(process.execPath, [bin, "hook"], { cwd: engineRepo, env, encoding: "utf8", input: edit(engineRepo, join(engineRepo, "packages", "core", "world.mbt")) });
  let decision = null;
  try { decision = JSON.parse(denied.stdout); } catch { /* said below */ }
  found.add("a hook denies a change under packages/ with no spec card open", denied.status === 0 && decision?.decision === "deny" && decision.reason.length > 20, `${denied.stdout.slice(0, 120)} ${denied.stderr.slice(0, 120)} (exit ${denied.status})`);

  // the server, and the commit's own beside it: the package answers what the commit answers
  const modern = { _meta: { "io.modelcontextprotocol/protocolVersion": "2026-07-28", "io.modelcontextprotocol/clientInfo": { name: "release-check", version: "0" }, "io.modelcontextprotocol/clientCapabilities": {} } };
  const server = await serve(process.execPath, [bin, "mcp"], root, env);
  const own = await serve(process.execPath, [join(tree, "plugin", "bin", "a3dfm.mjs"), "mcp"], join(tree, "plugin"), { ...env, PLUGIN_ROOT: join(tree, "plugin"), A3DFM_ENGINE_HOME: join(tree, "dist") });
  try {
    const discovered = await server.call("server/discover", modern);
    found.add("the server says whose it is and which protocol it speaks", discovered.result?._meta?.["io.modelcontextprotocol/serverInfo"]?.version === plugin && discovered.result?.supportedVersions?.includes("2026-07-28"), JSON.stringify(discovered.result?._meta ?? discovered).slice(0, 200));
    const listed = await server.call("tools/list", modern);
    const tools = listed.result?.tools ?? [];
    found.add("the server lists nine tools, each closed", tools.map((tool) => tool.name).join() === "applyScene,observe,inspect,tx,gym,rsi,sheet,spec,criteria" && tools.every((tool) => tool.inputSchema?.type === "object" && tool.inputSchema.additionalProperties === false), list(tools.map((tool) => `${tool.name}${tool.inputSchema?.additionalProperties === false ? "" : " (open)"}`)));
    found.add("the tools are the commit's own", JSON.stringify(tools) === JSON.stringify((await own.call("tools/list", modern)).result?.tools), "tools/list differs from what the commit's server lists");
    const scene = { ops: [{ method: "spawn", args: [{ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5], color: 0xe07030 }] }, { method: "camera", args: [[2.4, 1.8, 3.2], [0, 0.4, 0]] }] };
    const applied = (await server.call("tools/call", { ...modern, name: "applyScene", arguments: scene })).result;
    found.add("applyScene builds the guide's scene, code 0", applied?.structuredContent?.code === 0, JSON.stringify(applied?.structuredContent ?? applied).slice(0, 200));
    const observed = (await server.call("tools/call", { ...modern, name: "observe", arguments: {} })).result;
    const here = observed?.structuredContent ?? {};
    found.add("observe answers a state hash", typeof here.stateHash === "string" && here.stateHash.length === 16, JSON.stringify(here).slice(0, 200));
    await own.call("tools/call", { ...modern, name: "applyScene", arguments: scene });
    const there = (await own.call("tools/call", { ...modern, name: "observe", arguments: {} })).result?.structuredContent;
    found.add("the state hash is the one the commit's engine and server reach", JSON.stringify(here) === JSON.stringify(there), `${here.stateHash} against ${there?.stateHash}`);
    const refused = await server.call("tools/call", { ...modern, name: "applyScene", arguments: { ops: [], bogus: 1 } });
    found.add("an argument a tool does not take is refused, naming it", /bogus/.test(JSON.stringify(refused)), JSON.stringify(refused).slice(0, 200));
    const bare = await server.call("tools/call", { name: "ping" });
    found.add("a request that says nothing of its client is refused", /-32602|clientCapabilities|_meta/.test(JSON.stringify(bare)), JSON.stringify(bare).slice(0, 200));
    found.add("the server is still up", (await server.call("ping", modern)).result?.resultType === "complete", "");
    found.add("the server said nothing on stderr", server.stderr === "", server.stderr.slice(0, 200));
  } finally {
    await server.close();
    await own.close();
  }
  return found;
}

// **assets.** The two pages' attachments and the unpacked plugin
export async function assets({ tree, out, engineDir, pluginDir, work = join(out, "work") }) {
  const { version, plugin } = await versionOf(tree);
  const engine = await judgeEngine({ tree, out, dir: engineDir, version });
  const packaged = await judgePlugin({ tree, out, dir: pluginDir, version, plugin });
  const ran = packaged.entries.length ? await runs({ tree, entries: packaged.entries, engineDir, work }) : null;
  return { checks: [...engine.checks, ...packaged.checks, ...(ran?.checks ?? [])], version, plugin };
}

// One MCP server over its stdio pipes, with a small client: a request is answered by its id —
// with a result or with an error, whichever it gives — and what it writes to stderr is kept
function serve(command, args, cwd, env) {
  const child = spawn(command, args, { cwd, env, stdio: ["pipe", "pipe", "pipe"] });
  const server = { child, stderr: "", sequence: 0, pending: new Map() };
  let buffer = "";
  child.stderr.on("data", (chunk) => { server.stderr += chunk; });
  child.stdin.on("error", () => { /* the server is gone already */ });
  child.stdout.on("data", (chunk) => {
    buffer += chunk;
    let cut;
    while ((cut = buffer.indexOf("\n")) >= 0) {
      const message = JSON.parse(buffer.slice(0, cut));
      buffer = buffer.slice(cut + 1);
      const waiting = server.pending.get(message.id);
      if (!waiting) continue;
      server.pending.delete(message.id);
      waiting.resolve(message.error ? { error: message.error } : { result: message.result });
    }
  });
  server.call = (method, params) => new Promise((done) => {
    const id = ++server.sequence;
    server.pending.set(id, { resolve: done });
    child.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", id, method, ...(params === undefined ? {} : { params }) })}\n`);
  });
  server.close = () => new Promise((done) => {
    if (child.exitCode !== null) { done(child.exitCode); return; }
    child.on("exit", done);
    child.stdin.end();
  });
  return server;
}

// **public.** The public addresses, with the downloaded plugin unpacked and no engine at hand
export async function publicAddresses({ pluginDir, work = resolve(ROOT, "tmp/release/public"), gone = [] }) {
  const zip = (await readdir(pluginDir)).find((file) => /^a3dfm-plugin-.+\.zip$/.test(file));
  if (!zip) throw new Error(`${named(pluginDir)} holds no a3dfm-plugin-<version>.zip`);
  await rm(work, { recursive: true, force: true });
  const root = join(work, NAME);
  for (const entry of readZip(await readFile(join(pluginDir, zip)))) {
    const to = join(work, entry.name);
    await mkdir(dirname(to), { recursive: true });
    await writeFile(to, contentOf(entry), { mode: (entry.mode & 0o777) || 0o644 });
  }
  const { lock, version } = await packageVersions(root);
  const found = findings();
  // the addresses of versions deleted from the repository: the CDN is asked whether it has
  // forgotten them — an edge keeps what it fetched while the CDN's index still knew the name
  const slug = new URL(repository).pathname.replace(/^\/+|\/+$/g, "");
  for (const name of gone) {
    const response = await fetch(`https://cdn.jsdelivr.net/gh/${slug}@${name}/dist/runtime.js`, { signal: AbortSignal.timeout(120_000) });
    found.add(`the CDN no longer serves ${name}, deleted`, response.status === 404, `HTTP ${response.status}: purge.jsdelivr.net/gh/${slug}@${name}/dist/runtime.js clears what an edge kept, and stays cleared once the CDN's index of versions has dropped the name`);
  }
  // what a plugin client gives a subprocess, and a home and an npm cache of the probe's own
  const env = { PATH: process.env.PATH, HOME: join(work, "home"), npm_config_cache: join(work, "npm-cache"), PLUGIN_ROOT: root, PLUGIN_DATA: join(work, "data") };
  await mkdir(env.HOME, { recursive: true });
  const bin = join(root, "bin", "a3dfm.mjs");
  const run = (cwd, ...args) => spawnSync(process.execPath, [bin, ...args], { cwd, env, encoding: "utf8", timeout: 600_000 });

  for (const file of DIST_FILES) {
    const response = await fetch(new URL(file, lock.cdn), { signal: AbortSignal.timeout(120_000) });
    const digest = sha256(new Uint8Array(await response.arrayBuffer()));
    found.add(`the CDN serves ${file}, the version's bytes`, response.status === 200 && digest === lock.sha256[file], `HTTP ${response.status}, SHA-256 ${digest.slice(0, 12)}… where plugin/engine.json says ${lock.sha256[file].slice(0, 12)}…`);
    const origin = response.headers.get("access-control-allow-origin");
    const type = response.headers.get("content-type") ?? "";
    found.add(`${file} is had from any page${file.endsWith(".wasm") ? ", as a wasm" : ""}`, origin === "*" && (!file.endsWith(".wasm") || /application\/wasm/.test(type)), `access-control-allow-origin ${origin}; content-type ${type}`);
  }

  // a page that names the address: a tool takes the engine from there and keeps what it weighed
  const page = join(work, "page");
  await mkdir(page, { recursive: true });
  await writeFile(join(page, "index.html"), `<!doctype html>\n<script type="importmap">{ "imports": { "a3dfm": "${lock.cdn}runtime.js" } }</script>\n`);
  const loaded = run(page, "doctor", "--json");
  let seen = null;
  try { seen = JSON.parse(loaded.stdout); } catch { /* said below */ }
  found.add("a tool loads the engine from the address a page names", loaded.status === 0 && seen?.engine?.version === version && String(seen?.engine?.from).includes(lock.cdn), `${loaded.stdout.slice(0, 240)} ${loaded.stderr.slice(0, 240)}`.trim());
  const kept = join(env.PLUGIN_DATA, "engine", version);
  const copies = existsSync(kept) ? await readdir(kept) : [];
  const differs = [];
  for (const copy of copies) {
    for (const file of DIST_FILES) {
      if (sha256(await readFile(join(kept, copy, file)).catch(() => Buffer.alloc(0))) !== lock.sha256[file]) differs.push(`${copy}/${file}`);
    }
  }
  found.add("what the tool kept of the address weighs the same", copies.length === 1 && !differs.length, `${list(copies)}: ${list(differs)}`);

  const empty = join(work, "empty");
  await mkdir(empty, { recursive: true });
  const lines = run(empty, "engine", "install", "--way", "cdn");
  found.add("engine install --way cdn gives a page its lines", lines.status === 0 && lines.stdout.includes(`"a3dfm": "${lock.cdn}runtime.js"`) && lines.stdout.includes(`load_agent_field("${lock.cdn}engine-gc.wasm", "${lock.cdn}engine.wasm")`), `${lines.stdout} ${lines.stderr}`.slice(0, 300).trim());
  found.add("… and writes nothing into the project", (await readdir(empty)).length === 0, list(await readdir(empty)));

  const project = join(work, "npm");
  await mkdir(project, { recursive: true });
  await writeFile(join(project, "package.json"), `${JSON.stringify({ name: "a-page", version: "0.0.0", private: true }, null, 2)}\n`);
  const installed = run(project, "engine", "install");
  found.add("in an empty npm project engine install runs the npm install of the tag's archive", installed.status === 0 && installed.stdout.includes(`  npm install ${lock.npm}`), `${installed.stdout} ${installed.stderr}`.slice(-300).trim());
  const brought = join(project, "node_modules", NAME);
  const wrong = [];
  for (const file of DIST_FILES) if (sha256(await readFile(join(brought, "dist", file)).catch(() => Buffer.alloc(0))) !== lock.sha256[file]) wrong.push(file);
  found.add("the package npm brought holds the version's three files", !wrong.length, list(wrong));
  let manifest = null;
  try { manifest = JSON.parse(await readFile(join(brought, "package.json"), "utf8")); } catch { /* said below */ }
  found.add("the package npm brought names the version as npm spells it", manifest?.version === npmVersion(version), String(manifest?.version));
  const after = run(project, "doctor", "--json");
  let held = null;
  try { held = JSON.parse(after.stdout); } catch { /* said below */ }
  found.add("a tool then takes the engine from node_modules", after.status === 0 && held?.engine?.version === version && String(held?.engine?.from).includes("node_modules"), `${after.stdout.slice(0, 240)} ${after.stderr.slice(0, 240)}`.trim());
  return { ...found, version, plugin: zip };
}

// What is evaluated in the page, as source: each answers a JSON string, for the two protocols
// hand a value back in two different shapes. The panel a visitor reads — the chapter, the
// backend, the tick and the state hash — and whether the page's script is up. A reading is taken
// with the page stopped and shown at a tick, so it does not depend on when it is looked at
export const PAGE_READ = `() => { const observation = window.agentfield?.engine?.observe?.() ?? null; return JSON.stringify({ sequence: observation ? String(observation.sequence) : "", frame: observation ? observation.frameWidth + "x" + observation.frameHeight : "", scene: window.agentfield?.currentScene?.() ?? "", backend: document.getElementById("stat-backend")?.textContent?.trim() ?? "", entities: document.getElementById("stat-entities")?.textContent?.trim() ?? "", tick: document.getElementById("stat-tick")?.textContent?.trim() ?? "", hash: document.getElementById("stat-state-hash")?.textContent?.trim() ?? "", error: document.getElementById("stat-error")?.textContent?.trim() ?? "", ready: typeof window.agentfield?.seek === "function" }); }`;
export const PAGE_SEEK = (tick) => `() => { const plan = window.agentfield.seek(${tick}); return JSON.stringify({ snapshot: plan?.snapshotHashHex ?? null, plan: plan?.hashHex ?? null }); }`;
export const PAGE_SCENES = `() => JSON.stringify((window.agentfield?.scenes ?? []).map((scene) => typeof scene === "string" ? scene : scene.id))`;

// what a browser reported while a page was open: its errors, and every wasm it was asked for
const empty = () => ({ errors: [], wasm: [], asked: new Map() });
// no WebGPU for a page: the engine's loader and the page both fall back to WebGL2
const NO_GPU = "Object.defineProperty(Navigator.prototype, \"gpu\", { get() { return undefined; } });";
// a wasm's URL says whether it is the engine's
const isWasm = (url) => /\.wasm$/.test(url);

// One tab of a Chromium browser over the DevTools protocol: what is evaluated in the page, and
// what the page said and asked for while it was open
async function openCdp(url) {
  let tab;
  try {
    tab = await (await fetch(`${url}/json/new?about:blank`, { method: "PUT" })).json();
  } catch (error) {
    throw new Error(`no browser at ${url}: ${error.message}`);
  }
  const socket = new WebSocket(tab.webSocketDebuggerUrl);
  await new Promise((done, fail) => {
    socket.onopen = done;
    socket.onerror = () => fail(new Error(`cannot talk to the browser at ${url}`));
  });
  let sequence = 0;
  const pending = new Map();
  let heard = empty();
  const said = (value) => value?.value ?? value?.description ?? value?.unserializableValue ?? "";
  socket.onmessage = (event) => {
    const message = JSON.parse(event.data);
    if (message.id !== undefined) {
      const waiting = pending.get(message.id);
      if (!waiting) return;
      pending.delete(message.id);
      if (message.error) waiting.reject(new Error(message.error.message));
      else waiting.resolve(message.result);
      return;
    }
    const { method, params } = message;
    if (method === "Network.requestWillBeSent") heard.asked.set(params.requestId, params.request.url);
    else if (method === "Network.responseReceived") {
      if (params.response.status >= 400) heard.errors.push(`HTTP ${params.response.status} ${params.response.url}`);
      if (isWasm(params.response.url)) heard.wasm.push(`${params.response.status} ${params.response.url}`);
    } else if (method === "Network.loadingFailed" && !params.canceled) heard.errors.push(`a request failed, ${params.errorText}: ${heard.asked.get(params.requestId) ?? ""}`);
    else if (method === "Runtime.consoleAPICalled" && ["error", "assert"].includes(params.type)) heard.errors.push(`console.${params.type}: ${params.args.map(said).join(" ").slice(0, 160)}`);
    else if (method === "Runtime.exceptionThrown") heard.errors.push(`an exception: ${(params.exceptionDetails.exception?.description ?? params.exceptionDetails.text).slice(0, 160)}`);
    else if (method === "Log.entryAdded" && params.entry.level === "error") heard.errors.push(`log: ${params.entry.text.slice(0, 160)} ${params.entry.url ?? ""}`);
  };
  const send = (method, params = {}) => new Promise((done, fail) => {
    const id = ++sequence;
    pending.set(id, { resolve: done, reject: fail });
    socket.send(JSON.stringify({ id, method, params }));
  });
  const evaluate = async (source) => {
    const result = await send("Runtime.evaluate", { expression: `(${source})()`, awaitPromise: true, returnByValue: true });
    if (result.exceptionDetails) throw new Error(`page: ${result.exceptionDetails.exception?.description ?? result.exceptionDetails.text}`);
    return JSON.parse(result.result.value);
  };
  return {
    start: async () => {
      for (const domain of ["Runtime", "Page", "Log", "Network"]) await send(`${domain}.enable`);
      await send("Network.setCacheDisabled", { cacheDisabled: true });
    },
    navigate: (target) => send("Page.navigate", { url: target }),
    // from here on a page starts without WebGPU, and falls back to WebGL2, as gpu.mjs makes it
    hideGpu: () => send("Page.addScriptToEvaluateOnNewDocument", { source: NO_GPU }),
    // what the page shows a visitor; the page stopped and shown at a tick, as its plan says; the
    // chapters it lists; anything else, as a function that answers a JSON string
    read: () => evaluate(PAGE_READ),
    seek: (tick) => evaluate(PAGE_SEEK(tick)),
    scenes: () => evaluate(PAGE_SCENES),
    ask: evaluate,
    hear: () => { heard = empty(); },
    heard: () => heard,
    close: async () => {
      try { await fetch(`${url}/json/close/${tab.id}`); } catch { /* the tab is gone already */ }
      socket.close();
    },
  };
}

// A WebSocket with a promise a message: a command is answered by its id, an error rejected; what
// is not an answer is handed to the listener `onEvent` installs
function lineTo(target) {
  return new Promise((done, fail) => {
    const socket = new WebSocket(target);
    let sequence = 0;
    let listener = null;
    const pending = new Map();
    socket.onopen = () => done({
      socket,
      send: (method, params = {}) => new Promise((ok, no) => {
        const id = ++sequence;
        pending.set(id, { ok, no });
        socket.send(JSON.stringify({ id, method, params }));
      }),
      onEvent: (handler) => { listener = handler; },
    });
    socket.onerror = () => fail(new Error(`no connection to ${target}`));
    socket.onmessage = (event) => {
      const message = JSON.parse(event.data);
      if (message.id === undefined) { listener?.(message); return; }
      const waiting = pending.get(message.id);
      if (!waiting) return;
      pending.delete(message.id);
      if (message.type === "error") waiting.no(new Error(message.message));
      else waiting.ok(message.result);
    };
  });
}

// One tab of a Firefox browser over the WebDriver BiDi protocol — Firefox has no DevTools
// protocol any more (129 removed it) and names no WebSocket over HTTP: its ready line says it
// listens on the port itself, an older one under /session. A session is made first, and commands
// go where the server says the session's socket is
async function openBidi(url) {
  const base = url.replace(/^http/, "ws");
  let line = null;
  for (const target of [base, `${base}/session`]) {
    line = await lineTo(target).catch(() => null);
    if (line) break;
  }
  if (!line) throw new Error(`no browser at ${url}`);
  let session;
  try {
    session = await line.send("session.new", { capabilities: {} });
  } catch (error) {
    line.socket.close();
    throw new Error(`no WebDriver BiDi at ${url}: ${error.message}`);
  }
  if (session.capabilities?.webSocketUrl) {
    const own = await lineTo(session.capabilities.webSocketUrl);
    line.socket.close();
    line = own;
  }
  const { send, socket } = line;
  let heard = empty();
  line.onEvent(({ method, params }) => {
    if (method === "network.beforeRequestSent") heard.asked.set(params.request.request, params.request.url);
    else if (method === "network.responseCompleted") {
      if (params.response.status >= 400) heard.errors.push(`HTTP ${params.response.status} ${params.request.url}`);
      if (isWasm(params.request.url)) heard.wasm.push(`${params.response.status} ${params.request.url}`);
    } else if (method === "network.fetchError") heard.errors.push(`a request failed, ${params.error}: ${heard.asked.get(params.requestId) ?? ""}`);
    // an uncaught exception is a console entry too, with a stack trace of its own
    else if (method === "log.entryAdded" && params.level === "error") heard.errors.push(`${params.source}: ${params.text} ${params.url ?? ""}`.slice(0, 200));
  });
  const { contexts } = await send("browsingContext.getTree", {});
  const context = contexts[0]?.context;
  await send("session.subscribe", { events: ["log.entryAdded", "network.beforeRequestSent", "network.responseCompleted", "network.fetchError"] });
  const evaluate = async (source) => {
    const answer = await send("script.evaluate", { expression: `(${source})()`, target: { context }, awaitPromise: true });
    if (answer.type === "error") throw new Error(`page: ${answer.message}`);
    return JSON.parse(answer.result.value);
  };
  return {
    start: async () => {},
    navigate: (target) => send("browsingContext.navigate", { context, url: target, wait: "complete" }),
    hideGpu: () => send("script.addPreloadScript", { functionDeclaration: `(() => { ${NO_GPU} })()` }),
    read: () => evaluate(PAGE_READ),
    seek: (tick) => evaluate(PAGE_SEEK(tick)),
    scenes: () => evaluate(PAGE_SCENES),
    ask: evaluate,
    hear: () => { heard = empty(); },
    heard: () => heard,
    // the session is ended by name: a Firefox keeps one it was left with, and refuses the next
    close: async () => {
      await send("session.end", {}).catch(() => { /* the browser is gone already */ });
      socket.close();
    },
  };
}

// a tab of whatever browser answers at the port: one with the DevTools protocol's HTTP side
// (Chromium) is driven by it, any other by WebDriver BiDi (Firefox)
export async function open(url) {
  try {
    const info = await (await fetch(`${url}/json/version`)).json();
    if (info.webSocketDebuggerUrl && !/firefox/i.test(info.Browser ?? "")) return openCdp(url);
  } catch { /* no HTTP side to the port: WebDriver BiDi, below */ }
  return openBidi(url);
}

const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

// **live.** The showcase at a site, read in a browser; the reading comes back to be kept, and is
// held to one kept before when `against` names it
export async function live({ site, scenes = PLACES, tick = TICK, against = null, url = CDP_URL }) {
  const { lock } = await versionOf(ROOT);
  const pin = toolchainPinned();
  const found = findings();
  const origin = `${site.replace(/\/+$/, "")}/`;
  const got = async (path) => {
    const response = await fetch(new URL(path, origin), { signal: AbortSignal.timeout(120_000) });
    return { status: response.status, body: await response.text() };
  };
  const page = await got("index.html");
  // where the page says the engine is: a CDN's address once it is deployed, the checkout's build on a demo server
  const meta = /<meta name="a3dfm-engine" content="([^"]*)">/.exec(page.body)?.[1] ?? "";
  // the engine's address as a URL: a CDN's as the page writes it, a relative one on the site itself
  const engineAt = meta ? new URL(meta, origin).href : "";
  if (against) found.add("the page sends visitors to the tag's engine", page.status === 200 && meta === lock.cdn, `HTTP ${page.status}, a3dfm-engine ${meta || "none"}: ${lock.cdn}`);
  const script = await got("demo.js");
  found.add("the page's script is served whole", script.status === 200 && script.body.length > 1_000_000, `HTTP ${script.status}, ${script.body.length} characters`);
  const notice = await got("NOTICE");
  found.add("the site was built with the toolchain the repository names", notice.status === 200 && notice.body.includes(`moonc v${pin} (`), `HTTP ${notice.status}: ${/Built with:[^\n]*/.exec(notice.body)?.[0] ?? "no line says what built it"}`);
  const index = await got("bundles/index.txt");
  const baked = new Set(index.status === 200 ? index.body.split("\n").filter(Boolean).map((line) => line.split(/\s+/)[0]) : []);

  const tab = await open(url);
  const readings = [];
  try {
    await tab.start();
    // the chapters the page lists, read once it is up: each is baked, and served
    const bakedAll = (listed) => found.add("every chapter the page lists is baked, and served", listed.length > 0 && index.status === 200 && listed.every((scene) => baked.has(scene)), index.status !== 200 ? `bundles/index.txt answers HTTP ${index.status}: the site was not baked (npm run bake, after npm run build)` : list(listed.filter((scene) => !baked.has(scene))) || `the page lists ${list(listed)}`);
    for (const { query, wanted } of placesOf(scenes)) {
      const name = query || "the bare page";
      tab.hear();
      await tab.navigate(`${origin}${query}`);
      let shown = null;
      // up to two minutes: the heaviest chapter bakes for a while on its first visit
      for (let waited = 0; waited < 120_000; waited += 250) {
        await sleep(250);
        shown = await tab.read().catch(() => null);
        if (shown?.error && shown.error !== "无") break;
        if (shown?.ready && shown.backend && shown.backend !== "—" && shown.hash && shown.hash !== "—") break;
      }
      found.add(`${name} opens ${wanted}`, shown?.scene === wanted, `it shows ${shown?.scene || "nothing"}`);
      found.add(`${name} comes up on a backend, with no error`, !!shown?.backend && shown.backend !== "—" && shown.error === "无", `backend ${shown?.backend || "none"}, error ${shown?.error || "none"}`);
      if (!readings.length) bakedAll(await tab.scenes().catch(() => []));
      // a chapter that plays does: the tick goes on
      if (Number(shown?.tick) > 0) {
        // up to three seconds: a chapter's first frames compile shaders before they advance anything
        const before = Number(shown.tick);
        let after = before;
        for (let waited = 0; waited < 3_000 && after <= before; waited += 250) {
          await sleep(250);
          after = Number((await tab.read().catch(() => null))?.tick);
        }
        found.add(`${name} plays`, after > before, `tick ${before}, then ${after}`);
      }
      // the page stopped and shown at the tick: the panel's state hash, and the plan's own hash
      const plan = shown?.ready ? await tab.seek(tick).catch((error) => ({ told: error.message })) : null;
      shown = await tab.read().catch(() => null);
      found.add(`${name} at tick ${tick} shows a state hash, and its plan a hash`, shown?.tick === String(tick) && /^[0-9a-f]{16}$/.test(shown?.hash ?? "") && /^[0-9a-f]{16}$/.test(plan?.plan ?? ""), `tick ${shown?.tick}, hash ${shown?.hash}, plan ${plan?.plan ?? plan?.told ?? "none"}`);
      const heard = tab.heard();
      found.add(`${name}: no error in the console, no exception, no failed request, no HTTP error`, !heard.errors.length, heard.errors.slice(0, 3).join(" | "));
      const engine = heard.wasm.filter((line) => line.endsWith("engine-gc.wasm"));
      found.add(`${name}: the engine is loaded from where the page says, and nowhere else`, engineAt !== "" && engine.length === 1 && engine[0].startsWith("200 ") && engine[0].includes(engineAt) && heard.wasm.every((line) => line.includes(engineAt)), heard.wasm.join(" | ") || `no wasm was asked for (${meta || "the page names no engine"})`);
      // the plan's hash is kept with the reading and not compared: it names the frame's size too
      readings.push({ query, ...shown, planHash: plan?.plan ?? null });
    }
  } finally {
    await tab.close();
  }
  if (against) {
    const before = JSON.parse(readFileSync(against, "utf8"));
    for (const place of readings) {
      const was = before.places?.find((item) => item.query === place.query);
      // the backend is the browser's to choose; the rest is the engine's answer
      const differs = ["scene", "entities", "tick", "hash"].filter((key) => was?.[key] !== place[key]);
      // the state hash moves with every frameSize the page sends, and a quality tier that steps
      // sends one a step: a hash that differs alone says how many commands each side had counted
      const counted = differs.includes("hash") && differs.length === 1
        ? ` (the commands counted: ${was?.sequence || "?"} there, ${place.sequence || "?"} here; frame ${was?.frame || "?"} there, ${place.frame || "?"} here)`
        : "";
      found.add(`${place.query || "the bare page"} is what the reading kept before saw`, !!was && !differs.length, was ? `different: ${list(differs)}${counted}` : "the reading kept before has no such place");
    }
  }
  return { ...found, reading: { site: origin, tick, meta, places: readings } };
}

// **quickstart.** The zip unzipped, served, and opened in a browser: the guide's page on the
// zip's own files, on both backends and both builds
export async function quickstartInBrowser({ zip, work = resolve(ROOT, "tmp/release/quickstart"), url = CDP_URL }) {
  const found = findings();
  const entries = readZip(await readFile(zip));
  await rm(work, { recursive: true, force: true });
  const dir = join(work, "site");
  for (const entry of entries) {
    const to = join(dir, entry.name);
    await mkdir(dirname(to), { recursive: true });
    await writeFile(to, contentOf(entry));
  }
  // after the guide's own last line the page hands what it made to the window; nothing else in it moves
  const guide = await readFile(join(dir, "index.html"), "utf8");
  const last = "console.log(engine.observe());";
  const at = guide.indexOf(last);
  found.add("the page is the guide's own, and ends with what it observed", at >= 0 && guide.indexOf("</script>", at) > at, at < 0 ? "the guide's page does not end with console.log(engine.observe())" : "");
  if (at < 0) return found;
  // fields picked one by one: the observation carries BigInts, which JSON does not take
  await writeFile(join(dir, "index.html"), `${guide.slice(0, at + last.length)}\n      window.__quickstart = { hash: engine.observe().stateHashHex, entities: engine.observe().entityCount, target: String(engine.wasmTarget), backend: String(renderer.backend) };${guide.slice(at + last.length)}`);
  // what the same files give in Node: the page's own command lines on the page's own runtime
  const { create_agent_field } = await import(pathToFileURL(join(dir, "runtime.js")).href);
  const commands = guide.split("\n").filter((line) => /^\s*engine\.(reset|spawn|camera)\(/.test(line)).join("\n");
  const inNode = create_agent_field(new Uint8Array(await readFile(join(dir, "engine-gc.wasm"))));
  new Function("engine", commands)(inNode);
  const expected = inNode.observe().stateHashHex;
  found.add("the page's command lines on these files give a state hash in Node", /^[0-9a-f]{16}$/.test(expected), String(expected));
  // the zip's directory served as a static site; one file may be left out on purpose
  const serve = async (leftOut) => {
    const types = { ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".wasm": "application/wasm" };
    const server = createServer(async (request, response) => {
      const name = decodeURIComponent(new URL(request.url, "http://localhost").pathname).replace(/^\//, "") || "index.html";
      if (name === leftOut) { response.writeHead(404).end(); return; }
      try {
        const body = await readFile(join(dir, name));
        response.writeHead(200, { "content-type": types[extname(name)] ?? "application/octet-stream" }).end(body);
      } catch { response.writeHead(404).end(); }
    });
    await new Promise((done) => server.listen(0, "127.0.0.1", done));
    return { origin: `http://127.0.0.1:${server.address().port}/`, close: () => new Promise((done) => server.close(done)) };
  };
  for (const build of ["wasm-gc", "wasm"]) {
    const site = await serve(build === "wasm" ? "engine-gc.wasm" : null);
    try {
      for (const backend of ["webgpu", "webgl2"]) {
        const named = `${backend}, ${build}`;
        const tab = await open(url);
        try {
          await tab.start();
          if (backend === "webgl2") await tab.hideGpu();
          tab.hear();
          await tab.navigate(site.origin);
          let shown = null;
          for (let waited = 0; waited < 60_000 && !shown; waited += 250) {
            await sleep(250);
            // an answer is the reading as JSON; the empty string while the page is still working
          shown = await tab.ask('() => window.__quickstart ? JSON.stringify(window.__quickstart) : ""').catch(() => "");
          if (typeof shown === "object") shown = JSON.stringify(shown);
          }
          const made = shown ? JSON.parse(shown) : null;
          found.add(`${named}: the guide's page runs on the zip's files and shows one orb`, made?.entities === 1, made ? `${made.entities} entities` : "the page did not finish");
          found.add(`${named}: its state hash is the one the same files give in Node`, made?.hash === expected, `${made?.hash ?? "none"} against ${expected}`);
          found.add(`${named}: on the backend and the build asked for`, made?.backend === backend && made?.target === build, `${made?.backend ?? "no backend"}, ${made?.target ?? "no build"}`);
          // the file left out on purpose answers 404, and the loader says so with a warning: neither is the page's
          const leftOut = build === "wasm" ? "engine-gc.wasm" : "__nothing__";
          const errors = tab.heard().errors.filter((line) => !line.includes(leftOut));
          found.add(`${named}: no error in the console, no exception, no failed request`, !errors.length, errors.slice(0, 3).join(" | "));
        } finally {
          await tab.close();
        }
      }
    } finally {
      await site.close();
    }
  }
  return found;
}

const USAGE = `usage: node scripts/check/release.mjs build [--tree <dir>] [--no-build]
       node scripts/check/release.mjs pack [--tree <dir>] [--out tmp/release]
       node scripts/check/release.mjs npm [--tree <dir>] [--out tmp/release]
       node scripts/check/release.mjs assets <tree> <out> <engine assets> <plugin assets> [--work <dir>]
       node scripts/check/release.mjs public <plugin assets> [--work <dir>] [--gone <version>,<version>]
       node scripts/check/release.mjs live <site> [--scenes studio,rain] [--tick 120] [--against <json>] [--reading <json>]
       node scripts/check/release.mjs quickstart <quickstart.zip> [--work <dir>]`;

async function main(argv) {
  const [stage, ...rest] = argv;
  const options = { tree: ROOT, out: resolve(ROOT, "tmp/release"), make: true, work: null, scenes: PLACES, tick: TICK, against: null, reading: null, gone: [] };
  const positional = [];
  for (let index = 0; index < rest.length; index += 1) {
    const flag = rest[index];
    const value = () => {
      if (rest[index + 1] === undefined) throw new Error(USAGE);
      return rest[++index];
    };
    if (flag === "--tree") options.tree = resolve(value());
    else if (flag === "--out") options.out = resolve(value());
    else if (flag === "--no-build") options.make = false;
    else if (flag === "--work") options.work = resolve(value());
    else if (flag === "--scenes") options.scenes = value().split(",").filter(Boolean);
    else if (flag === "--tick") options.tick = Number(value());
    else if (flag === "--against") options.against = resolve(value());
    else if (flag === "--reading") options.reading = resolve(value());
    else if (flag === "--gone") options.gone = value().split(",").filter(Boolean);
    else if (flag.startsWith("--")) throw new Error(USAGE);
    else positional.push(flag);
  }
  // the stages before `live` take directories, and answer for them as the paths they are
  if (stage !== "live") for (let index = 0; index < positional.length; index += 1) positional[index] = resolve(positional[index]);
  const took = (count) => positional.length === count || (() => { throw new Error(USAGE); })();
  let found;
  telling = true;
  if (stage === "build" && took(0)) {
    found = await build(options);
  } else if (stage === "pack" && took(0)) {
    found = await pack(options);
  } else if (stage === "npm" && took(0)) {
    found = await npmPackage(options);
  } else if (stage === "assets" && took(4)) {
    found = await assets({ tree: positional[0], out: positional[1], engineDir: positional[2], pluginDir: positional[3], work: options.work ?? join(positional[1], "work") });
  } else if (stage === "public" && took(1)) {
    found = await publicAddresses({ pluginDir: positional[0], work: options.work ?? resolve(ROOT, "tmp/release/public"), gone: options.gone });
  } else if (stage === "quickstart" && took(1)) {
    found = await quickstartInBrowser({ zip: positional[0], work: options.work ?? resolve(ROOT, "tmp/release/quickstart") });
  } else if (stage === "live" && took(1)) {
    found = await live({ site: positional[0], scenes: options.scenes, tick: options.tick, against: options.against });
    if (options.reading) await writeFile(options.reading, `${JSON.stringify(found.reading, null, 2)}\n`);
  } else {
    throw new Error(USAGE);
  }
  telling = false;
  // what a page carries: its name, its weight and its digest, and where it was made
  for (const [page, file, from] of found.carries ?? []) {
    const bytes = await readFile(from);
    console.log(`${page} page carries  ${file}  ${bytes.length}  ${sha256(bytes)}  ${named(from)}`);
  }
  console.log(`${found.checks.length} checks, ${failed(found).length} failed`);
  return failed(found).length ? 1 : 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exit(await main(process.argv.slice(2)));
  } catch (error) {
    console.error(`release: ${error.message}`);
    process.exit(2);
  }
}
