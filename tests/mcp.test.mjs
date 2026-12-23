import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { join, resolve } from "node:path";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { MCP_MODERN, MCP_VERSION_KEY, bytes, mcpClient } from "./helpers.mjs";
import { template } from "../plugin/lib/spec.mjs";

// one MCP server over its stdio pipes, with the small client of tests/helpers.mjs
const start = (...flags) => mcpClient(process.execPath, ["plugin/bin/a3dfm.mjs", "mcp", ...flags]);

const VERSION = MCP_VERSION_KEY;
const modern = MCP_MODERN;
const call = (client, name, args, meta = modern) => client.send("tools/call", { ...meta, name, arguments: args }).then((message) => message.result);
const stage = [
  { method: "buildMesh", args: [{ kind: "plane", width: 12, depth: 12 }] },
  { method: "spawnMesh", args: [{ meshId: 1, color: 0x26344a }] },
  { method: "spawn", args: [{ shape: "orb", position: [0, 1, 0], scale: [0.8, 0.8, 0.8], color: 0xffc65c }] },
  { method: "spawn", args: [{ shape: "orb", position: [3, 1, 0], scale: [0.35, 0.35, 0.35], color: 0x6fb7ff }] },
  { method: "track", args: [{ id: 1, target: 3, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [3, 3], period: 240 }] },
  { method: "camera", args: [[0, 3.5, 6], [0, 1, 0]] },
  { method: "light", args: [[5, 8, 4], 0xffffff] },
];

// the same scene through the API, for the hashes the server must reach
function direct(tick = 0) {
  const engine = create_agent_field(bytes);
  const batch = engine.applyScene({ ops: stage });
  assert.equal(batch.code, 0);
  const plan = engine.renderAt(tick);
  const digest = engine.canonicalDigest();
  return { state: engine.observe().stateHashHex, plan: plan.hashHex, install: plan.installHashHex, created: batch.created, canonical: { version: digest.version, staged: digest.staged, tick: digest.tick, code: digest.code, world: digest.worldSha256, install: digest.installSha256, plan: digest.planSha256 } };
}

test("a modern client discovers the server and lists nine tools inside the token budget", async () => {
  const client = start();
  try {
    const discovered = await client.send("server/discover", modern);
    assert.equal(discovered.result.resultType, "complete");
    assert.ok(discovered.result.supportedVersions.includes("2026-07-28"));
    assert.deepEqual(Object.keys(discovered.result.capabilities), ["tools"]);
    assert.equal(discovered.result._meta["io.modelcontextprotocol/serverInfo"].name, "a3dfm");
    assert.ok(discovered.result.instructions.length > 100);
    const listed = await client.send("tools/list", modern);
    assert.equal(listed.result.resultType, "complete");
    const tools = listed.result.tools;
    assert.deepEqual(tools.map((tool) => tool.name), ["applyScene", "observe", "inspect", "tx", "gym", "rsi", "sheet", "spec", "criteria"]);
    for (const tool of tools) {
      assert.match(tool.name, /^[A-Za-z0-9_.-]{1,128}$/);
      assert.equal(tool.inputSchema.type, "object");
      // closed: the server refuses an argument a tool does not take (2026-07-28 asks a
      // server to validate every input). The two that change nothing say so for a client
      // that asks before a call
      assert.equal(tool.inputSchema.additionalProperties, false, tool.name);
      assert.deepEqual(tool.annotations, ["observe", "inspect"].includes(tool.name) ? { readOnlyHint: true } : undefined, tool.name);
      assert.ok(tool.description.length > 40, tool.name);
    }
    // the budget of the roadmap: 1,200 tokens for every schema, a token being four bytes
    const size = Buffer.byteLength(JSON.stringify(tools));
    assert.ok(size <= 4800, `tools/list is ${size} bytes`);
    assert.deepEqual((await client.send("tools/list", modern)).result.tools, tools);
    assert.deepEqual(await client.send("ping", modern).then((message) => message.result.resultType), "complete");
    assert.deepEqual(client.lines.map((line) => JSON.parse(line).jsonrpc), ["2.0", "2.0", "2.0", "2.0"]);
    assert.equal(client.stderr, "");
  } finally {
    await client.close();
  }
});

test("a legacy client shakes hands and gets the same tools without _meta", async () => {
  const client = start();
  try {
    // a request before the handshake is refused in a standard JSON-RPC code: 2026-07-28 asks a
    // new implementation to leave the legacy -32000 range alone, and a probing client keys
    // its fallback to no code
    const early = await client.send("tools/list", {});
    assert.equal(early.error.code, -32600);
    assert.match(early.error.message, /^Server not initialized: a 2025-11-25 client sends initialize first/);
    const probe = await client.send("server/discover", {});
    assert.equal(probe.error.code, -32601);
    const initialized = await client.send("initialize", { protocolVersion: "2025-11-25", capabilities: {}, clientInfo: { name: "legacy", version: "1" } });
    assert.equal(initialized.result.protocolVersion, "2025-11-25");
    assert.equal(initialized.result.serverInfo.name, "a3dfm");
    // a notification is never answered: the next reply is the ping's
    client.notify("notifications/initialized");
    assert.equal((await client.send("ping", {})).id, client.seq);
    const listed = await client.send("tools/list", {});
    assert.equal(listed.result.tools.length, 9);
    assert.equal(listed.result.nextCursor, undefined);
    // a request without a params field at all is a listing too
    assert.equal((await client.send("tools/list")).result.tools.length, 9);
    const built = await call(client, "applyScene", { ops: stage }, {});
    assert.equal(built.isError, false);
    assert.ok(built.structuredContent.planHash);
    assert.match(built.content[0].text, /^ok seq=\d+ rev=\d+ tick=0 entities=3 state=[0-9a-f]{16}/);
    assert.equal(built.resultType, undefined);
    // a client of an older revision is answered with the latest legacy one and gets no structured content
    const old = start();
    try {
      const handshake = await old.send("initialize", { protocolVersion: "2024-11-05", capabilities: {}, clientInfo: { name: "old", version: "1" } });
      assert.equal(handshake.result.protocolVersion, "2024-11-05");
      const seen = await call(old, "observe", {}, {});
      assert.equal(seen.structuredContent, undefined);
      assert.match(seen.content[0].text, /entities=0/);
      // a closed schema holds in the legacy era too
      const carelessOld = await call(old, "gym", { action: "step", tick: 5 }, {});
      assert.equal(carelessOld.isError, true);
      assert.match(carelessOld.content[0].text, /^error gym: unknown argument "tick": gym takes action, ticks, seed$/);
      // a version the handshake does not speak for, the modern one included, gets the latest legacy one
      for (const asked of ["1999-01-01", "2026-07-28"]) {
        const stranger = await old.send("initialize", { protocolVersion: asked, capabilities: {}, clientInfo: { name: "x", version: "1" } });
        assert.equal(stranger.result.protocolVersion, "2025-11-25");
      }
    } finally {
      await old.close();
    }
    // once the legacy era is open, a request that carries modern _meta is still served modern
    const mixed = await client.send("tools/list", modern);
    assert.equal(mixed.result.resultType, "complete");
    for (const line of client.lines) assert.equal(JSON.parse(line).jsonrpc, "2.0");
  } finally {
    await client.close();
  }
});

test("protocol mistakes are JSON-RPC errors and never reach the engine", async () => {
  const client = start();
  try {
    const unsupported = await client.send("ping", { _meta: { [VERSION]: "1999-01-01" } });
    assert.equal(unsupported.error.code, -32022);
    assert.equal(unsupported.error.message, "Unsupported protocol version");
    assert.deepEqual(unsupported.error.data.supported.slice(0, 2), ["2026-07-28", "2025-11-25"]);
    assert.equal(unsupported.error.data.requested, "1999-01-01");
    const unknownMethod = await client.send("resources/list", modern);
    assert.equal(unknownMethod.error.code, -32601);
    const handshake = await client.send("initialize", modern);
    assert.equal(handshake.error.code, -32601);
    const unknownTool = await client.send("tools/call", { ...modern, name: "render", arguments: {} });
    assert.equal(unknownTool.error.code, -32602);
    assert.match(unknownTool.error.message, /Unknown tool: render/);
    const badArguments = await client.send("tools/call", { ...modern, name: "observe", arguments: [] });
    assert.equal(badArguments.error.code, -32602);
    client.raw("{not json");
    client.raw("[1, 2]");
    const shape = await client.send("tools/call", []);
    assert.equal(shape.error.code, -32602);
    // every answer carried the id of its request, the broken lines null
    assert.deepEqual(client.lines.map((line) => JSON.parse(line).id), [1, 2, 3, 4, 5, null, null, 6]);
    assert.equal(JSON.parse(client.lines[5]).error.code, -32700);
    assert.equal(JSON.parse(client.lines[6]).error.code, -32600);
    // the other field every modern request has to carry is the client's capabilities: an
    // object, {} when there are none (2026-07-28). And a request's id is a string or an
    // integer, never null; jsonrpc, when written, is "2.0"
    const bare = { _meta: { [VERSION]: modern._meta[VERSION] } };
    const row = (request) => client.raw(JSON.stringify({ jsonrpc: "2.0", method: "ping", params: modern, ...request }));
    row({ id: 51, params: bare });
    row({ id: 51, params: { _meta: { ...bare._meta, "io.modelcontextprotocol/clientCapabilities": [] } } });
    row({ id: null });
    row({ id: 1.5 });
    row({ id: 51, jsonrpc: "1.0" });
    assert.equal((await client.send("ping", modern)).result.resultType, "complete");
    const answers = client.lines.map((line) => JSON.parse(line));
    assert.deepEqual(answers.map((answer) => answer.id), [1, 2, 3, 4, 5, null, null, 6, 51, 51, null, null, null, 7]);
    assert.deepEqual(answers.slice(8, 13).map((answer) => answer.error.code), [-32602, -32602, -32600, -32600, -32600]);
    assert.match(answers[8].error.message, /_meta\["io\.modelcontextprotocol\/clientCapabilities"\] is required on every request of 2026-07-28, \{\} when the client has none/);
    assert.match(answers[10].error.message, /id is a string or an integer, never null/);
    // the version comes first: a probe with no capabilities is answered about its version
    const probing = await client.send("server/discover", { _meta: { [VERSION]: "1999-01-01" } });
    assert.equal(probing.error.code, -32022);
    assert.equal(client.stderr, "");
  } finally {
    await client.close();
  }
});

test("one applyScene and observe round trip reaches the hashes of calling the API directly", async () => {
  const client = start();
  try {
    const expected = direct();
    const built = await call(client, "applyScene", { ops: stage });
    assert.equal(built.isError, false);
    assert.equal(built.resultType, "complete");
    const { structuredContent } = built;
    assert.equal(structuredContent.code, 0);
    assert.equal(structuredContent.joined, false);
    assert.equal(structuredContent.stateHash, expected.state);
    assert.equal(structuredContent.planHash, expected.plan);
    assert.equal(structuredContent.installHash, expected.install);
    assert.deepEqual(structuredContent.created, expected.created);
    assert.deepEqual(structuredContent.diagnostics, []);
    assert.match(built.content[0].text, /^ok seq=\d+ rev=\d+ tick=0 entities=3 state=[0-9a-f]{16}\ne1 shape=mesh/);
    assert.match(built.content[0].text, /\ncreated: mesh 1\(op 0\) e1\(op 1\) e2\(op 2\) e3\(op 3\)$/);
    // the answer already was the delta, so the next observe has nothing to add
    const seen = await call(client, "observe", {});
    assert.match(seen.content[0].text, /^ok seq=\d+ rev=\d+ tick=0 entities=3 state=[0-9a-f]{16}\nunchanged: 3 entities and world$/);
    assert.equal(seen.structuredContent.planHash, expected.plan);
    const everything = await call(client, "observe", { all: true });
    assert.match(everything.content[0].text, /^ok [^\n]+\ne1 shape=mesh/);
    // a receipt is asked for: the three canonical digests of what calling the API directly reaches
    assert.equal(built.structuredContent.canonical, null);
    assert.doesNotMatch(built.content[0].text, /canonical/);
    const receipt = await call(client, "applyScene", { ops: stage, canonical: true });
    assert.equal(receipt.isError, false);
    assert.deepEqual(receipt.structuredContent.canonical, expected.canonical);
    // the receipt is the last line of the answer, after what the ops created
    assert.match(receipt.content[0].text, new RegExp(`\\ncreated: mesh 1\\(op 0\\) e1\\(op 1\\) e2\\(op 2\\) e3\\(op 3\\)\\ncanonical sha256: world ${expected.canonical.world} install ${expected.canonical.install} plan ${expected.canonical.plan}$`));
    const carelessType = await call(client, "applyScene", { ops: stage, canonical: "yes" });
    assert.equal(carelessType.isError, true);
    assert.match(carelessType.content[0].text, /canonical must be a boolean/);
    assert.equal(carelessType.structuredContent.stateHash, receipt.structuredContent.stateHash);
    // a seed is the replace's, and a wrong argument is the tool's own error
    const seeded = await call(client, "applyScene", { ops: [{ method: "spawn", args: [{ shape: "orb" }] }], seed: 5 });
    assert.equal(seeded.structuredContent.code, 0);
    assert.equal(seeded.structuredContent.tick, 0);
    const careless = await call(client, "applyScene", { ops: "spawn" });
    assert.equal(careless.isError, true);
    assert.match(careless.content[0].text, /ops must be an array/);
    assert.equal(careless.structuredContent.stateHash, seeded.structuredContent.stateHash);
  } finally {
    await client.close();
  }
});

test("a refused batch is an error result with its diagnostic and changes nothing", async () => {
  const client = start();
  try {
    const built = await call(client, "applyScene", { ops: stage });
    const refused = await call(client, "applyScene", { mode: "patch", ops: [{ method: "spawn", args: [{ shape: "cube", position: [0, 3, 0], scale: [0.2, 0.2, 0.2] }] }, { method: "lamp", args: [{ target: 3, intensity: 9 }] }] });
    assert.equal(refused.isError, true);
    assert.match(refused.content[0].text, /^error patchScene op 1 \(lamp\) \(code -5\)\n  AF202 lamp\.intensity: intensity must be from 0 to 8; got 9$/);
    assert.deepEqual([refused.structuredContent.code, refused.structuredContent.failedOp, refused.structuredContent.failedMethod, refused.structuredContent.joined], [-5, 1, "lamp", false]);
    assert.deepEqual(refused.structuredContent.created, []);
    assert.equal(refused.structuredContent.stateHash, built.structuredContent.stateHash);
    assert.equal(refused.structuredContent.planHash, built.structuredContent.planHash);
    // an unknown key is a warning: the batch runs and the answer carries it
    const warned = await call(client, "applyScene", { mode: "patch", ops: [{ method: "spawn", args: [{ shape: "orb", colour: 0xff0000 }] }] });
    assert.equal(warned.isError, false);
    assert.deepEqual(warned.structuredContent.diagnostics.map((item) => [item.code, item.op, item.param]), [["AF201", 0, "colour"]]);
    // an argument the tool itself does not take is not a warning: refused by name, with
    // what it takes, before the engine sees anything
    const misspelt = await call(client, "applyScene", { ops: [{ method: "spawn", args: [{ shape: "orb" }] }], seedd: 5 });
    assert.equal(misspelt.isError, true);
    assert.match(misspelt.content[0].text, /^error applyScene: unknown argument "seedd": applyScene takes ops, mode, seed, canonical$/);
    assert.match(misspelt.structuredContent.error, /^unknown argument "seedd"/);
    assert.equal(misspelt.structuredContent.stateHash, warned.structuredContent.stateHash);
  } finally {
    await client.close();
  }
});

test("tx stages a batch, commit publishes it and rollback brings the published scene back", async () => {
  const client = start();
  try {
    const built = await call(client, "applyScene", { ops: stage });
    await call(client, "gym", { action: "step", ticks: 120 });
    const published = (await call(client, "observe", {})).structuredContent;
    const extra = { mode: "patch", ops: [{ method: "spawn", args: [{ shape: "cube", position: [0, 3, 0], scale: [0.2, 0.2, 0.2] }] }] };
    const begun = await call(client, "tx", { action: "begin" });
    assert.equal(begun.structuredContent.staged, true);
    assert.match(begun.content[0].text, /revision open: applyScene calls join it until tx commit or tx rollback$/);
    const staged = await call(client, "applyScene", extra);
    assert.equal(staged.isError, false);
    assert.equal(staged.structuredContent.joined, true);
    assert.equal(staged.structuredContent.staged, true);
    assert.match(staged.content[0].text, /\nrevision still open: tx commit publishes it, tx rollback discards it$/);
    assert.match((await call(client, "observe", {})).content[0].text, /^ok [^\n]* staged /);
    const rolled = await call(client, "tx", { action: "rollback" });
    assert.match(rolled.content[0].text, /- e4\nunchanged: 3 entities and world\nrolled back$/);
    assert.equal(rolled.structuredContent.stateHash, published.stateHash);
    assert.equal(rolled.structuredContent.planHash, published.planHash);
    assert.equal(rolled.structuredContent.tick, 120);
    // the same patch outside a revision reaches the state the commit publishes
    const reference = create_agent_field(bytes);
    reference.applyScene({ ops: stage });
    const expected = reference.patchScene(extra);
    assert.equal(expected.code, 0);
    await call(client, "tx", { action: "begin" });
    await call(client, "applyScene", extra);
    const committed = await call(client, "tx", { action: "commit" });
    assert.match(committed.content[0].text, /committed$/);
    assert.equal(committed.structuredContent.staged, false);
    assert.equal(committed.structuredContent.stateHash, expected.state.stateHashHex);
    // there is nothing to commit or roll back any more
    const late = await call(client, "tx", { action: "commit" });
    assert.equal(late.isError, true);
    assert.match(late.content[0].text, /no revision is open/);
    assert.equal(built.structuredContent.code, 0);
  } finally {
    await client.close();
  }
});

test("a refused batch inside an open revision rolls the whole revision back and closes it", async () => {
  const client = start();
  try {
    await call(client, "applyScene", { ops: stage });
    const before = (await call(client, "observe", {})).structuredContent;
    await call(client, "tx", { action: "begin" });
    const kept = await call(client, "applyScene", { mode: "patch", ops: [{ method: "label", args: [2, "kept"] }] });
    assert.equal(kept.structuredContent.joined, true);
    const refused = await call(client, "applyScene", { mode: "patch", ops: [{ method: "spawn", args: [{ shape: "orb" }] }, { method: "move", args: [99, [0, 0, 0]] }] });
    assert.equal(refused.isError, true);
    assert.match(refused.content[0].text, /^error patchScene op 1 \(move\) \(code -4\)\n  AF204 move: there is no entity or resource with that id/);
    assert.match(refused.content[0].text, /the whole open revision was rolled back$/);
    assert.equal(refused.structuredContent.staged, false);
    assert.equal(refused.structuredContent.stateHash, before.stateHash);
    // the label that the good batch staged is gone too
    const after = await call(client, "observe", { all: true });
    assert.doesNotMatch(after.content[0].text, /"kept"/);
    // a second begin is refused while one is open
    const twice = await call(client, "tx", { action: "begin" });
    assert.equal(twice.isError, false);
    const again = await call(client, "tx", { action: "begin" });
    assert.equal(again.isError, true);
    assert.match(again.content[0].text, /a revision is already open/);
    await call(client, "tx", { action: "rollback" });
  } finally {
    await client.close();
  }
});

test("gym steps state time that one call's budget does not reach, and a step back lands on the plan a played run holds", async () => {
  mkdirSync("tmp", { recursive: true });
  const dir = mkdtempSync(join("tmp", "a3dfm-mcp-"));
  const log = join(dir, "carry.jsonl");
  const client = start("--log", log);
  try {
    // a field that carries three quarters of itself is state time, and a tick of
    // it weighs more than a particle step: 200 of them do not fit one call
    const mist = [
      { method: "spawn", args: [{ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }] },
      { method: "emitter", args: [{ target: 1, count: 32, speed: 0, gravity: 0, life: 60, period: 60 }] },
      { method: "scatter", args: [{ target: 1, resolution: 8, iterations: 2, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [4, 4, 4], carry: 0.75 }] },
      { method: "camera", args: [[0, 3.5, 6], [0, 0, 0]] },
    ];
    const applied = await call(client, "applyScene", { ops: mist });
    assert.equal(applied.isError, false, applied.content[0].text);
    const stepped = await call(client, "gym", { action: "step", ticks: 200 });
    assert.equal(stepped.isError, false, stepped.content[0].text);
    assert.equal(stepped.structuredContent.tick, 200);
    // the same scene through the API: played to 137, then warmed the rest of the way
    const played = create_agent_field(bytes);
    assert.equal(played.applyScene({ ops: mist }).code, 0);
    for (let tick = 0; tick <= 137; tick += 1) played.renderAt(tick);
    const playedHash = played.renderAt(137).hashHex;
    const jumper = create_agent_field(bytes);
    assert.equal(jumper.applyScene({ ops: mist }).code, 0);
    assert.throws(() => jumper.renderAt(200), /AF206/);
    for (;;) {
      const warmed = played.warmSimulation(200);
      assert.equal(warmed.code, 0);
      if (warmed.done) break;
    }
    assert.equal(played.renderAt(200).hashHex, stepped.structuredContent.planHash);
    assert.notEqual(stepped.structuredContent.planHash, playedHash);
    // a step back seeks from the checkpoint, and the session keeps the road
    const back = await call(client, "gym", { action: "step", ticks: -63 });
    assert.equal(back.isError, false, back.content[0].text);
    assert.equal(back.structuredContent.tick, 137);
    assert.equal(back.structuredContent.planHash, playedHash);
  } finally {
    await client.close();
  }
  // and a fresh server replays the logged session to the same answers
  const replayed = spawnSync(process.execPath, ["plugin/bin/a3dfm.mjs", "mcp", "--replay", log], { encoding: "utf8" });
  assert.equal(replayed.status, 0, replayed.stderr);
  assert.match(replayed.stdout, /3 calls replayed into a fresh engine, every code and hash identical/);
  rmSync(dir, { recursive: true, force: true });
});

test("a cancellation is read while another request runs: one that has not started is skipped, one that is waiting on the engine's loading is never answered, and the id is free again", async () => {
  const client = start();
  try {
    // a step of state time is one synchronous run of the engine (about 200 ms here): while
    // it runs the reader goes on reading, which is what a cancellation behind it needs
    const mist = [
      { method: "spawn", args: [{ shape: "orb", scale: [0.0625, 0.0625, 0.0625], color: 0xff4000 }] },
      { method: "emitter", args: [{ target: 1, count: 32, speed: 0, gravity: 0, life: 60, period: 60 }] },
      { method: "scatter", args: [{ target: 1, resolution: 8, iterations: 2, diffusivity: 0.5, centre: [0, 0, 0], halfExtent: [4, 4, 4], carry: 0.75 }] },
    ];
    assert.equal((await call(client, "applyScene", { ops: mist })).isError, false);
    const raw = (id, method, params) => client.raw(JSON.stringify({ jsonrpc: "2.0", id, method, params }));
    raw(901, "tools/call", { ...modern, name: "gym", arguments: { action: "step", ticks: 6000 } });
    raw(902, "ping", modern);
    client.notify("notifications/cancelled", { requestId: 902, reason: "the user changed their mind" });
    // nothing of that id is pending: ignored, and it will not shadow the next request that takes the id
    client.notify("notifications/cancelled", { requestId: 905 });
    // the ping is answered behind the step, which is what makes the lines final
    assert.equal((await client.send("ping", modern)).id, client.seq);
    assert.deepEqual(client.lines.map((line) => JSON.parse(line).id), [1, 901, client.seq]);
    // the work itself ended: the engine is synchronous, and the time moved
    assert.equal((await call(client, "observe", {})).structuredContent.tick, 6000);
    raw(902, "ping", modern);
    raw(905, "ping", modern);
    assert.equal((await client.send("ping", modern)).id, client.seq);
    assert.deepEqual(client.lines.map((line) => JSON.parse(line).id), [1, 901, 2, 3, 902, 905, client.seq]);
    assert.equal(client.stderr, "");
  } finally {
    await client.close();
  }
  // a call that is waiting on something asynchronous, here the engine loading, is cancelled
  // while it waits: its work may end, and nothing is said about it
  const fresh = start();
  try {
    fresh.raw(JSON.stringify({ jsonrpc: "2.0", id: 910, method: "tools/call", params: { ...modern, name: "observe", arguments: {} } }));
    fresh.notify("notifications/cancelled", { requestId: 910 });
    assert.equal((await fresh.send("ping", modern)).id, fresh.seq);
    assert.deepEqual(fresh.lines.map((line) => JSON.parse(line).id), [1]);
    assert.equal(fresh.stderr, "");
  } finally {
    await fresh.close();
  }
});

test("gym moves time and inspect discloses the reference one topic at a time", async () => {
  const client = start();
  try {
    await call(client, "applyScene", { ops: stage });
    const expected = direct(60);
    const stepped = await call(client, "gym", { action: "step", ticks: 60 });
    assert.equal(stepped.isError, false);
    assert.equal(stepped.structuredContent.tick, 60);
    assert.equal(stepped.structuredContent.planHash, expected.plan);
    assert.match(stepped.content[0].text, /^ok [^\n]* tick=60 [^\n]*\n~ e3 position=\[-?[\d.]+, -?[\d.]+, -?[\d.]+\]\nunchanged: 2 entities and world\ntick 60$/);
    const back = await call(client, "gym", { action: "step", ticks: -30 });
    assert.equal(back.structuredContent.tick, 30);
    const nowhere = await call(client, "gym", { action: "step", ticks: -60 });
    assert.equal(nowhere.isError, true);
    assert.match(nowhere.content[0].text, /tick -30 is outside 0\.\.5184000/);
    const empty = await call(client, "gym", { action: "reset", seed: 2 });
    assert.equal(empty.isError, false);
    assert.match(empty.content[0].text, /reset: empty scene at tick 0 \(seed 2\)$/);
    assert.equal(empty.structuredContent.tick, 0);
    const index = await call(client, "inspect", {});
    const topics = index.structuredContent.topics;
    assert.ok(topics.includes("time") && topics.includes("examples") && topics.includes("lint") && topics.includes("quality"));
    for (const topic of topics) assert.ok(index.content[0].text.includes(`- ${topic}:`), topic);
    assert.match(index.content[0].text, /- time: .* \(emitter, clearTrack, clearEmitter, warmSimulation, bakeIK, solveIK, track\)/);
    const time = await call(client, "inspect", { topic: "time" });
    assert.match(time.content[0].text, /^## time: /);
    assert.match(time.content[0].text, /### engine\.track\(/);
    assert.doesNotMatch(time.content[0].text, /### engine\.lamp\(/);
    const examples = await call(client, "inspect", { topic: "examples" });
    assert.match(examples.content[0].text, /## Worked scenes[\s\S]*## Self-repair/);
    const codes = await call(client, "inspect", { topic: "diagnostics" });
    assert.match(codes.content[0].text, /- AF204 \(error\)/);
    // the quality statement: every lever from the engine's own table, and the page's tiers
    const quality = await call(client, "inspect", { topic: "quality" });
    assert.match(quality.content[0].text, /^## quality: the renderer's statement/);
    assert.match(quality.content[0].text, /- temporalUp \(opt-in: off unless the statement says true\)/);
    assert.match(quality.content[0].text, /- final: internal resolution 1, anisotropy 16, /);
    const lint = await call(client, "inspect", { topic: "lint" });
    assert.match(lint.content[0].text, /^lint tick=0 entities=0 inView=0 coverage=[\d.]+%\n(error|warning) AF311 /);
    assert.equal(lint.structuredContent.lint.entities, 0);
    const lost = await call(client, "inspect", { topic: "tim" });
    assert.equal(lost.isError, true);
    assert.match(lost.content[0].text, /unknown topic "tim"/);
    // a mesh is listed by its vertex positions: what skin weights follow
    // (mesh ids keep growing across resets, so the box is spawned in a patch that names the id it got)
    const built = await call(client, "applyScene", { ops: [{ method: "buildMesh", args: [{ kind: "box", width: 0.2, height: 2, depth: 0.2, segmentsY: 2 }] }] });
    const box = built.structuredContent.created[0].id;
    const rod = await call(client, "applyScene", { mode: "patch", ops: [{ method: "spawnMesh", args: [{ meshId: box }] }] });
    assert.equal(rod.isError, false);
    const mesh = await call(client, "observe", { mesh: box });
    assert.equal(mesh.isError, false);
    assert.match(mesh.content[0].text, new RegExp(`^mesh ${box}: 32 vertices, 60 indices, bounds -0\\.1 -1 -0\\.1 0\\.1 1 0\\.1, skin none\\nv0 0\\.1 -1 -0\\.1\\n`));
    assert.equal(mesh.structuredContent.mesh.vertices.length, 32);
    const unseen = await call(client, "observe", { mesh: 99 });
    assert.equal(unseen.isError, true);
    assert.match(unseen.content[0].text, /mesh 99 is not in the scene/);
  } finally {
    await client.close();
  }
});

test("rsi runs one improvement through the server, and is refused while a revision is open", async () => {
  const client = start();
  try {
    const ops = [
      { method: "spawn", args: [{ shape: "orb", position: [2, 0.7, 1], scale: [0.5, 0.5, 0.5], color: 0xff8552 }] },
      { method: "camera", args: [[4, 3, 7], [0, 0.5, 0]] },
    ];
    await call(client, "applyScene", { ops });
    const spec = { target: 1, metrics: [{ kind: "distance" }, { kind: "picking" }], mutations: [{ op: "cameraFocus", rate: 0.5 }, { op: "move", rate: 0.5 }], acceptance: { threshold: 98_500 } };
    const run = await call(client, "rsi", { spec });
    assert.equal(run.isError, false);
    assert.equal(run.structuredContent.code, 0);
    assert.equal(run.structuredContent.stopped, "threshold");
    assert.ok(run.structuredContent.candidates <= 2 && run.structuredContent.accepted > 0);
    assert.match(run.content[0].text, /^rsi threshold: [12] candidates, [12] accepted, 1 round\(s\), \d+ ms\nbaseline +\d+: distance [\d.]+, picking [\d.]+\nbest +\d+: distance [\d.]+, picking [\d.]+(?:\n +\d+ \w+ accepted \d+)*$/);
    // the same run through the API reaches the same hashes
    const reference = create_agent_field(bytes);
    assert.equal(reference.applyScene({ ops }).code, 0);
    const expected = reference.rsi(spec);
    assert.equal(JSON.stringify(run.structuredContent.history), JSON.stringify(expected.history));
    assert.equal(run.structuredContent.best.stateHash, expected.state.stateHashHex);
    assert.equal(run.structuredContent.stateHash, expected.state.stateHashHex);
    // the next observation sees the improved scene
    const seen = await call(client, "observe", {});
    assert.match(seen.content[0].text, /~ e1 position=\[-?[\d.]+, [\d.]+, -?[\d.]+\]/);
    // a wrong spec is a refused run, and a wrong argument is the tool's own error
    const refused = await call(client, "rsi", { spec: { metrics: [{ kind: "distance" }], mutations: [{ op: "move" }] } });
    assert.equal(refused.isError, true);
    assert.equal(refused.structuredContent.code, -5);
    assert.equal(refused.structuredContent.stopped, "refused");
    assert.match(refused.content[0].text, /AF202 rsi target: spec: target is missing/);
    const careless = await call(client, "rsi", { spec: "frame it" });
    assert.equal(careless.isError, true);
    assert.match(careless.content[0].text, /error rsi: spec must be the objective spec/);
    await call(client, "tx", { action: "begin" });
    const busy = await call(client, "rsi", { spec });
    assert.equal(busy.isError, true);
    assert.match(busy.content[0].text, /error rsi: a revision is open: tx commit or tx rollback first/);
    await call(client, "tx", { action: "rollback" });
    // the reference names the spec where the other authoring commands are
    const authoring = await call(client, "inspect", { topic: "authoring" });
    assert.match(authoring.content[0].text, /### engine\.rsi\(/);
    assert.match(authoring.content[0].text, /mutations is one to 64 of cameraFocus, move, scale, rotate, material, light, environment/);
  } finally {
    await client.close();
  }
});

test("a logged session replays with identical answers, and a tampered log is caught", async () => {
  // the session log is scratch: the repository's own tmp, not the system's
  mkdirSync("tmp", { recursive: true });
  const dir = mkdtempSync(join("tmp", "a3dfm-mcp-"));
  const log = join(dir, "session.jsonl");
  const client = start("--log", log);
  try {
    await call(client, "applyScene", { ops: stage, canonical: true });
    await call(client, "gym", { action: "step", ticks: 60 });
    await call(client, "tx", { action: "begin" });
    await call(client, "applyScene", { mode: "patch", ops: [{ method: "scale", args: [3, [0.5, 0.5, 0.5]] }], canonical: true });
    await call(client, "tx", { action: "commit" });
    await call(client, "rsi", { spec: { target: 3, metrics: [{ kind: "field", field: "roughness", to: 0.3 }], mutations: [{ op: "material", roughness: 0.3, rate: 1 }] } });
    await call(client, "applyScene", { mode: "patch", ops: [{ method: "delete", args: [99] }] });
    await call(client, "observe", {});
    await call(client, "inspect", { topic: "lint" });
  } finally {
    await client.close();
  }
  const entries = readFileSync(log, "utf8").split("\n").filter(Boolean).map((line) => JSON.parse(line));
  assert.deepEqual(entries.map((entry) => [entry.tool, entry.ok]), [["applyScene", true], ["gym", true], ["tx", true], ["applyScene", true], ["tx", true], ["rsi", true], ["applyScene", false], ["observe", true], ["inspect", true]]);
  assert.deepEqual(Object.keys(entries[0]).sort(), ["args", "canonical", "code", "failedOp", "installHash", "ms", "ok", "planHash", "seq", "staged", "stateHash", "tick", "tool"]);
  assert.deepEqual(Object.keys(entries[0].canonical), ["version", "staged", "tick", "code", "world", "install", "plan"]);
  for (const key of ["world", "install", "plan"]) assert.match(entries[0].canonical[key], /^[0-9a-f]{64}$/);
  // a staged batch's receipt describes the candidate, and the rsi one is not asked for a receipt
  assert.deepEqual([entries[3].canonical.staged, entries[3].canonical.tick], [true, 60]);
  assert.notEqual(entries[3].canonical.world, entries[0].canonical.world);
  assert.equal(entries[2].canonical, null);
  assert.equal(entries[5].canonical, null);
  const replay = (...args) => spawnSync(process.execPath, ["plugin/bin/a3dfm.mjs", "mcp", ...args], { encoding: "utf8" });
  const good = replay("--replay", log);
  assert.equal(good.status, 0, good.stderr);
  assert.match(good.stdout, /7 calls replayed into a fresh engine, every code and hash identical/);
  // the log of a session is never appended to or replaced
  const again = start("--log", log);
  assert.equal(await again.close(), 2);
  assert.match(again.stderr, /cannot start: EEXIST/);
  assert.equal(readFileSync(log, "utf8").split("\n").filter(Boolean).length, 9);
  const tampered = join(dir, "tampered.jsonl");
  entries[3].stateHash = "0000000000000000";
  writeFileSync(tampered, entries.map((entry) => JSON.stringify(entry)).join("\n") + "\n");
  const caught = replay("--replay", tampered);
  assert.equal(caught.status, 1);
  assert.match(caught.stdout, /applyScene\) answers differently after replay\n  stateHash: logged "0000000000000000", replayed "[0-9a-f]{16}"/);
  // a receipt that does not come back the same is a failed replay too
  const forged = join(dir, "forged.jsonl");
  entries[0].canonical.world = "0".repeat(64);
  writeFileSync(forged, entries.map((entry) => JSON.stringify(entry)).join("\n") + "\n");
  const caughtDigest = replay("--replay", forged);
  assert.equal(caughtDigest.status, 1);
  assert.match(caughtDigest.stdout, /applyScene\) answers differently after replay\n  canonical: logged .*"world":"0{64}".*, replayed /);
  assert.equal(replay("--replay", join(dir, "missing.jsonl")).status, 2);
  rmSync(dir, { recursive: true, force: true });
});

test("the spec tool keeps a card through its rounds in the repository it names, a pass carrying the receipt itself", async () => {
  const client = start();
  mkdirSync("tmp", { recursive: true });
  const project = resolve(mkdtempSync(join("tmp", "a3dfm-mcp-spec-")));
  const text = (answer) => answer.content.map((item) => item.text ?? "").join("\n");
  try {
    // a server's working directory is the plugin's, so the repository is named
    assert.equal((await call(client, "spec", { action: "status" })).isError, true);
    assert.match(text(await call(client, "spec", { action: "status", project: "relative" })).replace(/^error spec: /, ""), /project is the repository's directory, an absolute path/);
    assert.equal((await call(client, "spec", { action: "spin", project })).isError, true);
    const opened = await call(client, "spec", { action: "open", project, slug: "k1" });
    assert.equal(opened.isError, true);
    assert.match(text(opened), /written from the template/);
    writeFileSync(join(project, "specs", "k1", "card.md"), template("k1")
      .replace("- 目标：", "- 目标：the feet stay on the pedals")
      .replace("- 方向：", "- 方向：time structure first")
      .replace("- 层级：", "- 层级：引擎机制")
      .replace("- 不变量：", "- 不变量：the reference scene's hashes")
      .replace("- 穿模：", "- 穿模：脚与踏板，CC-23"));
    assert.equal((await call(client, "spec", { action: "open", project, slug: "k1" })).isError, false);
    assert.equal((await call(client, "spec", { action: "start", project, options: { direction: "general; passes; byte-identical" } })).isError, false);
    assert.match(text(await call(client, "spec", { action: "end", project, options: { gate: "pass", receipt: { kit: "a3dfm-criteria", summary: { pass: 3, fail: 1 } } } })), /has 1 failing criterion: that is --gate fail, not a pass/);
    const passed = await call(client, "spec", { action: "end", project, options: { gate: "pass", receipt: { kit: "a3dfm-criteria", summary: { pass: 4, fail: 0 } }, changed: "pedal constraint" } });
    assert.equal(passed.isError, false);
    assert.match(text(passed), /round 1 \(R1\) ends: 过 — 回执 the receipt · /);
    assert.deepEqual(passed.structuredContent.lines, passed.content.map(() => passed.content[0].text).join("\n").split("\n"));
    const status = await call(client, "spec", { action: "status", project });
    assert.equal(status.structuredContent.code, 0);
    assert.match(text(status), /the card k1, version 1, 进行中; 1 of 12 rounds used\n(?:.*\n)*  round 1 R1 过 — 回执 the receipt/);
    assert.equal((await call(client, "spec", { action: "revise", project, options: { reason: "narrower", criteria: "CC-23" } })).isError, true);
    assert.equal((await call(client, "spec", { action: "revise", project, options: { reason: "narrower", criteria: "CC-23", confirmedByUser: true } })).isError, false);
    assert.equal((await call(client, "spec", { action: "close", project, options: { summary: "done" } })).isError, false);
    assert.equal((await call(client, "spec", { action: "start", project })).isError, true);
  } finally {
    await client.close();
    rmSync(project, { recursive: true, force: true });
  }
});
