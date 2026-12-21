// The humanoid reference asset of the form templates: a two-legged walker with
// a pelvis root, a torso, a head, two arms and two legs. The legs follow the
// same closed-form foot targets as the multi-legged walker, with the hip height
// carried by a small pelvis bob; the arms counter-swing the legs. The
// acceptance table compares the evaluated feet and arms with those formulas.
//
// The handle the builder returns is what the acceptance table addresses; a
// scene run through `a3dfm lint` ignores it.

const humanoid = {
  name: "humanoid",
  seed: 523,
  loopTicks: 120,
  pelvisY: 0.95,
  bob: 0.025,
  hipX: 0.22,
  hipDrop: 0.05,
  thighLength: 0.5,
  shinLength: 0.52,
  ankleY: 0.07,
  stride: 0.26,
  lift: 0.13,
  footPhase: { l: 0, r: 0.5 },
  armPhase: { l: 0.5, r: 0 },
  step: 2,
  jointLimits: {
    hip: { min: 0.2, max: 1.0 },
    knee: { min: -1.65, max: -0.85 },
    shoulder: { min: -0.9, max: 0.5 },
    elbow: { min: -1.2, max: -0.1 },
    neck: { min: -0.35, max: 0.35 },
  },
};

function pelvisAt(form, tick) {
  return form.pelvisY + form.bob * Math.sin((4 * Math.PI * tick) / form.loopTicks);
}

function footTarget(form, side, tick) {
  const phase = (((tick / form.loopTicks) % 1) + form.footPhase[side]) % 1;
  const x = side === "l" ? -form.hipX : form.hipX;
  return [
    x,
    form.ankleY + form.lift * Math.max(0, -Math.sin(2 * Math.PI * phase)),
    form.stride * Math.cos(2 * Math.PI * phase),
  ];
}

function solveLeg(form, hipY, foot) {
  const dy = foot[1] - hipY;
  const dz = foot[2];
  const straight = form.thighLength + form.shinLength;
  const d = Math.min(Math.max(Math.hypot(dy, dz), Math.abs(form.thighLength - form.shinLength) + 1e-4), straight - 1e-4);
  const gamma = Math.atan2(-dz, -dy);
  const alpha = Math.acos(Math.min(1, Math.max(-1, (d * d + form.thighLength * form.thighLength - form.shinLength * form.shinLength) / (2 * d * form.thighLength))));
  const beta = Math.acos(Math.min(1, Math.max(-1, (form.thighLength * form.thighLength + form.shinLength * form.shinLength - d * d) / (2 * form.thighLength * form.shinLength))));
  return { hip: gamma + alpha, knee: -(Math.PI - beta) };
}

function buildHumanoid(engine) {
  const form = humanoid;
  engine.reset(form.seed);
  engine.spawn({ shape: "cube", position: [0, -0.1, 0], scale: [3, 0.1, 3], color: 0x24333f });
  const mesh = {
    pelvis: engine.buildMesh({ kind: "box", width: 0.42, height: 0.25, depth: 0.28 }).id,
    torso: engine.buildMesh({ kind: "box", width: 0.55, height: 0.65, depth: 0.32 }).id,
    head: engine.buildMesh({ kind: "sphere", radius: 0.17, segments: 18, rings: 12 }).id,
    joint: engine.buildMesh({ kind: "sphere", radius: 0.07, segments: 12, rings: 8 }).id,
    thigh: engine.buildMesh({ kind: "cylinder", radiusTop: 0.09, radiusBottom: 0.075, height: form.thighLength, segments: 12 }).id,
    shin: engine.buildMesh({ kind: "cylinder", radiusTop: 0.075, radiusBottom: 0.06, height: form.shinLength, segments: 12 }).id,
    upperArm: engine.buildMesh({ kind: "cylinder", radiusTop: 0.06, radiusBottom: 0.055, height: 0.36, segments: 12 }).id,
    lowerArm: engine.buildMesh({ kind: "cylinder", radiusTop: 0.055, radiusBottom: 0.05, height: 0.34, segments: 12 }).id,
    hand: engine.buildMesh({ kind: "box", width: 0.1, height: 0.16, depth: 0.08 }).id,
    foot: engine.buildMesh({ kind: "box", width: 0.16, height: 0.08, depth: 0.26 }).id,
  };
  const ids = {};
  const spawnBone = (name, meshId, position, parent, color) => {
    const id = engine.spawnMesh({ meshId, position, color }).lastSpawned;
    if (parent) engine.parent(id, parent);
    engine.material(id, { metallic: 0.2, roughness: 0.45, clearcoat: 0.3 });
    ids[name] = id;
    return id;
  };
  const pelvis = spawnBone("pelvis", mesh.pelvis, [0, form.pelvisY, 0], 0, 0x4a5a6a);
  const torso = spawnBone("torso", mesh.torso, [0, 0.42, 0], pelvis, 0x5a6c7d);
  const head = spawnBone("head", mesh.head, [0, 0.5, 0], torso, 0xd9b38c);
  const bones = [
    { id: pelvis, parent: 0, name: "pelvis", part: "torso" },
    { id: torso, parent: pelvis, name: "torso", part: "torso" },
    { id: head, parent: torso, name: "head", part: "head", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.neck } },
  ];
  const tracks = [];
  for (const side of ["l", "r"]) {
    const sign = side === "l" ? -1 : 1;
    const shoulder = spawnBone(`${side}_shoulder`, mesh.joint, [sign * 0.36, 0.2, 0], torso, 0x5a6c7d);
    const upper = engine.spawnMesh({ meshId: mesh.upperArm, position: [0, -0.18, 0], color: 0x6a7c8d }).lastSpawned;
    engine.parent(upper, shoulder);
    engine.material(upper, { metallic: 0.2, roughness: 0.45 });
    const elbow = spawnBone(`${side}_elbow`, mesh.joint, [0, -0.36, 0], shoulder, 0x5a6c7d);
    const lower = engine.spawnMesh({ meshId: mesh.lowerArm, position: [0, -0.17, 0], color: 0xd9b38c }).lastSpawned;
    engine.parent(lower, elbow);
    engine.material(lower, { metallic: 0.1, roughness: 0.5 });
    const hand = spawnBone(`${side}_hand`, mesh.hand, [0, -0.34, 0], elbow, 0xd9b38c);
    bones.push(
      { id: shoulder, parent: torso, name: `${side}_shoulder`, part: "upperLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.shoulder } },
      { id: elbow, parent: shoulder, name: `${side}_elbow`, part: "lowerLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.elbow } },
      { id: hand, parent: elbow, name: `${side}_hand`, part: "hand" },
    );
    const hip = spawnBone(`${side}_hip`, mesh.joint, [sign * form.hipX, -form.hipDrop, 0], pelvis, 0x3f4b57);
    const thigh = engine.spawnMesh({ meshId: mesh.thigh, position: [0, -form.thighLength / 2, 0], color: 0x3f4b57 }).lastSpawned;
    engine.parent(thigh, hip);
    engine.material(thigh, { metallic: 0.15, roughness: 0.5 });
    const knee = spawnBone(`${side}_knee`, mesh.joint, [0, -form.thighLength, 0], hip, 0x3f4b57);
    const shin = engine.spawnMesh({ meshId: mesh.shin, position: [0, -form.shinLength / 2, 0], color: 0x4a5a6a }).lastSpawned;
    engine.parent(shin, knee);
    engine.material(shin, { metallic: 0.15, roughness: 0.5 });
    const foot = spawnBone(`${side}_foot`, mesh.foot, [0, -form.shinLength, 0], knee, 0x2f3842);
    bones.push(
      { id: hip, parent: pelvis, name: `${side}_hip`, part: "upperLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.hip } },
      { id: knee, parent: hip, name: `${side}_knee`, part: "lowerLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.knee } },
      { id: foot, parent: knee, name: `${side}_foot`, part: "foot" },
    );
    // the shoulder swings opposite the same-side leg; the elbow keeps a small bend
    const armKeys = [];
    const elbowKeys = [];
    for (let tick = 0; tick <= form.loopTicks; tick += 5) {
      const phase = (((tick / form.loopTicks) % 1) + form.armPhase[side]) % 1;
      armKeys.push([tick, 0.35 * Math.cos(2 * Math.PI * phase), 0, 0]);
      elbowKeys.push([tick, -0.4 + 0.15 * Math.sin(2 * Math.PI * phase), 0, 0]);
    }
    tracks.push({ part: `${side}_shoulder`, property: "rotation", interp: "smooth", keys: armKeys });
    tracks.push({ part: `${side}_elbow`, property: "rotation", interp: "smooth", keys: elbowKeys });
    // the leg angles are baked from the foot target and the pelvis bob
    const hipKeys = [];
    const kneeKeys = [];
    for (let tick = 0; tick <= form.loopTicks; tick += form.step) {
      const hipY = pelvisAt(form, tick) - form.hipDrop;
      const solved = solveLeg(form, hipY, footTarget(form, side, tick));
      hipKeys.push([tick, solved.hip, 0, 0]);
      kneeKeys.push([tick, solved.knee, 0, 0]);
    }
    tracks.push({ part: `${side}_hip`, property: "rotation", interp: "linear", keys: hipKeys });
    tracks.push({ part: `${side}_knee`, property: "rotation", interp: "linear", keys: kneeKeys });
  }
  tracks.push({ part: "head", property: "rotation", interp: "smooth", keys: [[0, 0.06, 0, 0], [60, -0.06, 0, 0], [120, 0.06, 0, 0]] });
  tracks.push({ part: "pelvis", property: "position", interp: "smooth", keys: [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100, 105, 110, 115, 120].map((tick) => [tick, 0, pelvisAt(form, tick), 0]) });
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
  engine.skeleton({ target: pelvis, bones });
  engine.camera([3.0, 1.9, 3.7], [0, 1.0, 0]);
  engine.light([-2.5, 5, 3], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.65, exposure: 1.1, skyStrength: 0.35, shadowSoftness: 0.55, aoStrength: 0.2 });
  return { root: pelvis, parts: ids, tracks: trackIds, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildHumanoid(engine);
