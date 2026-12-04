// What a set of runs says: pass rates per model and per task, the rounds and
// tokens each cost, the checks that failed most. One JSON record for the file
// and one Markdown table for the pull request.

const median = (values) => {
  const sorted = values.filter((value) => Number.isFinite(value)).sort((left, right) => left - right);
  if (!sorted.length) return null;
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
};
const mean = (values) => (values.length ? values.reduce((sum, value) => sum + value, 0) / values.length : null);
const round = (value, digits = 1) => (value === null || value === undefined ? null : Number(value.toFixed(digits)));

export function summarise(runs, { tasks, prices = {} } = {}) {
  const keyOf = (run) => `${run.model}|${run.surface}`;
  const groups = new Map();
  for (const run of runs) groups.set(keyOf(run), [...(groups.get(keyOf(run)) ?? []), run]);
  const models = [...groups].map(([key, list]) => {
    const [model, surface] = key.split("|");
    const price = prices[`${model}|${surface}`] ?? prices[model];
    const tokens = list.map((run) => run.prompt + run.completion);
    const byTask = Object.fromEntries(tasks.map((task) => {
      const own = list.filter((run) => run.task === task.id);
      return [task.id, own.length ? { passed: own.filter((run) => run.passed).length, runs: own.length } : null];
    }));
    return {
      model,
      surface,
      runs: list.length,
      tasks: tasks.filter((task) => byTask[task.id]?.passed > 0).length,
      attempted: tasks.filter((task) => byTask[task.id]).length,
      passAt1: round(list.filter((run) => run.passed).length / list.length, 3),
      // a task counts when any of its runs passed
      passAtK: round(tasks.filter((task) => byTask[task.id]?.passed > 0).length / tasks.filter((task) => byTask[task.id]).length, 3),
      byTask,
      roundsMedian: median(list.map((run) => run.rounds)),
      callsMean: round(mean(list.map((run) => run.calls))),
      refusedMean: round(mean(list.map((run) => run.refused)), 2),
      tokensMean: round(mean(tokens)),
      promptMean: round(mean(list.map((run) => run.prompt))),
      completionMean: round(mean(list.map((run) => run.completion))),
      cachedMean: round(mean(list.map((run) => run.cached))),
      secondsMean: round(mean(list.map((run) => run.ms / 1000))),
      cost: price ? round(list.reduce((sum, run) => sum + (run.prompt * price[0] + run.completion * price[1]) / 1e6, 0), 4) : null,
    };
  });
  const perTask = tasks.map((task) => {
    const own = runs.filter((run) => run.task === task.id);
    const failed = new Map();
    for (const run of own) for (const check of run.checks) if (!check.ok) failed.set(check.name, (failed.get(check.name) ?? 0) + 1);
    return {
      task: task.id,
      group: task.group,
      title: task.title,
      runs: own.length,
      passed: own.filter((run) => run.passed).length,
      roundsMedian: median(own.map((run) => run.rounds)),
      tokensMean: round(mean(own.map((run) => run.prompt + run.completion))),
      // the checks that failed, the most often first
      failed: [...failed].sort((left, right) => right[1] - left[1]).map(([name, times]) => `${name} (${times})`),
    };
  });
  return { runs: runs.length, models, tasks: perTask };
}

const cell = (entry) => {
  if (!entry) return "-";
  if (entry.passed === entry.runs) return "✓";
  return entry.passed ? `${entry.passed}/${entry.runs}` : "✗";
};
const count = (value) => (value === null || value === undefined ? "-" : value);

export function markdown(report) {
  const ids = report.tasks.map((task) => task.task);
  const lines = [
    `# Agent behaviour benchmark: ${report.runs} runs`,
    "",
    `| model | surface | ${ids.join(" | ")} | tasks | pass@1 | any@k | rounds | calls | tokens | s | cost |`,
    `|---|---|${ids.map(() => "---").join("|")}|---|---|---|---|---|---|---|---|`,
  ];
  for (const model of report.models) {
    const tokens = model.tokensMean === null ? "-" : model.tokensMean >= 1000 ? `${(model.tokensMean / 1000).toFixed(1)}k` : model.tokensMean;
    lines.push(`| ${model.model} | ${model.surface} | ${ids.map((id) => cell(model.byTask[id])).join(" | ")} | ${model.tasks}/${model.attempted} | ${count(model.passAt1)} | ${count(model.passAtK)} | ${count(model.roundsMedian)} | ${count(model.callsMean)} | ${tokens} | ${count(model.secondsMean)} | ${model.cost === null ? "-" : `$${model.cost}`} |`);
  }
  lines.push("", "Tasks: a task counts when a run passes it; `any@k` when any of the k runs does. Rounds: the median turns of the model per run. Tokens: the mean of prompt plus completion per run as the endpoint reports them. Cost needs prices in the configuration file.", "", "| task | title | passed | rounds | tokens | checks that failed |", "|---|---|---|---|---|---|");
  for (const task of report.tasks) {
    lines.push(`| ${task.task} | ${task.title} | ${task.runs ? `${task.passed}/${task.runs}` : "-"} | ${count(task.roundsMedian)} | ${count(task.tokensMean)} | ${task.failed.join("; ") || ""} |`);
  }
  return `${lines.join("\n")}\n`;
}
