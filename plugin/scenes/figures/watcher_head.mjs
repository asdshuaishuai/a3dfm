// K1, second cut: the watcher bust. The head is one sculpted sphere with a
// flattened face plane, pressed eye sockets and raised brow, nose, lips, chin
// and ears; the eyes are built from sclera, iris, pupil and highlight spheres.
// Hair is a lathe cap plus a fringe, side locks and back locks; the bust is a
// lathe coat with a standing collar and a brooch, on a pedestal in a dark
// studio with a key light and two practicals.
//
// The handle the builder returns is what tests/figures.test.mjs addresses; a
// scene run through `a3dfm lint` ignores it.

const watcherBust = {
  name: "watcher-bust",
  seed: 977,
  head: [0, 1.62, 0],
  headRadius: 0.12,
  neck: [0, 1.475, 0],
  bust: [0, 1.34, 0],
  collar: [0, 1.42, 0],
  loopTicks: 120,
  sculpt: [
    { brush: "flatten", centre: [0, 0, 0.120], radius: 0.115, strength: 0.95, falloff: 2, direction: [0, 0, 1] },
    { brush: "gather", centre: [0, -0.085, 0.04], radius: 0.105, strength: 0.55, falloff: 2, direction: [0, 1, 0] },
    { brush: "raise", centre: [0, 0.006, 0.126], radius: 0.024, strength: 0.030, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0, 0.064, 0.118], radius: 0.052, strength: 0.012, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [-0.058, -0.014, 0.114], radius: 0.036, strength: 0.011, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0.058, -0.014, 0.114], radius: 0.036, strength: 0.011, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0, -0.092, 0.116], radius: 0.032, strength: 0.016, falloff: 2, direction: [0, 0, 1] },
    { brush: "crease", centre: [-0.044, 0.028, 0.118], radius: 0.032, strength: -0.022, falloff: 2, direction: [0, 0, 1] },
    { brush: "crease", centre: [0.044, 0.028, 0.118], radius: 0.032, strength: -0.022, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0, -0.047, 0.124], radius: 0.016, strength: 0.006, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0, -0.064, 0.124], radius: 0.016, strength: 0.007, falloff: 2, direction: [0, 0, 1] },
    { brush: "crease", centre: [0, -0.055, 0.126], radius: 0.022, strength: -0.008, falloff: 2, direction: [0, 0, 1] },
    { brush: "smooth", centre: [0, 0, 0.116], radius: 0.118, strength: 0.10, falloff: 2 },
  ],
  fringe: [
    { spine: [[-0.010, 0.155, 0.045], [-0.030, 0.115, 0.105], [-0.052, 0.085, 0.135], [-0.072, 0.075, 0.128]], radius: 0.014, taper: 0.55 },
    { spine: [[0.010, 0.155, 0.045], [0.030, 0.115, 0.105], [0.052, 0.085, 0.135], [0.072, 0.075, 0.128]], radius: 0.014, taper: 0.55 },
    { spine: [[-0.038, 0.150, 0.030], [-0.070, 0.112, 0.088], [-0.092, 0.082, 0.110], [-0.104, 0.065, 0.098]], radius: 0.012, taper: 0.6 },
    { spine: [[0.038, 0.150, 0.030], [0.070, 0.112, 0.088], [0.092, 0.082, 0.110], [0.104, 0.065, 0.098]], radius: 0.012, taper: 0.6 },
    { spine: [[0.0, 0.160, 0.035], [0.0, 0.125, 0.105], [0.0, 0.092, 0.138], [0.0, 0.080, 0.132]], radius: 0.011, taper: 0.6 },
  ],
  sideHair: [
    { spine: [[-0.092, 0.090, 0.030], [-0.126, 0.030, 0.060], [-0.136, -0.040, 0.040], [-0.128, -0.130, 0.000]], radius: 0.022, taper: 0.6 },
    { spine: [[0.092, 0.090, 0.030], [0.126, 0.030, 0.060], [0.136, -0.040, 0.040], [0.128, -0.130, 0.000]], radius: 0.022, taper: 0.6 },
    { spine: [[-0.112, 0.060, -0.010], [-0.146, 0.000, 0.010], [-0.152, -0.070, -0.010], [-0.140, -0.150, -0.040]], radius: 0.024, taper: 0.6 },
    { spine: [[0.112, 0.060, -0.010], [0.146, 0.000, 0.010], [0.152, -0.070, -0.010], [0.140, -0.150, -0.040]], radius: 0.024, taper: 0.6 },
  ],
  backHair: [
    { spine: [[-0.080, 0.100, -0.070], [-0.108, 0.045, -0.110], [-0.120, -0.040, -0.110], [-0.114, -0.135, -0.080]], radius: 0.026, taper: 0.6 },
    { spine: [[0.080, 0.100, -0.070], [0.108, 0.045, -0.110], [0.120, -0.040, -0.110], [0.114, -0.135, -0.080]], radius: 0.026, taper: 0.6 },
    { spine: [[-0.030, 0.115, -0.084], [-0.040, 0.050, -0.130], [-0.052, -0.045, -0.134], [-0.058, -0.150, -0.106]], radius: 0.025, taper: 0.6 },
    { spine: [[0.030, 0.115, -0.084], [0.040, 0.050, -0.130], [0.052, -0.045, -0.134], [0.058, -0.150, -0.106]], radius: 0.025, taper: 0.6 },
    { spine: [[0.0, 0.118, -0.088], [0.0, 0.050, -0.142], [0.0, -0.050, -0.144], [0.0, -0.160, -0.114]], radius: 0.027, taper: 0.6 },
  ],
};

function buildEye(engine, form, side, hairMeshes) {
  const sign = side === "l" ? -1 : 1;
  const x = sign * 0.044;
  const y = 0.020;
  const scleraMesh = engine.buildMesh({ kind: "sphere", radius: 0.017, segments: 20, rings: 14 }).id;
  const irisMesh = engine.buildMesh({ kind: "sphere", radius: 0.009, segments: 16, rings: 10 }).id;
  const pupilMesh = engine.buildMesh({ kind: "sphere", radius: 0.0045, segments: 12, rings: 8 }).id;
  const glintMesh = engine.buildMesh({ kind: "sphere", radius: 0.0025, segments: 8, rings: 6 }).id;
  const place = (meshId, offset, color, material) => {
    const id = engine.spawnMesh({
      meshId,
      position: [form.head[0] + x + offset[0], form.head[1] + y + offset[1], form.head[2] + offset[2]],
      color,
    }).lastSpawned;
    engine.material(id, material);
    return id;
  };
  const sclera = place(scleraMesh, [0, 0, 0.108], 0xf4efe6, { metallic: 0, roughness: 0.28, clearcoat: 0.5 });
  const iris = place(irisMesh, [0, 0, 0.128], 0x3d6a86, { metallic: 0.1, roughness: 0.25, clearcoat: 0.6 });
  const pupil = place(pupilMesh, [0, 0, 0.134], 0x0d1118, { metallic: 0, roughness: 0.2, emissive: 0.02 });
  const glint = place(glintMesh, [sign * 0.003, 0.005, 0.136], 0xffffff, { metallic: 0, roughness: 0.1, emissive: 1.2 });
  const lid = engine.strand({ spine: [[x - 0.026, y + 0.005, 0.128], [x, y + 0.016, 0.134], [x + 0.026, y + 0.005, 0.128]], radius: 0.006, taper: 0.5, sides: 5, twist: 0 });
  const brow = engine.strand({ spine: [[x - 0.032, y + 0.050, 0.118], [x, y + 0.060, 0.124], [x + 0.034, y + 0.052, 0.116]], radius: 0.0045, taper: 0.35, sides: 5, twist: 0 });
  const lidId = engine.spawnMesh({ meshId: lid.id, position: form.head, color: 0x161b26 }).lastSpawned;
  const browId = engine.spawnMesh({ meshId: brow.id, position: form.head, color: 0x1b2233 }).lastSpawned;
  engine.material(lidId, { metallic: 0, roughness: 0.4 });
  engine.material(browId, { metallic: 0, roughness: 0.4 });
  hairMeshes.push(lid.id, brow.id);
  return { sclera, iris, pupil, glint, lid: lidId, brow: browId };
}

function buildWatcherBust(engine) {
  const form = watcherBust;
  engine.reset(form.seed);
  // studio: floor, backdrop and two practicals
  const floorMesh = engine.buildMesh({ kind: "plane", width: 5, depth: 5 }).id;
  const floor = engine.spawnMesh({ meshId: floorMesh, position: [0, 0.70, 0], color: 0x020304 }).lastSpawned;
  engine.material(floor, { metallic: 0, roughness: 0.75 });
  const backdropMesh = engine.buildMesh({ kind: "plane", width: 3.2, depth: 2.4 }).id;
  const backdrop = engine.spawnMesh({ meshId: backdropMesh, position: [0, 1.25, -1.05], rotation: [Math.PI / 2, 0, 0], color: 0x03040a }).lastSpawned;
  engine.material(backdrop, { metallic: 0, roughness: 0.8 });
  const rimHolder = engine.spawn({ shape: "orb", position: [-0.95, 2.15, -0.75], scale: [0.01, 0.01, 0.01] }).lastSpawned;
  engine.opacityMode(rimHolder, "hidden");
  engine.lamp({ target: rimHolder, color: 0x8fb8ff, intensity: 0.8 });
  const fillHolder = engine.spawn({ shape: "orb", position: [-0.55, 1.65, 0.95], scale: [0.01, 0.01, 0.01] }).lastSpawned;
  engine.opacityMode(fillHolder, "hidden");
  engine.lamp({ target: fillHolder, color: 0x9db4d6, intensity: 0.25 });
  // pedestal and bust
  const baseMesh = engine.buildMesh({ kind: "cylinder", radiusTop: 0.22, radiusBottom: 0.24, height: 0.06, segments: 32 }).id;
  const base = engine.spawnMesh({ meshId: baseMesh, position: [0, 0.73, 0], color: 0x2a2f38 }).lastSpawned;
  engine.material(base, { metallic: 0.2, roughness: 0.55 });
  const standMesh = engine.buildMesh({ kind: "cylinder", radiusTop: 0.15, radiusBottom: 0.17, height: 0.42, segments: 32 }).id;
  const stand = engine.spawnMesh({ meshId: standMesh, position: [0, 0.97, 0], color: 0x2f3540 }).lastSpawned;
  engine.material(stand, { metallic: 0.2, roughness: 0.5 });
  const bustMesh = engine.buildMesh({
    kind: "lathe",
    segments: 48,
    caps: 0,
    profile: [[0.060, 0.16], [0.10, 0.10], [0.17, 0.03], [0.21, -0.04], [0.21, -0.12], [0.19, -0.19]],
  }).id;
  const bust = engine.spawnMesh({ meshId: bustMesh, position: [0, 1.34, 0], scale: [1.0, 0.95, 0.62], color: 0x1a2433 }).lastSpawned;
  engine.material(bust, { metallic: 0.05, roughness: 0.68, clearcoat: 0.05 });
  const shoulderMesh = engine.buildMesh({ kind: "sphere", radius: 0.09, segments: 24, rings: 16 }).id;
  for (const sign of [-1, 1]) {
    const shoulder = engine.spawnMesh({ meshId: shoulderMesh, position: [sign * 0.195, 1.42, 0], scale: [1.0, 0.8, 0.95], color: 0x1a2433 }).lastSpawned;
    engine.material(shoulder, { metallic: 0.05, roughness: 0.68, clearcoat: 0.05 });
  }
  const lapelMesh = engine.buildMesh({ kind: "box", width: 0.05, height: 0.20, depth: 0.02 }).id;
  for (const sign of [-1, 1]) {
    const lapel = engine.spawnMesh({ meshId: lapelMesh, position: [sign * 0.075, 1.36, 0.135], rotation: [0, 0, sign * 0.28], color: 0x24364c }).lastSpawned;
    engine.material(lapel, { metallic: 0.08, roughness: 0.58, clearcoat: 0.1 });
  }
  const collarMesh = engine.buildMesh({
    kind: "lathe",
    segments: 40,
    caps: 0,
    profile: [[0.058, 0.0], [0.072, 0.04], [0.095, 0.08], [0.105, 0.10]],
  }).id;
  const collar = engine.spawnMesh({ meshId: collarMesh, position: form.collar, color: 0x121c2a }).lastSpawned;
  engine.material(collar, { metallic: 0.05, roughness: 0.66, clearcoat: 0.05 });
  const broochMesh = engine.buildMesh({ kind: "sphere", radius: 0.022, segments: 16, rings: 10 }).id;
  const brooch = engine.spawnMesh({ meshId: broochMesh, position: [0, 1.36, 0.150], color: 0xc9a227 }).lastSpawned;
  engine.material(brooch, { metallic: 0.9, roughness: 0.22, emissive: 0.06 });
  // neck and head
  const neckMesh = engine.buildMesh({ kind: "cylinder", radiusTop: 0.055, radiusBottom: 0.065, height: 0.16, segments: 24 }).id;
  const neck = engine.spawnMesh({ meshId: neckMesh, position: form.neck, color: 0xe0bfa6 }).lastSpawned;
  engine.material(neck, { metallic: 0, roughness: 0.45 });
  const headMesh = engine.buildMesh({ kind: "sphere", radius: form.headRadius, segments: 64, rings: 48 }).id;
  let moved = 0;
  for (const stroke of form.sculpt) {
    const result = engine.sculpt({ meshId: headMesh, ...stroke });
    if (result.code !== 0) throw new Error(`sculpt ${stroke.brush} failed: ${result.code}`);
    moved += result.moved;
  }
  const head = engine.spawnMesh({ meshId: headMesh, position: form.head, scale: [0.94, 1.06, 0.92], color: 0xe6c9b0 }).lastSpawned;
  engine.material(head, { metallic: 0, roughness: 0.62, clearcoat: 0.08, scatter: 0.18 });
  // lips: two small flattened lobes over the sculpted mouth line
  const lipMesh = engine.buildMesh({ kind: "sphere", radius: 0.020, segments: 16, rings: 10 }).id;
  for (const [y, sy, color] of [[-0.050, 0.24, 0xb86a6a], [-0.066, 0.28, 0xa95f62]]) {
    const lip = engine.spawnMesh({ meshId: lipMesh, position: [form.head[0], form.head[1] + y, form.head[2] + 0.128], scale: [0.78, sy, 0.36], color }).lastSpawned;
    engine.material(lip, { metallic: 0, roughness: 0.45, clearcoat: 0.2 });
  }
  // ears
  const earMesh = engine.buildMesh({ kind: "sphere", radius: 0.028, segments: 16, rings: 10 }).id;
  for (const sign of [-1, 1]) {
    const ear = engine.spawnMesh({ meshId: earMesh, position: [form.head[0] + sign * 0.112, form.head[1] + 0.005, form.head[2] + 0.0], scale: [0.55, 1.15, 0.8], color: 0xdfbca2 }).lastSpawned;
    engine.material(ear, { metallic: 0, roughness: 0.55, scatter: 0.2 });
  }
  // hair: a cap, a fringe, side locks and back locks
  const capMesh = engine.buildMesh({
    kind: "lathe",
    segments: 48,
    caps: 0,
    profile: [[0.108, 0.075], [0.115, 0.10], [0.110, 0.122], [0.090, 0.142], [0.050, 0.155], [0.0, 0.160]],
  }).id;
  for (let index = 0; index < 8; index += 1) {
    const angle = (index / 8) * Math.PI * 2;
    engine.sculpt({
      meshId: capMesh,
      brush: "crease",
      centre: [0.115 * Math.cos(angle), 0.105, 0.115 * Math.sin(angle)],
      radius: 0.022,
      strength: -0.006,
      falloff: 2,
      direction: [Math.cos(angle), 0, Math.sin(angle)],
    });
  }
  const cap = engine.spawnMesh({ meshId: capMesh, position: form.head, color: 0x1b2233 }).lastSpawned;
  engine.material(cap, { metallic: 0.05, roughness: 0.36, clearcoat: 0.45 });
  const hairMeshes = [capMesh];
  const hairIds = [];
  const locks = [...form.fringe, ...form.sideHair, ...form.backHair];
  locks.forEach((lock, index) => {
    const mesh = engine.strand({ spine: lock.spine, radius: lock.radius, taper: lock.taper, sides: 6, twist: 0 });
    if (mesh.code !== 0) throw new Error(`strand failed: ${mesh.code}`);
    const id = engine.spawnMesh({ meshId: mesh.id, position: form.head, color: index === 2 || index === 3 ? 0x2e3a55 : 0x1b2233 }).lastSpawned;
    engine.material(id, { metallic: 0.05, roughness: 0.36, clearcoat: 0.45 });
    hairMeshes.push(mesh.id);
    hairIds.push(id);
  });
  // eyes
  const eyes = [buildEye(engine, form, "l", hairMeshes), buildEye(engine, form, "r", hairMeshes)];
  // the three-view orbit
  engine.track({
    id: 1,
    target: 0,
    property: "cameraPosition",
    kind: "keys",
    mode: "clamp",
    interp: "smooth",
    length: form.loopTicks,
    keys: [[0, 0, 1.50, 0.68], [40, 0.68, 1.50, 0], [80, 0, 1.50, -0.68], [120, 0, 1.50, 0.68]],
  });
  engine.track({
    id: 2,
    target: 0,
    property: "cameraTarget",
    kind: "keys",
    mode: "clamp",
    interp: "smooth",
    length: form.loopTicks,
    keys: [[0, 0, 1.47, 0], [120, 0, 1.47, 0]],
  });
  engine.camera([0, 1.50, 0.68], [0, 1.47, 0]);
  engine.light([1.35, 2.55, 1.65], 0xffe9cf);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.22, exposure: 0.64, skyStrength: 0, shadowSoftness: 0.55, aoStrength: 0.35 });
  return { head, neck, bust, collar, brooch, pedestal: stand, base, floor, backdrop, cap, hairs: hairIds, eyes, headMesh, moved, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildWatcherBust(engine);
