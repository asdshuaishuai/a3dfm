// The model behind a run: any OpenAI-compatible chat-completions endpoint,
// named by an environment variable for the URL and one for the key. Zero
// dependencies: fetch, retries with backoff, nothing else.
//
//   A3DFM_BENCH_URL    the base URL, https://api.openai.com/v1 by default
//   A3DFM_BENCH_KEY    the key sent as a bearer token
//
// A configuration file (--config) names models and may override the URL, the
// key, extra headers, the output limit and the prices per million tokens of
// each one. Its `key` is always the NAME of an environment variable, never the
// key itself, so the file can be shared:
//
//   { "url": "https://api.openai.com/v1", "key": "OPENAI_KEY", "price": [2, 8],
//     "models": { "qwen": { "url": "https://dashscope.aliyuncs.com/compatible-mode/v1", "key": "DASHSCOPE_KEY", "price": [0.4, 1.2], "maxTokens": 8192 } } }

const RETRIES = 4;
const TIMEOUT = 180_000;

// the endpoint of one model: the file's defaults, then the model's own entry,
// then the environment for whatever names a key
export function endpoint(model, config = {}, env = process.env) {
  const own = config.models?.[model] ?? {};
  const merged = { ...config, ...own };
  const keyName = merged.key ?? "A3DFM_BENCH_KEY";
  return {
    model,
    url: merged.url ?? env.A3DFM_BENCH_URL ?? "https://api.openai.com/v1",
    key: env[keyName] ?? "",
    keyName,
    headers: merged.headers ?? {},
    maxTokens: merged.maxTokens,
    body: merged.body ?? {},
    // per million tokens: [input, output]
    price: merged.price,
    timeout: merged.timeout ?? TIMEOUT,
    // the pause before the first retry; the tests make it a millisecond
    pause: merged.pause ?? 1000,
  };
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// one completion with tool calling: { message, usage, ms }. A usage that the
// endpoint does not report is an empty object, never a guess.
export async function chat(config, { messages, tools }) {
  const body = { model: config.model, messages, tools, tool_choice: "auto", temperature: 0, ...(config.maxTokens ? { max_tokens: config.maxTokens } : {}), ...config.body };
  const url = `${config.url.replace(/\/+$/, "")}/chat/completions`;
  for (let attempt = 0; ; attempt += 1) {
    const started = performance.now();
    let response;
    try {
      response = await fetch(url, { method: "POST", headers: { "content-type": "application/json", authorization: `Bearer ${config.key}`, ...config.headers }, body: JSON.stringify(body), signal: AbortSignal.timeout(config.timeout) });
    } catch (error) {
      if (attempt >= RETRIES) throw new Error(`cannot reach ${url}: ${error.message}`);
      await sleep(config.pause * 2 ** attempt);
      continue;
    }
    if (!response.ok) {
      const text = await response.text();
      // a rate limit or a server fault is worth another try; a bad request is not
      if ((response.status === 429 || response.status >= 500) && attempt < RETRIES) {
        await sleep(config.pause * 2 ** attempt);
        continue;
      }
      throw new Error(`HTTP ${response.status} from ${url}: ${text.slice(0, 300)}`);
    }
    const answer = await response.json();
    const message = answer.choices?.[0]?.message;
    if (!message) throw new Error(`${url} answered without a choice: ${JSON.stringify(answer).slice(0, 300)}`);
    return { message, usage: answer.usage ?? {}, ms: performance.now() - started };
  }
}
