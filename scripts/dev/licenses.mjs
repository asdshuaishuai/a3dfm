// The third-party notices of what `npm run build` publishes, read from the MoonBit
// toolchain that builds it and never typed by hand.
//
//   node scripts/dev/licenses.mjs                     check the installed toolchain's core
//                                                     library and the repository's copies
//   node scripts/dev/licenses.mjs --write             write the repository's copies again from
//                                                     the installed core library
//   node scripts/dev/licenses.mjs --write --core DIR  ... or from another core library (for
//                                                     instance the newest published one, so
//                                                     that the copies also cover a CI that
//                                                     installs a newer toolchain)
//
// What is published and what it carries. engine.wasm, runtime.js and demo.js hold this
// project's own code (AGPL-3.0-only, the file LICENSE) and three things that are not this
// project's:
//
//   - code compiled from the MoonBit core library (moonbitlang/core): Apache-2.0, with a
//     copyright header on every source file and a NOTICE of its own for the parts of it
//     that are adapted from fdlibm, V8, Go, musl and FreeBSD. Sections 4(a), 4(c) and 4(d)
//     of the Apache License ask for a copy of the license, the notices kept and that NOTICE
//     carried along.
//   - parts of the MoonBit compiler's runtime, which the compiler embeds in what it
//     generates. The compiler is under the MoonBit Public Source License, whose compiler
//     exception lets the embedded parts be conveyed under the MIT License.
//   - this project's own files that are adapted from a source under another license (the
//     `adapted` list below). What those licenses ask is that the source's notice is kept,
//     in the file and in this notice; the check reads the file, so an edit that drops the
//     notice there is refused.
//
// The core library is not pinned: `moon` installs its latest version, so the one on the
// machine that builds (`scripts/dev/copy-wasm.mjs`) is the one the published files were
// compiled from, and the published NOTICE is generated from it there. Two versions of it
// have differed in their NOTICE within two weeks. The copies this script keeps in the
// repository are a reference for people reading the source; the check asks of them only
// that they carry everything the installed one does.
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");
export const repository = "https://github.com/asdshuaishuai/a3dfm";
const apacheCopy = join(root, "licenses", "Apache-2.0.txt");
const reference = join(root, "NOTICE");

// The compiler's license is not shipped with the toolchain. Its text is read from the
// compiler's repository (LICENSE.TXT, "MoonBit Public Source License, Version 1, 11
// December 2024", read on 2026-12-10); these statements are quoted from it.
export const compiler = {
  copyright: "Copyright (C) 2024 International Digital Economy Academy.",
  license: "MoonBit Public Source License, Version 1",
  licenseUrl: "https://github.com/moonbitlang/moonbit-compiler/blob/main/LICENSE.TXT",
  exception: "As an exception, if, as a result of your compiling your source code, portions of this Program are embedded into the output source code or object code, you may convey such embedded portions under the MIT License.",
};

// This project's own files that are adapted from a source under another license, and the
// notice that source asks to have kept. The first line of softmath.mbt's header says what it
// is; the lines after it are fdlibm's notice, which the check reads back from the file.
export const adapted = [
  {
    file: "packages/core/fixed/softmath.mbt",
    name: "fdlibm",
    url: "http://www.netlib.org/fdlibm",
    what: "the engine's own double-precision sine, cosine, tangent, exponent and arc functions",
    notice: [
      "Copyright (C) 1993, 2004 Sun Microsystems, Inc. All rights reserved.",
      "Developed at SunSoft, a Sun Microsystems, Inc. business.",
      "Permission to use, copy, modify, and distribute this software is freely granted, provided that this notice is preserved.",
    ],
  },
];

const mit = `${compiler.copyright}

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included
in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.`;

const apacheHeader = 'Licensed under the Apache License, Version 2.0 (the "License");';
const anotherLicense = /Permission is hereby granted|Redistribution and use|Licensed under the (?!Apache License)|\b(?:MIT|BSD|Eclipse|GNU|Lesser|General Public) License\b/;
const ownCopyright = /^Copyright 20\d\d International Digital Economy Academy$/;

// The core library that comes with the installed toolchain. The toolchain that builds is the
// `moon` on PATH, and a `moon` finds the SDK relative to its own executable: the library beside
// it is the one the build compiled from. A named `MOON_HOME` comes first, since that is where
// `moon` then looks; `~/.moon/lib/core`, where about every installation keeps it, comes last —
// on a machine with two toolchains and the newer one on PATH it was read first, and the
// repository's copies were refused for lacking the older toolchain's notices (2026-12-25)
export function coreLibrary(explicit) {
  // what `moon` answers last on its first line is the path of its own executable
  const moon = spawnSync("moon", ["--version"], { encoding: "utf8" }).stdout.split("\n")[0]?.trim().split(/\s+/).at(-1) ?? "";
  const candidates = explicit ? [explicit] : [
    ...(process.env.MOON_HOME ? [join(process.env.MOON_HOME, "lib", "core")] : []),
    join(dirname(moon.replace(/^~/, homedir())), "..", "lib", "core"),
    join(homedir(), ".moon", "lib", "core"),
  ];
  const found = candidates.find((dir) => existsSync(join(dir, "LICENSE")) && existsSync(join(dir, "NOTICE")));
  if (!found) throw new Error(`no MoonBit core library (LICENSE and NOTICE) under ${candidates.join(", ")}: pass --core <dir>`);
  return resolve(found);
}

function walk(dir, into = []) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if (entry.name.startsWith(".") || entry.name === "_build") continue;
    const path = join(dir, entry.name);
    if (entry.isDirectory()) walk(path, into);
    else if (entry.name.endsWith(".mbt")) into.push(path);
  }
  return into;
}

// What the core library says about itself: its license text, its NOTICE, the copyright
// line on its source files, and every source file whose header is not the one this script
// knows (a copyright line and the Apache license, and nothing else): those are for a
// person to read before anything is published from them. A file may go on, past its
// header, with the notices of the code it was adapted from; the copyright lines among
// them are collected too, as notices from the source form.
export function readCore(coreDir) {
  const files = walk(coreDir);
  const copyrights = new Set();
  const others = new Set();
  const unexpected = [];
  for (const file of files) {
    const source = readFileSync(file, "utf8");
    const header = [];
    for (const line of source.split("\n")) {
      if (!line.startsWith("//")) break;
      header.push(line);
    }
    const text = header.join("\n");
    const copyright = text.match(/^\/\/\s*(Copyright[^\n]*)$/m);
    const known = Boolean(copyright) && text.includes(apacheHeader) && !anotherLicense.test(text.replace(apacheHeader, ""));
    if (copyright) copyrights.add(copyright[1].trim());
    if (!known) unexpected.push(file.slice(coreDir.length + 1));
    for (const match of source.matchAll(/^\s*\/\/\/?\s*((?:Portions )?Copyright\b.*)$/gm)) {
      if (!ownCopyright.test(match[1].trim())) others.add(match[1].trim());
    }
  }
  const license = readFileSync(join(coreDir, "LICENSE"), "utf8");
  const notice = readFileSync(join(coreDir, "NOTICE"), "utf8");
  const version = readFileSync(join(coreDir, "moon.mod"), "utf8").match(/^version\s*=\s*"([^"]+)"/m)?.[1] ?? "unknown version";
  return { dir: coreDir, version, license, notice, copyrights: [...copyrights].sort(), others: [...others].sort(), files: files.length, unexpected };
}

// `moon --version`, for the record: which compiler and which build tool made the files
export function toolchain() {
  const output = spawnSync("moon", ["--version"], { encoding: "utf8" });
  if (output.status !== 0) return null;
  // one line a tool, without the path it was run from
  const lines = output.stdout.split("\n").map((line) => line.trim().split(/\s+/).filter((token) => !token.includes("/") && !token.startsWith("~")).join(" ")).filter(Boolean);
  return lines.length ? lines : null;
}

const rule = (character) => character.repeat(72);
const fenced = (text) => text.trimEnd().split("\n").map((line) => `    ${line}`).join("\n");

// The part of a NOTICE that is about the third-party pieces. It is the same in the published
// NOTICE and in the reference copy; only the lines around it differ.
export function thirdPartySection(core) {
  const inside = core.others.length
    ? `after it, the copyright notices that stand inside its sources for code it\n   was adapted from.`
    : "it names the code the library was adapted from.";
  return `${rule("=")}
 Third-party software
${rule("=")}

The files engine.wasm, runtime.js and demo.js contain, besides this project's own
code, the following third-party software. Each remains under its own license; this
notice carries what those licenses ask to be carried along with a distribution.

1. MoonBit core library (moonbitlang/core)
   https://github.com/moonbitlang/core
   ${core.version}; ${core.files} source files, each headed
${core.copyrights.map((line) => `     ${line}`).join("\n")}
   Licensed under the Apache License, Version 2.0 (the "License"). A copy of the
   License is in licenses/Apache-2.0.txt. Its NOTICE file follows without
   modification; ${inside}

   ----- BEGIN NOTICE of moonbitlang/core -----
${fenced(core.notice)}
   ----- END NOTICE of moonbitlang/core -----
${core.others.length ? `
   Copyright notices inside its sources, besides the one on every file:
${core.others.map((line) => `     ${line}`).join("\n")}
` : ""}
2. Parts of the MoonBit compiler's runtime
   The MoonBit compiler (moonc) embeds parts of its runtime in the code it
   generates; those parts are in engine.wasm, runtime.js and demo.js because
   this project's source code was compiled with it.
     ${compiler.copyright}
   The compiler is licensed under the ${compiler.license}
   (${compiler.licenseUrl}), which ends with:

     ---- MoonBit Compiler Exceptions to the MoonBit Public Source License ----

     ${compiler.exception}

   Those embedded parts are conveyed under the MIT License:

${fenced(mit)}
${adapted.map((entry, index) => `${index + 3}. ${entry.name}, adapted in ${entry.file}
   ${entry.url}
   ${entry.file} is this project's file for ${entry.what},
   adapted from ${entry.name}. Its notice, as it stands at the top of that file:
${entry.notice.map((line) => `     ${line}`).join("\n")}
`).join("\n")}`;
}

// The NOTICE published with a build: the source it was built from, and the toolchain
// the third-party notices were read from
export function publishedNotice({ core, toolchain: built = null, source }) {
  return [
    "a3dfm (Agent Operate 3D with Moon)",
    "",
    "License: GNU Affero General Public License, version 3 only (AGPL-3.0-only).",
    "The license is in the file LICENSE next to this notice.",
    "",
    `Corresponding source: ${source.url}${source.note ? ` ${source.note}` : ""}`,
    "It builds engine.wasm, runtime.js and demo.js with the MoonBit toolchain named at",
    "the end of this file.",
    "",
    thirdPartySection(core),
    rule("-"),
    `Built with: ${built ? built.join("; ") : "the MoonBit toolchain"}.`,
    `Third-party notices read from its core library, ${core.version} (${core.files} source files), by scripts/dev/licenses.mjs.`,
  ].join("\n");
}

// The NOTICE kept in the repository: the same third-party part, read from whichever
// core library it was written from
export function referenceNotice(core) {
  return [
    "a3dfm (Agent Operate 3D with Moon)",
    "",
    "License: GNU Affero General Public License, version 3 only (AGPL-3.0-only).",
    "The license is in the file LICENSE next to this notice.",
    "",
    "This is the repository's reference copy of the third-party notices. The one published",
    "with a build is generated from the core library of the toolchain that built it",
    "(scripts/dev/copy-wasm.mjs and this script), because the core library is not pinned",
    "and its NOTICE changes between versions. Without --write this script checks that the",
    "copies carry all of the installed one's notices.",
    "",
    thirdPartySection(core),
    rule("-"),
    `Reference copy read from moonbitlang/core ${core.version} (${core.files} source files).`,
  ].join("\n");
}

const normalise = (text) => text.split("\n").map((line) => line.trim()).filter(Boolean);

// What is wrong with the repository's copies for the core library installed here. Nothing
// means they may be published from: a copy of the license is kept, and every line of the
// installed NOTICE, every copyright line on its sources and the compiler's part are carried;
// and every adapted file still stands its source's notice at its top, which NOTICE carries too
export function problems(core, { license = readFileSync(apacheCopy, "utf8"), notice = readFileSync(reference, "utf8"), sources = {} } = {}) {
  const found = [];
  if (!/^\s*Apache License\s+Version 2\.0, January 2004/.test(core.license)) found.push(`${core.dir}: LICENSE is not the Apache License, Version 2.0`);
  if (core.notice.trim() === "") found.push(`${core.dir}: NOTICE is empty`);
  if (core.files === 0) found.push(`${core.dir}: no .mbt source file to read a header from`);
  for (const file of core.unexpected) found.push(`${core.dir}: ${file} does not open with a copyright line and the Apache license alone`);
  if (license !== core.license) found.push("licenses/Apache-2.0.txt is not the installed core library's LICENSE");
  const carried = new Set(normalise(notice));
  for (const line of [...normalise(core.notice), ...core.copyrights, ...core.others, compiler.copyright, compiler.exception, mit.split("\n")[0]]) {
    if (!carried.has(line)) found.push(`NOTICE does not carry: ${line.slice(0, 100)}`);
  }
  for (const entry of adapted) {
    const source = entry.file in sources ? sources[entry.file] : readFileSync(join(root, entry.file), "utf8");
    for (const line of entry.notice) {
      if (!source.split("\n").some((text) => text.replace(/^\s*\/\//, "").trim() === line)) found.push(`${entry.file} does not keep the notice of ${entry.name}: ${line.slice(0, 100)}`);
      if (!carried.has(line)) found.push(`NOTICE does not carry: ${line.slice(0, 100)}`);
    }
  }
  return found;
}

export function writeReference(core) {
  mkdirSync(dirname(apacheCopy), { recursive: true });
  writeFileSync(apacheCopy, core.license);
  writeFileSync(reference, `${referenceNotice(core)}\n`);
  return [apacheCopy, reference];
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const write = process.argv.includes("--write");
  const flag = process.argv.indexOf("--core");
  const core = readCore(coreLibrary(flag < 0 ? undefined : process.argv[flag + 1]));
  if (write) {
    for (const file of writeReference(core)) console.log(`Wrote ${file.slice(root.length + 1)} from moonbitlang/core ${core.version}`);
  }
  const found = problems(core);
  for (const line of found) console.error(line);
  if (found.length) {
    console.error(`\nThe repository's copies do not carry the notices of moonbitlang/core ${core.version}. Read it again with: node scripts/dev/licenses.mjs --write`);
    process.exit(1);
  }
  console.log(`licenses: licenses/Apache-2.0.txt and NOTICE carry the notices of moonbitlang/core ${core.version} (${core.files} source files)`);
}
