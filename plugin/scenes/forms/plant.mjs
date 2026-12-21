// The plant reference asset of the form templates: a trunk with four branches
// in two axes, each two bones long, and a leaf at every tip. The branches sway
// with a phase per branch and the upper bone lags the lower; the acceptance
// table compares each leaf with that two-link chain in closed form.
//
// The handle the builder returns is what the acceptance table addresses; a
// scene run through `a3dfm lint` ignores it.

const plant = {
  name: "plant",
  seed: 811,
  loopTicks: 120,
  lowerAmplitude: 0.09,
  upperAmplitude: 0.13,
  lag: 0.5,
  branches: [
    { key: "xp", base: [0.11, 0.5, 0], local: [0.5, 0, 0], axis: [0, 0, 1], phase: 0 },
    { key: "xn", base: [-0.11, 0.5, 0], local: [-0.5, 0, 0], axis: [0, 0, 1], phase: Math.PI },
    { key: "zp", base: [0, 0.45, 0.11], local: [0, 0, 0.5], axis: [1, 0, 0], phase: Math.PI / 2 },
    { key: "zn", base: [0, 0.45, -0.11], local: [0, 0, -0.5], axis: [1, 0, 0], phase: (3 * Math.PI) / 2 },
  ],
  jointLimits: {
    lower: { min: -0.35, max: 0.35 },
    upper: { min: -0.45, max: 0.45 },
  },
};

function lowerAt(form, branch, tick) {
  return form.lowerAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks + branch.phase);
}

function upperAt(form, branch, tick) {
  return form.upperAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks + branch.phase - form.lag);
}

function rotate(axis, angle, value) {
  const [x, y, z] = value;
  const c = Math.cos(angle);
  const s = Math.sin(angle);
  if (axis[0] !== 0) return [x, y * c - z * s, y * s + z * c];
  return [x * c - y * s, x * s + y * c, z];
}

function buildPlant(engine) {
  const form = plant;
  engine.reset(form.seed);
  engine.spawn({ shape: "cube", position: [0, -0.1, 0], scale: [3, 0.1, 3], color: 0x24333f });
  const mesh = {
    trunk: engine.buildMesh({ kind: "box", width: 0.22, height: 1.4, depth: 0.22 }).id,
    joint: engine.buildMesh({ kind: "sphere", radius: 0.06, segments: 10, rings: 8 }).id,
    branchX: engine.buildMesh({ kind: "box", width: 0.5, height: 0.08, depth: 0.08 }).id,
    branchZ: engine.buildMesh({ kind: "box", width: 0.08, height: 0.08, depth: 0.5 }).id,
    leaf: engine.buildMesh({ kind: "petal", height: 0.34, width: 0.22, curl: 0.4, segments: 8 }).id,
  };
  const ids = {};
  const spawnBone = (name, meshId, position, parent, color) => {
    const id = engine.spawnMesh({ meshId, position, color }).lastSpawned;
    if (parent) engine.parent(id, parent);
    engine.material(id, { metallic: 0.05, roughness: 0.6, clearcoat: 0.1 });
    ids[name] = id;
    return id;
  };
  const trunk = spawnBone("trunk", mesh.trunk, [0, 0.7, 0], 0, 0x5a4230);
  const bones = [{ id: trunk, parent: 0, name: "trunk", part: "torso" }];
  const tracks = [];
  const leaves = {};
  for (const branch of form.branches) {
    const alongX = branch.axis[0] === 0;
    const lower = spawnBone(`${branch.key}_lower`, mesh.joint, branch.base, trunk, 0x6b5a3a);
    const lowerVisual = engine.spawnMesh({
      meshId: alongX ? mesh.branchX : mesh.branchZ,
      position: [branch.local[0] / 2, branch.local[1] / 2, branch.local[2] / 2],
      color: 0x6b5a3a,
    }).lastSpawned;
    engine.parent(lowerVisual, lower);
    engine.material(lowerVisual, { metallic: 0.05, roughness: 0.6 });
    const upper = spawnBone(`${branch.key}_upper`, mesh.joint, branch.local, lower, 0x7a6a45);
    const upperVisual = engine.spawnMesh({
      meshId: alongX ? mesh.branchX : mesh.branchZ,
      position: [branch.local[0] / 2, branch.local[1] / 2, branch.local[2] / 2],
      color: 0x7a6a45,
    }).lastSpawned;
    engine.parent(upperVisual, upper);
    engine.material(upperVisual, { metallic: 0.05, roughness: 0.6 });
    const leaf = engine.spawnMesh({
      meshId: mesh.leaf,
      position: branch.local,
      color: branch.key[1] === "p" ? 0x7fb84a : 0x5a8f3a,
    }).lastSpawned;
    engine.parent(leaf, upper);
    engine.material(leaf, { metallic: 0, roughness: 0.55, scatter: 0.4 });
    leaves[branch.key] = leaf;
    bones.push(
      { id: lower, parent: trunk, name: `${branch.key}_lower`, part: "upperLimb", joint: { type: "revolute", axis: branch.axis, ...form.jointLimits.lower } },
      { id: upper, parent: lower, name: `${branch.key}_upper`, part: "tail", joint: { type: "revolute", axis: branch.axis, ...form.jointLimits.upper } },
    );
    const lowerKeys = [];
    const upperKeys = [];
    for (let tick = 0; tick <= form.loopTicks; tick += 5) {
      lowerKeys.push([tick, ...(alongX ? [0, 0, lowerAt(form, branch, tick)] : [lowerAt(form, branch, tick), 0, 0])]);
      upperKeys.push([tick, ...(alongX ? [0, 0, upperAt(form, branch, tick)] : [upperAt(form, branch, tick), 0, 0])]);
    }
    tracks.push({ part: `${branch.key}_lower`, property: "rotation", interp: "smooth", keys: lowerKeys });
    tracks.push({ part: `${branch.key}_upper`, property: "rotation", interp: "smooth", keys: upperKeys });
  }
  const trackIds = {};
  tracks.forEach((track, index) => {
    const id = index + 1;
    trackIds[track.part] = id;
    engine.track({
      id,
      target: ids[track.part],
      property: track.property,
      kind: "keys",
      mode: "loop",
      interp: track.interp,
      length: form.loopTicks,
      keys: track.keys,
    });
  });
  engine.skeleton({ target: trunk, bones });
  engine.camera([2.4, 1.9, 2.8], [0, 1.2, 0]);
  engine.light([-2.2, 4.5, 3], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.7, exposure: 1.1, skyStrength: 0.4, shadowSoftness: 0.5, aoStrength: 0.2 });
  return { root: trunk, parts: ids, leaves, tracks: trackIds, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildPlant(engine);
