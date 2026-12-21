// The reference ruler: a character (or any labelled part) at three fixed
// distances, front and side, against the crops of a reference image. It is the
// modelling step's judgement, not a pixel gate: the three numbers are the
// silhouette overlap, the edge density and the tone distribution, and the sheet
// puts the render next to the reference crop so the difference is visible.
//
// The three framings are fixed in character heights:
//   full  the whole bounds, the subject filling `fill` of the frame height
//   half  the top 55% of the bounds (chest and head)
//   face  the top 20% of the bounds
// The camera's horizontal direction is the scene's own (front); the side view
// is that direction turned 90 degrees about the vertical.
//
// usage: CDP_URL=http://127.0.0.1:9334 DEMO_URL=http://127.0.0.1:4173/ \
//        node scripts/check/reference.mjs <scene> <label[,label...]> --ref reference.png \
//        [--out tmp/reference/<scene>] [--tick N] [--views front,side] [--frames full,half,face] \
//        [--ref-crops "full=x,y,w,h;half=x,y,w,h;face=x,y,w,h"] [--front x,y,z] \
//        [--focal 3.4] [--fill 0.85] [--keep label,...] [--full-scene] [--json]
//   --ref        the reference PNG; its crops are normalised rectangles (0..1)
//   --ref-crops  where each framing sits in the reference (defaults: full is the
//                whole image, half and face are centred boxes below the top)
//   --front      the horizontal direction the front view looks from (default:
//                the scene camera's horizontal direction)
//   --full-scene keep every entity; otherwise only the labels and --keep draw
// Needs the demo server and a verification browser, like gpu.mjs.
// Exit codes: 0 written, 1 I/O or comparison error, 2 environment unusable,
// no entity carries the labels, or the reference image is missing.
import { createHash } from "node:crypto";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { resolve } from "node:path";

import { CDP_URL, DEMO_URL, connect, toolUrl } from "../../plugin/lib/lib.mjs";
import { compareImages, composeSideBySide, cropImage, decodePng, encodePng, resizeImage } from "../../plugin/lib/visual.mjs";

const DEFAULT_CROPS = {
  full: [0, 0, 1, 1],
  half: [0.15, 0.05, 0.7, 0.5],
  face: [0.3, 0.02, 0.4, 0.3],
};

function usage() {
  console.error("reference: usage: node scripts/check/reference.mjs <scene> <label[,label...]> --ref reference.png [--out dir] [--tick N] [--views front,side] [--frames full,half,face] [--ref-crops \"full=x,y,w,h;half=...;face=...\"] [--front x,y,z] [--focal 3.4] [--fill 0.85] [--keep label,...] [--full-scene] [--json]");
}

function parseCrops(value) {
  const crops = { ...DEFAULT_CROPS };
  for (const entry of value.split(";")) {
    const [name, numbers] = entry.split("=");
    if (!name || numbers === undefined || !(name in crops)) {
      throw new Error(`unknown reference crop "${entry}" (expected full=..., half=..., face=...)`);
    }
    const rect = numbers.split(",").map(Number);
    if (rect.length !== 4 || rect.some(Number.isNaN) || rect[2] <= 0 || rect[3] <= 0) {
      throw new Error(`reference crop "${name}" needs x,y,width,height`);
    }
    crops[name] = rect;
  }
  return crops;
}

function parseLabels(value) {
  return value.split(",").map((label) => label.trim()).filter(Boolean);
}

function normalize(value) {
  const length = Math.hypot(value[0], value[1], value[2]);
  return length === 0 ? [0, 0, 1] : [value[0] / length, value[1] / length, value[2] / length];
}

function unionBounds(a, b) {
  return [
    Math.min(a[0], b[0]),
    Math.min(a[1], b[1]),
    Math.min(a[2], b[2]),
    Math.max(a[3], b[3]),
    Math.max(a[4], b[4]),
    Math.max(a[5], b[5]),
  ];
}

// One draw's world bounds. A mesh uses the bounds of the mesh it draws run
// through its evaluated model matrix; a built-in shape uses its evaluated
// position and scale (two units wide, so the scale is the half extent).
function drawBounds(draw, meshBounds) {
  const position = draw.position;
  const scale = draw.scale;
  const mesh = draw.meshId > 0 ? meshBounds(draw.meshId) : null;
  if (!mesh) {
    const x = Math.abs(scale.x);
    const y = Math.abs(scale.y);
    const z = Math.abs(scale.z);
    return [position.x - x, position.y - y, position.z - z, position.x + x, position.y + y, position.z + z];
  }
  const model = Array.isArray(draw.model) && draw.model.length === 16 ? draw.model : null;
  const [minX, minY, minZ, maxX, maxY, maxZ] = mesh;
  const corners = [];
  for (const x of [minX, maxX]) {
    for (const y of [minY, maxY]) {
      for (const z of [minZ, maxZ]) {
        if (model) {
          corners.push([
            model[0] * x + model[4] * y + model[8] * z + model[12],
            model[1] * x + model[5] * y + model[9] * z + model[13],
            model[2] * x + model[6] * y + model[10] * z + model[14],
          ]);
        } else {
          corners.push([position.x + x, position.y + y, position.z + z]);
        }
      }
    }
  }
  return [
    Math.min(...corners.map((point) => point[0])),
    Math.min(...corners.map((point) => point[1])),
    Math.min(...corners.map((point) => point[2])),
    Math.max(...corners.map((point) => point[0])),
    Math.max(...corners.map((point) => point[1])),
    Math.max(...corners.map((point) => point[2])),
  ];
}

// The three framings and two bearings, in world units. The frame height a
// camera sees at a target is 2 * distance / focal (the engine's lens), so a
// framing that should fill `fill` of the frame needs that distance.
function referenceCameras(bounds, options) {
  const [minX, minY, minZ, maxX, maxY, maxZ] = bounds;
  const centre = [(minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2];
  const height = Math.max(1e-3, maxY - minY);
  const front = normalize(options.front ?? [0, 0, 1]);
  const side = normalize([front[2], 0, -front[0]]);
  const directions = { front, side };
  const framings = {
    full: { target: [centre[0], centre[1], centre[2]], height: height / options.fill },
    half: { target: [centre[0], maxY - height * 0.27, centre[2]], height: (height * 0.55) / options.fill },
    face: { target: [centre[0], maxY - height * 0.1, centre[2]], height: (height * 0.2) / options.fill },
  };
  const cameras = [];
  for (const frame of options.frames) {
    const framing = framings[frame];
    if (!framing) continue;
    const distance = Math.max(0.25, (options.focal * Math.max(0.1, framing.height)) / 2);
    for (const view of options.views) {
      const direction = directions[view];
      if (!direction) continue;
      cameras.push({
        frame,
        view,
        target: framing.target,
        eye: [
          framing.target[0] + direction[0] * distance,
          framing.target[1] + direction[1] * distance,
          framing.target[2] + direction[2] * distance,
        ],
        distance,
      });
    }
  }
  return cameras;
}

function hstack(images, gap) {
  const height = Math.max(...images.map((image) => image.height));
  const width = images.reduce((sum, image) => sum + image.width, 0) + gap * (images.length - 1);
  const out = new Uint8Array(width * height * 4);
  out.fill(24);
  for (let i = 3; i < out.length; i += 4) out[i] = 255;
  let left = 0;
  for (const image of images) {
    for (let y = 0; y < image.height; y += 1) {
      out.set(image.data.subarray(y * image.width * 4, (y + 1) * image.width * 4), (y * width + left) * 4);
    }
    left += image.width + gap;
  }
  return { width, height, data: out };
}

function vstack(images, gap) {
  const width = Math.max(...images.map((image) => image.width));
  const height = images.reduce((sum, image) => sum + image.height, 0) + gap * (images.length - 1);
  const out = new Uint8Array(width * height * 4);
  out.fill(24);
  for (let i = 3; i < out.length; i += 4) out[i] = 255;
  let top = 0;
  for (const image of images) {
    for (let y = 0; y < image.height; y += 1) {
      out.set(image.data.subarray(y * image.width * 4, (y + 1) * image.width * 4), ((top + y) * width) * 4);
    }
    top += image.height + gap;
  }
  return { width, height, data: out };
}

const [scene, labelArg, ...rest] = process.argv.slice(2);
const options = {
  out: `tmp/reference/${scene ?? "scene"}`,
  ref: null,
  tick: null,
  views: ["front", "side"],
  frames: ["full", "half", "face"],
  crops: { ...DEFAULT_CROPS },
  front: null,
  focal: 3.4,
  fill: 0.85,
  keep: [],
  fullScene: false,
  json: false,
};
for (let at = 0; at < rest.length; at += 1) {
  const name = rest[at];
  if (name === "--full-scene") {
    options.fullScene = true;
    continue;
  }
  if (name === "--json") {
    options.json = true;
    continue;
  }
  const value = rest[at + 1];
  if (value === undefined) {
    usage();
    process.exit(2);
  }
  at += 1;
  try {
    if (name === "--out") options.out = value;
    else if (name === "--ref") options.ref = value;
    else if (name === "--tick") options.tick = Number(value);
    else if (name === "--views") options.views = value.split(",").map((view) => view.trim()).filter(Boolean);
    else if (name === "--frames") options.frames = value.split(",").map((frame) => frame.trim()).filter(Boolean);
    else if (name === "--ref-crops") options.crops = parseCrops(value);
    else if (name === "--front") options.front = value.split(",").map(Number);
    else if (name === "--focal") options.focal = Number(value);
    else if (name === "--fill") options.fill = Number(value);
    else if (name === "--keep") options.keep = value.split(",").map((label) => label.trim()).filter(Boolean);
    else {
      usage();
      process.exit(2);
    }
  } catch (error) {
    console.error(`reference: ${error.message}`);
    process.exit(2);
  }
}
const labels = labelArg ? parseLabels(labelArg) : [];
if (!scene || labels.length === 0 || !options.ref) {
  usage();
  process.exit(2);
}
if (options.front && (options.front.length !== 3 || options.front.some(Number.isNaN))) {
  console.error("reference: --front needs x,y,z");
  process.exit(2);
}
if (options.frames.some((frame) => !(frame in options.crops)) || options.views.some((view) => !["front", "side"].includes(view))) {
  console.error("reference: --frames are full,half,face and --views are front,side");
  process.exit(2);
}

const browser = await connect(CDP_URL);
let rendered;
try {
  await browser.send("Runtime.enable");
  await browser.send("Page.enable");
  await browser.send("Network.setCacheDisabled", { cacheDisabled: true });
  await browser.send("Page.navigate", { url: toolUrl(`${DEMO_URL}?scene=${scene}`) });
  let ready = false;
  for (let attempt = 0; attempt < 160 && !ready; attempt += 1) {
    await new Promise((resolvePromise) => setTimeout(resolvePromise, 250));
    ready = await browser.evaluate(() => typeof agentfield === "object" && agentfield !== null && Array.isArray(agentfield.scenes) && Boolean(agentfield.renderer) && typeof agentfield.loadScene === "function" && !document.querySelector("#backend")?.textContent.includes("检测"));
  }
  if (!ready) throw new Error(`the demo at ${DEMO_URL} did not start`);
  const page = await browser.evaluate(async (config) => {
    agentfield.loadScene(config.scene);
    agentfield.pause();
    const engine = agentfield.engine;
    engine.frameSize(1920, 1080);
    const wanted = new Set([...config.labels, ...config.keep]);
    if (!config.fullScene) {
      for (const entity of engine.observe().entities) {
        if (!wanted.has(entity.label) && entity.opacityMode !== "hidden") engine.opacityMode(entity.id, "hidden");
      }
    }
    const meta = agentfield.scenes.find((item) => item.id === config.scene) ?? {};
    const tick = config.tick ?? meta.default_tick ?? 0;
    agentfield.seek(tick);
    const plan = engine.renderPlan();
    const observed = engine.observe();
    const draws = [];
    const ids = new Set();
    for (const draw of plan.draws) {
      if (!wanted.has(draw.label)) continue;
      draws.push({
        label: draw.label,
        meshId: draw.meshId,
        position: { x: draw.position.x, y: draw.position.y, z: draw.position.z },
        scale: { x: draw.scale.x, y: draw.scale.y, z: draw.scale.z },
        model: Array.isArray(draw.model) ? draw.model.slice() : null,
      });
      if (draw.meshId > 0) ids.add(draw.meshId);
    }
    const meshBounds = {};
    for (const id of ids) {
      const info = engine.meshInfo(id);
      if (info && info.code === 0 && Array.isArray(info.bounds)) meshBounds[id] = info.bounds;
    }
    const entities = observed.entities
      .filter((entity) => wanted.has(entity.label))
      .map((entity) => ({
        label: entity.label,
        position: { x: entity.position.x, y: entity.position.y, z: entity.position.z },
        scale: { x: entity.scale.x, y: entity.scale.y, z: entity.scale.z },
      }));
    return {
      draws,
      meshBounds,
      entities,
      camera: observed.camera,
      tick,
      length: Math.max(1, meta.play_length ?? 1),
      missing: draws.length === 0 && entities.length === 0,
      seen: observed.entities.map((entity) => entity.label).filter(Boolean),
      errors: (window.__errors ?? []).length,
    };
  }, { ...options, scene, labels });

  if (page.missing) {
    console.error(`reference: no entity of ${scene} is drawn under the labels "${labels.join(", ")}"; the chapter's labels are: ${(page.seen ?? []).join(" | ")}`);
    process.exit(2);
  }
  let bounds = null;
  for (const draw of page.draws) {
    const next = drawBounds(draw, (id) => page.meshBounds[id] ?? null);
    bounds = bounds ? unionBounds(bounds, next) : next;
  }
  if (!bounds) {
    for (const entity of page.entities) {
      const scale = Math.max(Math.abs(entity.scale.x), Math.abs(entity.scale.y), Math.abs(entity.scale.z), 0.1);
      const next = [entity.position.x - scale, entity.position.y - scale, entity.position.z - scale, entity.position.x + scale, entity.position.y + scale, entity.position.z + scale];
      bounds = bounds ? unionBounds(bounds, next) : next;
    }
  }
  const front = options.front ?? [page.camera.position.x - page.camera.target.x, 0, page.camera.position.z - page.camera.target.z];
  const cameras = referenceCameras(bounds, { ...options, front });
  const result = await browser.evaluate(async (config) => {
    const engine = agentfield.engine;
    const out = [];
    for (const camera of config.cameras) {
      engine.cameraFocal(camera.eye, camera.target, config.focal);
      engine.track({ id: 126, target: 0, property: "cameraPosition", kind: "keys", mode: "loop", interp: "linear", length: config.length, keys: [[0, ...camera.eye], [config.length, ...camera.eye]] });
      engine.track({ id: 127, target: 0, property: "cameraTarget", kind: "keys", mode: "loop", interp: "linear", length: config.length, keys: [[0, ...camera.target], [config.length, ...camera.target]] });
      agentfield.seek(config.tick);
      out.push({ frame: camera.frame, view: camera.view, eye: camera.eye, target: camera.target, png: document.querySelector("#viewport").toDataURL("image/png") });
    }
    return { frames: out, errors: (window.__errors ?? []).length };
  }, { cameras, tick: page.tick, length: page.length, focal: options.focal });
  rendered = { ...page, bounds, frames: result.frames, errors: result.errors };
} finally {
  await browser.close();
}
if (!rendered.frames?.length) {
  console.error("reference: the page rendered no framing");
  process.exit(2);
}

let reference;
try {
  reference = decodePng(await readFile(resolve(options.ref)));
} catch (error) {
  console.error(`reference: cannot read ${options.ref}: ${error.message}`);
  process.exit(2);
}

await mkdir(options.out, { recursive: true });
const report = {
  scene,
  labels,
  tick: rendered.tick,
  reference: options.ref,
  crops: options.crops,
  focal: options.focal,
  fill: options.fill,
  bounds: rendered.bounds,
  frames: {},
  renders: {},
  pageErrors: rendered.errors,
};
const rows = [];
const panelWidth = 640;
const panelHeight = 360;
for (const frame of rendered.frames) {
  const pngBytes = Buffer.from(frame.png.slice(frame.png.indexOf(",") + 1), "base64");
  const actual = decodePng(pngBytes);
  const crop = cropImage(reference, options.crops[frame.frame]);
  const referenceImage = resizeImage(crop, actual.width, actual.height);
  const metrics = compareImages(actual, referenceImage);
  const key = `${frame.frame}-${frame.view}`;
  report.frames[frame.frame] ??= {};
  report.frames[frame.frame][frame.view] = metrics;
  report.renders[key] = {
    sha256: createHash("sha256").update(pngBytes).digest("hex"),
    digest: metrics.digestActual,
    referenceDigest: metrics.digestRef,
  };
  await writeFile(`${options.out}/${key}.png`, pngBytes);
  await writeFile(`${options.out}/ref-${frame.frame}.png`, encodePng(crop));
  rows.push({ frame: frame.frame, view: frame.view, metrics, actual, reference: referenceImage });
}
const panels = [];
for (const frame of options.frames) {
  const views = options.views.map((view) => {
    const row = rows.find((item) => item.frame === frame && item.view === view);
    if (!row) return null;
    return composeSideBySide(
      resizeImage(row.actual, panelWidth, panelHeight),
      resizeImage(row.reference, panelWidth, panelHeight),
    );
  }).filter(Boolean);
  if (views.length) panels.push(hstack(views, 8));
}
if (panels.length) {
  const sheet = vstack(panels, 8);
  await writeFile(`${options.out}/sheet.png`, encodePng(sheet));
  report.sheet = { width: sheet.width, height: sheet.height, sha256: createHash("sha256").update(encodePng(sheet)).digest("hex") };
}
await writeFile(`${options.out}/metrics.json`, JSON.stringify(report, null, 2));

for (const row of rows) {
  const m = row.metrics;
  console.log(`${row.frame.padEnd(4)} ${row.view.padEnd(5)} silhouetteIoU=${m.silhouetteIoU.toFixed(4)} edgeDensity=${m.edgeDensityActual.toFixed(4)} (ref ${m.edgeDensityRef.toFixed(4)}, ratio ${m.edgeDensityRatio === null ? "n/a" : m.edgeDensityRatio.toFixed(2)}) toneDistance=${m.toneDistance.toFixed(4)} (bins ${m.toneBinsActual}/${m.toneBinsRef})`);
}
if (options.json) console.log(JSON.stringify(report, null, 2));
console.log(`${options.out}/sheet.png`);
console.log(`${options.out}/metrics.json (${rendered.frames.length} framings${rendered.errors ? `, ${rendered.errors} page errors` : ""})`);
