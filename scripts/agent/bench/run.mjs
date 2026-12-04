// One run: a task, a surface and a model, from the system prompt to the verdict.
// The model is any `complete({ messages, tools })` that answers { message,
// usage, ms }: the OpenAI-compatible adapter, or a scripted fake in the tests.
import { apiTools } from "./surfaces.mjs";

const FINISH = "The scene is judged on the engine's final state, at the ticks named. Anything left in an open revision is not part of it. When the scene is done, reply with a short summary and no tool call.";

export async function runTask({ surface, task, complete, maxRounds = 24, model = "scripted" }) {
  const started = performance.now();
  const session = await surface.open();
  const engine = await session.engine;
  const messages = [{ role: "system", content: `${await session.system(engine)}\n\n## Task\n\n${task.spec}\n\n${FINISH}` }];
  const tools = apiTools(session.tools);
  const count = { rounds: 0, calls: 0, refused: 0, prompt: 0, completion: 0, cached: 0, outputChars: 0, modelMs: 0 };
  let failure = null;
  let finished = false;
  while (count.rounds < maxRounds) {
    let reply;
    try {
      reply = await complete({ messages, tools });
    } catch (error) {
      failure = `model: ${error.message}`;
      break;
    }
    count.rounds += 1;
    count.prompt += reply.usage.prompt_tokens ?? 0;
    count.completion += reply.usage.completion_tokens ?? 0;
    count.cached += reply.usage.prompt_tokens_details?.cached_tokens ?? reply.usage.prompt_cache_hit_tokens ?? 0;
    count.modelMs += reply.ms ?? 0;
    // the assistant's message goes back the way it came: some endpoints want
    // their own extra fields (a reasoning trace) echoed during tool calls
    messages.push({ ...reply.message, role: "assistant" });
    if (!reply.message.tool_calls?.length) {
      finished = true;
      break;
    }
    for (const call of reply.message.tool_calls) {
      count.calls += 1;
      let outcome;
      try {
        outcome = await session.execute(call.function?.name, JSON.parse(call.function?.arguments ?? "{}"));
      } catch (error) {
        outcome = { text: `error: ${error.message}`, isError: true };
      }
      if (outcome.isError) count.refused += 1;
      count.outputChars += outcome.text.length;
      messages.push({ role: "tool", tool_call_id: call.id, content: outcome.text });
    }
  }
  if (!failure && !finished) failure = `stopped after ${maxRounds} rounds without a final answer`;
  let verdict;
  if (failure) verdict = { passed: false, checks: [{ name: "run", ok: false, detail: failure }] };
  else if (engine.observeActive().staged) verdict = { passed: false, checks: [{ name: "published", ok: false, detail: "a revision is still open (tx commit never came), so nothing was delivered" }] };
  else verdict = task.judge(engine);
  return { model, surface: surface.name, task: task.id, group: task.group, ...verdict, ...count, ms: Math.round(performance.now() - started), messages };
}
