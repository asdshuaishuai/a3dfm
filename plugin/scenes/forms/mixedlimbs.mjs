// The mixed-limb reference asset of the form templates: a centaur. The horse
// body carries four legs on the closed-form trot used by the multi-legged
// walker, and a humanoid torso, head and two arms on top; the acceptance table
// measures the four feet against the gait and the two hands against the arm
// chain, so one asset exercises both limb types.
//
// The handle the builder returns is what the acceptance table addresses; a
// scene run through `a3dfm lint` ignores it.

const centaur = {
  name: "mixedLimbs",
  seed: 733,
  loopTicks: 120,
  bodyY: 1.05,
  hipDrop: 0.05,
  hipX: 0.28,
  hipZ: 0.55,
  thighLength: 0.5,
  shinLength: 0.52,
  ankleY: 0.07,
  stride: 0.24,
  lift: 0.14,
  step: 2,
  footPhase: { fl: 0, br: 0, fr: 0.5, bl: 0.5 },
  armPhase: { l: 0.5, r: 0 },
  armShoulder: [0.32, 0.2, 0],
  upperArm: 0.36,
  lowerArm: 0.34,
  armSwing: 0.3,
  elbowBend: -0.4,
  elbowSwing: 0.15,
  jointLimits: {
    hip: { min: 0.2, max: 1.0 },
    knee: { min: -1.65, max: -0.85 },
    shoulder: { min: -0.9, max: 0.5 },
    elbow: { min: -1.2, max: -0.1 },
    neck: { min: -0.35, max: 0.35 },
  },
};

function footTarget(form, leg, tick) {
  const side = leg[1] === "l" ? -1 : 1;
  const end = leg[0] === "f" ? 1 : -1;
  const phase = (((tick / form.loopTicks) % 1) + form.footPhase[leg]) % 1;
  return [
    side * form.hipX,
    form.ankleY + form.lift * Math.max(0, -Math.sin(2 * Math.PI * phase)),
    end * form.hipZ + form.stride * Math.cos(2 * Math.PI * phase),
  ];
}

function solveLeg(form, hip, foot) {
  const dy = foot[1] - hip[1];
  const dz = foot[2] - hip[2];
  const straight = form.thighLength + form.shinLength;
  const d = Math.min(Math.max(Math.hypot(dy, dz), Math.abs(form.thighLength - form.shinLength) + 1e-4), straight - 1e-4);
  const gamma = Math.atan2(-dz, -dy);
  const alpha = Math.acos(Math.min(1, Math.max(-1, (d * d + form.thighLength * form.thighLength - form.shinLength * form.shinLength) / (2 * d * form.thighLength))));
  const beta = Math.acos(Math.min(1, Math.max(-1, (form.thighLength * form.thighLength + form.shinLength * form.shinLength - d * d) / (2 * form.thighLength * form.shinLength))));
  return { hip: gamma + alpha, knee: -(Math.PI - beta) };
}

function shoulderAt(form, side, tick) {
  const phase = (((tick / form.loopTicks) % 1) + form.armPhase[side]) % 1;
  return form.armSwing * Math.cos(2 * Math.PI * phase);
}

function elbowAt(form, side, tick) {
  const phase = (((tick / form.loopTicks) % 1) + form.armPhase[side]) % 1;
  return form.elbowBend + form.elbowSwing * Math.sin(2 * Math.PI * phase);
}

function buildCentaur(engine) {
  const form = centaur;
  engine.reset(form.seed);
  engine.spawn({ shape: "cube", position: [0, -0.1, 0], scale: [4, 0.1, 4], color: 0x24333f });
  const mesh = {
    body: engine.buildMesh({ kind: "box", width: 0.7, height: 0.5, depth: 1.6 }).id,
    joint: engine.buildMesh({ kind: "sphere", radius: 0.08, segments: 12, rings: 8 }).id,
    thigh: engine.buildMesh({ kind: "cylinder", radiusTop: 0.09, radiusBottom: 0.075, height: form.thighLength, segments: 12 }).id,
    shin: engine.buildMesh({ kind: "cylinder", radiusTop: 0.075, radiusBottom: 0.06, height: form.shinLength, segments: 12 }).id,
    foot: engine.buildMesh({ kind: "box", width: 0.16, height: 0.08, depth: 0.24 }).id,
    torso: engine.buildMesh({ kind: "box", width: 0.5, height: 0.6, depth: 0.3 }).id,
    head: engine.buildMesh({ kind: "sphere", radius: 0.16, segments: 18, rings: 12 }).id,
    upperArm: engine.buildMesh({ kind: "cylinder", radiusTop: 0.06, radiusBottom: 0.055, height: form.upperArm, segments: 12 }).id,
    lowerArm: engine.buildMesh({ kind: "cylinder", radiusTop: 0.055, radiusBottom: 0.05, height: form.lowerArm, segments: 12 }).id,
    hand: engine.buildMesh({ kind: "box", width: 0.1, height: 0.15, depth: 0.08 }).id,
  };
  const ids = {};
  const spawnBone = (name, meshId, position, parent, color) => {
    const id = engine.spawnMesh({ meshId, position, color }).lastSpawned;
    if (parent) engine.parent(id, parent);
    engine.material(id, { metallic: 0.2, roughness: 0.45, clearcoat: 0.2 });
    ids[name] = id;
    return id;
  };
  const body = spawnBone("body", mesh.body, [0, form.bodyY, 0], 0, 0x6b4f3a);
  const torso = spawnBone("torso", mesh.torso, [0, 0.35, 0.65], body, 0x52647a);
  const head = spawnBone("head", mesh.head, [0, 0.5, 0], torso, 0xd9b38c);
  const bones = [
    { id: body, parent: 0, name: "body", part: "torso" },
    { id: torso, parent: body, name: "torso", part: "torso" },
    { id: head, parent: torso, name: "head", part: "head", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.neck } },
  ];
  const tracks = [];
  for (const leg of ["fl", "fr", "bl", "br"]) {
    const [x, z] = [leg[1] === "l" ? -form.hipX : form.hipX, leg[0] === "f" ? form.hipZ : -form.hipZ];
    const hip = spawnBone(`${leg}_hip`, mesh.joint, [x, -form.hipDrop, z], body, 0x3f4b57);
    const thigh = engine.spawnMesh({ meshId: mesh.thigh, position: [0, -form.thighLength / 2, 0], color: 0x3f4b57 }).lastSpawned;
    engine.parent(thigh, hip);
    engine.material(thigh, { metallic: 0.15, roughness: 0.5 });
    const knee = spawnBone(`${leg}_knee`, mesh.joint, [0, -form.thighLength, 0], hip, 0x3f4b57);
    const shin = engine.spawnMesh({ meshId: mesh.shin, position: [0, -form.shinLength / 2, 0], color: 0x4a5a6a }).lastSpawned;
    engine.parent(shin, knee);
    engine.material(shin, { metallic: 0.15, roughness: 0.5 });
    const foot = spawnBone(`${leg}_foot`, mesh.foot, [0, -form.shinLength, 0], knee, 0x2f3842);
    bones.push(
      { id: hip, parent: body, name: `${leg}_hip`, part: "upperLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.hip } },
      { id: knee, parent: hip, name: `${leg}_knee`, part: "lowerLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.knee } },
      { id: foot, parent: knee, name: `${leg}_foot`, part: "foot" },
    );
    const hipKeys = [];
    const kneeKeys = [];
    for (let tick = 0; tick <= form.loopTicks; tick += form.step) {
      const solved = solveLeg(
        form,
        [x, form.bodyY - form.hipDrop, z],
        footTarget(form, leg, tick),
      );
      hipKeys.push([tick, solved.hip, 0, 0]);
      kneeKeys.push([tick, solved.knee, 0, 0]);
    }
    tracks.push({ part: `${leg}_hip`, property: "rotation", interp: "linear", keys: hipKeys });
    tracks.push({ part: `${leg}_knee`, property: "rotation", interp: "linear", keys: kneeKeys });
  }
  for (const side of ["l", "r"]) {
    const sign = side === "l" ? -1 : 1;
    const shoulder = spawnBone(`${side}_shoulder`, mesh.joint, [sign * form.armShoulder[0], form.armShoulder[1], form.armShoulder[2]], torso, 0x52647a);
    const upper = engine.spawnMesh({ meshId: mesh.upperArm, position: [0, -form.upperArm / 2, 0], color: 0x6a7c8d }).lastSpawned;
    engine.parent(upper, shoulder);
    engine.material(upper, { metallic: 0.2, roughness: 0.45 });
    const elbow = spawnBone(`${side}_elbow`, mesh.joint, [0, -form.upperArm, 0], shoulder, 0x52647a);
    const lower = engine.spawnMesh({ meshId: mesh.lowerArm, position: [0, -form.lowerArm / 2, 0], color: 0xd9b38c }).lastSpawned;
    engine.parent(lower, elbow);
    engine.material(lower, { metallic: 0.1, roughness: 0.5 });
    const hand = spawnBone(`${side}_hand`, mesh.hand, [0, -form.lowerArm, 0], elbow, 0xd9b38c);
    bones.push(
      { id: shoulder, parent: torso, name: `${side}_shoulder`, part: "upperLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.shoulder } },
      { id: elbow, parent: shoulder, name: `${side}_elbow`, part: "lowerLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.elbow } },
      { id: hand, parent: elbow, name: `${side}_hand`, part: "hand" },
    );
    const shoulderKeys = [];
    const elbowKeys = [];
    for (let tick = 0; tick <= form.loopTicks; tick += 5) {
      shoulderKeys.push([tick, shoulderAt(form, side, tick), 0, 0]);
      elbowKeys.push([tick, elbowAt(form, side, tick), 0, 0]);
    }
    tracks.push({ part: `${side}_shoulder`, property: "rotation", interp: "smooth", keys: shoulderKeys });
    tracks.push({ part: `${side}_elbow`, property: "rotation", interp: "smooth", keys: elbowKeys });
  }
  tracks.push({ part: "head", property: "rotation", interp: "smooth", keys: [[0, 0.05, 0, 0], [60, -0.05, 0, 0], [120, 0.05, 0, 0]] });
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
  engine.camera([4.0, 2.8, 5.0], [0, 1.0, 0.2]);
  engine.light([-3.2, 6, 3.5], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.65, exposure: 1.1, skyStrength: 0.35, shadowSoftness: 0.55, aoStrength: 0.2 });
  return { root: body, parts: ids, tracks: trackIds, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildCentaur(engine);
