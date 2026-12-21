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
// `--clay` draws the part as clay (what `--keep` leaves beside it keeps its
// own skin), one flat colour without its maps and with a
// dull material: the form on its own, the way a modeller turns the textures
// off. A black hide under the one light is too dark to read, so `--exposure`
// raises the exposure for it (0.6 is the default).
//
// usage: CDP_URL=http://127.0.0.1:9334 node scripts/check/sculpt.mjs <scene> <label> [--out tmp/sculpt/head]
//        [--eye x,y,z] [--aim x,y,z] [--focal 3.4] [--views front,three,side,below] [--keep label,label]
//        [--light x,y,z] [--clay 9aa0a8] [--exposure 0.6] [--crop 800,800] [--tick 0]
//   <label>    the label of the entities to draw; entities carrying another label are hidden
//   --eye      where the front bearing looks from, in world units (default 0,1.465,0.66)
//   --aim      what it looks at (default 0,1.462,0)
//   --focal    the lens (default 3.4): at the default distance the frame is 0.39 tall
//   --views    the bearings to read: front, three, side, below (the default), back, above
//   --keep     labels of other entities to leave drawn
//   --light    where the even light stands, in world units (default 1.4,2.4,2.4)
//   --clay     the part as clay, in this colour (hex, as 9aa0a8 or 0x9aa0a8)
//   --exposure  the exposure it is drawn at (default 0.6)
//   --crop      the part of the frame's middle each bearing keeps, in pixels of
//               the 1920x1080 frame (default 800,800): a long part wants a wide one
//   --tick     the tick it is drawn at (default 0): a jaw that opens, a limb that
//              bends, read where they move
// Needs the demo server (DEMO_URL) and a verification browser (CDP_URL), like gpu.mjs.
// Exit codes: 0 written, 2 environment unusable or no entity carries the label.
import { mkdir, writeFile } from "node:fs/promises";

import { CDP_URL, DEMO_URL, connect, toolUrl } from "../../plugin/lib/lib.mjs";
import { decodePng, encodePng } from "../../plugin/lib/visual.mjs";

const [scene, label, ...rest] = process.argv.slice(2);
const options = { out: `tmp/sculpt/${label ?? "part"}`, eye: [0, 1.465, 0.66], aim: [0, 1.462, 0], focal: 3.4, views: ["front", "three", "side", "below"], keep: [], light: [1.4, 2.4, 2.4], clay: null, exposure: 0.6, crop: [800, 800], tick: 0 };
for (let at = 0; at < rest.length; at += 2) {
  const name = rest[at];
  if (!["--out", "--eye", "--aim", "--focal", "--views", "--keep", "--light", "--clay", "--exposure", "--crop", "--tick"].includes(name) || rest[at + 1] === undefined) {
    console.error(`sculpt: unknown or incomplete option ${name ?? ""}`);
    process.exit(2);
  }
  const value = rest[at + 1];
  if (name === "--out") options.out = value;
  else if (name === "--eye" || name === "--aim" || name === "--light") options[name.slice(2)] = value.split(",").map(Number);
  else if (name === "--focal") options.focal = Number(value);
  else if (name === "--exposure") options.exposure = Number(value);
  else if (name === "--tick") options.tick = Number(value);
  else if (name === "--crop") options.crop = value.split(",").map(Number);
  else if (name === "--clay") options.clay = Number.parseInt(value.replace(/^0x/, ""), 16);
  else if (name === "--views") options.views = value.split(",");
  else options.keep = value.split(",").filter(Boolean);
}
if (!scene || !label || options.eye.some(Number.isNaN) || options.aim.some(Number.isNaN) || options.light.some(Number.isNaN) || Number.isNaN(options.focal) || Number.isNaN(options.exposure) || Number.isNaN(options.clay) || Number.isNaN(options.tick) || options.crop.some(Number.isNaN) || options.crop.some((size) => size < 64)) {
  console.error("sculpt: usage: node scripts/check/sculpt.mjs <scene> <label> [--out dir] [--eye x,y,z] [--aim x,y,z] [--focal f] [--views a,b] [--keep a,b] [--light x,y,z] [--clay 9aa0a8] [--exposure e] [--crop 800,800] [--tick n]");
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
    if (config.clay !== null) {
      for (const entity of engine.observe().entities) {
        // the part itself, and not what is kept beside it
        if (entity.label !== config.label) continue;
        engine.color(entity.id, config.clay);
        for (const command of ["texture", "normalTexture", "roughnessTexture", "metallicTexture", "emissiveTexture", "aoTexture", "heightTexture"]) {
          if (typeof engine[command] === "function") engine[command](entity.id, 0);
        }
        engine.material(entity.id, { metallic: 0, roughness: 0.62, emissive: 0, clearcoat: 0, scatter: 0 });
      }
    }
    // exposure 0.6: a bare part is often the lightest thing in its chapter (skin,
    // white cloth), and at the exposure that suits the chapter the light clips it to
    // white and the form goes with it; at 0.6 it reads like clay
    engine.environment({ exposure: config.exposure, ambientColor: 0xc4c8d0, ambientIntensity: 0.42, ambientModel: "hemisphere", skyStrength: 0, skyBackground: 0.35, starField: 0, shadowSoftness: 0.2, ssrStrength: 0, aoStrength: 0, bloomStrength: 0, haze: 0, lampShadows: 0 });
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
      agentfield.seek(config.tick);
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
const [crop_w, crop_h] = [options.crop[0], Math.min(options.crop[1], 1080)];
const columns = Math.min(options.views.length, 2);
const rows = Math.ceil(shown.frames.length / columns);
const sheet = new Uint8Array(crop_w * columns * crop_h * rows * 4).fill(255);
for (const [index, frame] of shown.frames.entries()) {
  const image = decodePng(Buffer.from(frame.png.slice(frame.png.indexOf(",") + 1), "base64"));
  await writeFile(`${options.out}/${frame.name}.png`, encodePng(image));
  // the middle of the frame, where the part sits
  const left = Math.floor((image.width - crop_w) / 2);
  const top = Math.floor((image.height - crop_h) / 2);
  for (let y = 0; y < crop_h; y += 1) {
    const from = ((top + y) * image.width + left) * 4;
    const to = ((Math.floor(index / columns) * crop_h + y) * crop_w * columns + (index % columns) * crop_w) * 4;
    sheet.set(image.data.subarray(from, from + crop_w * 4), to);
  }
  console.log(`${options.out}/${frame.name}.png`);
}
await writeFile(`${options.out}/sheet.png`, encodePng({ width: crop_w * columns, height: crop_h * rows, data: sheet }));
console.log(`${options.out}/sheet.png (${shown.frames.length} bearings${shown.errors ? `, ${shown.errors} page errors` : ""})`);
