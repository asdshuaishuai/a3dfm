// The judges against what they should say, with no model: every reference
// solution passes and every near miss fails on the check it was written for.
import { SURFACES } from "./surfaces.mjs";
import { TASKS } from "./tasks.mjs";

async function attempt(surface, task, name, script, shouldPass, fails) {
  const session = await surface.open();
  let refused = false;
  await script(async (tool, args) => {
    const outcome = await session.execute(tool, args);
    refused ||= Boolean(outcome.isError);
    return outcome;
  });
  const verdict = task.judge(await session.engine);
  const failed = verdict.checks.filter((check) => !check.ok).map((check) => check.name);
  const ok = shouldPass ? verdict.passed : !verdict.passed && failed.includes(fails);
  return { task: task.id, name, ok, shouldPass, failed, refused };
}

export async function selftest(surface = SURFACES.mcp) {
  const rows = [];
  for (const task of TASKS) {
    rows.push(await attempt(surface, task, "reference", task.script, true));
    for (const negative of task.negatives) rows.push(await attempt(surface, task, negative.name, negative.script, false, negative.fails));
  }
  return { rows, ok: rows.every((row) => row.ok) };
}
