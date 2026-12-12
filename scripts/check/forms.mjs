// Image acceptance for the form templates: render a four-quarter contact sheet
// per reference asset in the demo page and keep the PNG. Each frame must be in
// view with a positive coverage and no error finding; the script exits 1 when a
// form fails and 2 when the browser or demo server is unusable.
//
//   node scripts/check/forms.mjs [--out tmp/forms] [--ticks 0,30,60,90]
//                                [--backend webgl2|webgpu]
//
// Needs CDP_URL (default http://127.0.0.1:9333) and DEMO_URL (default
// http://127.0.0.1:4173/), like scripts/check/gpu.mjs and agent.mjs sheet.
import { mkdir, writeFile } from "node:fs/promises";
import { resolve } from "node:path";

import { renderSheet, sceneSource } from "../agent/lib.mjs";

const FORMS = [
  ["mechanical", "scripts/agent/scenes/forms/mechanical.mjs"],
  ["axial", "scripts/agent/scenes/forms/axial.mjs"],
  ["multi-leg", "scripts/agent/scenes/forms/multileg.mjs"],
  ["humanoid", "scripts/agent/scenes/forms/humanoid.mjs"],
  ["winged", "scripts/agent/scenes/forms/winged.mjs"],
  ["mixed-limbs", "scripts/agent/scenes/forms/mixedlimbs.mjs"],
  ["plant", "scripts/agent/scenes/forms/plant.mjs"],
];

function argument(name, fallback) {
  const index = process.argv.indexOf(`--${name}`);
  return index < 0 ? fallback : process.argv[index + 1];
}

const out = resolve(argument("out", "tmp/forms"));
const ticks = argument("ticks", "0,30,60,90").split(",").map((value) => Number(value));
const backend = argument("backend", "webgl2");

if (ticks.some((tick) => !Number.isInteger(tick) || tick < 0)) {
  console.error("forms: --ticks takes non-negative integers");
  process.exit(1);
}

await mkdir(out, { recursive: true });
let failed = false;
for (const [name, path] of FORMS) {
  let frame;
  try {
    frame = await renderSheet({
      source: await sceneSource(path),
      steps: [],
      ticks,
      backend,
      width: 768,
      height: 480,
      columns: ticks.length,
      grid: false,
    });
  } catch (error) {
    console.error(`forms: ${name}: ${error.message}`);
    process.exit(2);
  }
  const errors = frame.frames.flatMap((entry) => entry.lint.findings.filter((finding) => finding.severity === "error").map((finding) => `${entry.tick}:${finding.code} ${finding.message}`));
  const gpu = frame.gpuErrors ?? [];
  const off = frame.frames.filter((entry) => entry.lint.inView === 0 || entry.lint.coverage <= 0);
  const ok = frame.frames.length === ticks.length && errors.length === 0 && gpu.length === 0 && off.length === 0;
  failed ||= !ok;
  await writeFile(resolve(out, `${name}.png`), Buffer.from(frame.png.split(",")[1], "base64"));
  const summary = frame.frames.map((entry) => `tick ${entry.tick}: ${entry.lint.entities} entities, ${entry.lint.inView} in view, ${(100 * entry.lint.coverage).toFixed(1)}%`).join("; ");
  console.log(`  ${name.padEnd(11)} ${ok ? "pass" : "FAIL"}  ${summary}${errors.length ? ` errors ${errors.join(" | ")}` : ""}${gpu.length ? ` gpu ${gpu.join(" | ")}` : ""}`);
}
console.log(`forms: ${failed ? "failed" : "passed"} (${FORMS.length} assets, ${ticks.length} frames each, ${backend}, ${out})`);
process.exit(failed ? 1 : 0);
