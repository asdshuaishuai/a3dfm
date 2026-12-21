// What a frame and a new tick of every showcase chapter cost, read without a browser: the
// cost model's estimate of the frame on the GPU it was calibrated on (from the plan and the
// page's final tier alone), and the time a new tick takes to plan, by the measure of a fixed
// load planned in the same process, in blocks beside the chapter's own tries. The budgets
// they are held to are in
// plugin/lib/criteria/cost-budget.json: `--record` writes them from this machine, and
// without it every chapter is read against them: a frame over a tenth over what was recorded
// of it fails, and a plan over a quarter.
//
// usage: node scripts/check/cost_budget.mjs [--record] [--ticks 240]
// exit codes: 0 every chapter inside its budgets, 1 one over them, 2 the builds cannot be read

import { readFile, writeFile } from "node:fs/promises";
import { pathToFileURL } from "node:url";
import { DEFAULT_TARGET } from "../../plugin/lib/engine.mjs";

export const ROOT = new URL("../../", import.meta.url);
export const BUDGETS = new URL("plugin/lib/criteria/cost-budget.json", ROOT);
export const BACKENDS = ["webgl2", "webgpu"];
// a record is the median of this many readings, taken one after another past a first pass that
// warms the code up and is not used: a reading is one pass over the chapters, and with nine
// programs rasterising beside it three chapters of one pass read a sixth over what they read
// in five others of one build
const RECORDINGS = 5;

// a chapter's frame may cost a tenth over what was recorded of it, and a new tick's plan a
// quarter. The frame's share is a deterministic number, the model's estimate from the plan.
// A plan's share is a reading in tens of microseconds, made on whatever the machine is doing
// at the time: `npm test` runs its files in parallel, so the machine is never idle while it
// is read. The quarter was set when the ratio of a chapter's plan to the load moved by a
// tenth at the widest between processes of one build with nine programs rasterising in
// software beside it (by a fifth on the measures before that: see chapterCosts). As the two
// are read now it moved by a twentieth over six processes in that state, and three chapters
// read in one of two regimes a sixth apart from one process to the next; the record was taken
// with those nine rasterising and no reading on a quiet machine has been set against it, so
// the quarter stays until one has. The frame's tenth holds; a plan's does not
export const TOLERANCE = 1.1;
export const PLAN_TOLERANCE = 1.25;
// the tier the budgets are read at
export const TIER = "final";
// the engine build they are read on: the Node tests are run once on each, and a plan that
// re-parses its meshes every tick costs two to three times its loads on the build without
// WasmGC, so what a plan costs is recorded for each build (`ENGINE_TARGET` names one)
export const ENGINE = process.env.ENGINE_TARGET ?? DEFAULT_TARGET;

// the engine build, the page bundle and the engine's bytes
export async function loadCostTools(root = ROOT) {
  const runtime = await import(pathToFileURL(new URL("_build/js/release/build/packages/runtime/runtime.js", root).pathname).href);
  const page = await import(pathToFileURL(new URL("_build/js/release/build/demo/src/src.js", root).pathname).href);
  const { engineBytes } = await import(pathToFileURL(new URL("plugin/lib/engine.mjs", root).pathname).href);
  return { runtime, page, bytes: await engineBytes() };
}

// the page's tier as the cost model reads it: the tier's statement and the chapter's own
// probe stride
export function chapterTier(meta, page, name = TIER) {
  return { ...page.quality_tier_config(name), sceneIndirectStride: meta.indirectStride ?? 1 };
}

// the frame a chapter is shown at: the verification size under the chapter's own scale
export function frameSizeFor(meta) {
  const scale = meta.frameScale ?? 1;
  return [Math.max(64, Math.round(768 * scale / 4) * 4), Math.max(64, Math.round(480 * scale / 4) * 4)];
}

// the fixed load a plan's time is measured against: the reference scene (a floor, twelve
// orbs and three bodies, as gpu.mjs cost builds it), planned tick after tick
function referenceScene(engine) {
  engine.reset(9);
  engine.spawn({ shape: "cube", position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a });
  for (let index = 0; index < 12; index += 1) {
    const angle = index * Math.PI * 2 / 12;
    engine.spawn({ shape: "orb", position: [Math.cos(angle) * 3.5, 0.5, Math.sin(angle) * 3.5], scale: [0.5, 0.5, 0.5], color: 0x55ddff });
  }
  engine.spawn({ shape: "cube", position: [0, 1.4, 0], scale: [1.2, 1.2, 1.2], color: 0xffa94d });
  engine.spawn({ shape: "orb", position: [-2, 1.5, 1], scale: [0.7, 0.7, 0.7], color: 0xff6f91 });
  engine.spawn({ shape: "cube", position: [2, 1.8, -1], scale: [0.65, 0.65, 0.65], color: 0x9cf27d });
  engine.camera([8, 6, 10], [0, 0.5, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
}

// the mean of the cleanest quarter of some tries: what one costs when nothing else came
// between it and the clock, read over enough tries that one lucky one does not decide it
function cleanest(tries) {
  const sorted = [...tries].sort((a, b) => a - b);
  const count = Math.max(1, Math.floor(sorted.length / 4));
  return sorted.slice(0, count).reduce((sum, value) => sum + value, 0) / count;
}

// a pair of tries is cut to one length, about half a millisecond: a block of the load's ticks
// and a block of the chapter's, each read as the mean of its ticks. Both are blocks because a
// single tick planned after another engine's pays a cold start: planned as one tick after a
// tick of the chapter's, the load read 16 to 31 microseconds by which chapter it stood beside
// and moved by a quarter between processes of one build, while as the mean of a block of
// twenty-one ticks or more it read 16 to 17 whatever the chapter; and a plan of twenty-eight
// microseconds read one tick a try went a quarter over its record once in six processes. And
// one length because the chance of a try's being preempted grows with how long it is: with the
// load half a millisecond and a chapter of two-millisecond ticks read four a try, that chapter
// read half again its record in a full test run, the machine then carrying seven test processes
// beside nine rasterising — in the cleanest quarter of its tries every one had been preempted,
// in the load's none. Cut alike, a preemption falls on both sides alike, and what is left of it
// pulls the ratio down (the budget reads looser on a busy machine), never up into a failure —
// for a small scene. A big one reads the other way with the machine's load: in four
// alternating rounds of two builds (GM-10, 2026-12-19) the harbour read 46.7 loads at a load
// of 27 and 39.1 at 25 in one build, 43.4 and 39.5 in the other, while studio, forge, gallery
// and blackhole did not move; and the budgets recorded again that day at a load of 27 read
// the big chapters 5-11% over the record before them on wasm-gc, the two builds within 2% of
// each other. So a record taken with the machine busy is the looser side for a big chapter: it
// cannot fail a quiet reading, where one taken quiet could fail a busy one
const BLOCK_MS = 0.5;
const LOAD_TICKS = 32;
const MOST_TICKS = 4096;

// every chapter shown in the showcase, on a fresh engine each: its frame's statement on both
// backends, and what a new tick of it took to plan read against the load, `ticks` pairs of a
// block of the load and a block of the chapter's ticks of one length, the ratio being that of
// each one's cleanest quarter. A plan is planned in tens of microseconds, and another program's
// work can only make one try slower. But the share a run gets of the machine changes from one
// scheduler slice to the next — on four cores of two threads each, nine programs rasterising
// leave a thread beside a busy one in one slice and beside an idle one in the next — and a
// load read in slices of its own, before and after the chapters, stood in another state than
// they did: with those nine rasterising, the ratio of one chapter to the load read +3%, -4%
// and +9% in three runs of one build, and another chapter's +5%, +6% and +21%. Alternated tick
// by tick, the two stand in the same slices; read by the shortest try they still moved by a
// sixth over sixty pairs and by a ninth over 240, by the cleanest quarter over 240 pairs by 7%
// at the widest in one batch of six processes and by 16% in another, the load being then one
// cold tick; with the load a block's mean, by 10% at the widest; with both blocks, by 5% at the
// widest over six processes at a load of twelve — and by half again in a test run's own load,
// the chapter's block sixteen times the load's, which is why they are cut to one length
export async function chapterCosts(tools, { ticks = 240 } = {}) {
  const { runtime, page, bytes } = tools;
  const load = runtime.create_agent_field(bytes);
  referenceScene(load);
  load.renderAt(0);
  let loadTick = 0;
  const planLoad = () => {
    loadTick += 1;
    load.renderAt(loadTick);
  };
  const chapters = [];
  for (const meta of page.headless_scene_list()) {
    if (meta.hidden) continue;
    const engine = runtime.create_agent_field(bytes);
    engine.transact(() => page.headless_build_scene(engine, meta.id));
    const [width, height] = frameSizeFor(meta);
    engine.frameSize(width, height);
    const plan = engine.renderAt(meta.compareTick);
    const statement = runtime.frame_cost(plan, engine.installManifest(), chapterTier(meta, page));
    // how long a tick of each is, to cut the blocks: the shortest of the chapter's forty, and
    // the shortest mean of eight blocks of the load's
    let step = 0;
    let planShort = Infinity;
    for (let tick = 0; tick < 40; tick += 1) {
      const started = performance.now();
      step += 1;
      engine.renderAt(meta.compareTick + step);
      planShort = Math.min(planShort, performance.now() - started);
    }
    // the load's tick as the shortest of eight blocks: the first block after the chapter's
    // ticks pays a cold start and any block may be preempted, and a tick read at three times
    // its length cut a long chapter's load block to a third of its own
    let loadTickMs = Infinity;
    let started = performance.now();
    for (let block = 0; block < 8; block += 1) {
      started = performance.now();
      for (let tick = 0; tick < LOAD_TICKS; tick += 1) planLoad();
      loadTickMs = Math.min(loadTickMs, (performance.now() - started) / LOAD_TICKS);
    }
    const planTicks = Math.max(1, Math.min(64, Math.round(BLOCK_MS / planShort)));
    const loadTicks = Math.max(LOAD_TICKS, Math.min(MOST_TICKS, Math.ceil((planTicks * planShort) / loadTickMs)));
    const loads = [];
    const plans = [];
    for (let pair = 0; pair < ticks; pair += 1) {
      started = performance.now();
      for (let tick = 0; tick < loadTicks; tick += 1) planLoad();
      loads.push((performance.now() - started) / loadTicks);
      started = performance.now();
      for (let tick = 0; tick < planTicks; tick += 1) {
        step += 1;
        engine.renderAt(meta.compareTick + step);
      }
      plans.push((performance.now() - started) / planTicks);
    }
    chapters.push({
      id: meta.id,
      tick: meta.compareTick,
      size: [width, height],
      model: Object.fromEntries(BACKENDS.map((backend) => [backend, statement[backend].total])),
      planMs: cleanest(plans),
      loadMs: cleanest(loads),
      planTicks,
      loadTicks,
    });
  }
  return { tier: TIER, ticks, chapters, loadMs: Math.min(...chapters.map((chapter) => chapter.loadMs)) };
}

export async function readBudgets(file = BUDGETS) {
  try {
    return JSON.parse(await readFile(file, "utf8"));
  } catch (error) {
    console.error(`cost_budget: cannot read ${file.pathname}: ${error.message}`);
    return null;
  }
}

// the record a fit leaves: the model's version, what each chapter costs by the model and by
// the measure of the load, and the frames measured on the real GPU, kept as they are
// one reading out of several: each chapter's plan at the median of its ratios, the model's
// estimate and the rest being the same in every reading
export function medianReading(readings) {
  const median = (values) => [...values].sort((a, b) => a - b)[values.length >> 1];
  return {
    ...readings[0],
    chapters: readings[0].chapters.map((chapter, index) => {
      const ratio = median(readings.map((reading) => reading.chapters[index].planMs / reading.chapters[index].loadMs));
      return { ...chapter, planMs: ratio * chapter.loadMs };
    }),
  };
}

// every chapter against its budgets, read once; a chapter that is over on its plan alone is
// read once more, and the second reading decides. A plan's ratio is a reading in tens of
// microseconds on a machine that is doing other things, and a busy moment shows in one reading
// where a regression is in every one. The first readings are returned beside, for the output
export async function judgeBudgets(tools, budgets, { ticks = 240 } = {}) {
  // the first pass of a process warms the code up and reads high (a chapter a tenth over its
  // second), on the record's side as on this one: it is taken and not used
  await chapterCosts(tools, { ticks });
  const first = againstBudgets(await chapterCosts(tools, { ticks }), budgets);
  const again = {};
  const uncertain = first.filter((reading) => !reading.ok && !reading.reason && reading.lines.every((line) => line.ok || line.what === "a new tick's plan"));
  if (uncertain.length) {
    for (const reading of againstBudgets(await chapterCosts(tools, { ticks }), budgets)) {
      if (uncertain.some((earlier) => earlier.id === reading.id)) again[reading.id] = reading;
    }
  }
  return { readings: first.map((reading) => again[reading.id] ?? reading), first, again: Object.keys(again) };
}

export function recordBudgets(costs, statement, previous) {
  const chapters = {};
  for (const chapter of costs.chapters) {
    chapters[chapter.id] = {
      tick: chapter.tick,
      size: chapter.size,
      model: { ...chapter.model },
      // a new tick's plan, in loads, for each engine build: the load is planned in the same
      // process, in blocks beside it, so the ratio does not move with the machine's speed, and
      // as little as a reading in microseconds can with the share of it this run gets
      plan: { ...previous?.chapters?.[chapter.id]?.plan, [ENGINE]: chapter.planMs / chapter.loadMs },
      measured: previous?.chapters?.[chapter.id]?.measured ?? {},
    };
  }
  // what the real GPU measured stays as it was, with when and against which reading of the
  // lightest frame: recording the model's estimate again must not drop them (it did once,
  // and the frames' check had nothing to stand a chapter's excess against)
  const kept = {};
  for (const field of ["measuredAt", "reference"]) if (previous?.[field] !== undefined) kept[field] = previous[field];
  return { model: statement.version, tier: costs.tier, about: ABOUT, ...kept, chapters };
}

// every chapter against its budgets: the model's estimate of its frame on both backends and
// its plan in loads, the frame allowed a tenth and the plan a quarter over what was recorded
export function againstBudgets(costs, budgets) {
  const readings = [];
  for (const chapter of costs.chapters) {
    const budget = budgets.chapters?.[chapter.id];
    if (!budget) {
      readings.push({ id: chapter.id, ok: false, reason: "no budget is recorded for it" });
      continue;
    }
    const loads = chapter.planMs / chapter.loadMs;
    const planLoads = budget.plan?.[ENGINE];
    if (!Number.isFinite(planLoads)) {
      readings.push({ id: chapter.id, ok: false, reason: `no plan budget is recorded for the ${ENGINE} build; record them again on it (ENGINE_TARGET=${ENGINE} node scripts/check/cost_budget.mjs --record)` });
      continue;
    }
    const lines = BACKENDS.filter((backend) => Number.isFinite(budget.model?.[backend])).map((backend) => {
      const share = chapter.model[backend] / budget.model[backend];
      return { what: `${backend} frame`, value: chapter.model[backend], recorded: budget.model[backend], share, tolerance: TOLERANCE, ok: share <= TOLERANCE };
    });
    lines.push({ what: "a new tick's plan", value: chapter.planMs, recorded: planLoads * chapter.loadMs, share: loads / planLoads, tolerance: PLAN_TOLERANCE, ok: loads / planLoads <= PLAN_TOLERANCE });
    const ok = lines.every((line) => line.ok);
    readings.push({ id: chapter.id, ok, lines });
  }
  return readings;
}

const ABOUT = "每章的成本预算：`model` 是成本模型（cost.mbt，在标定过的 GPU 上）对该章一帧的估计；`plan` 是该章一个新 tick 的计划耗时以同进程固定负载计的倍数，按引擎构建各一份（`wasm-gc` 与 `wasm`）；`measured` 与 `reference` 是真机上量到的帧与那一会话最轻的帧（证据，参与 TM-12 真机帧的那一半判定）。由 node scripts/check/cost_budget.mjs --record 写入，`ENGINE_TARGET=wasm` 时写回落构建的那一份：帧超过记录值的 1.10 倍、计划耗时超过 1.25 倍，TM-12 即失败。";

const fixed = (value, digits = 2) => `${value >= 0 ? "" : "-"}${Math.abs(value).toFixed(digits)}`;

async function main(argv) {
  const record = argv.includes("--record");
  const ticksAt = argv.indexOf("--ticks");
  const ticks = ticksAt >= 0 ? Number(argv[ticksAt + 1]) : 240;
  if (!Number.isInteger(ticks) || ticks < 1) {
    console.error("usage: node scripts/check/cost_budget.mjs [--record] [--ticks 240]");
    return 2;
  }
  let tools;
  try {
    tools = await loadCostTools();
  } catch (error) {
    console.error(`cost_budget: the builds cannot be read (${error.message}); run npm run build first`);
    return 2;
  }
  const budgets = await readBudgets();
  if (!budgets && !record) return 2;
  const statement = tools.runtime.cost_statement();
  if (record) {
    await chapterCosts(tools, { ticks });
    const readings = [];
    for (let recording = 0; recording < RECORDINGS; recording += 1) readings.push(await chapterCosts(tools, { ticks }));
    const costs = medianReading(readings);
    const next = recordBudgets(costs, statement, budgets ?? {});
    await writeFile(BUDGETS, `${JSON.stringify(next, null, 1)}\n`);
    console.log(`cost_budget: recorded ${next.chapters && Object.keys(next.chapters).length} chapters at the ${costs.tier} tier for the ${ENGINE} build, the median of ${RECORDINGS} readings (a load plans in ${costs.loadMs.toFixed(3)} ms here)`);
    for (const chapter of costs.chapters) console.log(`  ${chapter.id.padEnd(10)} model ${BACKENDS.map((backend) => `${backend} ${fixed(chapter.model[backend])}`).join(", ")} ms, a new tick ${fixed(chapter.planMs, 3)} ms (${fixed(chapter.planMs / chapter.loadMs)} loads; ${readings.map((reading) => fixed(reading.chapters.find((other) => other.id === chapter.id).planMs / reading.chapters.find((other) => other.id === chapter.id).loadMs)).join(", ")})`);
    return 0;
  }
  if (budgets.model !== statement.version) {
    console.error(`cost_budget: the budgets were recorded for model version ${budgets.model} and the build's model is version ${statement.version}; record them again`);
    return 1;
  }
  const { readings, first, again } = await judgeBudgets(tools, budgets, { ticks });
  console.log(`cost_budget: ${readings.length} chapters against their budgets on the ${ENGINE} build (model version ${statement.version}; a new tick's plan read in ${ticks} pairs of blocks)`);
  for (const reading of readings) {
    if (reading.reason) { console.log(`  ${reading.id.padEnd(10)} FAIL ${reading.reason}`); continue; }
    const earlier = again.includes(reading.id) ? `; read again, the first reading was ${first.find((other) => other.id === reading.id).lines.filter((line) => !line.ok).map((line) => `${line.what} ${Math.round((line.share - 1) * 100)}%`).join(", ")} over` : "";
    console.log(`  ${reading.id.padEnd(10)} ${reading.ok ? "ok  " : "FAIL"} ${reading.lines.map((line) => `${line.what} ${fixed(line.value)}${line.share <= line.tolerance ? "" : ` (recorded ${fixed(line.recorded)})`} ${Math.round((line.share - 1) * 100) >= 0 ? "+" : ""}${Math.round((line.share - 1) * 100)}%`).join("; ")}${earlier}`);
  }
  const over = readings.filter((reading) => !reading.ok);
  console.log(over.length ? `cost_budget: over the budget: ${over.map((reading) => reading.id).join(", ")}` : "cost_budget: every chapter is inside its budgets");
  return over.length ? 1 : 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exit(await main(process.argv.slice(2)));
}
