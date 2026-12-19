// Writes every showcase chapter as it stands into demo/web/bundles: <id>.bundle,
// the same compressed twice over (<id>.bundle.gz and <id>.bundle.br), and an
// index.txt naming them with the bundle's digest and the sizes of its three forms.
// A visitor's page then loads a chapter from the compressed file its browser
// unpacks instead of waiting for the page to model it again. Nothing is written
// that does not read back: each bundle is imported into an emptied engine and
// judged by its three canonical digests against the scene it was made from, and
// each compressed form is unpacked and held against the bundle.
//
//   node scripts/dev/bake.mjs                 every chapter
//   node scripts/dev/bake.mjs --only solar,city
//   node scripts/dev/bake.mjs --check         judge the bundles that are there against
//                                             the chapters modelled now, write nothing
//
// Needs a release build (`npm run build`); no browser and no GPU. The bundles are
// build products like engine.wasm: they are not kept in the repository, the Pages
// workflow bakes them before it deploys, and a page that finds none models the
// chapter as it always did. A deployment serves the compressed files as they are,
// without a Content-Encoding of its own: the page unpacks them itself, and falls
// back to the plain bundle where it finds none.
//
// Exit codes: 0 written (or every bundle current with --check), 1 a bundle did not
// read back or is not current, 2 usage or environment.
import { createHash } from "node:crypto";
import { mkdir, readdir, readFile, rm, writeFile } from "node:fs/promises";
import { promisify } from "node:util";
import { brotliCompress, brotliDecompress, constants, gunzip, gzip } from "node:zlib";

import { create_agent_field } from "../../_build/js/release/build/packages/runtime/runtime.js";
import { headless_export_scene, headless_scene_list } from "../../_build/js/release/build/demo/src/src.js";
import { bytes } from "../../tests/helpers.mjs";

const OUT = new URL("../../demo/web/bundles/", import.meta.url);
const args = process.argv.slice(2);
const only = args.includes("--only") ? args[args.indexOf("--only") + 1].split(",").filter(Boolean) : null;
const check = args.includes("--check");
if (args.some((arg) => !["--only", "--check"].includes(arg) && arg !== (only ?? []).join(","))) {
  console.error("usage: node scripts/dev/bake.mjs [--only id,id] [--check]");
  process.exit(2);
}

// the bundle's two compressed forms and the way back from each; brotli at its ninth
// quality, which is where it stops gaining much for what it costs to bake
const pack = promisify(gzip);
const roll = promisify(brotliCompress);
const unpack = promisify(gunzip);
const unroll = promisify(brotliDecompress);
const BROTLI = { params: { [constants.BROTLI_PARAM_QUALITY]: 9 } };

// what identifies a scene: the three digests the bundle carries and reproduces
function identity(engine) {
  const digest = engine.canonicalDigest();
  return `${digest.worldSha256}/${digest.installSha256}/${digest.planSha256}`;
}

// a file under the bundles, or null where there is none
async function held(name) {
  try {
    return await readFile(new URL(name, OUT));
  } catch {
    return null;
  }
}

const scenes = headless_scene_list().map((scene) => scene.id).filter((id) => !only || only.includes(id));
if (scenes.length === 0) {
  console.error(check ? "no chapter to check" : "no chapter to bake");
  process.exit(2);
}
if (!check) await mkdir(OUT, { recursive: true });
const index = [];
let failed = false;
for (const id of scenes) {
  const engine = create_agent_field(bytes);
  const started = performance.now();
  // the chapter is modelled inside its own transaction and written out after it
  const built = headless_export_scene(engine, id);
  const modelMs = performance.now() - started;
  if (built.code < 0) {
    console.error(`${id}: export failed, code ${built.code}`);
    failed = true;
    continue;
  }
  const data = built.bytes;
  const sha256 = createHash("sha256").update(data).digest("hex");
  const before = identity(engine);
  const loadStarted = performance.now();
  engine.reset(1);
  const imported = engine.importBundle(data);
  const loadMs = performance.now() - loadStarted;
  const after = imported.code < 0 ? `refused, code ${imported.code}` : identity(engine);
  if (imported.code < 0 || after !== before) {
    console.error(`${id}: the bundle does not read back as the scene that made it (${after})`);
    failed = true;
    continue;
  }
  const mib = (length) => (length / 1048576).toFixed(2);
  if (check) {
    const plain = await held(`${id}.bundle`);
    const gz = await held(`${id}.bundle.gz`);
    const br = await held(`${id}.bundle.br`);
    let packed = plain !== null && gz !== null && br !== null;
    if (packed) {
      try {
        packed = (await unpack(gz)).equals(plain) && (await unroll(br)).equals(plain);
      } catch {
        packed = false;
      }
    }
    const current = plain !== null && createHash("sha256").update(plain).digest("hex") === sha256;
    console.log(`${id}: ${current && packed ? "current" : "STALE"}, ${mib(plain?.byteLength ?? 0)} of ${mib(data.byteLength)} MiB on disk, ${gz === null ? "no" : mib(gz.byteLength)} MiB gzip, ${br === null ? "no" : mib(br.byteLength)} MiB brotli`);
    if (!current || !packed) failed = true;
    continue;
  }
  const gzipped = await pack(data, { level: 9 });
  const brolled = await roll(data, BROTLI);
  if (!(await unpack(gzipped)).equals(data) || !(await unroll(brolled)).equals(data)) {
    console.error(`${id}: a compressed form does not unpack as the bundle`);
    failed = true;
    continue;
  }
  await writeFile(new URL(`${id}.bundle`, OUT), data);
  await writeFile(new URL(`${id}.bundle.gz`, OUT), gzipped);
  await writeFile(new URL(`${id}.bundle.br`, OUT), brolled);
  index.push(`${id} ${sha256} ${data.byteLength} ${gzipped.byteLength} ${brolled.byteLength}`);
  console.log(`${id}: ${mib(data.byteLength)} MiB (${mib(gzipped.byteLength)} gzip, ${mib(brolled.byteLength)} brotli), modelled in ${(modelMs / 1000).toFixed(2)} s, loads in ${(loadMs / 1000).toFixed(2)} s`);
}
if (!check) {
  if (only === null) {
    // an index of what stands: a bundle of a chapter that is gone goes with it, its
    // compressed forms too
    const kept = new Set(scenes);
    for (const name of await readdir(OUT).catch(() => [])) {
      if (name.endsWith(".bundle") && !kept.has(name.slice(0, -7))) {
        await rm(new URL(name, OUT));
        await rm(new URL(`${name}.gz`, OUT), { force: true });
        await rm(new URL(`${name}.br`, OUT), { force: true });
      }
    }
    await writeFile(new URL("index.txt", OUT), index.join("\n") + "\n");
  } else {
    // the chapters asked for take their place in the index that stands
    const previous = await readFile(new URL("index.txt", OUT), "utf8").catch(() => "");
    const lines = new Map(previous.split("\n").filter((line) => line.includes(" ")).map((line) => [line.split(" ")[0], line]));
    for (const line of index) lines.set(line.split(" ")[0], line);
    await writeFile(new URL("index.txt", OUT), [...lines.values()].sort().join("\n") + "\n");
  }
}
process.exit(failed ? 1 : 0);
