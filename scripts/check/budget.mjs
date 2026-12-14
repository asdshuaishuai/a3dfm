// Store budget of the showcase, without a browser or GPU. It builds every
// chapter in one engine, the way a visitor's page session does, and prints what
// each one adds to the stores the page never releases, so a new chapter can be
// planned against what is left instead of raising a cap when it fails. The caps
// are measured on throwaway engines rather than copied out of `core`.
//
//   node scripts/check/budget.mjs          needs a release build first (npm run build)
//   node scripts/check/budget.mjs --all    also list the largest meshes and textures
import { readFile } from "node:fs/promises";
import { create_agent_field } from "../../_build/js/release/build/packages/runtime/runtime.js";
import { headless_build_scene } from "../../_build/js/release/build/demo/src/src.js";

const bytes = new Uint8Array(await readFile(new URL("../../_build/wasm/release/build/packages/wasm/wasm.wasm", import.meta.url)));
const chapters = ["studio", "lens", "forge", "gallery", "orrery", "physics", "atmosphere", "atrium", "solar", "assembly", "pelican", "blackhole", "city", "yggdrasil"];
const pad = (text, width) => String(text).padStart(width);

function caps() {
  const triangle = [0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1];
  const count = create_agent_field(bytes);
  let meshes = 0;
  while (count.uploadMesh(triangle, [0, 1, 2]).code === 0 && meshes < 4096) meshes += 1;
  let textures = 0;
  while (count.uploadTexture({ width: 1, height: 1, pixels: [255, 255, 255, 255] }).code === 0 && textures < 4096) textures += 1;
  // the byte ceiling is its own limit: whole-mebibyte textures fill a fresh engine up to it
  const size = create_agent_field(bytes);
  const tile = { width: 512, height: 512, pixels: new Uint8Array(512 * 512 * 4).fill(255) };
  while (size.uploadTexture(tile).code === 0) { /* full */ }
  return { meshes, textures, textureBytes: size.textureTotalBytes() };
}

const limits = caps();
console.log(`caps measured on fresh engines: ${limits.meshes} meshes, ${limits.textures} textures, ${limits.textureBytes} bytes of texture`);
console.log(`${"chapter".padEnd(11)}${pad("entities", 9)}${pad("tracks", 7)}${pad("lamps", 6)}${pad("fields", 7)}${pad("meshes", 14)}${pad("textures", 14)}${pad("texture bytes", 15)}`);
const engine = create_agent_field(bytes);
const resources = new Map();
for (const id of chapters) {
  const meshesBefore = engine.meshCount();
  const texturesBefore = engine.textureCount();
  // the page builds a chapter inside a transaction, so a rejected command throws here
  try {
    engine.transact(() => headless_build_scene(engine, id));
  } catch (error) {
    console.log(`${id.padEnd(11)} failed: ${error.message}`);
    process.exit(1);
  }
  const observation = engine.observe();
  const installed = engine.installManifest();
  for (const mesh of installed.meshes) resources.set(`mesh ${mesh.id}`, mesh);
  for (const texture of installed.textures ?? []) resources.set(`texture ${texture.id}`, texture);
  const meshes = engine.meshCount();
  const textures = engine.textureCount();
  console.log(`${id.padEnd(11)}${pad(observation.entityCount, 9)}${pad(observation.trackCount, 7)}${pad(observation.lampCount, 6)}${pad(observation.scatterCount, 7)}${pad(`+${meshes - meshesBefore} -> ${meshes}`, 14)}${pad(`+${textures - texturesBefore} -> ${textures}`, 14)}${pad(engine.textureTotalBytes(), 15)}`);
}
console.log(`after thirteen chapters: ${engine.meshCount()} of ${limits.meshes} meshes, ${engine.textureCount()} of ${limits.textures} textures, ${engine.textureTotalBytes()} of ${limits.textureBytes} bytes`);
if (process.argv.includes("--all")) {
  const meshes = [...resources.values()].filter((item) => item.vertexCount !== undefined);
  const textures = [...resources.values()].filter((item) => item.width !== undefined);
  console.log("largest meshes:");
  for (const mesh of meshes.sort((a, b) => b.vertexCount - a.vertexCount).slice(0, 12)) {
    console.log(`  mesh ${String(mesh.id).padEnd(5)}${pad(mesh.vertexCount, 6)} vertices ${pad(mesh.indexCount, 6)} indices`);
  }
  console.log("largest textures:");
  for (const texture of textures.sort((a, b) => b.width * b.height - a.width * a.height).slice(0, 12)) {
    console.log(`  texture ${String(texture.id).padEnd(5)}${texture.width}x${texture.height} = ${texture.width * texture.height * 4} bytes`);
  }
}
