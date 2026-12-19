// The cost model's calibration scenes. Each is a small scene built on a fresh engine through
// the public API with one thing varied against the one before it in its group, so that what
// that one thing costs is a difference of two measurements and not a coefficient of a fit over
// chapters whose features move together. `calibrationScene` runs in the page as well as in Node
// (gpu.mjs cost --calibrate sends its source there), so it closes over nothing: every helper it
// uses is inside it.
//
// A scene's `about` says what it adds. The page's own tier is used throughout; a scene's `tier`
// overrides the levers it varies. Every scene stands on one wall that fills the frame.

export const CALIBRATION = [
  // the frame's always-on passes, then one environment effect at a time
  { name: "bare", about: "hard shadows, no lamps, nothing else" },
  { name: "bloom", about: "bloomStrength 0.3" },
  { name: "ao", about: "aoStrength 0.5" },
  { name: "noaa", about: "bare with the page's antialias off", tier: { antialias: false } },
  { name: "noindirect", about: "bare with the scene's indirect light off", tier: { sceneIndirect: false } },
  { name: "probe1", about: "bare with the probe on a stride of six, one face a tick", tier: { sceneIndirectStride: 6 } },
  { name: "noaa-ao", about: "occlusion with the page's antialias off", tier: { antialias: false } },
  { name: "skybg", about: "skyBackground 1" },
  { name: "stars", about: "starField 1" },
  { name: "haze", about: "haze 0.8" },
  { name: "grade", about: "gradeVignette 0.3, gradeSaturation 0.9" },
  { name: "lens", about: "aperture 0.5" },
  { name: "autoexposure", about: "autoExposure 1" },
  { name: "skytable", about: "ambientModel sky, the irradiance table" },
  { name: "skydome", about: "skyStrength 0.5" },
  // the main shader's weights
  { name: "soft0.25", about: "shadowSoftness 0.25" },
  { name: "soft0.5", about: "shadowSoftness 0.5" },
  { name: "soft0.75", about: "shadowSoftness 0.75" },
  { name: "soft1", about: "shadowSoftness 1" },
  { name: "lamp1", about: "one lamp, no shadows" },
  { name: "lamp2", about: "two lamps, no shadows" },
  { name: "lamp3", about: "three lamps, no shadows" },
  { name: "lamp3shadow", about: "three lamps, lampShadows 1" },
  { name: "lamp3shadowsoft", about: "three shadowed lamps under soft shadows 0.5" },
  { name: "tex", about: "a colour map" },
  { name: "texmin", about: "a colour map seen eight times as fine" },
  { name: "texaniso1", about: "a colour map at anisotropy 1", tier: { anisotropy: 1 } },
  { name: "normal", about: "a normal map" },
  { name: "roughmap", about: "a roughness map" },
  { name: "metalmap", about: "a metallic map" },
  { name: "emissivemap", about: "an emissive map with emissive 1" },
  { name: "aomap", about: "an occlusion map" },
  { name: "height", about: "a height map, heightScale 0.1" },
  { name: "heightoff", about: "the same with parallax occlusion off", tier: { parallaxOcclusion: false } },
  { name: "clearcoat", about: "clearcoat 1" },
  { name: "metal", about: "metallic 1" },
  { name: "scatter", about: "the material scatter 0.5" },
  { name: "anisotropic", about: "anisotropic 0.8" },
  { name: "toon", about: "toon shading" },
  { name: "outline", about: "a screen-space outline of 2 pixels" },
  { name: "energy", about: "brdfModel energy" },
  { name: "energysoft", about: "brdfModel energy under soft shadows 0.5" },
  { name: "srgb", about: "a colour map read as sRGB" },
  // geometry: draws, vertices, overdraw and the order it is drawn in
  { name: "draws16", about: "sixteen small cubes over the wall" },
  { name: "draws64", about: "sixty-four small cubes over the wall" },
  { name: "draws256", about: "two hundred and fifty-six small cubes over the wall" },
  { name: "groups16", about: "sixteen small cubes over the wall, each its own colour and so its own draw" },
  { name: "groups64", about: "sixty-four of them, a draw each" },
  { name: "verts8k", about: "one small mesh of 16 000 triangles" },
  { name: "verts65k", about: "eight of them, 130 000 triangles" },
  { name: "verts65kedge", about: "eight dense meshes six times as wide, half of them out of the frame" },
  { name: "verts65kout", about: "eight dense meshes beside the frame: their vertices and nothing of their pixels" },
  { name: "verts16kwide", about: "one dense mesh twelve units wide: twenty-two pixels a triangle, a chapter's own geometry" },
  { name: "verts65kwide", about: "eight of them, one over another" },
  { name: "beads", about: "three hundred and forty orbs of a thousand triangles each, the physics chapter's beads" },
  { name: "beads6", about: "the beads with the probe on a stride of six, as the chapter runs it", tier: { sceneIndirectStride: 6 } },
  { name: "beadsout", about: "the beads beside the frame" },
  { name: "beadsbig", about: "the beads twice as wide" },
  { name: "orbs64", about: "sixty-four built-in orbs of a thousand and two hundred and eighty triangles each, twelve pixels wide" },
  { name: "orbs8big", about: "eight of them, forty-eight pixels wide" },
  { name: "over2far", about: "two walls, the far one drawn first" },
  { name: "over4far", about: "four walls, the far ones first" },
  { name: "over8far", about: "eight walls, the far ones first (each shaded whole, then covered)" },
  { name: "over2near", about: "two walls, the near one drawn first" },
  { name: "over4near", about: "four walls, the near ones first" },
  { name: "over8near", about: "eight walls, the near ones first" },
  { name: "over8farao", about: "eight walls far first, aoStrength 0.5 (a depth pre-pass)" },
  { name: "over8nearao", about: "eight walls near first, aoStrength 0.5 (a depth pre-pass)" },
  { name: "cutout", about: "a wall drawn cutout through a checker that keeps every texel" },
  { name: "alpha", about: "a half-transparent wall over the wall" },
  { name: "additive", about: "an additive wall over the wall" },
  { name: "glass", about: "a transmissive pane over a textured wall" },
  { name: "particles256", about: "an emitter of 256 particles over the wall" },
  { name: "particles1024", about: "four of them" },
  // the pixel passes with a step count
  { name: "ssr0.1", about: "screen-space reflection 1 on a floor of roughness 0.1" },
  { name: "ssr0.3", about: "the same at roughness 0.3" },
  { name: "ssr0.6", about: "the same at roughness 0.6" },
  { name: "volume", about: "one noise field over the view, the tier's steps and resolution" },
  { name: "volume16", about: "volumeSteps 16", tier: { volumeSteps: 16 } },
  { name: "volume128", about: "volumeSteps 128", tier: { volumeSteps: 128 } },
  { name: "volume-full", about: "volumeResolution 1", tier: { volumeResolution: 1 } },
  { name: "volume-quarter", about: "volumeResolution 0.25", tier: { volumeResolution: 0.25 } },
  { name: "volume-light8", about: "lightSteps 8" },
  { name: "volume-octaves4", about: "scatterOctaves 4" },
  { name: "volume-nodenoise", about: "the volume denoise off", tier: { volumeDenoise: false } },
  { name: "volume-slab", about: "the field in a slab on the ground: the lower half of the view" },
  { name: "volume-small", about: "the field in a small box: a cloud in a corner of the view" },
  { name: "volume-sparse", about: "coverage 0.2" },
  { name: "volume-dense", about: "coverage 0.85" },
  { name: "volume-lowfreq", about: "frequency 0.0625 in five octaves, a weather's cloud rather than a puff" },
  { name: "emitterfield", about: "an emitter's field, as the physics chapter's mist: particles diffused into a box and marched whole" },
  { name: "structure", about: "a Schwarzschild structure over a lit wall" },
];

export function calibrationScene(engine, name) {
  const code = (result, what) => {
    const value = result && result.code !== undefined ? result.code : result && result.lastError;
    if (value !== 0) throw new Error(`${name}: ${what} answered ${value} ${JSON.stringify((result && result.diagnostics) ?? [])}`);
    return result;
  };
  const matte = { metallic: 0, roughness: 0.8, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
  const spawnWall = (z, colour) => {
    const id = code(engine.spawn({ shape: "cube", position: [0, 0, z], scale: [16, 16, 0.05], rotation: [0, 0, 0], color: colour }), "spawn").lastSpawned;
    code(engine.material(id, matte), "material");
    return id;
  };
  const texture = (size, paint) => {
    const pixels = new Uint8Array(size * size * 4);
    for (let y = 0; y < size; y += 1) for (let x = 0; x < size; x += 1) pixels.set(paint(x, y), (y * size + x) * 4);
    return code(engine.uploadTexture({ width: size, height: size, pixels, wrap: 1, filter: 1 }), "uploadTexture").id;
  };
  const checker = (cells = 16, a = [220, 200, 180], b = [40, 50, 60]) => texture(256, (x, y) => ((((x * cells / 256) | 0) + ((y * cells / 256) | 0)) & 1 ? b : a).concat(255));
  const flat = (red, green, blue) => texture(2, () => [red, green, blue, 255]);
  const lamps = (count) => {
    const spots = [[2, 1, 3], [-2, 1, 3], [0, -1.5, 3]];
    for (let index = 0; index < count; index += 1) {
      const holder = code(engine.spawn({ shape: "cube", position: spots[index], scale: [0.02, 0.02, 0.02], rotation: [0, 0, 0], color: 0xffffff }), "spawn holder").lastSpawned;
      code(engine.lamp({ target: holder, color: 0xffffff, intensity: 1 }), "lamp");
    }
  };
  const environment = (change) => code(engine.environment(change), "environment");
  const cubeGrid = (side, own = false) => {
    // the entity table's default holds sixty-four; the grid needs a row more than that
    code(engine.worldBudget({ entities: side * side + 1 }), "worldBudget");
    for (let row = 0; row < side; row += 1) {
      for (let column = 0; column < side; column += 1) {
        const id = code(engine.spawn({ shape: "cube", position: [(column + 0.5) / side * 6 - 3, (row + 0.5) / side * 6 - 3, 1], scale: [0.03, 0.03, 0.03], rotation: [0, 0, 0], color: 0x66aa88 + (own ? (row * side + column) * 0x0101 : 0) }), "spawn").lastSpawned;
        code(engine.material(id, matte), "material");
      }
    }
  };
  const denseMeshes = (count, width = 0.6, across = 0) => {
    const mesh = code(engine.buildMesh({ kind: "plane", width: 1, depth: 1, segmentsX: 89, segmentsZ: 90 }), "buildMesh").id;
    for (let index = 0; index < count; index += 1) {
      const id = code(engine.spawnMesh({ meshId: mesh, position: [across, 0, 1 + index * 0.01], rotation: [Math.PI / 2, 0, 0], scale: [width, width, width], color: 0x6688aa }), "spawnMesh").lastSpawned;
      code(engine.material(id, matte), "material");
    }
  };
  // orbs out of an emitter, as the physics chapter's beads: each is the built-in sphere, about
  // a thousand triangles, and all of them are one instanced draw
  const beads = (across = 0, width = 0.14, count = 34, holders = 10) => {
    for (let index = 0; index < holders; index += 1) {
      const holder = code(engine.spawn({ shape: "orb", position: [across + ((index % 5) - 2) * 0.9, (Math.floor(index / 5) - 0.5) * 0.9, 2.5], scale: [width, width, width], rotation: [0, 0, 0], color: 0x6688aa }), "spawn").lastSpawned;
      code(engine.material(holder, matte), "material");
      code(engine.emitter({ target: holder, count, speed: 0.05, spread: 3.14159, tilt: 1.5708, gravity: 0, life: 600, period: 600, seed: 11 + index, floor: -16 }), "emitter");
    }
  };
  // the built-in orb itself, a thousand and two hundred and eighty triangles, instanced
  const orbs = (count, width, span) => {
    code(engine.worldBudget({ entities: count + 1 }), "worldBudget");
    const side = Math.round(Math.sqrt(count));
    for (let index = 0; index < count; index += 1) {
      const id = code(engine.spawn({ shape: "orb", position: [((index % side) + 0.5) / side * span - span / 2, (Math.floor(index / side) + 0.5) / side * span * 0.625 - span * 0.3125, 3], scale: [width, width, width], rotation: [0, 0, 0], color: 0x6688aa }), "spawn").lastSpawned;
      code(engine.material(id, matte), "material");
    }
  };
  const walls = (count, nearFirst) => {
    // the wall every scene stands on is drawn first, so the others stand in front of it:
    // nothing refuses them before their turn. Far first, each is shaded whole and then
    // covered by the next; near first, the ones behind the nearest are refused by its depth
    for (let index = 1; index < count; index += 1) {
      // the camera stands at z = 6, so the smaller z is the farther wall
      spawnWall((nearFirst ? count - index : index) * 0.5, 0x808080);
    }
  };
  const particles = (count) => {
    for (let index = 0; index < count; index += 1) {
      const holder = code(engine.spawn({ shape: "cube", position: [(index - (count - 1) / 2) * 2, 0, 3], scale: [0.02, 0.02, 0.02], rotation: [0, 0, 0], color: 0xffffff }), "spawn").lastSpawned;
      code(engine.emitter({ target: holder, count: 256, speed: 1.5, spread: 3.14159, tilt: 1.5708, gravity: 0.5, life: 600, period: 600, seed: 7 + index, floor: -16 }), "emitter");
    }
  };
  const field = (change) => code(engine.scatter({ target: base, source: "noise", octaves: 1, frequency: 0.5, seed: 3, coverage: 0.5, detail: 0.3, warp: 0.2, baseFeather: 0.5, density: 1, centre: [0, 0, 3], halfExtent: [14, 14, 3], resolution: 8, iterations: 4, diffusivity: 0.5, extinction: 1, emission: 0.3, lightSteps: 0, scatterOctaves: 1, ...change }), "scatter");
  const base = spawnWall(0, 0x808080);
  engine.frameSize(768, 480);
  code(engine.camera([0, 0, 6], [0, 0, 0]), "camera");
  code(engine.light([-4, 8, 5], 0xfff1d6), "light");
  switch (name) {
    case "bare": case "noaa": case "noindirect": case "probe1": break;
    case "bloom": environment({ bloomStrength: 0.3 }); break;
    case "ao": case "noaa-ao": environment({ aoStrength: 0.5 }); break;
    case "skybg": environment({ skyBackground: 1 }); break;
    case "stars": environment({ starField: 1 }); break;
    case "haze": environment({ haze: 0.8, hazeDistance: 6 }); break;
    case "grade": environment({ gradeVignette: 0.3, gradeSaturation: 0.9 }); break;
    case "lens": environment({ aperture: 0.5, focus: 6 }); break;
    case "autoexposure": environment({ autoExposure: 1 }); break;
    case "skytable": environment({ ambientModel: "sky" }); break;
    case "skydome": environment({ skyStrength: 0.5 }); break;
    case "soft0.25": environment({ shadowSoftness: 0.25 }); break;
    case "soft0.5": environment({ shadowSoftness: 0.5 }); break;
    case "soft0.75": environment({ shadowSoftness: 0.75 }); break;
    case "soft1": environment({ shadowSoftness: 1 }); break;
    case "lamp1": lamps(1); break;
    case "lamp2": lamps(2); break;
    case "lamp3": lamps(3); break;
    case "lamp3shadow": lamps(3); environment({ lampShadows: 1 }); break;
    case "lamp3shadowsoft": lamps(3); environment({ lampShadows: 1, shadowSoftness: 0.5 }); break;
    case "tex": code(engine.texture(base, checker()), "texture"); break;
    case "texmin": code(engine.texture(base, checker()), "texture"); code(engine.uvTransform(base, { scale: [8, 8], offset: [0, 0] }), "uvTransform"); break;
    case "texaniso1": code(engine.texture(base, checker()), "texture"); break;
    case "normal": code(engine.normalTexture(base, flat(128, 128, 255)), "normalTexture"); break;
    case "roughmap": code(engine.roughnessTexture(base, checker(8, [200, 200, 200], [60, 60, 60])), "roughnessTexture"); break;
    case "metalmap": code(engine.metallicTexture(base, checker(8, [255, 255, 255], [0, 0, 0])), "metallicTexture"); break;
    case "emissivemap": code(engine.emissiveTexture(base, checker()), "emissiveTexture"); code(engine.material(base, { ...matte, emissive: 1 }), "material"); break;
    case "aomap": code(engine.aoTexture(base, flat(128, 128, 128)), "aoTexture"); break;
    case "height":
    case "heightoff": {
      const ramp = texture(64, (x) => [Math.round(x * 255 / 63), 0, 0, 255]);
      code(engine.heightTexture(base, ramp), "heightTexture");
      code(engine.heightScale(base, 0.1), "heightScale");
      break;
    }
    case "clearcoat": code(engine.material(base, { ...matte, clearcoat: 1 }), "material"); break;
    case "metal": code(engine.material(base, { ...matte, metallic: 1 }), "material"); break;
    case "scatter": code(engine.material(base, { ...matte, scatter: 0.5 }), "material"); break;
    case "anisotropic": code(engine.material(base, { ...matte, anisotropic: 0.8 }), "material"); break;
    case "toon": code(engine.material(base, { ...matte, shading: "toon" }), "material"); break;
    case "outline": code(engine.outline(base, { width: 2, color: 0x000000 }), "outline"); break;
    case "energy": environment({ brdfModel: "energy" }); break;
    case "energysoft": environment({ brdfModel: "energy", shadowSoftness: 0.5 }); break;
    case "srgb": code(engine.texture(base, checker()), "texture"); environment({ colourSpace: "srgb" }); break;
    case "draws16": cubeGrid(4); break;
    case "draws64": cubeGrid(8); break;
    case "draws256": cubeGrid(16); break;
    case "groups16": cubeGrid(4, true); break;
    case "groups64": cubeGrid(8, true); break;
    case "verts8k": denseMeshes(1); break;
    case "verts65k": denseMeshes(8); break;
    case "verts65kedge": denseMeshes(8, 6, 8); break;
    case "verts65kout": denseMeshes(8, 6, 14); break;
    case "verts16kwide": denseMeshes(1, 12); break;
    case "verts65kwide": denseMeshes(8, 12); break;
    case "beads": case "beads6": beads(); break;
    case "beadsout": beads(7); break;
    case "beadsbig": beads(0, 0.28); break;
    case "orbs64": orbs(64, 0.12, 5); break;
    case "orbs8big": orbs(8, 0.5, 5); break;
    case "over2far": walls(2, false); break;
    case "over4far": walls(4, false); break;
    case "over8far": walls(8, false); break;
    case "over2near": walls(2, true); break;
    case "over4near": walls(4, true); break;
    case "over8near": walls(8, true); break;
    case "over8farao": walls(8, false); environment({ aoStrength: 0.5 }); break;
    case "over8nearao": walls(8, true); environment({ aoStrength: 0.5 }); break;
    case "cutout": {
      // nothing is thrown away: what the discard has in its way is read on a scene that keeps
      // every texel (a checker that throws half of them away shades half a wall, and so costs
      // less than the plain one)
      const kept = texture(128, (x, y) => ((((x * 16 / 128) | 0) + ((y * 16 / 128) | 0)) & 1 ? [220, 200, 180, 255] : [40, 50, 60, 255]));
      code(engine.texture(base, kept), "texture");
      code(engine.opacityMode(base, "cutout"), "opacityMode");
      break;
    }
    case "alpha": code(engine.opacity(spawnWall(0.5, 0xcc4444), 0.5), "opacity"); break;
    case "additive": code(engine.opacityMode(spawnWall(0.5, 0x4444cc), "additive"), "opacityMode"); break;
    case "glass": {
      code(engine.texture(base, checker()), "texture");
      const pane = code(engine.buildMesh({ kind: "plane", width: 16, depth: 16 }), "buildMesh").id;
      const id = code(engine.spawnMesh({ meshId: pane, position: [0, 0, 1], rotation: [Math.PI / 2, 0, 0], scale: [1, 1, 1], color: 0xffffff }), "spawnMesh").lastSpawned;
      code(engine.material(id, { ...matte, roughness: 0.05 }), "material");
      code(engine.transmission(id, 0.8), "transmission");
      break;
    }
    case "particles256": particles(1); break;
    case "particles1024": particles(4); break;
    case "ssr0.1": reflective(0.1); break;
    case "ssr0.3": reflective(0.3); break;
    case "ssr0.6": reflective(0.6); break;
    case "volume": field({}); break;
    case "volume16": field({}); break;
    case "volume128": field({}); break;
    case "volume-full": field({}); break;
    case "volume-quarter": field({}); break;
    case "volume-light8": field({ lightSteps: 8 }); break;
    case "volume-octaves4": field({ scatterOctaves: 4 }); break;
    case "volume-nodenoise": field({}); break;
    case "volume-slab": field({ centre: [0, -0.6, 2], halfExtent: [12, 0.6, 12] }); break;
    case "volume-small": field({ centre: [2.5, 1.8, 3], halfExtent: [1.2, 1.2, 1.2] }); break;
    case "volume-sparse": field({ coverage: 0.2 }); break;
    case "volume-dense": field({ coverage: 0.85 }); break;
    case "volume-lowfreq": field({ frequency: 0.0625, octaves: 5, detail: 0.42, warp: 0.06, baseFeather: 0.16, density: 1.9 }); break;
    case "emitterfield": {
      // an emitter's field is marched over the whole frame at a fixed count of steps, where a
      // noise field is marched at the tier's: it is the physics chapter's mist, read apart
      const source = code(engine.spawn({ shape: "cube", position: [0, 0, 2], scale: [0.05, 0.05, 0.05], rotation: [0, 0, 0], color: 0x8ed8ff }), "spawn source").lastSpawned;
      code(engine.opacity(source, 0), "opacity");
      code(engine.emitter({ target: source, count: 84, speed: 1.4, spread: 0.95, tilt: 0, gravity: 0.35, life: 90, period: 120, seed: 29, floor: -2 }), "emitter");
      code(engine.scatter({ target: source, source: "emitter", resolution: 14, iterations: 8, diffusivity: 0.9, operator: "anisotropic", centre: [0, 0, 2], halfExtent: [1.7, 0.95, 1.5], extinction: 1.45, emission: 0.95, anisotropy: 0.35, lightSteps: 4, edgeFade: 0.22 }), "scatter");
      break;
    }
    case "structure": {
      code(engine.texture(base, checker()), "texture");
      code(engine.move(base, [0, 0, -5]), "move");
      const carrier = code(engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [1, 1, 1], rotation: [0, 0, 0], color: 0x202020 }), "spawn carrier").lastSpawned;
      code(engine.spaceTime({ target: carrier, metric: "schwarzschild", radius: 0.5, extent: 4 }), "spaceTime");
      break;
    }
    default: throw new Error(`no calibration scene is called ${name}`);
  }
  function reflective(roughness) {
    const floor = code(engine.buildMesh({ kind: "plane", width: 16, depth: 16 }), "buildMesh").id;
    const id = code(engine.spawnMesh({ meshId: floor, position: [0, -1.5, 2], rotation: [0, 0, 0], scale: [1, 1, 1], color: 0x606060 }), "spawnMesh").lastSpawned;
    code(engine.material(id, { ...matte, roughness }), "material");
    code(engine.move(base, [0, 0, -4]), "move");
    code(engine.texture(base, checker()), "texture");
    code(engine.camera([0, 1.2, 5], [0, 0, 0]), "camera");
    environment({ ssrStrength: 1 });
  }
  return base;
}
