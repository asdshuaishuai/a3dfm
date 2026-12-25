import test, { after } from "node:test";
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { chmodSync, cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, utimesSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { PAGE_READ, PAGE_SEEK, PAGE_SCENES, build, contentOf, judgeEngine, judgePlugin, placesOf, publicAddresses, quickstartInBrowser, readZip, runs } from "../scripts/check/release.mjs";
import { DIST_FILES } from "../scripts/dev/dist.mjs";
import { ZIPPED_IN } from "../scripts/dev/pack.mjs";
import { quickstart } from "../scripts/dev/quickstart.mjs";
import { npmPack } from "../scripts/dev/npm-pack.mjs";
import { midnight } from "../plugin/lib/versions.mjs";

// What a release is checked by (scripts/check/release.mjs): the pages' attachments downloaded
// back, the unpacked plugin running against the downloaded engine, and the commit's build being
// the version. A release is made here as it should be — the repository's own dist/, licence
// texts, reference and plugin, the quickstart the guide's page makes, a plugin zip under the
// version's date — and then one thing is spoilt at a time: the checks that name it fail, and
// only those the same spoil moves. Nothing here asks the network or a browser: `public` and
// `quickstart` are judged on refusing what they cannot use, and `live` needs a browser.
const SCRIPT = resolve("scripts/check/release.mjs");
const VERSION = JSON.parse(readFileSync("plugin/engine.json", "utf8")).version;
const PLUGIN = JSON.parse(readFileSync("plugin/plugin.json", "utf8")).version;
const STAMP = midnight(VERSION);
const ZIP = `a3dfm-plugin-${PLUGIN}.zip`;
const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
const failed = (found) => found.checks.filter((check) => !check.ok);
const names = (found) => found.map((check) => check.name);
const walk = (dir, prefix = "") => readdirSync(dir, { withFileTypes: true }).flatMap((entry) => (entry.isDirectory() ? walk(join(dir, entry.name), `${prefix}${entry.name}/`) : [`${prefix}${entry.name}`])).sort();
const PLUGIN_FILES = walk("plugin").map((file) => `plugin/${file}`);
const inside = (file) => file.slice("plugin/".length);
const made = [];
const scratch = (name) => {
  mkdirSync("tmp", { recursive: true });
  const dir = resolve(mkdtempSync(join("tmp", name)));
  made.push(dir);
  return dir;
};
after(() => { for (const dir of made) rmSync(dir, { recursive: true, force: true }); });

// a zip as pack.mjs writes one: the files copied into a staging directory with the time and the
// mode given, named in sorted order, no directory entries, the archiver by the world's clock
function zipped(target, files, { stamp = STAMP, modes = {}, edit = null } = {}) {
  const stage = join(dirname(target), "stage");
  rmSync(stage, { recursive: true, force: true });
  for (const [name, from] of files) {
    mkdirSync(dirname(join(stage, name)), { recursive: true });
    cpSync(from, join(stage, name));
    if (edit) edit(join(stage, name), name);
    chmodSync(join(stage, name), modes[name] ?? 0o644);
    utimesSync(join(stage, name), stamp, stamp);
  }
  const sorted = files.map(([name]) => name).sort();
  execFileSync("zip", ["-q", "-X", "-D", target, "-@"], { cwd: stage, input: `${sorted.join("\n")}\n`, env: ZIPPED_IN });
  return readZip(readFileSync(target));
}

// A release as it should be: a tree holding the version's files, what pack wrote under out/, and
// the two pages' attachments in the directories they were downloaded into. The options spoil it
async function release(work, { files = PLUGIN_FILES, stamp = STAMP, modes = { "a3dfm/bin/a3dfm.mjs": 0o755 }, sumsOf = null, edit = null, extra = [] } = {}) {
  const tree = join(work, "tree");
  for (const file of [...DIST_FILES.map((file) => `dist/${file}`), "dist/SHA256SUMS", "llms.txt", "LICENSE", "licenses/Apache-2.0.txt", "NOTICE", "docs/usage.md", ...PLUGIN_FILES]) {
    mkdirSync(dirname(join(tree, file)), { recursive: true });
    cpSync(file, join(tree, file));
  }
  // the notice a build wrote: the reference copy's notices under another first line
  const reference = readFileSync("NOTICE", "utf8");
  mkdirSync(join(tree, "demo", "web"), { recursive: true });
  writeFileSync(join(tree, "demo", "web", "NOTICE"), `a notice a build wrote\n${reference.slice(reference.indexOf("\n") + 1)}`);
  const out = join(work, "out");
  const start = await quickstart({ out, root: tree });
  mkdirSync(join(out, "again"));
  cpSync(start.archive, join(out, "again", "quickstart.zip"));
  const sums = files.map((file) => `${sha256(readFileSync(file))}  ${inside(file)}`);
  writeFileSync(join(work, "sums"), `${(sumsOf ? sumsOf(sums) : sums).join("\n")}\n`);
  const entries = [...files.map((file) => [`a3dfm/${inside(file)}`, file]), ...extra, ["a3dfm/SHA256SUMS", join(work, "sums")]];
  for (const again of ["", "again/"]) {
    zipped(join(out, `${again}${ZIP}`), entries, { stamp, modes, edit });
    writeFileSync(join(out, `${again}${ZIP}.sha256`), `${sha256(readFileSync(join(out, `${again}${ZIP}`)))}  ${ZIP}\n`);
  }
  const engineDir = join(work, "engine");
  mkdirSync(engineDir);
  // as a page carries them: flat, though the tree keeps them under dist/, licenses/ and demo/web/
  const where = Object.fromEntries([...DIST_FILES, "SHA256SUMS"].map((name) => [name, join(tree, "dist", name)]));
  Object.assign(where, { "Apache-2.0.txt": join(tree, "licenses", "Apache-2.0.txt"), NOTICE: join(tree, "demo", "web", "NOTICE") });
  for (const name of [...DIST_FILES, "SHA256SUMS", "llms.txt", "LICENSE", "Apache-2.0.txt", "NOTICE"]) cpSync(where[name] ?? join(tree, name), join(engineDir, name));
  cpSync(start.archive, join(engineDir, "quickstart.zip"));
  const pluginDir = join(work, "plugin-page");
  mkdirSync(pluginDir);
  for (const name of [ZIP, `${ZIP}.sha256`]) cpSync(join(out, name), join(pluginDir, name));
  cpSync(join(tree, "llms.txt"), join(pluginDir, "llms.txt"));
  return { tree, out, engineDir, pluginDir };
}

const judge = (made, tracked = PLUGIN_FILES.map(inside)) => Promise.all([
  judgeEngine({ tree: made.tree, out: made.out, dir: made.engineDir, version: VERSION }),
  judgePlugin({ tree: made.tree, out: made.out, dir: made.pluginDir, version: VERSION, plugin: PLUGIN, tracked }),
]).then(([engine, packaged]) => ({ engine, packaged, failed: [...failed(engine), ...failed(packaged)] }));

test("a release as it should be holds every check, and its plugin runs against the downloaded engine as the commit's own does", async () => {
  const made = await release(scratch("release-check-good-"));
  const { engine, packaged, failed: wrong } = await judge(made);
  assert.deepEqual(wrong, []);
  // the engine's page: nine files, each the tag's, the quickstart whole; the plugin's: three
  assert.equal(engine.checks.length, 19);
  assert.equal(packaged.checks.length, 12);
  const ran = await runs({ tree: made.tree, entries: packaged.entries, engineDir: made.engineDir, work: join(made.out, "work") });
  assert.deepEqual(failed(ran), []);
  // its command line, its hooks, and a server that answers as the commit's own does
  assert.equal(ran.checks.length, 22);
});

test("the engine's page, one thing spoilt at a time, fails the checks that name it and only those", async () => {
  const spoilt = async (spoil) => {
    const made = await release(scratch("release-check-engine-"));
    await spoil(made);
    return failed(await judgeEngine({ tree: made.tree, out: made.out, dir: made.engineDir, version: VERSION }));
  };
  const held = "the engine's page holds its nine files";
  // a file that was not uploaded, and one that is not the page's
  assert.deepEqual(names(await spoilt((made) => rmSync(join(made.engineDir, "NOTICE")))), [held]);
  assert.deepEqual(names(await spoilt((made) => writeFileSync(join(made.engineDir, "notes.txt"), "a note"))), [held]);
  // a file that is not the tag's: one byte apart
  const runtime = await spoilt((made) => writeFileSync(join(made.engineDir, "runtime.js"), `${readFileSync(join(made.engineDir, "runtime.js"), "utf8")}\n`));
  const length = readFileSync("dist/runtime.js").length;
  assert.deepEqual(names(runtime), ["runtime.js is the tree's dist/runtime.js", "SHA256SUMS lists the three files and holds for each"]);
  assert.match(runtime[0].told, new RegExp(`lengths ${length + 1} and ${length}`));
  // the reference copy uploaded for the notice the build wrote (2026-12-24)
  const copy = await spoilt((made) => cpSync("NOTICE", join(made.engineDir, "NOTICE")));
  assert.deepEqual(names(copy), ["NOTICE is the tree's demo/web/NOTICE", "NOTICE is the one the build wrote, not the reference copy at the root"]);
  assert.match(copy[1].told, /it is the reference copy/);
  // a sum that is not what the file is
  const sums = await spoilt((made) => writeFileSync(join(made.engineDir, "SHA256SUMS"), readFileSync(join(made.engineDir, "SHA256SUMS"), "utf8").replace(/^[0-9a-f]{64}(?=\s+runtime\.js)/m, "0".repeat(64))));
  assert.deepEqual(names(sums), ["SHA256SUMS is the tree's dist/SHA256SUMS", "SHA256SUMS lists the three files and holds for each"]);
  // the quickstart: a directory in it, a page that is not the guide's, a date that is not the version's
  const start = (made) => join(made.out, "quickstart");
  const four = (made) => ["engine-gc.wasm", "engine.wasm", "index.html", "runtime.js"].map((name) => [name, join(start(made), name)]);
  const apart = "quickstart.zip is the one pack made";
  // another zip made beside them, put on the page in the quickstart's place
  const swapped = (made, files, options) => {
    const other = join(made.out, "other.zip");
    zipped(other, files, options);
    cpSync(other, join(made.engineDir, "quickstart.zip"));
  };
  // a zip that is not four flat files is said to be that, and is not read further
  assert.deepEqual(names(await spoilt((made) => swapped(made, [...four(made).filter(([name]) => name !== "index.html"), ["sub/index.html", join(start(made), "index.html")]]))), ["quickstart.zip is four flat files"]);
  const other = await spoilt((made) => {
    const page = join(made.out, "other.html");
    writeFileSync(page, `${readFileSync(join(start(made), "index.html"), "utf8")}\n`);
    swapped(made, four(made).map(([name, from]) => [name, name === "index.html" ? page : from]));
  });
  assert.deepEqual(names(other), ["quickstart's page is the guide's", apart]);
  const dated = await spoilt((made) => swapped(made, four(made), { stamp: STAMP + 86_400 }));
  assert.deepEqual(names(dated), ["every file in quickstart.zip carries the version's date", apart]);
  assert.match(dated[0].told, new RegExp(`engine-gc.wasm at ${new Date((STAMP + 86_400) * 1000).toISOString()}`));
});
test("the engine's page may carry the npm package with its sums: judged when it does, not waited for when it does not", async () => {
  const made = await release(scratch("release-check-npm-"));
  // the package is made from the tree's manifest and readme, which a page's files did not need
  cpSync("package.json", join(made.tree, "package.json"));
  cpSync("README.md", join(made.tree, "README.md"));
  const judge = () => judgeEngine({ tree: made.tree, out: made.out, dir: made.engineDir, version: VERSION });
  assert.equal((await judge()).checks.length, 19);
  const packed = await npmPack({ tree: made.tree, out: made.out });
  cpSync(packed.archive, join(made.engineDir, packed.name));
  assert.deepEqual(names(failed(await judge())), ["the package's .sha256 says what it is"]);
  cpSync(`${packed.archive}.sha256`, join(made.engineDir, `${packed.name}.sha256`));
  const riding = await judge();
  assert.deepEqual(failed(riding), []);
  assert.equal(riding.checks.length, 22);
  // the sums say something else
  writeFileSync(join(made.engineDir, `${packed.name}.sha256`), `${"0".repeat(64)}  ${packed.name}\n`);
  assert.deepEqual(names(failed(await judge())), ["the package's .sha256 says what it is"]);
  // another package under the name: a byte appended. A gzip reads past what follows its stream,
  // so the package still holds what it was made to hold — it is the sums and the packed one that say it apart
  writeFileSync(join(made.engineDir, `${packed.name}.sha256`), readFileSync(`${packed.archive}.sha256`));
  writeFileSync(join(made.engineDir, packed.name), Buffer.concat([readFileSync(packed.archive), Buffer.from([0])]));
  assert.deepEqual(names(failed(await judge())), ["the package is the one npm made", "the package's .sha256 says what it is"]);
  // another package under the name, made from another readme: whole and with sums that hold,
  // and apart from the one this checkout packed
  writeFileSync(join(made.tree, "README.md"), `${readFileSync("README.md", "utf8")}\n`);
  const other = await npmPack({ tree: made.tree, out: join(made.out, "elsewhere") });
  assert.notEqual(other.digest, packed.digest);
  cpSync(other.archive, join(made.engineDir, packed.name));
  cpSync(`${other.archive}.sha256`, join(made.engineDir, `${packed.name}.sha256`));
  assert.deepEqual(names(failed(await judge())), ["the package is the one npm made"]);
});


test("the plugin's page, one thing spoilt at a time, fails the checks that name it and only those", async () => {
  const spoilt = async (options, spoil = null) => {
    const made = await release(scratch("release-check-plugin-"), options);
    if (spoil) await spoil(made);
    return failed(await judgePlugin({ tree: made.tree, out: made.out, dir: made.pluginDir, version: VERSION, plugin: PLUGIN, tracked: PLUGIN_FILES.map(inside) }));
  };
  // a file of the commit left out of the package, and one in it that is no file of the commit's
  const whole = "the package is the commit's plugin/ and its SHA256SUMS, and nothing else";
  const fewer = await spoilt({ files: PLUGIN_FILES.filter((file) => file !== "plugin/README.md") });
  assert.deepEqual(names(fewer), [whole, "every file in the zip is the commit's"]);
  assert.match(fewer[0].told, /in the commit and not the zip: README\.md/);
  const readme = join(scratch("release-check-extra-"), "extra.txt");
  writeFileSync(readme, "a file that is no file of the commit's\n");
  const more = await spoilt({ extra: [["a3dfm/extra.txt", readme]] });
  assert.deepEqual(names(more), [whole, "the package's SHA256SUMS lists its files and holds for each"]);
  assert.match(more[0].told, /in the zip and not the commit: extra\.txt/);
  // a file changed on the way
  const edited = await spoilt({ edit: (path, name) => { if (name === "a3dfm/README.md") writeFileSync(path, `${readFileSync(path, "utf8")}\n`); } });
  assert.deepEqual(names(edited), ["every file in the zip is the commit's", "the package's SHA256SUMS lists its files and holds for each"]);
  // its entry point not executable; the commit's time for the version's date; a sum that does not hold; a sum that lists too little
  assert.deepEqual(names(await spoilt({ modes: {} })), ["bin/a3dfm.mjs is executable, and the other files are not"]);
  const dated = await spoilt({ stamp: STAMP - 3_600 });
  assert.deepEqual(names(dated), ["every file in the zip carries the version's date"]);
  assert.deepEqual(names(await spoilt({ sumsOf: (lines) => lines.filter((line) => !line.endsWith("  README.md")) })), ["the package's SHA256SUMS lists its files and holds for each"]);
  const page = await spoilt({}, (made) => writeFileSync(join(made.pluginDir, `${ZIP}.sha256`), `${"0".repeat(64)}  ${ZIP}\n`));
  assert.deepEqual(names(page), ["the .sha256 names the zip and holds"]);
  const twice = await spoilt({}, (made) => writeFileSync(join(made.out, "again", ZIP), "another package\n"));
  assert.deepEqual(names(twice), ["the zip is what the commit packs, twice"]);
  const reference = await spoilt({}, (made) => writeFileSync(join(made.pluginDir, "llms.txt"), `${readFileSync(join(made.pluginDir, "llms.txt"), "utf8")}\n`));
  assert.deepEqual(names(reference), ["llms.txt is the tag's"]);
});

test("a zip is read as the archiver wrote it, and an entry that is not what its zip says is refused", () => {
  const dir = scratch("release-check-zip-");
  const from = join(dir, "hello.txt");
  writeFileSync(from, "hello\n");
  const entries = zipped(join(dir, "a.zip"), [["bin/hello.txt", from], ["plain.txt", from]], { modes: { "bin/hello.txt": 0o755 } });
  assert.deepEqual(entries.map((entry) => entry.name), ["bin/hello.txt", "plain.txt"]);
  assert.equal(entries[0].mode & 0o777, 0o755);
  assert.equal(entries[1].mode & 0o777, 0o644);
  assert.ok(entries.every((entry) => entry.time === STAMP));
  assert.equal(contentOf(entries[1]).toString(), "hello\n");
  // one byte of an entry's data flipped: it no longer inflates to what the CRC was taken of
  const bytes = readFileSync(join(dir, "a.zip"));
  bytes[entries[1].at] ^= 0xff;
  const spoilt = readZip(Buffer.from(bytes));
  assert.throws(() => contentOf(spoilt[1]));
  assert.throws(() => readZip(Buffer.from("not a zip at all")), /no end of central directory/);
});

test("build judges a tree without building it, and as a command says what is apart", async () => {
  const made = await release(scratch("release-check-build-"));
  // the build's three files, as the copy step writes them beside the notice
  for (const file of DIST_FILES) cpSync(join(made.tree, "dist", file), join(made.tree, "demo", "web", file));
  const whole = await build({ tree: made.tree, make: false });
  assert.deepEqual(failed(whole), []);
  assert.equal(whole.checks.length, 5);
  assert.deepEqual(whole.carries.map(([page, file]) => `${page}/${file}`), ["engine/engine-gc.wasm", "engine/engine.wasm", "engine/runtime.js", "engine/SHA256SUMS", "engine/llms.txt", "engine/LICENSE", "engine/Apache-2.0.txt", "engine/NOTICE"]);
  const runtime = join(made.tree, "demo", "web", "runtime.js");
  const asBuilt = readFileSync(runtime);
  const command = () => spawnSync(process.execPath, [SCRIPT, "build", "--tree", made.tree, "--no-build"], { encoding: "utf8" });
  const good = command();
  assert.equal(good.status, 0, good.stderr);
  assert.match(good.stdout, /^5 checks, 0 failed\n$/m);
  writeFileSync(runtime, Buffer.concat([asBuilt, Buffer.from("\n")]));
  const bad = command();
  assert.equal(bad.status, 1);
  assert.match(bad.stdout, new RegExp(`^FAIL  runtime\\.js, built here, is dist/'s\\n      read: the build is not the version: lengths ${asBuilt.length + 1} and ${asBuilt.length}`, "m"));
  assert.match(bad.stdout, /^5 checks, 1 failed\n$/m);
  writeFileSync(runtime, asBuilt);
  // usage: a stage wants what it wants
  for (const argv of [[], ["bogus"], ["build", "--tree"], ["assets", made.tree], ["public"], ["live"], ["live", "http://127.0.0.1:1/", "--bogus"], ["quickstart"], ["quickstart", "no-such.zip", "--bogus"]]) {
    const refused = spawnSync(process.execPath, [SCRIPT, ...argv], { encoding: "utf8" });
    assert.equal(refused.status, 2, argv.join(" "));
    assert.match(refused.stderr, /^release: usage: node scripts\/check\/release\.mjs build/);
  }
});

// the bare page opens the chapter the page opens by itself, whatever chapters were asked for:
// asked for flange alone, it is still studio's hash that is read there (2026-12-24)
test("the places live reads: the bare page opens the page's own first chapter, then each chapter asked for", () => {
  assert.deepEqual(placesOf(["flange"]), [{ query: "", wanted: "studio" }, { query: "?scene=flange", wanted: "flange" }]);
  assert.deepEqual(placesOf(["rain", "solar"]).map((place) => place.query), ["", "?scene=rain", "?scene=solar"]);
});

// 2026-12-24: a brace left out of the source evaluated in the page made every read of it throw,
// and each place of the live reading waited its two minutes out for nothing
test("what is evaluated in the page is JavaScript a browser can parse", () => {
  for (const source of [PAGE_READ, PAGE_SEEK(120), PAGE_SCENES]) {
    assert.doesNotThrow(() => new Function(`return (${source})`), source.slice(0, 60));
  }
});

test("quickstart refuses a zip whose page is not the guide's, before asking a browser", async () => {
  const work = scratch("release-check-quickstart-");
  const page = join(work, "index.html");
  writeFileSync(page, "<!doctype html><p>a page that is not the guide's</p>\n");
  const zip = join(work, "quickstart.zip");
  zipped(zip, [["index.html", page]]);
  const found = await quickstartInBrowser({ zip, work: join(work, "out"), url: "http://127.0.0.1:1" });
  assert.deepEqual(names(failed(found)), ["the page is the guide's own, and ends with what it observed"]);
  // the zip is still unzipped where the stage works, page and all
  assert.equal(readFileSync(join(work, "out", "site", "index.html"), "utf8"), "<!doctype html><p>a page that is not the guide's</p>\n");
});

test("public refuses a directory that holds no plugin zip, before asking anyone anything", async () => {
  const empty = scratch("release-check-empty-");
  await assert.rejects(publicAddresses({ pluginDir: empty, work: join(empty, "work") }), /holds no a3dfm-plugin-<version>\.zip/);
});
