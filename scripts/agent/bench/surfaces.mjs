// The two tool surfaces a model can author a scene through. `mcp` is the
// server's six tools with the reference reached by inspect(topic), in process:
// the same callTool the stdio server runs. `raw` is the control, the surface as
// it was before the batch protocol, the compact observation and the topics: one
// generic tool that runs any engine method and answers with its whole result
// as JSON, and the flat reference in the system prompt. Both answer a tool call
// with { text, isError }; both hand the run the engine to judge.
import { flatReference, loadEngine } from "../lib.mjs";
import { callTool, createSession, INSTRUCTIONS, TOOL_LIST } from "../mcp.mjs";

const MODERN = "2026-07-28";
// a result the control surface may return, in bytes; the whole scene of a big
// frame plan is larger, and cutting it is what a context window would do
const LIMIT = 40_000;
// these are what the benchmark measures the worth of, so the control lacks them
const NOT_RAW = new Set(["applyScene", "patchScene", "observeText"]);

const RAW_INSTRUCTIONS = "You author deterministic 3D scenes in AgentField-min through one generic tool, call({ method, args }): it runs the engine method of that name with those arguments and returns the whole result as JSON. A command returns an observation whose lastError is 0 on success and negative when refused, with diagnostics that name the parameter and the range; a refused command changes nothing. A scene is built one command at a time. Reads: observe() is the scene as the engine sees it; renderAt(tick) evaluates time (60 ticks a second) and returns the plan, where each draw's model is the world matrix of an entity (sixteen floats, column-major: the first three columns are its scaled axes, the last its position); lint() reports framing, checkPhysics() the physics findings, sampleTracks(tick) the evaluated tracks and installManifest() the meshes with the authored poses. Motion is time structure: a track bound to an entity and sampled at a tick, never an edit per tick. The reference of every command follows.";

const RAW_TOOLS = [
  { name: "call", description: "Run one engine method: method is its name, args the list of its arguments in order. Returns the whole result as JSON: an observation with lastError and diagnostics, or what a read reports.", inputSchema: { type: "object", properties: { method: { type: "string" }, args: { type: "array" } }, required: ["method"] } },
];

// a result as text a model can read: typed arrays become lists, a 64-bit hash
// its hex digits, a function or an undefined nothing
function plain(value) {
  if (value === null || typeof value !== "object") return typeof value === "bigint" ? value.toString(16).padStart(16, "0") : value;
  if (ArrayBuffer.isView(value)) return Array.from(value, plain);
  if (Array.isArray(value)) return value.map(plain);
  const out = {};
  for (const [key, item] of Object.entries(value)) {
    if (item !== undefined && typeof item !== "function") out[key] = plain(item);
  }
  return out;
}

function json(value) {
  const text = JSON.stringify(plain(value));
  return text.length > LIMIT ? `${text.slice(0, LIMIT)}\n... truncated, ${text.length - LIMIT} more bytes` : text;
}

async function openMcp() {
  const session = createSession();
  const engine = await session.engine;
  return {
    engine,
    tools: TOOL_LIST,
    system: () => INSTRUCTIONS,
    async execute(name, args) {
      const result = await callTool(session, { name, arguments: args }, MODERN);
      return { text: result.content.filter((item) => item.type === "text").map((item) => item.text).join("\n"), isError: Boolean(result.isError) };
    },
  };
}

async function openRaw() {
  const engine = await loadEngine();
  return {
    engine,
    tools: RAW_TOOLS,
    system: () => `${RAW_INSTRUCTIONS}\n\n${flatReference(engine.apiSchema(), engine.diagnosticCodes(), [...NOT_RAW])}`,
    async execute(name, args) {
      if (name !== "call") return { text: `error: there is one tool, call; got ${name}`, isError: true };
      const method = args?.method;
      const known = typeof method === "string" && Object.hasOwn(engine, method) && typeof engine[method] === "function";
      if (!known || NOT_RAW.has(method)) return { text: `error: ${String(method)} is not an engine method you can call here`, isError: true };
      const list = args.args ?? [];
      if (!Array.isArray(list)) return { text: "error: args must be a list", isError: true };
      try {
        return { text: json(engine[method](...list)), isError: false };
      } catch (error) {
        return { text: `error: ${error.message}`, isError: true };
      }
    },
  };
}

export const SURFACES = {
  mcp: { name: "mcp", open: openMcp },
  raw: { name: "raw", open: openRaw },
};

// the tool list in the shape a chat-completions endpoint takes
export const apiTools = (tools) => tools.map((tool) => ({ type: "function", function: { name: tool.name, description: tool.description, parameters: tool.inputSchema } }));
