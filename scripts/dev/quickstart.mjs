// The quickstart an engine release page carries: the guide's minimal page (docs/usage.md §2.1)
// beside the engine's three files as the version's tag carries them (dist/), flat in one zip —
// a page, three files, nothing to install; unpacked into a directory, any static server shows it.
//
//   node scripts/dev/quickstart.mjs [--out tmp/release]
//
// Writes <out>/quickstart.zip and prints its digest. dist/ is judged first, as `dist.mjs --check`
// judges it: the three files are the engine version the plugin follows. Every file carries the
// version's own date (plugin/lib/versions.mjs `midnight`) and the archiver runs by the world's
// clock, as a release package does (pack.mjs), so the zip's bytes are the version's content alone
// — one zip on every machine and in every time zone — and the release record inside the release
// commit can hold its digest. The page is read from the guide as the tree holds it: a change to
// the example is a change to the zip.
//
// Exit codes: 0 written, 1 dist/ is not the version's, the example is not where the guide was read
// for it, or something went wrong, 2 usage.
import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { copyFile, mkdir, readFile, rm, utimes, writeFile } from "node:fs/promises";
import { join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { midnight } from "../../plugin/lib/versions.mjs";
import { checkDist, DIST_FILES } from "./dist.mjs";
import { ZIPPED_IN } from "./pack.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const NAME = "quickstart";
const PAGE = "index.html";
// the guide's section that shows a page the three files beside it run
const SECTION = "### 2.1";

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");

// the guide's minimal page: the html block of its section on the quickstart, as the text stands
export async function quickstartPage(root = ROOT) {
  const usage = await readFile(join(root, "docs", "usage.md"), "utf8");
  const section = usage.indexOf(SECTION);
  if (section < 0) throw new Error(`docs/usage.md has no section ${SECTION} for the quickstart to read its page from`);
  const fence = "```html\n";
  const start = usage.indexOf(fence, section) + fence.length;
  const end = usage.indexOf("\n```", start);
  const page = usage.slice(start, end + 1);
  if (!page.startsWith("<!doctype html>") || !page.includes("load_agent_field(")) throw new Error(`the minimal page is not where the quickstart reads it from: the html block of docs/usage.md's section ${SECTION}`);
  return page;
}

// `out` is resolved first: the zip is written with the output directory as its working one, so a
// relative archive path would be looked up inside it
// `root` is the repository the quickstart is made from, this one unless a test says another
export async function quickstart({ out = resolve(ROOT, "tmp/release"), root = ROOT } = {}) {
  out = resolve(out);
  // dist/ is judged by the lock of the tree it is read from, which need not be this script's
  // repository; a tree that carries none is judged as dist.mjs judges one, by this repository's
  const lock = await readFile(join(root, "plugin", "engine.json"), "utf8").then((text) => JSON.parse(text), () => null);
  const { version, dir } = await checkDist({ dir: join(root, "dist"), ...(lock ? { lock } : {}) });
  const page = await quickstartPage(root);
  const target = join(out, NAME);
  await rm(target, { recursive: true, force: true });
  await mkdir(target, { recursive: true });
  // utimes takes a number as seconds
  const stamp = midnight(version);
  await writeFile(join(target, PAGE), page);
  for (const file of DIST_FILES) await copyFile(join(dir, file), join(target, file));
  const entries = [PAGE, ...DIST_FILES].sort();
  for (const file of entries) await utimes(join(target, file), stamp, stamp);
  const archive = join(out, `${NAME}.zip`);
  await rm(archive, { force: true });
  // the entries are named in sorted order and carry no directory entries, and the archiver runs
  // by the world's clock (pack.mjs): the zip of one version's files is the same bytes everywhere
  execFileSync("zip", ["-q", "-X", "-D", archive, "-@"], { cwd: target, input: `${entries.join("\n")}\n`, env: ZIPPED_IN });
  return { version, archive, entries, digest: sha256(await readFile(archive)) };
}

const USAGE = "usage: node scripts/dev/quickstart.mjs [--out tmp/release]";

async function main(argv) {
  const options = { out: resolve(ROOT, "tmp/release") };
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === "--out" && argv[index + 1]) { options.out = resolve(argv[index + 1]); index += 1; }
    else { console.error(USAGE); return 2; }
  }
  const made = await quickstart(options);
  console.log(`${relative(process.cwd(), made.archive)}  ${made.digest}`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  try {
    process.exit(await main(process.argv.slice(2)));
  } catch (error) {
    console.error(`quickstart: ${error.message}`);
    process.exit(1);
  }
}
