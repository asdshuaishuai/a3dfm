// Store budget of the showcase, without a browser or GPU. It opens every
// chapter in one engine the way a visitor's page session does: the first is
// built, each next is built and what the one before held and this one does not
// list is released. It prints what each chapter holds, so a new one can be
// planned against the caps instead of raising one when it fails. The caps are
// measured on throwaway engines on each budget, default and hero, rather than
// copied out of `core`; the budget a chapter declares is its `tier` column. Until
// 2026-12-21 it built all fourteen into the one store without releasing, which
// is how the page stopped working on 2026-12-13 (V2.1 1.1, step 2c; the page
// releases, and tests/time.test.mjs opens them the page's way): the harbour's
// figures took that past 128 meshes, and the tool failed on the thirteenth.
//
//   node scripts/check/budget.mjs          needs a release build first (npm run build)
//   node scripts/check/budget.mjs --all    also list the largest meshes and textures
import { create_agent_field } from "../../_build/js/release/build/packages/runtime/runtime.js";
import { headless_build_scene, headless_open_scene } from "../../_build/js/release/build/demo/src/src.js";
import { engineBytes } from "../../plugin/lib/engine.mjs";

const bytes = await engineBytes();
const chapters = ["studio", "lens", "forge", "gallery", "orrery", "physics", "atmosphere", "atrium", "solar", "assembly", "pelican", "blackhole", "city", "yggdrasil", "rain", "flange"];
const pad = (text, width) => String(text).padStart(width);

function caps(tier) {
  const triangle = [0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 0, 1];
  const count = create_agent_field(bytes);
  count.assetBudget({ tier });
  let meshes = 0;
  while (count.uploadMesh(triangle, [0, 1, 2]).code === 0 && meshes < 4096) meshes += 1;
  let textures = 0;
  while (count.uploadTexture({ width: 1, height: 1, pixels: [255, 255, 255, 255] }).code === 0 && textures < 4096) textures += 1;
  // the byte ceiling is its own limit where the count is not reached first: four-mebibyte
  // textures fill a fresh engine up to it on either budget (one-mebibyte ones reach the 64
  // textures first on the hero budget, and read 64 MiB for its 96)
  const size = create_agent_field(bytes);
  size.assetBudget({ tier });
  const tile = { width: 1024, height: 1024, pixels: new Uint8Array(1024 * 1024 * 4).fill(255) };
  while (size.uploadTexture(tile).code === 0) { /* full */ }
  return { meshes, textures, textureBytes: size.textureTotalBytes() };
}

const capsOf = Object.fromEntries(["default", "hero"].map((tier) => [tier, caps(tier)]));
for (const [tier, measured] of Object.entries(capsOf)) {
  console.log(`caps measured on a fresh engine on the ${tier} budget: ${measured.meshes} meshes, ${measured.textures} textures, ${measured.textureBytes} bytes of texture`);
}
console.log(`${"chapter".padEnd(11)}${pad("entities", 9)}${pad("tracks", 7)}${pad("lamps", 6)}${pad("fields", 7)}${pad("budget", 8)}${pad("meshes", 14)}${pad("textures", 14)}${pad("texture bytes", 15)}`);
const engine = create_agent_field(bytes);
const resources = new Map();
for (const [index, id] of chapters.entries()) {
  // the page builds a chapter inside a transaction, so a rejected command throws here
  try {
    engine.transact(() => (index === 0 ? headless_build_scene(engine, id) : headless_open_scene(engine, id)));
  } catch (error) {
    console.log(`${id.padEnd(11)} failed: ${error.message}`);
    process.exit(1);
  }
  const observation = engine.observe();
  const installed = engine.installManifest();
  for (const mesh of installed.meshes) resources.set(`mesh ${mesh.id}`, mesh);
  for (const texture of installed.textures ?? []) resources.set(`texture ${texture.id}`, texture);
  const listedMeshes = installed.meshes.length;
  const listedTextures = (installed.textures ?? []).length;
  console.log(`${id.padEnd(11)}${pad(observation.entityCount, 9)}${pad(observation.trackCount, 7)}${pad(observation.lampCount, 6)}${pad(observation.scatterCount, 7)}${pad(engine.assetBudgetTier(), 8)}${pad(listedMeshes, 14)}${pad(listedTextures, 14)}${pad(engine.textureTotalBytes(), 15)}`);
}
const limits = capsOf[engine.assetBudgetTier()];
console.log(`after the ${chapters.length} chapters, the last one open, on the ${engine.assetBudgetTier()} budget: ${engine.meshCount()} of ${limits.meshes} meshes, ${engine.textureCount()} of ${limits.textures} textures, ${engine.textureTotalBytes()} of ${limits.textureBytes} bytes`);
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
