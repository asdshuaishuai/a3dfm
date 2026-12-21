// The axial reference asset of the form templates: a snake of one head and a
// chain of body beads, driven by a travelling wave. The action is a closed-form
// sine per body segment, so the acceptance table can compare the engine's
// evaluated rotation and world positions with the wave itself instead of a
// second copy of the tracks.
//
// The handle the builder returns is what the acceptance table addresses; a
// scene run through `a3dfm lint` ignores it.

const axial = {
  name: "axial",
  seed: 307,
  loopTicks: 120,
  spacing: 0.4,
  segments: 10,
  waveAmplitude: 0.45,
  waveLength: 5,
  headAmplitude: 0.3,
  jointLimit: 0.6,
};

function waveAt(tick, index, form) {
  return form.waveAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks - (2 * Math.PI * index) / form.waveLength);
}

function buildAxial(engine) {
  const form = axial;
  engine.reset(form.seed);
  engine.spawn({ shape: "cube", position: [0, -0.1, 1.8], scale: [5, 0.1, 5], color: 0x24333f });
  const headMesh = engine.buildMesh({ kind: "sphere", radius: 0.3, segments: 20, rings: 14 }).id;
  const bodyMesh = engine.buildMesh({ kind: "sphere", radius: 0.2, segments: 18, rings: 12 }).id;
  const eyeMesh = engine.buildMesh({ kind: "sphere", radius: 0.055, segments: 10, rings: 8 }).id;
  const ids = [];
  const names = [];
  let previous = 0;
  for (let index = 0; index < form.segments; index += 1) {
    const head = index === 0;
    const shade = head ? 0x2f5d3a : Math.round(0x3f + (0x8f * index) / (form.segments - 1));
    const color = head ? shade : (shade << 16) | (Math.round(0x6a + (0x5a * index) / (form.segments - 1)) << 8) | 0x3a;
    const id = engine.spawnMesh({
      meshId: head ? headMesh : bodyMesh,
      position: index === 0 ? [0, 0.32, 0] : [0, 0, form.spacing],
      color,
    }).lastSpawned;
    if (previous) engine.parent(id, previous);
    engine.material(id, { metallic: 0.15, roughness: 0.35, clearcoat: 0.5 });
    ids.push(id);
    names.push(head ? "head" : `body${index}`);
    previous = id;
  }
  // eyes ride on the head, outside the undulating chain
  const eyes = [];
  for (const side of [-1, 1]) {
    const id = engine.spawnMesh({
      meshId: eyeMesh,
      position: [0.12 * side, 0.08, 0.22],
      color: 0xf2e9c9,
    }).lastSpawned;
    engine.parent(id, ids[0]);
    engine.material(id, { metallic: 0, roughness: 0.2, emissive: 0.6 });
    eyes.push(id);
  }
  const bones = [
    { id: ids[0], parent: 0, name: "head", part: "head" },
    ...ids.slice(1).map((id, index) => ({
      id,
      parent: ids[index],
      name: names[index + 1],
      part: "tail",
      joint: { type: "revolute", axis: [0, 1, 0], min: -form.jointLimit, max: form.jointLimit },
    })),
    ...eyes.map((id, index) => ({ id, parent: ids[0], name: `eye${index}`, part: "other" })),
  ];
  engine.skeleton({ target: ids[0], bones });
  const tracks = [];
  engine.track({
    id: 1,
    target: ids[0],
    property: "rotation",
    kind: "keys",
    mode: "loop",
    interp: "smooth",
    length: form.loopTicks,
    keys: [0, 30, 60, 90, 120].map((tick) => [tick, 0, form.headAmplitude * Math.sin((2 * Math.PI * tick) / form.loopTicks), 0]),
  });
  tracks.push(1);
  for (let index = 1; index < form.segments; index += 1) {
    const id = index + 1;
    engine.track({
      id,
      target: ids[index],
      property: "rotation",
      kind: "keys",
      mode: "loop",
      interp: "smooth",
      length: form.loopTicks,
      keys: [0, 15, 30, 45, 60, 75, 90, 105, 120].map((tick) => [tick, 0, waveAt(tick, index, form), 0]),
    });
    tracks.push(id);
  }
  engine.camera([5.5, 3.8, 7.5], [0, 0.4, 1.8]);
  engine.light([-3.5, 7, 4], 0xfff1d6);
  engine.environment({ ambientColor: 0x9db4d6, ambientIntensity: 0.7, exposure: 1.1, skyStrength: 0.4, shadowSoftness: 0.5, aoStrength: 0.2 });
  return { root: ids[0], parts: ids, eyes, tracks, loopTicks: form.loopTicks, spec: form };
}

export default (engine) => buildAxial(engine);
