// The mechanical reference asset of the form templates: a tower crane with the
// four joint types the plan names (continuous, revolute, prismatic) and a set
// of actions that each joint has to carry. The parts are built-in primitives
// parented into one chain; `tests/forms.test.mjs` reads the acceptance table
// back from the engine (types, axes, ranges, parent graph and the motion).
//
// The handle the builder returns is what the acceptance table addresses; a
// scene run through `a3dfm lint` ignores it.

const mechanical = {
  name: "mechanical",
  seed: 211,
  loopTicks: 120,
  // every part is its own built mesh at unit scale, so a parent's scale never
  // reaches a child's offset and a joint's axis is the track's own Euler axis
  parts: [
    { name: "base", mesh: { kind: "cylinder", radiusTop: 1.0, radiusBottom: 1.0, height: 0.8, segments: 24 }, position: [0, 0.4, 0], color: 0x46505e, part: "torso" },
    {
      name: "turret",
      parent: "base",
      mesh: { kind: "cylinder", radiusTop: 0.7, radiusBottom: 0.7, height: 0.5, segments: 24 },
      position: [0, 0.8, 0],
      color: 0x6c7a8c,
      part: "upperLimb",
      joint: { type: "continuous", axis: [0, 1, 0] },
    },
    {
      name: "boom",
      parent: "turret",
      mesh: { kind: "box", width: 0.36, height: 0.36, depth: 2.0 },
      position: [0, 0.25, 0.8],
      color: 0xc98b3f,
      part: "upperLimb",
      joint: { type: "revolute", axis: [1, 0, 0], min: -0.35, max: 1.2 },
    },
    {
      name: "forearm",
      parent: "boom",
      mesh: { kind: "box", width: 0.28, height: 0.28, depth: 1.6 },
      position: [0, 0, 1.0],
      color: 0xd9a44c,
      part: "lowerLimb",
      joint: { type: "revolute", axis: [1, 0, 0], min: 0, max: 2.0 },
    },
    {
      name: "wrist",
      parent: "forearm",
      mesh: { kind: "box", width: 0.32, height: 0.32, depth: 0.32 },
      position: [0, 0, 0.8],
      color: 0xbfc7d1,
      part: "hand",
      joint: { type: "prismatic", axis: [0, 0, 1], min: 0, max: 0.6 },
    },
    { name: "gripL", parent: "wrist", mesh: { kind: "box", width: 0.1, height: 0.1, depth: 0.48 }, position: [-0.2, 0, 0.1], color: 0xe8edf2, part: "hand" },
    { name: "gripR", parent: "wrist", mesh: { kind: "box", width: 0.1, height: 0.1, depth: 0.48 }, position: [0.2, 0, 0.1], color: 0xe8edf2, part: "hand" },
    {
      name: "jack",
      parent: "base",
      mesh: { kind: "cylinder", radiusTop: 0.08, radiusBottom: 0.08, height: 0.7, segments: 12 },
      position: [0.55, 0.55, 0],
      color: 0xd9d2c4,
      part: "other",
      joint: { type: "screw", axis: [0, 1, 0], min: 0, max: 4 * Math.PI, pitch: 0.15 },
    },
  ],
  tracks: [
    { part: "turret", property: "rotation", interp: "linear", keys: [[0, 0, 0, 0], [30, 0, Math.PI / 2, 0], [60, 0, Math.PI, 0], [90, 0, 1.5 * Math.PI, 0], [120, 0, 2 * Math.PI, 0]] },
    { part: "boom", property: "rotation", interp: "smooth", keys: [[0, -0.35, 0, 0], [30, 0.425, 0, 0], [60, 1.2, 0, 0], [90, 0.425, 0, 0], [120, -0.35, 0, 0]] },
    { part: "forearm", property: "rotation", interp: "smooth", keys: [[0, 0, 0, 0], [60, 2.0, 0, 0], [120, 0, 0, 0]] },
    { part: "wrist", property: "position", interp: "smooth", keys: [[0, 0, 0, 0.8], [60, 0, 0, 1.4], [120, 0, 0, 0.8]] },
    { part: "gripL", property: "position", interp: "smooth", keys: [[0, -0.2, 0, 0.1], [60, -0.34, 0, 0.1], [120, -0.2, 0, 0.1]] },
    { part: "gripR", property: "position", interp: "smooth", keys: [[0, 0.2, 0, 0.1], [60, 0.34, 0, 0.1], [120, 0.2, 0, 0.1]] },
    { part: "jack", property: "rotation", interp: "linear", keys: [[0, 0, 0, 0], [120, 0, 4 * Math.PI, 0]] },
    { part: "jack", property: "position", interp: "linear", keys: [[0, 0.55, 0.55, 0], [120, 0.55, 0.85, 0]] },
  ],
};

function buildMechanical(engine) {
  const form = mechanical;
  engine.reset(form.seed);
  engine.spawn({ shape: "cube", position: [0, -0.1, 0], scale: [4, 0.1, 4], color: 0x26344a });
  const ids = {};
  const meshes = {};
  for (const part of form.parts) {
    meshes[part.name] = engine.buildMesh(part.mesh).id;
    const spawned = engine.spawnMesh({
      meshId: meshes[part.name],
      position: part.position,
      color: part.color,
    }).lastSpawned;
    ids[part.name] = spawned;
    if (part.parent) engine.parent(spawned, ids[part.parent]);
    engine.material(spawned, { metallic: 0.35, roughness: 0.4, clearcoat: 0.1 });
  }
  // the screw jack carries a plate on its top, outside the skeleton
  const plate = engine.spawnMesh({
    meshId: engine.buildMesh({ kind: "box", width: 0.34, height: 0.06, depth: 0.34 }).id,
    position: [0, 0.38, 0],
    color: 0xbfc7d1,
  }).lastSpawned;
  engine.parent(plate, ids.jack);
  engine.material(plate, { metallic: 0.5, roughness: 0.3 });
  const bones = form.parts.map((part, index) => ({
    id: ids[part.name],
    parent: part.parent ? ids[part.parent] : 0,
    name: part.name,
    part: part.part,
    ...(part.joint ? { joint: part.joint } : {}),
  }));
  engine.skeleton({ target: ids.base, bones });
  const tracks = {};
  form.tracks.forEach((track, index) => {
    const id = index + 1;
    if (!(track.part in tracks)) tracks[track.part] = id;
    tracks[`${track.part}_${track.property}`] = id;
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
  engine.camera([4.8, 3.6, 6.0], [0, 1.4, 0.5]);
  engine.light([-4.5, 8, 5], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.6, exposure: 1.1, skyStrength: 0.35, shadowSoftness: 0.55, aoStrength: 0.25 });
  return { root: ids.base, parts: ids, meshes, tracks, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildMechanical(engine);
