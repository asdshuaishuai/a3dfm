// The multi-legged reference asset of the form templates: a four-legged walker
// in a trot. Each leg's foot follows a closed-form gait target (a stance line on
// the floor and a lifted swing arc), and the hip and knee angles are baked from
// a two-link IK every two ticks, so the acceptance table can compare the foot's
// evaluated world position with the target instead of the joint angles.
//
// The handle the builder returns is what the acceptance table addresses; a
// scene run through `a3dfm lint` ignores it.

const walker = {
  name: "multiLeg",
  seed: 419,
  loopTicks: 120,
  hipY: 1.05,
  hipHalfWidth: 0.6,
  hipHalfLength: 0.6,
  upperLength: 0.55,
  lowerLength: 0.6,
  ankleY: 0.06,
  stride: 0.24,
  lift: 0.16,
  step: 2,
  phases: { fl: 0, br: 0, fr: 0.5, bl: 0.5 },
  jointLimits: {
    hip: { min: 0.2, max: 1.0 },
    knee: { min: -1.65, max: -0.85 },
    neck: { min: -0.3, max: 0.3 },
    tail: { min: -0.5, max: 0.5 },
  },
};

function legOffsets(form, leg) {
  const side = leg[1] === "l" ? -1 : 1;
  const end = leg[0] === "f" ? 1 : -1;
  return [side * form.hipHalfWidth, end * form.hipHalfLength];
}

function gaitAt(form, leg, tick) {
  const p = ((tick / form.loopTicks) % 1) + form.phases[leg];
  const phase = p % 1;
  const [x, z] = legOffsets(form, leg);
  return [
    x,
    form.ankleY + form.lift * Math.max(0, -Math.sin(2 * Math.PI * phase)),
    z + form.stride * Math.cos(2 * Math.PI * phase),
  ];
}

function solveLeg(form, hip, foot) {
  const dy = foot[1] - hip[1];
  const dz = foot[2] - hip[2];
  const straight = form.upperLength + form.lowerLength;
  const d = Math.min(Math.max(Math.hypot(dy, dz), Math.abs(form.upperLength - form.lowerLength) + 1e-4), straight - 1e-4);
  const gamma = Math.atan2(-dz, -dy);
  const alpha = Math.acos(Math.min(1, Math.max(-1, (d * d + form.upperLength * form.upperLength - form.lowerLength * form.lowerLength) / (2 * d * form.upperLength))));
  const beta = Math.acos(Math.min(1, Math.max(-1, (form.upperLength * form.upperLength + form.lowerLength * form.lowerLength - d * d) / (2 * form.upperLength * form.lowerLength))));
  return { hip: gamma + alpha, knee: -(Math.PI - beta) };
}

function buildMultiLeg(engine) {
  const form = walker;
  engine.reset(form.seed);
  engine.spawn({ shape: "cube", position: [0, -0.1, 0], scale: [4, 0.1, 4], color: 0x24333f });
  const mesh = {
    torso: engine.buildMesh({ kind: "box", width: 1.4, height: 0.35, depth: 1.9 }).id,
    head: engine.buildMesh({ kind: "box", width: 0.45, height: 0.35, depth: 0.5 }).id,
    tail: engine.buildMesh({ kind: "box", width: 0.16, height: 0.16, depth: 0.5 }).id,
    joint: engine.buildMesh({ kind: "sphere", radius: 0.1, segments: 14, rings: 10 }).id,
    upper: engine.buildMesh({ kind: "cylinder", radiusTop: 0.09, radiusBottom: 0.09, height: form.upperLength, segments: 14 }).id,
    lower: engine.buildMesh({ kind: "cylinder", radiusTop: 0.07, radiusBottom: 0.07, height: form.lowerLength, segments: 12 }).id,
    foot: engine.buildMesh({ kind: "box", width: 0.18, height: 0.1, depth: 0.26 }).id,
  };
  const ids = {};
  const spawnBone = (name, meshId, position, parent, color) => {
    const id = engine.spawnMesh({ meshId, position, color }).lastSpawned;
    if (parent) engine.parent(id, parent);
    engine.material(id, { metallic: 0.45, roughness: 0.35, clearcoat: 0.25 });
    ids[name] = id;
    return id;
  };
  const torso = spawnBone("torso", mesh.torso, [0, form.hipY, 0], 0, 0x5c6b7a);
  const head = spawnBone("head", mesh.head, [0, 0.22, 1.1], torso, 0x6e7f91);
  const tail1 = spawnBone("tail1", mesh.tail, [0, 0.05, -1.05], torso, 0x6e7f91);
  const tail2 = spawnBone("tail2", mesh.tail, [0, 0, -0.45], tail1, 0x7f90a2);
  const bones = [
    { id: torso, parent: 0, name: "torso", part: "torso" },
    { id: head, parent: torso, name: "head", part: "head", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.neck } },
    { id: tail1, parent: torso, name: "tail1", part: "tail", joint: { type: "revolute", axis: [0, 1, 0], ...form.jointLimits.tail } },
    { id: tail2, parent: tail1, name: "tail2", part: "tail", joint: { type: "revolute", axis: [0, 1, 0], ...form.jointLimits.tail } },
  ];
  const tracks = [];
  const legs = ["fl", "fr", "bl", "br"];
  for (const leg of legs) {
    const [x, z] = legOffsets(form, leg);
    const hip = spawnBone(`${leg}_hip`, mesh.joint, [x, 0, z], torso, 0x8a99a8);
    const upper = engine.spawnMesh({ meshId: mesh.upper, position: [0, -form.upperLength / 2, 0], color: 0x8a99a8 }).lastSpawned;
    engine.parent(upper, hip);
    engine.material(upper, { metallic: 0.35, roughness: 0.4 });
    const knee = spawnBone(`${leg}_knee`, mesh.joint, [0, -form.upperLength, 0], hip, 0x8a99a8);
    const lower = engine.spawnMesh({ meshId: mesh.lower, position: [0, -form.lowerLength / 2, 0], color: 0x9aa8b6 }).lastSpawned;
    engine.parent(lower, knee);
    engine.material(lower, { metallic: 0.35, roughness: 0.4 });
    const foot = spawnBone(`${leg}_foot`, mesh.foot, [0, -form.lowerLength, 0], knee, 0x2f3842);
    bones.push(
      { id: hip, parent: torso, name: `${leg}_hip`, part: "upperLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.hip } },
      { id: knee, parent: hip, name: `${leg}_knee`, part: "lowerLimb", joint: { type: "revolute", axis: [1, 0, 0], ...form.jointLimits.knee } },
      { id: foot, parent: knee, name: `${leg}_foot`, part: "foot" },
    );
    const hipKeys = [];
    const kneeKeys = [];
    for (let tick = 0; tick <= form.loopTicks; tick += form.step) {
      const target = gaitAt(form, leg, tick);
      const hipWorld = [0, form.hipY, 0];
      const ankle = solveLeg(form, [hipWorld[0] + x, hipWorld[1], hipWorld[2] + z], target);
      hipKeys.push([tick, ankle.hip, 0, 0]);
      kneeKeys.push([tick, ankle.knee, 0, 0]);
    }
    tracks.push({ part: `${leg}_hip`, property: "rotation", interp: "linear", keys: hipKeys });
    tracks.push({ part: `${leg}_knee`, property: "rotation", interp: "linear", keys: kneeKeys });
  }
  tracks.push({ part: "head", property: "rotation", interp: "smooth", keys: [[0, -0.1, 0, 0], [60, 0.1, 0, 0], [120, -0.1, 0, 0]] });
  tracks.push({ part: "tail1", property: "rotation", interp: "smooth", keys: [[0, 0, 0, 0], [30, 0, 0.4, 0], [60, 0, 0, 0], [90, 0, -0.4, 0], [120, 0, 0, 0]] });
  tracks.push({ part: "tail2", property: "rotation", interp: "smooth", keys: [[0, 0, -0.3, 0], [30, 0, 0.1, 0], [60, 0, 0.4, 0], [90, 0, 0.1, 0], [120, 0, -0.3, 0]] });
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
  engine.skeleton({ target: torso, bones });
  engine.camera([3.2, 2.2, 4.0], [0, 0.65, 0]);
  engine.light([-3.5, 7, 4], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.65, exposure: 1.1, skyStrength: 0.35, shadowSoftness: 0.55, aoStrength: 0.2 });
  return { root: torso, parts: ids, tracks: trackIds, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildMultiLeg(engine);
