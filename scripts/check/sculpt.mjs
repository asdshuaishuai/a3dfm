// The bare model, the way a modeller looks at one. Every entity of a chapter is
// hidden but the part named, one even white light stands in for the scene's at
// an exposure that keeps a white part from clipping (a bare part is often the
// lightest thing in its chapter, and clipped to white its form goes with it),
// and sky, stars, bloom, occlusion and reflections are off; the part is then
// read at the frame's full size from four bearings (front, three quarters,
// side, from below). Each bearing is written as a PNG and the four together as
// one sheet. The light is a point source that falls off with the square of its
// distance, so a part that does not sit near the origin needs `--light` near
// itself: a squirrel that runs a trunk three units out reads as a silhouette
// under the default one.
//
// It is the modelling step's check: what a form is before hair, cloth or light
// stand over it. The first head of chapter 13 had a 54-degree wedge missing
// from one side of it, from a bearing every picture had let the hair cover.
//
// usage: CDP_URL=http://127.0.0.1:9334 node scripts/check/sculpt.mjs <scene> <label> [--out tmp/sculpt/head]
//        [--eye x,y,z] [--aim x,y,z] [--focal 3.4] [--views front,three,side,below] [--keep label,label]
//        [--light x,y,z]
//   <label>    the label of the entities to draw; entities carrying another label are hidden
//   --eye      where the front bearing looks from, in world units (default 0,1.465,0.66)
//   --aim      what it looks at (default 0,1.462,0)
//   --focal    the lens (default 3.4): at the default distance the frame is 0.39 tall
//   --views    the bearings to read: front, three, side, below (the default), back, above
//   --keep     labels of other entities to leave drawn
//   --light    where the even light stands, in world units (default 1.4,2.4,2.4)
// Needs the demo server (DEMO_URL) and a verification browser (CDP_URL), like gpu.mjs.
// Exit codes: 0 written, 2 environment unusable or no entity carries the label.
import { mkdir, writeFile } from "node:fs/promises";

import { CDP_URL, DEMO_URL, connect, toolUrl } from "../agent/lib.mjs";
import { decodePng, encodePng } from "../agent/visual.mjs";

const [scene, label, ...rest] = process.argv.slice(2);
const options = { out: `tmp/sculpt/${label ?? "part"}`, eye: [0, 1.465, 0.66], aim: [0, 1.462, 0], focal: 3.4, views: ["front", "three", "side", "below"], keep: [], light: [1.4, 2.4, 2.4] };
for (let at = 0; at < rest.length; at += 2) {
  const name = rest[at];
  if (!["--out", "--eye", "--aim", "--focal", "--views", "--keep", "--light"].includes(name) || rest[at + 1] === undefined) {
    console.error(`sculpt: unknown or incomplete option ${name ?? ""}`);
    process.exit(2);
  }
  const value = rest[at + 1];
  if (name === "--out") options.out = value;
  else if (name === "--eye" || name === "--aim" || name === "--light") options[name.slice(2)] = value.split(",").map(Number);
  else if (name === "--focal") options.focal = Number(value);
  else if (name === "--views") options.views = value.split(",");
  else options.keep = value.split(",").filter(Boolean);
}
if (!scene || !label || options.eye.some(Number.isNaN) || options.aim.some(Number.isNaN) || options.light.some(Number.isNaN) || Number.isNaN(options.focal)) {
  console.error("sculpt: usage: node scripts/check/sculpt.mjs <scene> <label> [--out dir] [--eye x,y,z] [--aim x,y,z] [--focal f] [--views a,b] [--keep a,b] [--light x,y,z]");
  process.exit(2);
}

// how each bearing stands from the front one: a turn about the aim (degrees, positive toward +x)
// and a rise or a drop of the eye
const bearings = { front: [0, 0], three: [33, 0.1], side: [90, 0], back: [180, 0], below: [18, -0.16], above: [25, 0.3] };

const browser = await connect(CDP_URL);
let shown;
try {
  await browser.send("Runtime.enable");
  await browser.send("Page.enable");
  await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
  await browser.send("Page.navigate", { url: toolUrl(`${DEMO_URL}?scene=${scene}`) });
  let ready = false;
  for (let attempt = 0; attempt < 160 && !ready; attempt += 1) {
    await new Promise((resolve) => setTimeout(resolve, 250));
    ready = await browser.evaluate(() => typeof agentfield === "object" && agentfield !== null && Array.isArray(agentfield.scenes) && Boolean(agentfield.renderer) && typeof agentfield.loadScene === "function" && !document.querySelector("#backend")?.textContent.includes("检测"));
  }
  if (!ready) throw new Error(`the demo at ${DEMO_URL} did not start`);
  shown = await browser.evaluate(async (config) => {
    agentfield.loadScene(config.scene);
    agentfield.pause();
    const engine = agentfield.engine;
    const drawn = new Set([config.label, ...config.keep]);
    let found = 0;
    for (const entity of engine.observe().entities) {
      if (drawn.has(entity.label)) found += entity.opacityMode === "hidden" ? 0 : 1;
      else if (entity.opacityMode !== "hidden") engine.opacityMode(entity.id, "hidden");
    }
    if (found === 0) return { missing: true, seen: engine.observe().entities.map((entity) => entity.label).filter(Boolean) };
    for (const lamp of engine.observe().lamps ?? []) engine.clearLamp(lamp.id);
    engine.light(config.light, 0x9aa2b2);
    // exposure 0.6: a bare part is often the lightest thing in its chapter (skin,
    // white cloth), and at the exposure that suits the chapter the light clips it to
    // white and the form goes with it; at 0.6 it reads like clay
    engine.environment({ exposure: 0.6, ambientColor: 0xc4c8d0, ambientIntensity: 0.42, ambientModel: "hemisphere", skyStrength: 0, skyBackground: 0.35, starField: 0, shadowSoftness: 0.2, ssrStrength: 0, aoStrength: 0, bloomStrength: 0, haze: 0, lampShadows: 0 });
    engine.frameSize(1920, 1080);
    const length = (agentfield.scenes.find((item) => item.id === config.scene) ?? {}).play_length ?? 1;
    const away = [config.eye[0] - config.aim[0], config.eye[1] - config.aim[1], config.eye[2] - config.aim[2]];
    const frames = [];
    for (const name of config.views) {
      const bearing = config.bearings[name];
      if (!bearing) continue;
      const turn = (bearing[0] * Math.PI) / 180;
      const eye = [config.aim[0] + away[0] * Math.cos(turn) + away[2] * Math.sin(turn), config.eye[1] + bearing[1], config.aim[2] - away[0] * Math.sin(turn) + away[2] * Math.cos(turn)];
      engine.cameraFocal(eye, config.aim, config.focal);
      engine.track({ id: 126, target: 0, property: "cameraPosition", kind: "keys", mode: "loop", interp: "linear", length, keys: [[0, ...eye], [length, ...eye]] });
      engine.track({ id: 127, target: 0, property: "cameraTarget", kind: "keys", mode: "loop", interp: "linear", length, keys: [[0, ...config.aim], [length, ...config.aim]] });
      agentfield.seek(0);
      frames.push({ name, png: document.querySelector("#viewport").toDataURL("image/png") });
    }
    return { frames, errors: (window.__errors ?? []).length };
  }, { ...options, scene, label, bearings });
} finally {
  await browser.close();
}
if (shown.missing) {
  console.error(`sculpt: no entity of ${scene} is drawn under the label "${label}"; the chapter's labels are: ${(shown.seen ?? []).join(" | ")}`);
  process.exit(2);
}
await mkdir(options.out, { recursive: true });
const size = 800;
const columns = Math.min(options.views.length, 2);
const rows = Math.ceil(shown.frames.length / columns);
const sheet = new Uint8Array(size * columns * size * rows * 4).fill(255);
for (const [index, frame] of shown.frames.entries()) {
  const image = decodePng(Buffer.from(frame.png.slice(frame.png.indexOf(",") + 1), "base64"));
  await writeFile(`${options.out}/${frame.name}.png`, encodePng(image));
  // the middle of the frame, where the part sits
  const left = Math.floor((image.width - size) / 2);
  const top = Math.floor((image.height - size) / 2);
  for (let y = 0; y < size; y += 1) {
    const from = ((top + y) * image.width + left) * 4;
    const to = ((Math.floor(index / columns) * size + y) * size * columns + (index % columns) * size) * 4;
    sheet.set(image.data.subarray(from, from + size * 4), to);
  }
  console.log(`${options.out}/${frame.name}.png`);
}
await writeFile(`${options.out}/sheet.png`, encodePng({ width: size * columns, height: size * rows, data: sheet }));
console.log(`${options.out}/sheet.png (${shown.frames.length} bearings${shown.errors ? `, ${shown.errors} page errors` : ""})`);
