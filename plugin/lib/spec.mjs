// The spec card and the rounds of a change to the engine: the flow layer of the plugin
// (docs/baselines-and-repair-workflow.md §4) — spec first, the direction gate, three layers of
// recursion. A card is a file in the project, `specs/<slug>/card.md`, and it is the state: a
// command reads it and writes it, nothing is kept elsewhere, and the hooks (hook.mjs) read it
// too. Over the command line it is `a3dfm spec …` (lib/cli.mjs); the MCP server has the same
// as its `spec` tool, with the project's directory given.
//
//   a3dfm spec open <slug>                     the card exists, says enough to work by, and is open
//   a3dfm spec status [--slug <slug>]          what the card says, its rounds, and what the next one is
//   a3dfm spec round start [--slug <slug>] [--layer R1|R2|R3] [--direction "<the three answers>"]
//   a3dfm spec round end --gate pass|fail [--receipt receipt.json] [--worst <criterion>]
//                                        [--changed ".."] [--before ".."] [--after ".."]
//   a3dfm spec revise --reason ".." [--criteria CC-18,CC-22 --confirmed-by-user]
//   a3dfm spec close [--summary ".."]
//
// A round ends with the gate: `pass` needs a receipt of `a3dfm criteria receipt` whose failures
// are zero (criteria that need a browser are counted and named, not judged). The parameters of
// §4.4 are kept here: a criterion that fails three R1 rounds in a row ends R1 for it — the
// fourth is refused, and the answer says to go to R2; two R2 rounds without converging point to
// R3; the card's budget of rounds is the ceiling. An R3 round is a revision: it opens with
// `round start --layer R3` and `revise` ends it. A criterion is retired, relaxed or rebaselined
// only by a revision that says so and carries the user's confirmation (§4.6), which is what the
// hooks look for before they let the register change. A round that ended carries the moment it
// ended, which is what the hooks hold a later change to. A round starts only on a card that
// says enough to work by — the same five fields `spec open` waits for.
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { join, relative, resolve } from "node:path";

const FIELDS = ["日期", "目标", "方向", "层级", "不变量", "穿模", "基线记录", "预算", "待定事项"];
// what a card must say before a round may start: the goal, the direction, the layer, what must
// not change, the clipping pairs, and the budget
const NEEDED = ["目标", "方向", "层级", "不变量", "穿模", "预算"];
export const LAYERS = ["R1", "R2", "R3"];
export const R1_LIMIT = 3;
export const R2_LIMIT = 2;
const DEFAULT_BUDGET = 12;
const OPEN = "进行中";
const CLOSED = "关闭";
const SLUG = /^[a-z0-9][a-z0-9-]{0,63}$/;

// the day of the clock a card is written on: toISOString() would name the UTC day, which east of
// London is still yesterday until the morning
export const today = () => {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}-${String(now.getDate()).padStart(2, "0")}`;
};
// a table cell: one line, with its bars escaped
const cell = (text) => String(text ?? "").replaceAll("|", "\\|").replaceAll("\n", " ");
const oneLine = (text) => String(text ?? "").replaceAll("\n", " ");

// a new card: the fixed fields of §4.2, with a status line, empty and waiting to be filled in
export function template(slug) {
  return `# ${slug}

- 规范卡：${slug}，版本 1
- 状态：${OPEN}
- 日期：${today()}
- 目标：
- 方向：
- 层级：
- 不变量：
- 判据表：
  | 编号 | 陈述 | 测量命令 | 容差 | 基线值 | 目标值 | 状态 |
  | --- | --- | --- | --- | --- | --- | --- |
- 穿模：
- 基线记录：
- 预算：轮数上限 ${DEFAULT_BUDGET}
- 待定事项：

## 轮次表

| 轮次 | 层级 | 判据 | 之前 | 之后 | 改了什么 | 门禁 | 结论 |
| --- | --- | --- | --- | --- | --- | --- | --- |
`;
}

// the card as a tool reads it: the head fields and the rounds of its table. A round in progress
// is the row whose conclusion says so; a round that ended says when, after a middle dot in its
// gate cell
export function parseCard(text) {
  const head = /^- 规范卡：(\S+)，版本 (\d+)$/m.exec(text);
  const line = (label) => {
    const found = new RegExp(`^- ${label}：(.*)$`, "m").exec(text);
    return found ? found[1].trim() : undefined;
  };
  const card = {
    slug: head?.[1] ?? null,
    version: Number(head?.[2] ?? 0),
    status: line("状态") ?? OPEN,
    fields: Object.fromEntries(FIELDS.map((name) => [name, line(name) ?? ""])),
    rounds: [],
    notes: [],
  };
  card.budget = Number(/轮数上限\s*(\d+)/.exec(card.fields["预算"])?.[1] ?? DEFAULT_BUDGET);
  const rows = text.split("\n");
  const start = rows.findIndex((row) => /^\| 轮次 \|/.test(row));
  if (start >= 0) {
    for (const [offset, row] of rows.slice(start + 2).entries()) {
      if (!row.startsWith("|")) {
        // what follows the table: the direction gates and the revisions, as blockquotes
        card.notes = rows.slice(start + 2 + offset).filter((note) => note.startsWith(">"));
        break;
      }
      const cells = row.split("|").slice(1, -1).map((part) => part.trim());
      const gate = cells[6] ?? "";
      card.rounds.push({ n: Number(cells[0]), layer: cells[1], criterion: cells[2], before: cells[3], after: cells[4], changed: cells[5], gate, verdict: cells[7], ended: /· (\d{4}-\d{2}-\d{2}T[\d:.]+Z)$/.exec(gate)?.[1] ?? null });
    }
  }
  // a criterion the register may change: one a revision named with the user's confirmation
  card.released = new Set([...card.notes.join("\n").matchAll(/判据变更：([^（]+)（用户已确认）/g)].flatMap((found) => found[1].split(/[，,]\s*/)).map((id) => id.trim()).filter(Boolean));
  return card;
}

// where the cards of a project are
export const cardsDir = (project) => join(resolve(project), "specs");
export const cardPath = (project, slug) => join(cardsDir(project), slug, "card.md");

// the slugs of the cards a project has
export function findCards(project) {
  const dir = cardsDir(project);
  if (!existsSync(dir)) return [];
  return readdirSync(dir, { withFileTypes: true }).filter((entry) => entry.isDirectory() && existsSync(join(dir, entry.name, "card.md"))).map((entry) => entry.name).sort();
}

export function readCard(project, slug) {
  const path = cardPath(project, slug);
  if (!existsSync(path)) return null;
  const text = readFileSync(path, "utf8");
  return { slug, path, text, card: parseCard(text) };
}

// the one open card of a project: what the round commands and the hooks work on
export function openCard(project, slug = null) {
  const cards = (slug ? [slug] : findCards(project)).map((name) => readCard(project, name)).filter((held) => held && held.card.status === OPEN);
  if (cards.length > 1) throw new Error(`more than one card is open (${cards.map((held) => held.slug).join(", ")}): name it with --slug`);
  return cards[0] ?? null;
}

// the round table's rows: where the header is and where the last row is
function table(rows) {
  const start = rows.findIndex((row) => /^\| 轮次 \|/.test(row));
  if (start < 0) throw new Error("the card has no round table (## 轮次表)");
  let end = start + 1;
  while (end + 1 < rows.length && rows[end + 1].startsWith("|")) end += 1;
  return { start, end };
}

// the row of round n in the table, written over: a round in progress is the row a command
// ends, so it is never a second row
function writeRow(rows, rounds, n, cells) {
  const { end } = table(rows);
  for (let index = end; index > end - rounds.length && index >= 0; index -= 1) {
    if (rows[index].split("|")[1]?.trim() === String(n)) {
      rows[index] = `| ${cells.map(cell).join(" | ")} |`;
      return;
    }
  }
  throw new Error(`round ${n} has no row in the card's table`);
}

const withField = (text, label, value) => text.replace(new RegExp(`^- ${label}：.*$`, "m"), () => `- ${label}：${value}`);
const withNote = (text, note) => `${text}${text.endsWith("\n") ? "" : "\n"}${note}\n`;

// how the card stands between rounds: the round in progress, the last one that ended, how many
// times the same criterion failed R1 in a row, how many R2 rounds ran, and the budget
export function standing(card) {
  const done = card.rounds.filter((round) => round.verdict !== OPEN);
  const last = done.at(-1) ?? null;
  let r1 = 0;
  if (last?.verdict === "不过") {
    for (const round of done.slice().reverse()) {
      if (round.verdict === "不过" && round.layer === "R1" && round.criterion === last.criterion) r1 += 1;
      else break;
    }
  }
  return {
    progress: card.rounds.find((round) => round.verdict === OPEN) ?? null,
    last,
    r1,
    r2: done.filter((round) => round.layer === "R2").length,
    used: card.rounds.length,
    budget: card.budget,
    exhausted: card.rounds.length >= card.budget,
  };
}

// why a round may not start in a layer, or null: the parameters of §4.4
function refusal(state, layer) {
  if (state.exhausted) return `the budget is spent: ${state.used} rounds of ${state.budget}. Write up what was reached, the evidence and the advice for the next card, and close it (a3dfm spec close)`;
  if (layer === "R1" && state.r1 >= R1_LIMIT && state.r2 >= R2_LIMIT) return `R1 has failed on ${state.last.criterion} ${state.r1} rounds in a row and R2 has run ${state.r2}: this is R3 — a3dfm spec round start --layer R3, then a3dfm spec revise with the evidence; a change of direction is the user's to confirm`;
  if (layer === "R1" && state.r1 >= R1_LIMIT) return `R1 has failed on ${state.last.criterion} ${state.r1} rounds in a row: no fourth patch. Go to R2 (a3dfm spec round start --layer R2): stop patching where the symptom is and diagnose — the criterion itself, a mechanism the engine lacks, or the layer the change sits on`;
  if (layer === "R2" && state.r2 >= R2_LIMIT) return `R2 has run ${state.r2} rounds without converging: this is R3 (a3dfm spec round start --layer R3, then a3dfm spec revise)`;
  if (layer === "R3" && state.r2 < R2_LIMIT) return "R3 comes after R2 has run twice without converging: a3dfm spec round start --layer R2 diagnoses first";
  return null;
}

// what the end of a round says about the next one
function afterRound(state) {
  if (state.exhausted) return `the budget is spent: ${state.used} rounds of ${state.budget}`;
  if (state.last?.verdict === "不过" && state.r1 >= R1_LIMIT) return `${state.last.criterion} has failed ${state.r1} R1 rounds in a row: the next round is R2, not another patch`;
  return null;
}

const save = async (held, text) => {
  await writeFile(held.path, text);
  return { ...held, text, card: parseCard(text) };
};

const must = (held, project) => {
  if (!held) throw new Error(`no spec card is open here (specs/<slug>/card.md under ${resolve(project)}): a change to the engine starts with one — a3dfm spec open <slug>`);
  return held;
};

// what a card has left unsaid before it says enough to work by, or nothing
const unsaid = (held) => {
  const empty = NEEDED.filter((name) => !held.card.fields[name]);
  return empty.length ? `the card ${held.card.slug} does not say enough to work by: ${empty.join(", ")} ${empty.length === 1 ? "is" : "are"} empty (${held.path})` : null;
};

// `spec open`: a card from the template when there is none, refused while it says too little
// to work by, and open from then on
export async function openSpec({ project, slug }) {
  if (!SLUG.test(slug ?? "")) throw new Error("spec open needs a slug: lowercase letters, digits and hyphens");
  if (!readCard(project, slug)) {
    await mkdir(join(cardsDir(project), slug), { recursive: true });
    await writeFile(cardPath(project, slug), template(slug));
    return { code: 1, lines: [`${join("specs", slug, "card.md")} is written from the template. Fill in the fields — the goal, the direction, the layer, the invariants, the clipping pairs, the budget — then open it again`], card: null };
  }
  const held = readCard(project, slug);
  if (held.card.status !== OPEN) throw new Error(`the card ${slug} is ${held.card.status}: a new round of work starts with a new card`);
  const missing = unsaid(held);
  if (missing) throw new Error(missing);
  return { code: 0, lines: [`the card ${slug} is open (version ${held.card.version}, budget ${held.card.budget} rounds, ${held.card.rounds.length} used)`], card: held.card };
}

// `spec round start`: a row in progress, on a card that says enough to work by. The layer is
// held to §4.4, and the answers of the direction gate are kept under the table when they are given
export async function startRound({ project, slug = null, layer = "R1", direction = null }) {
  if (!LAYERS.includes(layer)) throw new Error(`--layer is one of ${LAYERS.join(", ")}, not ${layer}`);
  const held = must(openCard(project, slug), project);
  const missing = unsaid(held);
  if (missing) throw new Error(`${missing}: fill in the fields, then a3dfm spec open ${held.card.slug}`);
  const state = standing(held.card);
  if (state.progress) throw new Error(`round ${state.progress.n} (${state.progress.layer}) is still open: end it with a3dfm spec round end --gate pass|fail`);
  const refused = refusal(state, layer);
  if (refused) return { code: 1, lines: [refused], card: held.card };
  const rows = held.text.split("\n");
  const n = held.card.rounds.length + 1;
  rows.splice(table(rows).end + 1, 0, `| ${n} | ${layer} | | | | | | ${OPEN} |`);
  const saved = await save(held, direction ? withNote(rows.join("\n"), `> 第 ${n} 轮 · 方向闸：${oneLine(direction)}`) : rows.join("\n"));
  const lines = [`round ${n} starts (${layer}); end it with a3dfm spec round end --gate pass --receipt <file>, or --gate fail --worst <criterion>`];
  if (layer === "R3") lines.push("an R3 round is a revision: a3dfm spec revise --reason … ends it");
  if (saved.card.budget - n === 1) lines.push("one round is left in the budget");
  return { code: 0, lines, card: saved.card };
}

// `spec round end`: the row in progress is written, with the moment it ended. A pass carries a
// receipt of `a3dfm criteria receipt` with no failure in it — the file it wrote, or over MCP
// the receipt itself as it came back
export async function endRound({ project, slug = null, gate, receipt = null, worst = null, changed = null, before = null, after = null, summary = null }) {
  const held = must(openCard(project, slug), project);
  const progress = standing(held.card).progress;
  if (!progress) throw new Error("no round is open: a3dfm spec round start [--layer R1|R2|R3]");
  if (progress.layer === "R3") throw new Error(`round ${progress.n} is R3, a revision: it ends with a3dfm spec revise --reason …`);
  if (!["pass", "fail"].includes(gate)) throw new Error("round end needs --gate pass or --gate fail");
  const at = new Date().toISOString();
  let verdict;
  let door;
  if (gate === "pass") {
    if (!receipt) throw new Error("a pass carries its evidence: --receipt <file>, what a3dfm criteria receipt wrote");
    let read = receipt;
    let name = "the receipt";
    if (typeof receipt !== "object" || receipt === null) {
      const file = resolve(String(receipt));
      name = receipt;
      try {
        read = JSON.parse(await readFile(file, "utf8"));
      } catch (error) {
        throw new Error(`cannot read the receipt ${receipt}: ${error.message}`);
      }
      name = relative(resolve(project), file);
    }
    if (read?.kit !== "a3dfm-criteria" || typeof read.summary?.fail !== "number") throw new Error(`${name} is not what a3dfm criteria receipt wrote`);
    if (read.summary.fail > 0) throw new Error(`${name} has ${read.summary.fail} failing ${read.summary.fail === 1 ? "criterion" : "criteria"}: that is --gate fail, not a pass`);
    const pending = read.summary["needs-browser"] ?? 0;
    verdict = "过";
    door = `回执 ${name}${pending ? `；${pending} 条需浏览器，未判` : ""} · ${at}`;
  } else {
    if (!worst) throw new Error("a fail names its worst criterion: --worst <id>, the one the next round goes for");
    verdict = "不过";
    door = `${summary ? `${oneLine(summary)} · ` : ""}${at}`;
  }
  const rows = held.text.split("\n");
  writeRow(rows, held.card.rounds, progress.n, [progress.n, progress.layer, worst, before, after, changed, door, verdict]);
  const saved = await save(held, rows.join("\n"));
  const lines = [`round ${progress.n} (${progress.layer}) ends: ${verdict}${verdict === "过" ? ` — ${door}` : ""}`];
  const next = afterRound(standing(saved.card));
  if (next) lines.push(next);
  if (verdict === "过") lines.push("the exit of a round is a green tree and its commit: commit now, before anything under packages/ changes again");
  return { code: 0, lines, card: saved.card };
}

// `spec revise`: the version goes up and the reason is kept under the table. A criterion that
// is retired, relaxed or rebaselined is named here with the user's confirmation, and that is
// what the hooks look for. In an R3 round, this ends the round
export async function reviseSpec({ project, slug = null, reason, criteria = null, confirmedByUser = false }) {
  const held = must(openCard(project, slug), project);
  if (!reason) throw new Error("spec revise needs --reason: why the card changes");
  const ids = criteria ? String(criteria).split(/[，,]\s*/).map((id) => id.trim()).filter(Boolean) : [];
  if (ids.length && !confirmedByUser) throw new Error("a criterion is retired, relaxed or rebaselined only with the user's confirmation: say so with --confirmed-by-user once you have it");
  const released = ids.length ? `；判据变更：${ids.join(", ")}（用户已确认）` : "";
  const progress = standing(held.card).progress;
  if (progress && progress.layer !== "R3") throw new Error(`round ${progress.n} is ${progress.layer}: finish it (a3dfm spec round end), or revise between rounds`);
  const version = held.card.version + 1;
  let text = withNote(held.text.replace(/^- 规范卡：(\S+)，版本 \d+$/m, `- 规范卡：${held.card.slug}，版本 ${version}`), `> 修订：版本 ${version}（${today()}）：${oneLine(reason)}${released}`);
  if (progress) {
    const rows = text.split("\n");
    writeRow(rows, held.card.rounds, progress.n, [progress.n, "R3", ids.join(", "), `版本 ${held.card.version}`, `版本 ${version}`, reason, `修订 · ${new Date().toISOString()}`, "过"]);
    text = rows.join("\n");
  }
  const saved = await save(held, text);
  const lines = [`the card ${held.card.slug} is version ${version}${released ? `; the register may now change ${ids.join(", ")}` : ""}`];
  if (progress) lines.push(`round ${progress.n} (R3) ends: 过 — back to R1`);
  return { code: 0, lines, card: saved.card };
}

// `spec close`: no round in progress, and the card says it is closed
export async function closeSpec({ project, slug = null, summary = null }) {
  const held = must(openCard(project, slug), project);
  const state = standing(held.card);
  if (state.progress) throw new Error(`round ${state.progress.n} is still open: end it first`);
  const saved = await save(held, withNote(withField(held.text, "状态", CLOSED), summary ? `> 关闭（${today()}）：${oneLine(summary)}` : `> 关闭（${today()}）`));
  return { code: 0, lines: [`the card ${held.card.slug} is closed: ${state.used} round${state.used === 1 ? "" : "s"}, version ${saved.card.version}`], card: saved.card };
}

// `spec status`: the card as it stands — the open one, the one named, or the only one
export function specStatus({ project, slug = null }) {
  const slugs = findCards(project);
  const held = openCard(project, slug) ?? (slug ? readCard(project, slug) : null) ?? (slugs.length === 1 ? readCard(project, slugs[0]) : null);
  if (!held) return { code: slug ? 1 : 0, lines: [slugs.length ? `no card is open; the cards here: ${slugs.join(", ")}` : "no spec card here (specs/<slug>/card.md): a change to the engine starts with a3dfm spec open <slug>"], card: null };
  const { card } = held;
  const state = standing(card);
  const lines = [`the card ${card.slug}, version ${card.version}, ${card.status}; ${state.used} of ${card.budget} rounds used`];
  for (const name of NEEDED) lines.push(`  ${name}：${card.fields[name] || "—"}`);
  if (card.released.size) lines.push(`  判据可改（用户已确认）：${[...card.released].join(", ")}`);
  for (const round of card.rounds) lines.push(`  round ${round.n} ${round.layer} ${round.verdict}${round.criterion ? ` (${round.criterion})` : ""}${round.gate ? ` — ${round.gate}` : ""}`);
  if (state.progress) lines.push(`round ${state.progress.n} (${state.progress.layer}) is open`);
  else if (afterRound(state)) lines.push(`next: ${afterRound(state)}`);
  return { code: 0, lines, card };
}
