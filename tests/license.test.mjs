import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { join, resolve } from "node:path";
import { engines, scripts, bannerOf, licenseOf, publish, sections, sourceOf, sourcePage, textPage, withBanner, withLicenseSection } from "../scripts/dev/copy-wasm.mjs";
import { engineBytes } from "../plugin/lib/engine.mjs";
import { tagKind } from "../plugin/lib/versions.mjs";
import { adapted, compiler, coreLibrary, problems, readCore, referenceNotice, repository, thirdPartySection } from "../scripts/dev/licenses.mjs";

// What `npm run build` publishes carries the licenses of everything in it. The third-party
// notices are read from the MoonBit toolchain that builds — never typed — so these tests
// are about that reading: the toolchain's core library is the one the script knows how to
// carry, the repository's copies carry all of it, a build is published with its licenses,
// and the published artifacts differ from the build's only by the notice on them. The
// engine is published twice, once per wasm target, and each keeps its own build's bytes.

const root = new URL("..", import.meta.url);
const quoted = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const read = (path) => readFileSync(new URL(path, root), "utf8");
const apache = /^\s*Apache License\s+Version 2\.0, January 2004/;
const header = [
  "// Copyright 2026 International Digital Economy Academy",
  "//",
  "// Licensed under the Apache License, Version 2.0 (the \"License\");",
  "// you may not use this file except in compliance with the License.",
  "// You may obtain a copy of the License at",
  "//",
  "//     http://www.apache.org/licenses/LICENSE-2.0",
  "//",
  "// Unless required by applicable law or agreed to in writing, software",
  "// distributed under the License is distributed on an \"AS IS\" BASIS,",
  "// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.",
  "// See the License for the specific language governing permissions and",
  "// limitations under the License.",
  "",
].join("\n");

// a directory to publish into, under the repository's own tmp
const scratch = () => {
  mkdirSync("tmp", { recursive: true });
  return mkdtempSync(join("tmp", "a3dfm-license-"));
};

// What a page shows: the text between its <pre> and </pre>, as it was written
const shownBy = (page) => page.split("<pre>")[1].split("</pre>")[0].replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&");

test("the core library read is the one of the toolchain that builds: beside the moon on PATH, a named MOON_HOME first, the default home last", { skip: process.platform === "win32" }, () => {
  // two toolchains beside a home directory that keeps a third, each with a core library of its own
  const room = resolve(scratch());
  const toolchain = (at) => {
    mkdirSync(join(at, "bin"), { recursive: true });
    mkdirSync(join(at, "lib", "core"), { recursive: true });
    writeFileSync(join(at, "bin", "moon"), `#!/bin/sh\necho "moon 0.1.20260101 (0000000 2026-01-01) ${at}/bin/moon"\n`, { mode: 0o755 });
    writeFileSync(join(at, "lib", "core", "LICENSE"), "Apache License\nVersion 2.0\n");
    writeFileSync(join(at, "lib", "core", "NOTICE"), "a core library's notices\n");
    return join(at, "lib", "core");
  };
  const onPath = toolchain(join(room, "beside"));
  const named = toolchain(join(room, "named"));
  const home = join(room, "home");
  const inHome = toolchain(join(home, ".moon"));
  const kept = { PATH: process.env.PATH, HOME: process.env.HOME, MOON_HOME: process.env.MOON_HOME };
  const under = (environment, read) => {
    const set = (values) => {
      for (const [name, value] of Object.entries(values)) {
        if (value === undefined) delete process.env[name];
        else process.env[name] = value;
      }
    };
    set(environment);
    try {
      return read();
    } finally {
      set(kept);
    }
  };
  try {
    const first = join(room, "beside", "bin");
    assert.equal(under({ PATH: `${first}:${kept.PATH}`, HOME: home, MOON_HOME: undefined }, () => coreLibrary()), onPath, "the moon on PATH builds, so its core library is the one read");
    assert.equal(under({ PATH: `${first}:${kept.PATH}`, HOME: home, MOON_HOME: join(room, "named") }, () => coreLibrary()), named, "a named home is where moon looks first");
    assert.equal(under({ PATH: `${first}:${kept.PATH}`, HOME: home, MOON_HOME: undefined }, () => coreLibrary(inHome)), inHome, "a directory given is read as given");
  } finally {
    rmSync(room, { recursive: true, force: true });
  }
});

test("the installed core library's notices are what the publisher knows how to carry", () => {
  const core = readCore(coreLibrary());
  assert.ok(core.files > 100, `only ${core.files} source files under ${core.dir}`);
  assert.match(core.version, /^\d+\.\d+\.\d+/);
  assert.match(core.license, apache);
  assert.ok(core.license.includes("Copyright 20"), "the core library's LICENSE names no copyright holder");
  assert.match(core.notice, /International Digital Economy Academy/);
  // every source file opens with the one header: the library's own copyright line and the Apache license
  assert.deepEqual(core.unexpected, []);
  assert.deepEqual(core.copyrights, core.copyrights.filter((line) => /^Copyright 20\d\d International Digital Economy Academy$/.test(line)));
  // a third-party copyright line inside a source is noticed; the license text quoted in a doc-test is not
  for (const line of core.others) assert.match(line, /^(Portions )?Copyright\b/);
});

test("the repository's copies carry every notice the installed toolchain's core library has", () => {
  const core = readCore(coreLibrary());
  assert.deepEqual(problems(core), []);
  // what is asked of them, line by line: the license as it is, and nothing left out of NOTICE
  assert.equal(read("licenses/Apache-2.0.txt"), core.license);
  const notice = read("NOTICE");
  for (const line of [...core.notice.split("\n").map((line) => line.trim()).filter(Boolean), ...core.copyrights, ...core.others, compiler.copyright, compiler.exception]) {
    assert.ok(notice.includes(line), `NOTICE does not carry: ${line.slice(0, 80)}`);
  }
  // the Apache license is the copy beside it; the MIT license, under which the compiler's
  // embedded parts are conveyed, is in the notice itself, with its disclaimer
  assert.match(core.license, apache);
  assert.match(notice, /licenses\/Apache-2\.0\.txt[\s\S]*Permission is hereby granted, free of charge[\s\S]*THE SOFTWARE IS PROVIDED "AS IS"/);
  assert.equal(problems(core, { license: `${core.license}\n` }).length, 1);
  assert.ok(problems(core, { notice: `${notice}\n${notice}` }).length === 0, "carrying more is fine");
  const dropped = notice.replace(core.notice.trimEnd().split("\n")[0].trim(), "");
  assert.ok(problems(core, { notice: dropped }).some((line) => line.startsWith("NOTICE does not carry: ")));
  // a notice written from the installed library passes by construction
  assert.deepEqual(problems(core, { notice: referenceNotice(core) }), []);
});

test("a file of this project adapted from another source keeps that source's notice, there and in NOTICE", () => {
  const core = readCore(coreLibrary());
  assert.deepEqual(adapted.map((entry) => entry.name), ["fdlibm"]);
  const notice = read("NOTICE");
  const section = thirdPartySection(core);
  for (const entry of adapted) {
    const source = read(entry.file);
    for (const line of entry.notice) {
      // verbatim at the top of the file, as a comment line
      assert.ok(source.split("\n").includes(`// ${line}`), `${entry.file} does not keep: ${line.slice(0, 80)}`);
      assert.ok(notice.includes(`     ${line}`), `NOTICE does not carry: ${line.slice(0, 80)}`);
      assert.ok(section.includes(`     ${line}`));
    }
    assert.ok(section.includes(`3. ${entry.name}, adapted in ${entry.file}`));
    assert.ok(section.includes(`${entry.file} is this project's file for ${entry.what}`));
  }
  assert.deepEqual(problems(core), []);
  // a file edited until it no longer carries the notice is refused, and so is a NOTICE without it
  const forgot = "// a file that forgot where it came from\npub fn f() -> Int32 { 1 }\n";
  const without = problems(core, { sources: { [adapted[0].file]: forgot } });
  assert.equal(without.length, adapted[0].notice.length, without.join("\n"));
  assert.ok(without.every((line) => line.startsWith(`${adapted[0].file} does not keep the notice of fdlibm: `)), without.join("\n"));
  // the notice kept, but rewrapped, is not the notice
  const wrapped = forgot + adapted[0].notice.map((line) => `// ${line.slice(0, 60)}\n// ${line.slice(60)}`).join("");
  assert.equal(problems(core, { sources: { [adapted[0].file]: wrapped } }).length, adapted[0].notice.length);
  const dropped = notice.replace(adapted[0].notice[2], "");
  assert.ok(problems(core, { notice: dropped }).some((line) => line.startsWith("NOTICE does not carry: Permission to use")));
});

test("a core library with a header the script does not know is refused, not published", async () => {
  const real = readCore(coreLibrary());
  const dir = scratch();
  try {
    const fake = join(dir, "core");
    mkdirSync(fake);
    writeFileSync(join(fake, "LICENSE"), real.license);
    writeFileSync(join(fake, "NOTICE"), "This product includes software developed at International Digital Economy Academy (https://www.idea.edu.cn/).\n");
    writeFileSync(join(fake, "moon.mod"), 'name = "moonbitlang/core"\n\nversion = "0.0.0-test"\n');
    writeFileSync(join(fake, "plain.mbt"), `${header}\npub fn f() -> Int32 { 1 }\n`);
    const other = readCore(fake);
    assert.deepEqual(other.unexpected, []);
    assert.deepEqual(other.copyrights, ["Copyright 2026 International Digital Economy Academy"]);
    // a file under another license, and a file with no header at all
    writeFileSync(join(fake, "mit.mbt"), "// Copyright 2014 Somebody\n//\n// Permission is hereby granted, free of charge, to any person obtaining a copy\npub fn g() -> Int32 { 2 }\n");
    writeFileSync(join(fake, "bare.mbt"), "pub fn h() -> Int32 { 3 }\n");
    const found = readCore(fake);
    assert.deepEqual(found.unexpected, ["bare.mbt", "mit.mbt"]);
    assert.ok(problems(found).some((line) => line.endsWith("mit.mbt does not open with a copyright line and the Apache license alone")));
    await assert.rejects(publish({ to: join(dir, "web"), core: found, source: { commit: null, url: repository, note: "" }, toolchain: null }), /does not open with the header/);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("a published engine differs from the build's only by its license section, on both wasm targets", async () => {
  // the build that needs WasmGC and the one that does not: two files, the same exports
  assert.deepEqual(engines.map((engine) => engine.to), ["engine-gc.wasm", "engine.wasm"]);
  const build = readFileSync(engines[1].from);
  const gc = readFileSync(engines[0].from);
  assert.equal(WebAssembly.validate(gc), true, "this runtime has no WasmGC, so the gc build cannot be judged here");
  assert.deepEqual(WebAssembly.Module.exports(new WebAssembly.Module(gc)).map((entry) => entry.name), WebAssembly.Module.exports(new WebAssembly.Module(build)).map((entry) => entry.name));
  assert.notEqual(createHash("sha256").update(gc).digest("hex"), createHash("sha256").update(build).digest("hex"), "the two targets are two builds");
  const text = "a notice\n";
  const published = withLicenseSection(build, text);
  assert.equal(WebAssembly.validate(published), true);
  assert.equal(sections(published).at(-1).name, "license");
  assert.equal(sections(build).some((section) => section.name === "license"), false, "the build already carries a license section");
  assert.deepEqual(sections(published).slice(0, -1).map((section) => [section.id, section.name, section.end - section.start]), sections(build).map((section) => [section.id, section.name, section.end - section.start]));
  // taking the section off gives the build back, byte for byte
  const found = licenseOf(published);
  assert.equal(found.text, text);
  assert.equal(Buffer.compare(found.module, build), 0);
  assert.equal(licenseOf(build), null);
  // and both modules answer alike
  const imports = { agentfield: { metric: () => {} } };
  const first = await WebAssembly.instantiate(build, imports);
  const second = await WebAssembly.instantiate(published, imports);
  const names = WebAssembly.Module.exports(first.module);
  assert.deepEqual(WebAssembly.Module.exports(second.module), names);
  assert.ok(names.length > 50);
  for (const { name } of names) {
    const left = first.instance.exports[name];
    const right = second.instance.exports[name];
    if (typeof left !== "function") continue;
    const args = Array.from({ length: left.length }, (_, index) => (index + 2) * 29);
    const call = (fn) => {
      try {
        return { value: fn(...args) };
      } catch (error) {
        return { error: String(error) };
      }
    };
    assert.deepEqual(call(right), call(left), name);
  }
});

test("a published script differs from the build's only by the notice above it", async () => {
  const lines = ["first line", "second line"];
  for (const artifact of scripts) {
    const build = readFileSync(artifact.from, "utf8");
    assert.equal(bannerOf(build), null, `${artifact.to} already carries a notice`);
    const published = withBanner(build, lines);
    assert.equal(published, `/*! first line\n * second line\n */\n${build}`, "the notice is a comment above the first line of the build");
    const banner = bannerOf(published);
    assert.equal(banner, "/*! first line\n * second line\n */\n");
    assert.equal(published.slice(banner.length), build);
    assert.match(banner, /^[\x20-\x7e\n]+$/, "the notice is plain ASCII");
  }
  // the published runtime is the build's: imported as the module it is, it answers the same
  const source = readFileSync(scripts[0].from, "utf8");
  const notices = ["a3dfm https://github.com/asdshuaishuai/a3dfm", "License: AGPL-3.0-only"];
  const module = await import(`data:text/javascript;base64,${Buffer.from(withBanner(source, notices), "utf8").toString("base64")}`);
  const built = await import(scripts[0].from);
  assert.deepEqual(module.abi_constants(), built.abi_constants());
  const bytes = await engineBytes();
  const left = built.create_agent_field(bytes);
  const right = module.create_agent_field(bytes);
  left.reset(9);
  right.reset(9);
  assert.equal(right.renderPlan().hashHex, left.renderPlan().hashHex);
});

test("a build is published with its license, the third-party notices and the way back to its source", async () => {
  const core = readCore(coreLibrary());
  const dir = scratch();
  try {
    const source = { commit: "0123456789abcdef0123456789abcdef01234567", url: `${repository}/tree/0123456789abcdef0123456789abcdef01234567`, note: "" };
    const written = await publish({ to: dir, core, source, toolchain: null });
    assert.deepEqual(written.map((entry) => entry.file), ["engine-gc.wasm", "engine.wasm", "runtime.js", "demo.js", "LICENSE", "NOTICE", "licenses/Apache-2.0.txt", "source.html", "license.html", "notice.html"]);
    for (const entry of written) {
      assert.ok(entry.bytes > 0 && /^[0-9a-f]{32}$/.test(entry.md5), entry.file);
      assert.equal(entry.bytes, readFileSync(join(dir, entry.file)).length);
    }
    // the project's license as it is in the repository
    assert.equal(readFileSync(join(dir, "LICENSE"), "utf8"), read("LICENSE"));
    // the notices read from the toolchain that built: the Apache license and the upstream NOTICE of its core library
    assert.equal(readFileSync(join(dir, "licenses/Apache-2.0.txt"), "utf8"), core.license);
    const notice = readFileSync(join(dir, "NOTICE"), "utf8");
    assert.match(notice, /version 3 only \(AGPL-3\.0-only\)/);
    assert.ok(notice.includes(`Corresponding source: ${source.url}`));
    for (const line of [...core.notice.split("\n").map((line) => line.trim()).filter(Boolean), ...core.copyrights, ...core.others, compiler.copyright, compiler.exception, "Built with: the MoonBit toolchain."]) {
      assert.ok(notice.includes(line), `the published NOTICE does not carry: ${line.slice(0, 80)}`);
    }
    // the notice is on the artifacts themselves, each engine on its own build's bytes
    for (const engine of engines) {
      const wasm = readFileSync(join(dir, engine.to));
      assert.equal(Buffer.compare(licenseOf(wasm).module, readFileSync(engine.from)), 0, engine.to);
      assert.match(licenseOf(wasm).text, /AGPL-3\.0-only[\s\S]*moonbitlang\/core[\s\S]*Apache License, Version 2\.0[\s\S]*MIT License/);
    }
    assert.match(bannerOf(readFileSync(join(dir, "runtime.js"), "utf8")), /see NOTICE and licenses\/Apache-2\.0\.txt/);
    assert.ok(readFileSync(join(dir, "runtime.js"), "utf8").endsWith(readFileSync(scripts[0].from, "utf8")));
    // the source page goes on to the commit
    const page = readFileSync(join(dir, "source.html"), "utf8");
    assert.ok(page.includes(`content="0; url=${source.url}"`) && page.includes(`href="${source.url}"`));
    // the two pages the footer opens show the license and the notices as they are written,
    // and offer the files: a file without an extension is a download, not something to read
    assert.equal(shownBy(readFileSync(join(dir, "license.html"), "utf8")), read("LICENSE"));
    assert.equal(shownBy(readFileSync(join(dir, "notice.html"), "utf8")), notice);
    for (const [name, file] of [["license.html", "LICENSE"], ["notice.html", "NOTICE"]]) {
      const html = readFileSync(join(dir, name), "utf8");
      assert.ok(html.includes(`<a href="./${file}" download>`), `${name} offers ${file}`);
      assert.ok(html.includes('href="./"'), `${name} leads back to the site`);
    }
    assert.ok(readFileSync(join(dir, "notice.html"), "utf8").includes('href="./licenses/Apache-2.0.txt"'));
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("a text shown as a page is that text and nothing else", () => {
  const text = "<script>alert('&')</script>\n第二行: a < b\n";
  const page = textPage("a title", "LICENSE", text);
  assert.equal(shownBy(page), text);
  assert.ok(!page.includes("<script>"), "what the text says is not markup");
  assert.ok(page.includes('<a href="./LICENSE" download>'));
  assert.ok(textPage("a title", "NOTICE", "x", '<a href="./x">more</a>').includes('<a href="./x">more</a>'));
});

test("the source a build names is the commit GitHub Actions checked out, or the head of the repository — by the engine's tag when it carries one", () => {
  const sha = "0123456789abcdef0123456789abcdef01234567";
  assert.deepEqual(sourceOf({ GITHUB_SHA: sha }), { commit: sha, url: `${repository}/tree/${sha}`, note: "" });
  const head = sourceOf({});
  assert.match(head.commit, /^[0-9a-f]{40}$/);
  // an engine version's commit is named by its tag — the tag is the version (alpha.26.12.23),
  // and its tree carries the version's files in dist/: building the tag gives them back byte for
  // byte, which a build naming the commit's own hash never can. The plugin's tag on the same
  // commit (alpha.26.12.23.ver1) is not it
  const tags = execFileSync("git", ["tag", "--points-at", "HEAD"], { encoding: "utf8" }).trim().split("\n").filter(Boolean);
  const engine = tags.find((tag) => tagKind(tag) === "engine");
  assert.equal(head.url, `${repository}/tree/${engine ?? head.commit}`);
  // before the tag exists, a build made for it names it; any other name is refused — a branch,
  // the plugin's tag, a version spelled another way, or the names releases went by until 2026-12-23
  const ahead = sourceOf({ A3DFM_SOURCE_REF: "alpha.26.12.23" });
  assert.equal(ahead.url, `${repository}/tree/alpha.26.12.23`);
  assert.deepEqual([ahead.commit, ahead.note], [head.commit, head.note]);
  assert.equal(sourceOf({ A3DFM_SOURCE_REF: "beta.27.1.5" }).url, `${repository}/tree/beta.27.1.5`);
  assert.equal(sourceOf({ A3DFM_SOURCE_REF: "alpha.26.12.23.2" }).url, `${repository}/tree/alpha.26.12.23.2`);
  for (const other of ["alpha.26.12.23.ver1", "alpha.26.12.23.ver2", "main", "dev", "alpha-2", "alpha-2026.12.23-engine", "alpha-0.1", "alpha.26.12.023", "v0.1.0"]) {
    // (a regular expression is matched against the error's name and message together)
    assert.throws(() => sourceOf({ A3DFM_SOURCE_REF: other }), new RegExp(`A3DFM_SOURCE_REF names the engine's tag, which is its version \\(alpha\\.26\\.12\\.23; a day's second release adds \\.2\\), not ${quoted(other)}$`), other);
  }
  // in GitHub Actions the commit checked out is named, whatever is tagged or asked for
  assert.deepEqual(sourceOf({ GITHUB_SHA: sha, A3DFM_SOURCE_REF: "alpha.26.12.23" }), { commit: sha, url: `${repository}/tree/${sha}`, note: "" });
  assert.match(sourcePage(sourceOf({ GITHUB_SHA: sha })), /asdshuaishuai\/a3dfm@0123456789ab</);
  assert.match(sourcePage(ahead), /asdshuaishuai\/a3dfm@alpha\.26\.12\.23</);
  assert.ok(sourcePage({ commit: null, url: repository, note: "" }).includes(`url=${repository}"`));
});

test("the page links to its license, its source and the notices, and the deploy publishes nothing without them", () => {
  const page = read("demo/web/index.html");
  for (const link of ["./license.html", "./source.html", "./notice.html"]) assert.ok(page.includes(`href="${link}"`), link);
  assert.ok(page.includes("AGPL-3.0-only") && page.includes("https://github.com/asdshuaishuai/a3dfm"));
  // The footer says what the license is, in a sentence a visitor reads without opening the text,
  // then gives the way to the text, the source, the notices and the repository; on a wide window
  // the top bar links to it as well
  assert.match(page, /<p class="legal-note">[^<]*<a href="\.\/license\.html">GNU Affero General Public License v3\.0（AGPL-3\.0-only）<\/a>/);
  assert.match(page, /<p class="legal-note">[^]*?分发时须以同一协议提供对应源代码[^]*?<\/p>/);
  const footerLinks = page.match(/<nav class="legal-links"[^>]*>([^]*?)<\/nav>/)?.[1] ?? "";
  for (const link of ["./license.html", "./source.html", "./notice.html", "https://github.com/asdshuaishuai/a3dfm"]) {
    assert.ok(footerLinks.includes(`href="${link}"`), `the footer's links name ${link}`);
  }
  assert.match(page, /<a class="brand-legal" href="\.\/license\.html"/);
  // The page is a grid whose columns may not grow with a wide child: the scene rail, laid out in a
  // row on a narrow window, once made the whole page wider than that window, and the footer and the
  // top bar's buttons went off-screen with it. The viewport's width is worked out from the footer's
  // height, so the two are read together
  const style = read("demo/web/style.css");
  assert.match(style, /--legal-height:\s*\d+px/);
  assert.match(style, /#viewport\s*\{[^}]*max-width:\s*calc\(\(100vh - 140px - var\(--legal-height\)\) \* 1\.6\)/);
  for (const rule of [/\.app\s*\{[^}]*grid-template-columns:\s*minmax\(0, 1fr\)/, /\.workspace\s*\{[^}]*grid-template-columns:\s*272px minmax\(0, 1fr\)/, /@media \(max-width: 960px\)\s*\{\s*\.workspace\s*\{[^}]*grid-template-columns:\s*minmax\(0, 1fr\)/, /@media \(max-width: 600px\)\s*\{[^@]*\.stage\s*\{[^}]*grid-template-columns:\s*minmax\(0, 1fr\)/]) {
    assert.match(style, rule);
  }
  const workflow = read(".github/workflows/deploy-pages.yml");
  assert.match(workflow, /path: demo\/web\n/);
  for (const file of ["LICENSE", "NOTICE", "licenses/Apache-2.0.txt", "source.html", "license.html", "notice.html", "engine-gc.wasm", "engine.wasm"]) {
    assert.ok(workflow.includes(`test -s "demo/web/$file"`), `the deploy does not check demo/web/$file`);
  }
  // what the copy step writes into demo/web is not kept in the repository, the way the artifacts are not
  const ignored = read(".gitignore");
  for (const file of ["demo/web/LICENSE", "demo/web/NOTICE", "demo/web/licenses/", "demo/web/source.html", "demo/web/license.html", "demo/web/notice.html"]) assert.ok(ignored.includes(file), file);
});
