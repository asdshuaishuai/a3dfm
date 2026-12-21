// The winged reference asset of the form templates: a bird with a body, head,
// tail and two three-bone wings. Each wing flaps about the forward axis (Z) at
// the shoulder and folds at the elbow; the acceptance table compares the tip
// bones with the closed-form two-link chain and checks that the two wings are
// exact mirrors.
//
// The handle the builder returns is what the acceptance table addresses; a
// scene run through `a3dfm lint` ignores it.

const winged = {
  name: "winged",
  seed: 631,
  loopTicks: 120,
  body: [0, 1.2, 0],
  shoulder: [0.15, 0.08, 0.15],
  upperLength: 0.55,
  lowerLength: 0.55,
  flapAmplitude: 0.55,
  foldAmplitude: 0.25,
  foldLag: Math.PI / 3,
  step: 10,
  jointLimits: {
    shoulder: { min: -0.7, max: 0.9 },
    elbow: { min: -0.4, max: 0.6 },
    neck: { min: -0.2, max: 0.2 },
    tail: { min: -0.3, max: 0.3 },
  },
};

function flapAt(form, tick) {
  return form.flapAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks);
}

function foldAt(form, tick) {
  return form.foldAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks - form.foldLag);
}

function tipOffset(form, tick) {
  const theta = flapAt(form, tick);
  const phi = foldAt(form, tick);
  return [
    form.upperLength * Math.cos(theta) + form.lowerLength * Math.cos(theta + phi),
    form.upperLength * Math.sin(theta) + form.lowerLength * Math.sin(theta + phi),
  ];
}

function buildWinged(engine) {
  const form = winged;
  engine.reset(form.seed);
  engine.spawn({ shape: "cube", position: [0, -2.0, 0], scale: [5, 0.1, 5], color: 0x24333f });
  const mesh = {
    body: engine.buildMesh({ kind: "box", width: 0.32, height: 0.3, depth: 1.1 }).id,
    head: engine.buildMesh({ kind: "sphere", radius: 0.14, segments: 16, rings: 10 }).id,
    beak: engine.buildMesh({ kind: "box", width: 0.08, height: 0.06, depth: 0.18 }).id,
    tail: engine.buildMesh({ kind: "box", width: 0.26, height: 0.03, depth: 0.45 }).id,
    joint: engine.buildMesh({ kind: "sphere", radius: 0.06, segments: 10, rings: 8 }).id,
    upper: engine.buildMesh({ kind: "box", width: form.upperLength, height: 0.03, depth: 0.32 }).id,
    lower: engine.buildMesh({ kind: "box", width: form.lowerLength, height: 0.025, depth: 0.28 }).id,
    feather: engine.buildMesh({ kind: "box", width: 0.7, height: 0.02, depth: 0.34 }).id,
  };
  const ids = {};
  const spawnBone = (name, meshId, position, parent, color) => {
    const id = engine.spawnMesh({ meshId, position, color }).lastSpawned;
    if (parent) engine.parent(id, parent);
    engine.material(id, { metallic: 0.1, roughness: 0.55, clearcoat: 0.15 });
    ids[name] = id;
    return id;
  };
  const body = spawnBone("body", mesh.body, form.body, 0, 0x6b4f3a);
  const head = spawnBone("head", mesh.head, [0, 0.08, 0.62], body, 0xd9b38c);
  const beak = engine.spawnMesh({ meshId: mesh.beak, position: [0, -0.02, 0.2], color: 0xc9a227 }).lastSpawned;
  engine.parent(beak, head);
  engine.material(beak, { metallic: 0.1, roughness: 0.4 });
  const tail = spawnBone("tail", mesh.tail, [0, 0, -0.62], body, 0x5a4230);
  const bones = [
    { id: body, parent: 0, name: "body", part: "torso" },
    { id: head, parent: body, name: "head", part: "head", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.neck } },
    { id: tail, parent: body, name: "tail", part: "tail", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.tail } },
  ];
  const tracks = [];
  for (const side of ["l", "r"]) {
    const sign = side === "l" ? 1 : -1;
    const shoulder = spawnBone(`${side}_shoulder`, mesh.joint, [sign * form.shoulder[0], form.shoulder[1], form.shoulder[2]], body, 0x6b4f3a);
    const upper = engine.spawnMesh({ meshId: mesh.upper, position: [sign * form.upperLength / 2, 0, 0], color: 0x8a6a4a }).lastSpawned;
    engine.parent(upper, shoulder);
    engine.material(upper, { metallic: 0.1, roughness: 0.55 });
    const elbow = spawnBone(`${side}_elbow`, mesh.joint, [sign * form.upperLength, 0, 0], shoulder, 0x6b4f3a);
    const lower = engine.spawnMesh({ meshId: mesh.lower, position: [sign * form.lowerLength / 2, 0, 0], color: 0x8a6a4a }).lastSpawned;
    engine.parent(lower, elbow);
    engine.material(lower, { metallic: 0.1, roughness: 0.55 });
    const tip = spawnBone(`${side}_tip`, mesh.feather, [sign * form.lowerLength, 0, 0], elbow, 0x9a7a56);
    bones.push(
      { id: shoulder, parent: body, name: `${side}_shoulder`, part: "wing", joint: { type: "revolute", axis: [0, 0, 1], ...form.jointLimits.shoulder } },
      { id: elbow, parent: shoulder, name: `${side}_elbow`, part: "wing", joint: { type: "revolute", axis: [0, 0, 1], ...form.jointLimits.elbow } },
      { id: tip, parent: elbow, name: `${side}_tip`, part: "wing" },
    );
    const shoulderKeys = [];
    const elbowKeys = [];
    for (let tick = 0; tick <= form.loopTicks; tick += form.step) {
      shoulderKeys.push([tick, 0, 0, sign * flapAt(form, tick)]);
      elbowKeys.push([tick, 0, 0, sign * foldAt(form, tick)]);
    }
    tracks.push({ part: `${side}_shoulder`, property: "rotation", interp: "smooth", keys: shoulderKeys });
    tracks.push({ part: `${side}_elbow`, property: "rotation", interp: "smooth", keys: elbowKeys });
  }
  tracks.push({ part: "head", property: "rotation", interp: "smooth", keys: [[0, -0.08, 0, 0], [60, 0.08, 0, 0], [120, -0.08, 0, 0]] });
  tracks.push({ part: "tail", property: "rotation", interp: "smooth", keys: [[0, 0.1, 0, 0], [60, -0.1, 0, 0], [120, 0.1, 0, 0]] });
  const trackIds = {};
  tracks.forEach((track, index) => {
    const id = index + 1;
    if (!(track.part in trackIds)) trackIds[track.part] = id;
    trackIds[`${track.part}_${track.property}`] = id;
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
  engine.skeleton({ target: body, bones });
  engine.camera([3.2, 2.4, 4.0], [0, 1.2, 0]);
  engine.light([-2.5, 5, 3], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.65, exposure: 1.1, skyStrength: 0.35, shadowSoftness: 0.5, aoStrength: 0.2 });
  return { root: body, parts: ids, tracks: trackIds, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildWinged(engine);
