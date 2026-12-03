import { copyFile, mkdir } from "node:fs/promises";

const artifacts = [
  ["../../_build/wasm/release/build/packages/wasm/wasm.wasm", "../../demo/web/engine.wasm"],
  ["../../_build/js/release/build/packages/runtime/runtime.js", "../../demo/web/runtime.js"],
  ["../../_build/js/release/build/demo/src/src.js", "../../demo/web/demo.js"],
];

await mkdir(new URL("../../demo/web/", import.meta.url), { recursive: true });
for (const [source, target] of artifacts) {
  await copyFile(new URL(source, import.meta.url), new URL(target, import.meta.url));
  console.log(`Copied ${source} -> ${target}`);
}
