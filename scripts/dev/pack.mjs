// The agent suite as one package an agent can use without a checkout of the repository: the
// agent tools (the command line, the MCP server, what they share, the criteria register and
// the example scenes), the engine as `npm run build` published it (runtime.js and its two
// wasm builds, each with its licence notice), the reference (llms.txt, SKILL.md), the usage
// guide and the norms, and the licences. What needs the showcase page (a contact sheet, the
// checks behind a criterion) answers in the package that it needs a checkout.
//
//   node scripts/dev/pack.mjs [--out tmp/pack] [--no-zip] [--allow-dirty]
//
// Needs the release build (`npm run build`, or the builds `npm test` makes before its Node tests):
// the engine is published into the package by the copy step's own function, notices included, and
// the page's tiers are read from the page's module. Writes <out>/a3dfm-agent-suite-<release>/ and,
// unless --no-zip, the
// zip of it beside it with its SHA-256 in a .sha256 file, and prints both digests. The release
// is the tag on HEAD (alpha-0.1 on the release line), else `v` and package.json's version; the
// commit the package was made from is written into engine/suite.json, and a tree with changes
// in it is refused unless --allow-dirty is given, for a package is a release and names one
// commit.
//
// Exit codes: 0 written, 1 the tree is dirty or something the package carries is missing,
// 2 usage or environment.
import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { cp, mkdir, readFile, readdir, rm, writeFile } from "node:fs/promises";
import { dirname, join, relative, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

import { publish } from "./copy-wasm.mjs";
import { loadEngine, loadTiers } from "../agent/lib.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const ENGINE_FILES = ["engine-gc.wasm", "engine.wasm", "runtime.js"];
const TOOL_FILES = ["agent.mjs", "mcp.mjs", "lib.mjs", "visual.mjs"];
const DOC_FILES = [
  ["llms.txt", "llms.txt"],
  ["SKILL.md", "SKILL.md"],
  ["docs/usage.md", "usage.md"],
  ["docs/baselines-and-repair-workflow.md", "baselines.md"],
];
// what the copy step publishes besides the engine and the page's script: the licences
const LICENCE_FILES = ["LICENSE", "NOTICE", "licenses/Apache-2.0.txt"];

const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");

// what the package says about itself: the commit it was made from, or null off a repository.
// A tree has changes in it when a tracked file differs from HEAD, or when a directory the
// package copies whole (the criteria, the scenes) holds a file that was never committed: that
// file would travel with the package and belong to no commit. An untracked path elsewhere is
// not a change (a node_modules symlink a worktree was given shows as one)
const COPIED_WHOLE = ["scripts/agent/criteria", "scripts/agent/scenes"];
function readProvenance(allowDirty) {
  let commit = null;
  let changes = [];
  try {
    const git = (args) => execFileSync("git", args, { cwd: ROOT, encoding: "utf8" }).trim();
    commit = git(["rev-parse", "HEAD"]);
    changes = git(["status", "--porcelain", "--untracked-files=no"]).split("\n").filter(Boolean);
    changes.push(...git(["ls-files", "--others", "--exclude-standard", "--", ...COPIED_WHOLE]).split("\n").filter(Boolean));
  } catch {
    return { commit: null, dirty: false };
  }
  if (changes.length && !allowDirty) throw new Error(`the tree has changes in it${changes.length <= 3 ? ` (${changes.join(", ")})` : ""}: a package names one commit (commit first, or --allow-dirty for a package that is not a release)`);
  return { commit, dirty: changes.length > 0 };
}

// the release the package belongs to: the tag on the commit it is made from (the release line
// is tagged before the package is made), else null and package.json's version stands in
export function releaseName() {
  try {
    const tags = execFileSync("git", ["tag", "--points-at", "HEAD"], { cwd: ROOT, encoding: "utf8" }).trim().split("\n").filter(Boolean);
    return tags.find((tag) => /^alpha-/.test(tag)) ?? tags[0] ?? null;
  } catch {
    return null;
  }
}

async function filesUnder(directory, prefix = "") {
  const found = [];
  for (const entry of await readdir(directory, { withFileTypes: true })) {
    if (entry.isDirectory()) found.push(...await filesUnder(join(directory, entry.name), `${prefix}${entry.name}/`));
    else found.push(`${prefix}${entry.name}`);
  }
  return found.sort();
}

// `out` is resolved first: the zip is written with the output directory as its working one, so
// a relative archive path would be looked up inside it
export async function pack({ out = resolve(ROOT, "tmp/pack"), zip = true, allowDirty = false, release = null } = {}) {
  out = resolve(out);
  const { version } = JSON.parse(await readFile(join(ROOT, "package.json"), "utf8"));
  const source = readProvenance(allowDirty);
  const engine = await loadEngine();
  const suite = {
    name: "a3dfm-agent-suite",
    release: release ?? releaseName() ?? `v${version}`,
    version,
    engine: { protocol: engine.exports.protocol_version(), plan: engine.exports.plan_version() },
    commit: source.commit,
    tree: source.dirty ? "dirty" : "clean",
    made: new Date().toISOString(),
  };
  const name = `a3dfm-agent-suite-${suite.release}`;
  const target = join(out, name);
  await mkdir(join(target, "engine"), { recursive: true });
  await mkdir(join(target, "scripts/agent"), { recursive: true });
  await mkdir(join(target, "scripts/dev"), { recursive: true });
  for (const file of TOOL_FILES) await cp(join(ROOT, "scripts/agent", file), join(target, "scripts/agent", file));
  await cp(join(ROOT, "scripts/agent/criteria"), join(target, "scripts/agent/criteria"), { recursive: true });
  await cp(join(ROOT, "scripts/agent/scenes"), join(target, "scripts/agent/scenes"), { recursive: true });
  await cp(join(ROOT, "scripts/dev/engine.mjs"), join(target, "scripts/dev/engine.mjs"));
  for (const [from, to] of DOC_FILES) {
    await mkdir(dirname(join(target, to)), { recursive: true });
    await cp(join(ROOT, from), join(target, to));
  }
  // the engine as the copy step publishes it, notices included, made here into a scratch
  // directory: `npm test` reaches a pack before its last step has written demo/web
  const scratch = join(out, `.publish-${process.pid}`);
  await rm(scratch, { recursive: true, force: true });
  try {
    await publish({ to: scratch });
    for (const file of ENGINE_FILES) await cp(join(scratch, file), join(target, "engine", file));
    for (const file of LICENCE_FILES) {
      await mkdir(dirname(join(target, file)), { recursive: true });
      await cp(join(scratch, file), join(target, file));
    }
  } finally {
    await rm(scratch, { recursive: true, force: true });
  }
  // the page's tiers, read from the page's own table here: the package has no page to read them from
  await writeFile(join(target, "engine/tiers.json"), `${JSON.stringify(await loadTiers(), null, 1)}\n`);
  await writeFile(join(target, "engine/suite.json"), `${JSON.stringify(suite, null, 1)}\n`);
  await writeFile(join(target, "README.md"), readme({ name, version, suite }));
  const files = await filesUnder(target);
  const sums = [];
  for (const file of files) sums.push(`${sha256(await readFile(join(target, file)))}  ${file}`);
  await writeFile(join(target, "SHA256SUMS"), `${sums.join("\n")}\n`);
  let archive = null;
  if (zip) {
    archive = `${target}.zip`;
    execFileSync("zip", ["-q", "-X", "-r", archive, name], { cwd: out });
    await writeFile(`${archive}.sha256`, `${sha256(await readFile(archive))}  ${name}.zip\n`);
  }
  return { name, release: suite.release, target, archive, files: [...files, "SHA256SUMS"].length };
}

function readme({ name, version, suite }) {
  const lines = [
    `# ${name}`,
    "",
    `a3dfm 的 agent 套件（第一个版本，随引擎的 \`${suite.release}\` 发布）：让一个 agent 不用克隆仓库、不用构建，就用这个目录里的引擎搭确定性的 3D 场景——命令行、MCP 服务器、API 规格、工作流、四条基准线的判据与完整的《使用说明》。零依赖，只要 Node.js 22 或更新。`,
    "",
    "| | |",
    "| --- | --- |",
    `| 发布 | \`${suite.release}\`（发布线是分支 \`alpha-2\`） |`,
    `| 引擎 | Protocol ${suite.engine.protocol} / Plan ${suite.engine.plan}，\`package.json\` 的版本 ${version}。\`engine-gc.wasm\` 需要 WasmGC，\`engine.wasm\` 是给没有它的运行时的回落，工具自己挑 |`,
    `| 从哪个提交打包 | ${suite.commit ?? "（不在仓库里打的包）"}${suite.tree === "dirty" ? "（工作树里有未提交的改动）" : ""} |`,
    "",
    "## 三步验证",
    "",
    "```sh",
    "node scripts/agent/agent.mjs schema | head -40          # API 规格（与 llms.txt 同一份）",
    "node scripts/agent/agent.mjs lint scripts/agent/scenes/orbital.mjs --tick 60",
    "node scripts/agent/mcp.mjs --tools                       # MCP 的八个工具与它们的 token 估计",
    "```",
    "",
    "## 接进 MCP 客户端",
    "",
    "客户端的配置里写这一个服务器（把 `<suite>` 换成这个目录）：",
    "",
    "```json",
    '{ "mcpServers": { "a3dfm": { "command": "node", "args": ["<suite>/scripts/agent/mcp.mjs"] } } }',
    "```",
    "",
    "八个工具：`applyScene`、`observe`、`inspect`、`tx`、`gym`、`rsi`、`sheet`、`criteria`。工作流（先 `inspect` 读专题，再一次 `applyScene` 发整张场景，读它指名的毛病，一次 `patch` 修掉）在 [`SKILL.md`](SKILL.md)。",
    "",
    "## 目录",
    "",
    "```text",
    `${name}/`,
    "├── SKILL.md            agent 的工作流与常见陷阱",
    "├── llms.txt            API 规格：每条命令的参数、范围与诊断码，末尾有场景模板",
    "├── usage.md            完整的《使用说明》：接进网页、API、确定性、预算、agent 套件、已知问题",
    "├── baselines.md        四条基准线与判据（时空结构、物理规则、运动规则、接触与碰撞）",
    "├── engine/             引擎的发布物（runtime.js、engine-gc.wasm、engine.wasm）与套件自己的说明",
    "├── scripts/agent/      命令行 agent.mjs、MCP 服务器 mcp.mjs、判据注册表与示例场景",
    "├── scripts/dev/        工具找引擎字节的那一个文件",
    "├── LICENSE  NOTICE  licenses/    AGPL 全文、第三方声明、Apache-2.0 全文",
    "└── SHA256SUMS          上面每个文件的 SHA-256（sha256sum -c SHA256SUMS）",
    "```",
    "",
    "## 这个包里没有的",
    "",
    "- **展厅页**：`sheet`（接触表）与 `visual`（和参考图对比）在展厅页里画，要仓库的一份构建、它的开发服务器（`npm run dev`）和一个带 DevTools 端口的浏览器。",
    "- **判据背后的检查**：`criteria list` 能列出全部判据与它们的状态；`criteria run` 跑的是仓库自己的测试与解析判据，要在仓库里跑。",
    "- **构建与门禁**：从源码构建、测试、两个后端的像素与物理解析判据，都在仓库里（<https://github.com/asdshuaishuai/a3dfm>，发布线是分支 `alpha-2`）。",
    "",
    "## 许可",
    "",
    "GNU AGPL v3（仅 v3）。发布物含 MoonBit 标准库（Apache-2.0）与 MoonBit 编译器运行时的声明，见 `NOTICE`。",
    "",
  ];
  return lines.join("\n");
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
