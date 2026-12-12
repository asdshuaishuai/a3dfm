// K1, first cut: the watcher's head and face block, rebuilt with the engine's
// own sculpt brush and strand builder instead of the page's parametric patches.
// The figure is an original design: a narrow face plane with a raised brow,
// nose and chin, a gathered jaw, and nine layered hair locks. The bust is a
// neck and shoulder block; the coat and skirt are the next K1 cut.
//
// The handle the builder returns is what tests/figures.test.mjs addresses; a
// scene run through `agent.mjs` ignores it.

const watcherHead = {
  name: "watcher-head",
  seed: 977,
  head: [0, 1.55, 0],
  headRadius: 0.12,
  neck: [0, 1.41, 0],
  shoulder: [0, 1.32, 0],
  loopTicks: 120,
  sculpt: [
    { brush: "flatten", centre: [0, 0, 0.120], radius: 0.112, strength: 0.90, falloff: 2, direction: [0, 0, 1] },
    { brush: "gather", centre: [0, -0.085, 0.04], radius: 0.105, strength: 0.55, falloff: 2, direction: [0, 1, 0] },
    { brush: "raise", centre: [0, 0.004, 0.126], radius: 0.026, strength: 0.035, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0, 0.052, 0.122], radius: 0.050, strength: 0.014, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [-0.058, -0.012, 0.116], radius: 0.038, strength: 0.010, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0.058, -0.012, 0.116], radius: 0.038, strength: 0.010, falloff: 2, direction: [0, 0, 1] },
    { brush: "raise", centre: [0, -0.090, 0.118], radius: 0.034, strength: 0.016, falloff: 2, direction: [0, 0, 1] },
    { brush: "crease", centre: [-0.046, 0.024, 0.124], radius: 0.030, strength: -0.014, falloff: 2, direction: [0, 0, 1] },
    { brush: "crease", centre: [0.046, 0.024, 0.124], radius: 0.030, strength: -0.014, falloff: 2, direction: [0, 0, 1] },
    { brush: "crease", centre: [0, -0.052, 0.124], radius: 0.022, strength: -0.005, falloff: 2, direction: [0, 0, 1] },
    { brush: "smooth", centre: [0, 0, 0.120], radius: 0.115, strength: 0.10, falloff: 2 },
  ],
  hair: [
    { spine: [[-0.092, 0.090, 0.030], [-0.126, 0.030, 0.060], [-0.136, -0.040, 0.040], [-0.128, -0.130, 0.000]], radius: 0.024, taper: 0.6 },
    { spine: [[0.092, 0.090, 0.030], [0.126, 0.030, 0.060], [0.136, -0.040, 0.040], [0.128, -0.130, 0.000]], radius: 0.024, taper: 0.6 },
    { spine: [[-0.112, 0.060, -0.010], [-0.146, 0.000, 0.010], [-0.152, -0.070, -0.010], [-0.140, -0.150, -0.040]], radius: 0.026, taper: 0.6 },
    { spine: [[0.112, 0.060, -0.010], [0.146, 0.000, 0.010], [0.152, -0.070, -0.010], [0.140, -0.150, -0.040]], radius: 0.026, taper: 0.6 },
    { spine: [[-0.080, 0.100, -0.070], [-0.108, 0.045, -0.110], [-0.120, -0.040, -0.110], [-0.114, -0.135, -0.080]], radius: 0.027, taper: 0.6 },
    { spine: [[0.080, 0.100, -0.070], [0.108, 0.045, -0.110], [0.120, -0.040, -0.110], [0.114, -0.135, -0.080]], radius: 0.027, taper: 0.6 },
    { spine: [[-0.030, 0.115, -0.084], [-0.040, 0.050, -0.130], [-0.052, -0.045, -0.134], [-0.058, -0.150, -0.106]], radius: 0.026, taper: 0.6 },
    { spine: [[0.030, 0.115, -0.084], [0.040, 0.050, -0.130], [0.052, -0.045, -0.134], [0.058, -0.150, -0.106]], radius: 0.026, taper: 0.6 },
    { spine: [[0.0, 0.118, -0.088], [0.0, 0.050, -0.142], [0.0, -0.050, -0.144], [0.0, -0.160, -0.114]], radius: 0.028, taper: 0.6 },
  ],
};

function buildWatcherHead(engine) {
  const form = watcherHead;
  engine.reset(form.seed);
  const headMesh = engine.buildMesh({ kind: "sphere", radius: form.headRadius, segments: 48, rings: 32 }).id;
  let moved = 0;
  for (const stroke of form.sculpt) {
    const result = engine.sculpt({ meshId: headMesh, ...stroke });
    if (result.code !== 0) throw new Error(`sculpt ${stroke.brush} failed: ${result.code}`);
    moved += result.moved;
  }
  const head = engine.spawnMesh({ meshId: headMesh, position: form.head, scale: [0.92, 1.04, 0.92], color: 0xe6c9b0 }).lastSpawned;
  engine.material(head, { metallic: 0, roughness: 0.72, clearcoat: 0.05 });
  const neckMesh = engine.buildMesh({ kind: "cylinder", radiusTop: 0.045, radiusBottom: 0.055, height: 0.13, segments: 20 }).id;
  const neck = engine.spawnMesh({ meshId: neckMesh, position: form.neck, color: 0xddbda6 }).lastSpawned;
  engine.material(neck, { metallic: 0, roughness: 0.45 });
  const shoulderMesh = engine.buildMesh({ kind: "box", width: 0.34, height: 0.075, depth: 0.16 }).id;
  const shoulder = engine.spawnMesh({ meshId: shoulderMesh, position: form.shoulder, color: 0x243a52 }).lastSpawned;
  engine.material(shoulder, { metallic: 0.1, roughness: 0.5, clearcoat: 0.2 });
  // a hair cap over the skull, rim at the brow: a surface of revolution that
  // leaves the face below y = 0.06 exposed and gives the strands a mass to sit on
  const capMesh = engine.buildMesh({
    kind: "lathe",
    segments: 40,
    caps: 0,
    profile: [[0.112, 0.060], [0.116, 0.085], [0.108, 0.108], [0.084, 0.128], [0.045, 0.140], [0.0, 0.144]],
  }).id;
  const cap = engine.spawnMesh({ meshId: capMesh, position: form.head, color: 0x1d2230 }).lastSpawned;
  engine.material(cap, { metallic: 0.05, roughness: 0.4, clearcoat: 0.4 });
  const hairs = form.hair.map((lock) => {
    const mesh = engine.strand({ spine: lock.spine, radius: lock.radius, taper: lock.taper, sides: 6, twist: 0 });
    if (mesh.code !== 0) throw new Error(`strand failed: ${mesh.code}`);
    const id = engine.spawnMesh({ meshId: mesh.id, position: form.head, color: 0x1d2230 }).lastSpawned;
    engine.material(id, { metallic: 0.05, roughness: 0.35, clearcoat: 0.4 });
    return id;
  });
  // a three-view orbit: front at 0, side at 40, back at 80
  engine.track({
    id: 1,
    target: 0,
    property: "cameraPosition",
    kind: "keys",
    mode: "clamp",
    interp: "smooth",
    length: form.loopTicks,
    keys: [[0, 0, 1.55, 0.42], [40, 0.42, 1.55, 0], [80, 0, 1.55, -0.42], [120, 0, 1.55, 0.42]],
  });
  engine.track({
    id: 2,
    target: 0,
    property: "cameraTarget",
    kind: "keys",
    mode: "clamp",
    interp: "smooth",
    length: form.loopTicks,
    keys: [[0, 0, 1.51, 0], [120, 0, 1.51, 0]],
  });
  engine.camera([0, 1.55, 0.42], [0, 1.51, 0]);
  engine.light([1.75, 1.90, 1.15], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.35, exposure: 0.40, skyStrength: 0.3, shadowSoftness: 0.5, aoStrength: 0.25 });
  return { head, neck, shoulder, cap, hairs, headMesh, moved, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildWatcherHead(engine);
