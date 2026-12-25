// The engine as an npm package: a3dfm-0.0.0-<version>.tgz, a release page's attachment —
// installed by its address (`npm install https://…/releases/download/<version>/a3dfm-0.0.0-
// <version>.tgz`) and published to no registry (the user, 2026-12-25). It holds what a page
// loads and nothing of the repository:
//
//   package.json                 the package: its name, version and entries (`a3dfm`, `a3dfm/embedded`)
//   README.md, LICENSE, NOTICE   the readme, the licence, the notice the build wrote
//   dist/                        the version's three files and their sums, as the tag carries them
//                                (dist.mjs judges them), and the engine in one file (embed.mjs):
//                                dist/a3dfm.js
//
// Made from a checkout of the release commit: `npm pack` over a directory built from it, every
// file carrying the version's date and npm running by the world's clock (plugin/lib/versions.mjs
// `midnight`), so one version is one package on every machine; then the package is opened again
// and held to what it was made from.
//
//   node scripts/dev/npm-pack.mjs [--tree <dir>] [--out tmp/release]
//
// Writes <out>/npm/a3dfm-0.0.0-<version>.tgz and its .sha256. The tree is built, so that
// demo/web/NOTICE is the notice the build wrote (`npm run build`); a caller that holds a notice of
// its own names it (`notice`).
// Exit codes: 0 written, 1 dist/ is not the version's, the notice the build wrote is not in the
// tree, or the package is not what it was made to be, 2 usage.
import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { copyFile, mkdir, readFile, readdir, rm, utimes, writeFile } from "node:fs/promises";
import { join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { midnight, npmVersion } from "../../plugin/lib/versions.mjs";
import { checkDist, DIST_FILES } from "./dist.mjs";
import { EMBEDDED, embeddedOf, embeddedFaults } from "./embed.mjs";
import { ZIPPED_IN } from "./pack.mjs";
import { repository } from "./licenses.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
const SUMS = "SHA256SUMS";
export const packageName = (version) => `a3dfm-${npmVersion(version)}.tgz`;
// the package's files, as the tarball names them
export const packageFiles = (version) => ["LICENSE", "NOTICE", "README.md", "package.json", `dist/${SUMS}`, `dist/${EMBEDDED}`, ...DIST_FILES.map((file) => `dist/${file}`)].map((file) => `package/${file}`).sort();

// the package.json a page's package carries: the repository's own manifest without what is the
// repository's (its scripts, its privacy), with the engine in one file as a second entry
export function manifest(tree, version) {
  const own = JSON.parse(readFileSync(join(tree, "package.json"), "utf8"));
  const home = repository.replace(/\/$/, "");
  return {
    name: own.name,
    version: npmVersion(version),
    description: "An engine for AI agents to operate: a deterministic, low-level 3D modelling, rendering and design engine on space-time structure and diffusion fill (MoonBit to WebAssembly; WebGPU, WebGL2 as the fallback)",
    type: "module",
    main: "dist/runtime.js",
    exports: {
      ".": "./dist/runtime.js",
      "./embedded": `./dist/${EMBEDDED}`,
      "./dist/*": "./dist/*",
      "./package.json": "./package.json",
    },
    // npm brings README.md, LICENSE and package.json by itself; the notice is named
    files: ["dist", "NOTICE"],
    license: own.license,
    homepage: home,
    repository: { type: "git", url: `git+${home}.git#${version}` },
    bugs: `${home}/issues`,
    keywords: ["3d", "webgpu", "webgl2", "wasm", "moonbit", "agent", "deterministic"],
  };
}

// the package made from a checkout of the release commit: a directory built from the tree, packed
// once, opened again and judged
export async function npmPack({ tree = ROOT, out = resolve(ROOT, "tmp/release"), notice = null } = {}) {
  tree = resolve(tree);
  out = resolve(out);
  const lock = await readFile(join(tree, "plugin", "engine.json"), "utf8").then((text) => JSON.parse(text), () => null);
  const held = await checkDist({ dir: join(tree, "dist"), ...(lock ? { lock } : {}) });
  const version = held.version;
  const written = notice ?? join(tree, "demo", "web", "NOTICE");
  if (!existsSync(written)) throw new Error(`${relative(process.cwd(), written) || written} is not there: the package carries the notice the build wrote (npm run build)`);
  const target = join(out, "npm");
  const stage = join(target, "package");
  await rm(stage, { recursive: true, force: true });
  await mkdir(join(stage, "dist"), { recursive: true });
  // utimes takes a number as seconds
  const stamp = midnight(version);
  const put = async (file, bytes) => {
    await writeFile(join(stage, file), bytes);
    await utimes(join(stage, file), stamp, stamp);
  };
  for (const file of [...DIST_FILES, SUMS]) await put(`dist/${file}`, await readFile(join(held.dir, file)));
  const runtime = await readFile(join(held.dir, "runtime.js"));
  const wasm = await readFile(join(held.dir, "engine-gc.wasm"));
  await put(`dist/${EMBEDDED}`, embeddedOf(runtime, wasm));
  for (const file of ["README.md", "LICENSE"]) await put(file, await readFile(join(tree, file)));
  await put("NOTICE", await readFile(written));
  await put("package.json", `${JSON.stringify(manifest(tree, version), null, 2)}\n`);
  // npm packs what `files` names and nothing else runs (the manifest has no scripts); the
  // archiver runs by the world's clock (pack.mjs)
  const [packed] = JSON.parse(execFileSync("npm", ["pack", "--json", "--ignore-scripts", "--pack-destination", target], { cwd: stage, encoding: "utf8", env: ZIPPED_IN }));
  const archive = join(target, packed.filename);
  const digest = sha256(await readFile(archive));
  await writeFile(`${archive}.sha256`, `${digest}  ${packed.filename}\n`);
  return { version, archive, digest, stage, runtime, wasm, name: packed.filename };
}

// a package, opened again: its files are the package's and no others, its three files and sums
// are the version's (the lock's), its one file is what its own runtime.js and engine-gc.wasm give,
// and its manifest is the package's — what is wrong, or nothing
export async function packageFaults({ archive, version, lock, work, tree = ROOT }) {
  const wrong = [];
  const unpack = join(work, "unpack");
  await rm(unpack, { recursive: true, force: true });
  await mkdir(unpack, { recursive: true });
  const wanted = packageFiles(version);
  let names;
  try {
    names = execFileSync("tar", ["-tzf", archive], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).split("\n").filter((name) => name && !name.endsWith("/")).sort();
  } catch (error) {
    return [`it cannot be read as a tarball: ${String(error.stderr ?? error.message).trim().split("\n").at(-1) ?? error.status}`];
  }
  if (names.join() !== wanted.join()) wrong.push(`it holds ${names.join(", ") || "nothing"}: ${wanted.join(", ")} are waited for`);
  if (names.join() !== wanted.join()) return wrong;
  execFileSync("tar", ["-xzf", archive, "-C", unpack]);
  const at = (file) => join(unpack, "package", file);
  for (const file of DIST_FILES) {
    const digest = sha256(await readFile(at(`dist/${file}`)));
    if (digest !== lock.sha256[file]) wrong.push(`dist/${file} is not the engine ${version}: SHA-256 ${digest}, plugin/engine.json says ${lock.sha256[file]}`);
  }
  const sums = (await readFile(at(`dist/${SUMS}`), "utf8")).split("\n").filter(Boolean).map((line) => /^([0-9a-f]{64})  (\S+)$/.exec(line));
  if (!(sums.every(Boolean) && sums.map((line) => line[2]).sort().join() === DIST_FILES.join())) wrong.push(`dist/${SUMS} does not list the three files, one line each`);
  else for (const [, digest, file] of sums) if (sha256(await readFile(at(`dist/${file}`))) !== digest) wrong.push(`dist/${SUMS} says ${digest} of ${file}, which is not what the file is`);
  wrong.push(...embeddedFaults(await readFile(at(`dist/${EMBEDDED}`)), await readFile(at("dist/runtime.js")), await readFile(at("dist/engine-gc.wasm"))).map((fault) => `dist/${EMBEDDED}: ${fault}`));
  const own = manifest(tree, version);
  const theirs = JSON.parse(await readFile(at("package.json"), "utf8"));
  for (const key of ["name", "version", "type", "main", "exports", "files", "license", "repository"]) {
    if (JSON.stringify(theirs[key]) !== JSON.stringify(own[key])) wrong.push(`package.json's ${key} is ${JSON.stringify(theirs[key])}, not ${JSON.stringify(own[key])}`);
  }
  return wrong;
}

// the package installed the way a project installs it — `npm install <the tarball>`, from a file
// and with nothing fetched (offline) — into an empty project: what it brought is the version's
export async function installedFaults({ archive, lock, work }) {
  const project = join(work, "project");
  await rm(project, { recursive: true, force: true });
  await mkdir(project, { recursive: true });
  await writeFile(join(project, "package.json"), JSON.stringify({ name: "a-page", private: true }, null, 2));
  const ran = spawnNpm(["install", archive, "--offline", "--no-audit", "--no-fund", "--ignore-scripts", "--loglevel=error"], project);
  if (ran.status !== 0) return [`npm install of the package did not finish: ${ran.stderr.trim().split("\n").at(-1) ?? ran.status}`];
  const wrong = [];
  const held = JSON.parse(await readFile(join(project, "node_modules", "a3dfm", "package.json"), "utf8").catch(() => "null"));
  if (held?.version !== npmVersion(lock.version) || held?.name !== "a3dfm") wrong.push(`the project's node_modules/a3dfm says ${held?.name}@${held?.version}`);
  for (const file of [...DIST_FILES, SUMS, EMBEDDED]) {
    const bytes = await readFile(join(project, "node_modules", "a3dfm", "dist", file)).catch(() => null);
    if (!bytes) { wrong.push(`node_modules/a3dfm/dist/${file} is not there`); continue; }
    if (DIST_FILES.includes(file) && sha256(bytes) !== lock.sha256[file]) wrong.push(`node_modules/a3dfm/dist/${file} is not the engine ${lock.version}`);
  }
  return wrong;
}

const spawnNpm = (args, cwd) => {
  try {
    return { status: 0, stderr: "", stdout: execFileSync("npm", args, { cwd, encoding: "utf8", env: ZIPPED_IN, stdio: ["ignore", "pipe", "pipe"] }) };
  } catch (error) {
    return { status: error.status, stderr: error.stderr ?? "", stdout: error.stdout ?? "" };
  }
};

const USAGE = "usage: node scripts/dev/npm-pack.mjs [--tree <dir>] [--out tmp/release]";

async function main(argv) {
  const options = { tree: ROOT, out: resolve(ROOT, "tmp/release") };
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === "--tree" && argv[index + 1]) { options.tree = resolve(argv[index + 1]); index += 1; }
    else if (argv[index] === "--out" && argv[index + 1]) { options.out = resolve(argv[index + 1]); index += 1; }
    else { console.error(USAGE); return 2; }
  }
  const packed = await npmPack(options);
  const lock = await readFile(join(options.tree, "plugin", "engine.json"), "utf8").then((text) => JSON.parse(text));
  const wrong = await packageFaults({ archive: packed.archive, version: packed.version, lock, work: join(options.out, "npm") });
  if (wrong.length) throw new Error(wrong.join("; "));
  console.log(`${relative(process.cwd(), packed.archive)}  ${packed.digest}`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exit(await main(process.argv.slice(2)));
  } catch (error) {
    console.error(`npm-pack: ${error.message}`);
    process.exit(1);
  }
}
