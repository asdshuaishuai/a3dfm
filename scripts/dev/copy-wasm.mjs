// What `npm run build` publishes in demo/web, and what GitHub Pages then serves as it is
// (`.github/workflows/deploy-pages.yml`): the engine, built twice, and the two build
// outputs, each carrying its license notice, with the project's license, the third-party
// notices read from the toolchain that built them (scripts/dev/licenses.mjs), the two
// pages that show those texts and the page that leads back to the source they were built
// from.
//
// The engine is one source built for two targets: `engine-gc.wasm` needs WasmGC and is
// what a current browser is given, `engine.wasm` runs wherever plain WebAssembly does;
// the page picks one when it loads (scripts/dev/engine.mjs says which, and why). The four
// artifacts differ from the ones in _build only by their notice: a comment above a
// script, a custom section at the end of the module. Every engine skips custom sections,
// so the code published is the code that was built, byte for byte; the difference is what
// tests/license.test.mjs checks.
import { createHash } from "node:crypto";
import { spawnSync } from "node:child_process";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { compiler, coreLibrary, publishedNotice, readCore, repository, toolchain } from "./licenses.mjs";
import { tagKind } from "../../plugin/lib/versions.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
export const licenseSection = "license";
export const engines = [
  ["wasm-gc/release/build/packages/wasm/wasm.wasm", "engine-gc.wasm"],
  ["wasm/release/build/packages/wasm/wasm.wasm", "engine.wasm"],
].map(([from, to]) => ({ from: join(root, "_build", from), to }));

export const scripts = [
  ["js/release/build/packages/runtime/runtime.js", "runtime.js"],
  ["js/release/build/demo/src/src.js", "demo.js"],
].map(([from, to]) => ({ from: join(root, "_build", from), to }));

export const artifacts = [...engines, ...scripts];

const unsigned = (value) => {
  const bytes = [];
  do {
    let byte = value & 0x7f;
    value >>>= 7;
    if (value) byte |= 0x80;
    bytes.push(byte);
  } while (value);
  return Buffer.from(bytes);
};

// A WebAssembly module is its magic and version, then sections one after the other: an
// id, the payload's length and the payload. A custom section (id 0) opens with its name.
export function sections(module) {
  const found = [];
  let at = 8;
  const length = () => {
    let value = 0;
    let shift = 0;
    let byte;
    do {
      byte = module[at];
      at += 1;
      value |= (byte & 0x7f) << shift;
      shift += 7;
    } while (byte & 0x80);
    return value >>> 0;
  };
  while (at < module.length) {
    const id = module[at];
    const start = at;
    at += 1;
    const size = length();
    const payload = at;
    let name = null;
    if (id === 0) {
      const nameLength = length();
      name = module.subarray(at, at + nameLength).toString("utf8");
    }
    found.push({ id, name, start, end: payload + size });
    at = payload + size;
  }
  return found;
}

export function withLicenseSection(module, text) {
  const name = Buffer.from(licenseSection);
  const payload = Buffer.concat([unsigned(name.length), name, Buffer.from(text, "utf8")]);
  return Buffer.concat([module, Buffer.from([0]), unsigned(payload.length), payload]);
}

// The text of the license section, and the module as it was before the section was added
export function licenseOf(module) {
  const found = sections(module).filter((section) => section.id === 0 && section.name === licenseSection).at(-1);
  if (!found) return null;
  let at = found.start + 1;
  let size = 0;
  let shift = 0;
  let byte;
  do {
    byte = module[at];
    at += 1;
    size |= (byte & 0x7f) << shift;
    shift += 7;
  } while (byte & 0x80);
  const nameLength = module[at];
  const text = module.subarray(at + 1 + nameLength, found.end).toString("utf8");
  return { text, module: Buffer.concat([module.subarray(0, found.start), module.subarray(found.end)]) };
}

// The notice above a script, as a comment a minifier keeps
export function withBanner(script, lines) {
  return `/*! ${lines.join("\n * ")}\n */\n${script}`;
}

export function bannerOf(script) {
  const end = script.indexOf(" */\n");
  return script.startsWith("/*! ") && end > 0 ? script.slice(0, end + 4) : null;
}

// The engine's tag is its version (plugin/lib/versions.mjs reads the spelling: alpha.26.12.23,
// a day's second release .2); a plugin's tag adds `.ver<N>` to it and is not one. The tag's
// tree is what the release's files name as their source and carries them in dist/
// The source the published files name: the one GitHub Actions checked out, or the head of the
// repository this runs in, with a note when it has changes of its own. A release's commit is
// named by the engine's tag when it carries one, or by the tag a build is made for before the
// tag exists (`A3DFM_SOURCE_REF`): a commit cannot hold the build of its own hash, and the tag's
// tree carries files that building the tag gives back byte for byte
export function sourceOf(environment = process.env) {
  const git = (args) => spawnSync("git", args, { cwd: root, encoding: "utf8" }).stdout.trim();
  const commit = environment.GITHUB_SHA || git(["rev-parse", "HEAD"]);
  if (!/^[0-9a-f]{40}$/.test(commit)) return { commit: null, url: repository, note: "" };
  const dirty = environment.GITHUB_SHA ? "" : git(["status", "--porcelain", "--untracked-files=no"]);
  const note = dirty ? "(built from a working tree that has changes of its own to that source)" : "";
  if (environment.GITHUB_SHA) return { commit, url: `${repository}/tree/${commit}`, note };
  const given = environment.A3DFM_SOURCE_REF;
  if (given && tagKind(given) !== "engine") throw new Error(`A3DFM_SOURCE_REF names the engine's tag, which is its version (alpha.26.12.23; a day's second release adds .2), not ${given}`);
  const tag = given || git(["tag", "--points-at", "HEAD"]).split("\n").find((name) => tagKind(name) === "engine");
  return { commit, url: `${repository}/tree/${tag || commit}`, note };
}

// The page the footer's source link opens: it goes on to the tree the files name, by the tag
// when there is one and by the commit otherwise
export function sourcePage(source) {
  const ref = source.url.startsWith(`${repository}/tree/`) ? source.url.slice(`${repository}/tree/`.length) : null;
  const name = ref ? `asdshuaishuai/a3dfm@${ref.length === 40 ? ref.slice(0, 12) : ref}` : "asdshuaishuai/a3dfm";
  return `<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta http-equiv="refresh" content="0; url=${source.url}">
  <title>a3dfm · 源代码</title>
</head>
<body>
  <p>本页对应的源代码：<a href="${source.url}">${name}</a>。</p>
</body>
</html>
`;
}

// A text the site publishes as a page that shows it: the file's own bytes in a <pre>, with
// the file itself to download. A file without an extension is a download on a static host,
// and the footer's way in should be something to read.
export function textPage(title, file, text, more = "") {
  const shown = text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  return `<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${title}</title>
  <style>
    body { margin: 0; padding: 24px; background: #080b11; color: #edf2fb; font-family: Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Noto Sans CJK SC", sans-serif; font-size: 13px; line-height: 1.45; }
    nav { margin: 0 0 16px; color: #8b9ab4; display: flex; flex-wrap: wrap; gap: 14px; }
    a { color: #56ccf2; text-decoration: none; }
    pre { margin: 0; padding: 20px; background: #101521; border: 1px solid rgba(255, 255, 255, 0.085); border-radius: 10px; white-space: pre-wrap; font: 12px/1.6 ui-monospace, Menlo, Consolas, monospace; }
  </style>
</head>
<body>
  <nav><a href="./">返回 a3dfm</a><a href="./${file}" download>下载原文 ${file}</a>${more}</nav>
  <pre>${shown}</pre>
</body>
</html>
`;
}

export function noticeLines(core, source) {
  return [
    `a3dfm (Agent Operate 3D with Moon) ${repository}`,
    "License: GNU Affero General Public License, version 3 only (AGPL-3.0-only); see LICENSE",
    `Corresponding source: ${source.url}`,
    `Contains code compiled from the MoonBit core library (moonbitlang/core ${core.version}), ${core.copyrights.join("; ")}, under the Apache License, Version 2.0; see NOTICE and licenses/Apache-2.0.txt`,
    `Contains parts of the MoonBit compiler's runtime, ${compiler.copyright.replace(/\.$/, "")}, conveyed under the MIT License by the compiler's license exception; see NOTICE`,
  ];
}

// Copy the build into `to` with everything that goes with it. What it wrote comes back
// with the md5 of each file, which the caller prints: the CI log then names the bytes it
// published.
export async function publish({ to = join(root, "demo", "web"), core = readCore(coreLibrary()), source = sourceOf(), toolchain: built = toolchain() } = {}) {
  if (core.unexpected.length) throw new Error(`a file of the core library does not open with the header the notices are read from:\n  ${core.unexpected.join("\n  ")}`);
  await mkdir(join(to, "licenses"), { recursive: true });
  const lines = noticeLines(core, source);
  const written = [];
  const write = async (file, data) => {
    await writeFile(join(to, file), data);
    const bytes = Buffer.isBuffer(data) ? data : Buffer.from(data, "utf8");
    written.push({ file, bytes: bytes.length, md5: createHash("md5").update(bytes).digest("hex") });
  };
  for (const engine of engines) {
    await write(engine.to, withLicenseSection(await readFile(engine.from), `${lines.join("\n")}\n`));
  }
  for (const script of scripts) {
    await write(script.to, withBanner(await readFile(script.from, "utf8"), lines));
  }
  const license = await readFile(join(root, "LICENSE"));
  const notice = `${publishedNotice({ core, toolchain: built, source })}\n`;
  await write("LICENSE", license);
  await write("NOTICE", notice);
  await write("licenses/Apache-2.0.txt", core.license);
  await write("source.html", sourcePage(source));
  await write("license.html", textPage("a3dfm · 许可全文", "LICENSE", license.toString("utf8")));
  await write("notice.html", textPage("a3dfm · 第三方软件声明", "NOTICE", notice, `<a href="./licenses/Apache-2.0.txt">Apache License 2.0 全文</a>`));
  return written;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const to = join(root, "demo", "web");
  for (const { file, bytes, md5 } of await publish({ to })) {
    console.log(`Published ${relative(root, to)}/${file} (${bytes} bytes, md5 ${md5.slice(0, 8)})`);
  }
}
