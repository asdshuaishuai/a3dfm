// Which of the engine's two wasm builds a tool or a test loads. `npm run build` makes
// both from one source: `wasm-gc`, the build that needs WasmGC and the one a current
// browser is given, and `wasm`, the one that runs wherever plain WebAssembly does. They
// are the same engine: a digest, a plan or a bundle is the same bytes on both, which is
// what tests/targets.test.mjs judges. So the choice is the device's, and a tool that runs
// on this Node makes it the way the page does.
//
//   import { engineBytes } from "../scripts/dev/engine.mjs";
//   const bytes = await engineBytes();            // what ENGINE_TARGET names, else wasm-gc
//   const bytes = await engineBytes("wasm");
//
// A default that this runtime cannot run (WasmGC came with Node 22) falls back to `wasm`
// and says so; a target asked for by name that cannot run is an error, for a test that
// silently ran against the other build proves nothing.
//
// Where the bytes are read from. A checkout that was built keeps them in `_build`; the agent
// suite's package (scripts/dev/pack.mjs) carries the published ones, named as the release
// names them, in `engine/` two levels above this file; `A3DFM_ENGINE_HOME` names a directory
// holding those two files anywhere else.
import { existsSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

export const ENGINE_TARGETS = ["wasm-gc", "wasm"];

export const DEFAULT_TARGET = "wasm-gc";

const PUBLISHED = { "wasm-gc": "engine-gc.wasm", wasm: "engine.wasm" };
const built = (target) => new URL(`../../_build/${target}/release/build/packages/wasm/wasm.wasm`, import.meta.url);
const published = (target) => pathToFileURL(join(process.env.A3DFM_ENGINE_HOME ?? fileURLToPath(new URL("../../engine/", import.meta.url)), PUBLISHED[target]));

export const engineUrl = (target) => (!process.env.A3DFM_ENGINE_HOME && existsSync(built(target)) ? built(target) : published(target));

export async function engineBytes(target = process.env.ENGINE_TARGET ?? DEFAULT_TARGET) {
  if (!ENGINE_TARGETS.includes(target)) {
    throw new Error(`unknown engine target '${target}': one of ${ENGINE_TARGETS.join(", ")}`);
  }
  const bytes = new Uint8Array(await readFile(engineUrl(target)));
  if (WebAssembly.validate(bytes)) return bytes;
  const asked = target !== DEFAULT_TARGET || process.env.ENGINE_TARGET;
  if (asked) throw new Error(`this runtime cannot run the '${target}' build of the engine`);
  console.error(`engine: this runtime has no WasmGC, so it runs the '${ENGINE_TARGETS[1]}' build`);
  return engineBytes(ENGINE_TARGETS[1]);
}
