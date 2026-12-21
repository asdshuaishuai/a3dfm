// The plugin's hooks (hooks.json): the points of enforcement of the plugin's flow
// (docs/baselines-and-repair-workflow.md §4.1), run by a plugin client at the boundaries of an
// agent's loop. It is `a3dfm hook`, one process per event: the event is one JSON object on
// stdin — `hook_event_name`, `session_id`, `cwd`, and for a tool call `tool_use_id`,
// `tool_name`, `tool_input`, the portable `tool_profile` and, after the call, `tool_result` —
// and the answer on stdout is nothing (no opinion) or exactly what the event allows.
//
//   PreToolUse, file.modify:  a change under packages/ with no spec card open is denied; a
//                             change to the criteria register with no revision that released
//                             a criterion is denied; so is switching the hooks off while a
//                             card is open
//   PreToolUse, shell:        `git commit` while the open card's round is not a pass with a
//                             receipt — or while a governed file changed after that pass — is
//                             denied
//   PostToolUse, file.modify: a change that completed under a governed path is remembered
//                             under PLUGIN_DATA: the one thing the card cannot say
//
// The portable profile says what a call is; a client that sends none is read by the native
// fields its tools share (`tool_input.file_path` on a tool named like an edit,
// `tool_input.command` on a tool named like a shell), and a call that cannot be read gets no
// opinion. An event that cannot be parsed is no opinion too: a failed invocation would be the
// client's to report, and it would say less than silence. A client that runs no hooks enforces
// none of this, and the skill says so rather than pretending. A change made through a shell
// command is not seen by the file gate, and a commit made by another tool is not seen by the
// commit gate: both are said in the skill.
//
// `--format claude` is for hooks/hooks.json, the other family: no JSON there — a denial is its
// reason on stderr and exit code 2, and no opinion is silence and exit code 0.
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { dirname, isAbsolute, join, relative, resolve } from "node:path";

import { openCard, standing } from "./spec.mjs";

// the engine's own sources, the criteria register, and the switch that turns the hooks off:
// the last is a person's to throw, so an agent with a card open may not
const REGISTER = ["plugin/lib/criteria/registry.mjs", "plugin/lib/criteria/cost-budget.json"];
export const OFF = join("specs", ".hooks-off");
const under = (file, root) => file === root || file.startsWith(`${root}/`);
// what a change to is a change to the engine
const governed = (file) => under(file, "packages") || REGISTER.includes(file);

export const hooksOff = (project) => existsSync(join(resolve(project), OFF));
// `a3dfm hooks off|on`: the switch is a file in the project, visible and reviewable
export function setHooks(project, off) {
  const file = join(resolve(project), OFF);
  if (!off) {
    const was = existsSync(file);
    rmSync(file, { force: true });
    return was;
  }
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, "the a3dfm hooks are off for this project: delete this file to switch them on again\n");
  return true;
}

const isEngine = (project) => existsSync(join(project, "packages", "core")) && existsSync(join(project, "packages", "wasm"));

// what a call is, from its portable profile or its native fields: the files it changes, or the
// command it gives a shell
export function viewOf(event) {
  const profile = event?.tool_profile;
  if (profile?.name === "file.modify" && Array.isArray(profile.input?.operations)) {
    const paths = profile.input.operations.flatMap((op) => (typeof op?.path === "string" ? [op.path] : typeof op?.from === "string" && typeof op?.to === "string" ? [op.from, op.to] : []));
    return { kind: "files", paths };
  }
  if (profile?.name === "shell" && typeof profile.input?.command === "string") return { kind: "shell", command: profile.input.command };
  const input = event?.tool_input;
  const name = String(event?.tool_name ?? "");
  if (!input || typeof input !== "object" || Array.isArray(input)) return null;
  if (/write|edit|patch|create|update|notebook|apply/i.test(name)) {
    const paths = ["file_path", "path", "notebook_path"].map((key) => input[key]).filter((path) => typeof path === "string");
    if (paths.length) return { kind: "files", paths };
  }
  if (/bash|shell|zsh|terminal|powershell|\bcmd\b|exec|command/i.test(name) && typeof input.command === "string") return { kind: "shell", command: input.command };
  return null;
}

// whether a completed change went through: the profile's result, or the absence of an error in
// the native result
export function succeeded(event) {
  const result = event?.tool_profile?.result;
  if (result !== undefined) return typeof result?.error !== "string";
  const native = event?.tool_result ?? event?.tool_response;
  return !(native && typeof native === "object" && (native.isError === true || typeof native.error === "string"));
}

// the governed files changed since the last pass, per project: kept under PLUGIN_DATA, when a
// plugin client gave one — without it the commit gate sees the card alone
const memoryFile = () => (process.env.PLUGIN_DATA ? join(process.env.PLUGIN_DATA, "a3dfm", "edits.json") : null);
function memory() {
  const file = memoryFile();
  if (!file || !existsSync(file)) return {};
  try {
    return JSON.parse(readFileSync(file, "utf8"));
  } catch {
    return {};
  }
}
function remember(project, files) {
  const file = memoryFile();
  if (!file) return;
  try {
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(file, JSON.stringify({ ...memory(), [project]: { at: new Date().toISOString(), files } }, null, 1));
  } catch {
    // a memory that cannot be written is a gate that sees a little less
  }
}

const commit = (command) => /\bgit\b[^|;&\n]*\bcommit\b/.test(command) && !/--dry-run\b|\s-n\b/.test(command);
const switchesOff = (command) => /\ba3dfm\b[^|;&\n]*\bhooks\s+off\b/.test(command);

// one event: what it is allowed to answer — a denial with its reason — or null for no opinion
export function decide(event) {
  const project = resolve(String(event?.cwd ?? process.cwd()));
  if (hooksOff(project)) return null;
  const name = event?.hook_event_name;
  const viewed = viewOf(event);
  if (!viewed) return null;
  let card = null;
  try {
    card = openCard(project);
  } catch {
    // more than one card open: `a3dfm spec status` says so, and the gates stay shut
    card = { card: null, ambiguous: true };
  }
  const held = card?.card ? card : null;
  if (name === "PreToolUse" && viewed.kind === "files") {
    const files = viewed.paths.map((path) => relative(project, isAbsolute(path) ? path : join(project, path)));
    if (held && files.includes(OFF)) return { deny: "the hooks stay on while a spec card is open: specs/.hooks-off is a person's to write, not the agent's" };
    if (isEngine(project) && !held && files.some((file) => under(file, "packages"))) {
      return { deny: "packages/ is the engine's, and no spec card is open: a change to it starts with one. a3dfm spec open <slug> writes specs/<slug>/card.md — say the goal, the direction, the layer, the invariants, the clipping pairs and the budget, open it again, then a3dfm spec round start" };
    }
    const register = files.filter((file) => REGISTER.includes(file));
    if (register.length && !held?.card.released.size) {
      return { deny: `the criteria register only grows: ${register.join(", ")} changes under an open spec card, in a revision that names the criteria with the user's confirmation (a3dfm spec revise --reason … --criteria <ids> --confirmed-by-user)` };
    }
    return null;
  }
  if (name === "PreToolUse" && viewed.kind === "shell") {
    if (held && switchesOff(viewed.command)) return { deny: "the hooks stay on while a spec card is open: switching them off is a person's to do (specs/.hooks-off)" };
    if (!commit(viewed.command) || !held) return null;
    const state = standing(held.card);
    if (state.progress) return { deny: `round ${state.progress.n} (${state.progress.layer}) of the card ${held.card.slug} is open and its gate has not run: end it — a3dfm spec round end --gate pass --receipt <file>, which a3dfm criteria receipt writes — before committing` };
    if (state.last?.verdict !== "过") return { deny: `the card ${held.card.slug} has no round that passed its gate: a round ends green before its commit (a3dfm spec round start, the change, the gate, a3dfm spec round end --gate pass --receipt …)` };
    const since = memory()[project];
    if (since?.at && state.last.ended && since.at > state.last.ended) return { deny: `${since.files.join(", ")} changed after round ${state.last.n} passed: that change is a round of its own — a3dfm spec round start, the gate, a3dfm spec round end --gate pass — before the commit` };
    return null;
  }
  if (name === "PostToolUse" && viewed.kind === "files" && succeeded(event)) {
    const files = viewed.paths.map((path) => relative(project, isAbsolute(path) ? path : join(project, path))).filter(governed);
    if (files.length) remember(project, files);
  }
  return null;
}

// `a3dfm hook`: the event on stdin, the decision on stdout
export async function hookMain(options, read = readStdin) {
  let verdict = null;
  try {
    const event = JSON.parse(await read());
    verdict = event && typeof event === "object" ? decide(event) : null;
  } catch {
    verdict = null;
  }
  if (options.format === "claude") {
    if (verdict) console.error(verdict.deny);
    return verdict ? 2 : 0;
  }
  if (verdict) process.stdout.write(`${JSON.stringify({ decision: "deny", reason: verdict.deny })}\n`);
  return 0;
}

function readStdin() {
  return new Promise((done, reject) => {
    let text = "";
    process.stdin.setEncoding("utf8");
    process.stdin.on("data", (chunk) => { text += chunk; });
    process.stdin.on("end", () => done(text));
    process.stdin.on("error", reject);
  });
}
