// A scene is one function of the engine. See scripts/agent/agent.mjs for the tools
// that lint it, step through it and render contact sheets of it.
//
// A scatter field is a function of the tick unless it carries a share of itself
// from one tick to the next (`carry`). A carried field remembers where its
// emitter has been: the nozzle below goes round a circle in sixty ticks and
// sheds particles that live ten, so its samples cover a sixth of the circle;
// the mist keeps 0.8 of itself each tick and trails behind the nozzle for
// about five ticks more. From the first command with a carry the scene is state
// time: the engine reaches a tick by stepping to it, and `observe()` and the
// plan say `timeMode` "stateful". A tick of this field weighs 56 simulation
// steps, so one call reaches 64 ticks: `renderAt`, `sampleScatter` and `still`
// throw AF206 beyond that and are warmed first (`engine.warmSimulation(tick)`
// until `done`; the agent tools do it themselves).
export default (engine) => {
  engine.reset(11);
  engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [8, 0.25, 8], color: 0x26344a });
  engine.material(1, { metallic: 0.1, roughness: 0.35, pattern: 0, patternScale: 1 });
  // the nozzle's own geometry stands for its particles, which the field is
  // made of: hide them, so the picture shows the mist alone
  const nozzle = engine.spawn({ shape: "orb", position: [1.5, 1, 0], scale: [0.06, 0.06, 0.06], color: 0xffd9a0 }).lastSpawned;
  engine.opacity(nozzle, 0);
  engine.emitter({ target: nozzle, count: 96, speed: 0, spread: 0, tilt: 0, gravity: 0, life: 10, period: 60, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
  engine.scatter({
    target: nozzle,
    resolution: 12,
    iterations: 2,
    diffusivity: 0.4,
    carry: 0.8,
    centre: [0, 1, 0],
    halfExtent: [2.2, 0.8, 2.2],
    extinction: 8,
    emission: 1.6,
    anisotropy: 0.3,
    edgeFade: 0.3,
  });
  // a small lit marker where the nozzle is, so the head of the tail can be found
  const head = engine.spawn({ shape: "orb", position: [1.5, 1, 0], scale: [0.07, 0.07, 0.07], color: 0xffffff }).lastSpawned;
  engine.material(head, { metallic: 0, roughness: 0.3, emissive: 2, pattern: 0, patternScale: 1 });
  engine.track({ id: 1, target: nozzle, property: "position", kind: "orbit", mode: "loop", length: 60, centre: [0, 1, 0], radii: [1.5, 1.5], period: 60, yaw: 0, phase: 0 });
  engine.track({ id: 2, target: head, property: "position", kind: "orbit", mode: "loop", length: 60, centre: [0, 1, 0], radii: [1.5, 1.5], period: 60, yaw: 0, phase: 0 });
  engine.camera([1.9, 3.3, 2.9], [0, 0.8, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
  engine.environment({ skyStrength: 0.3, shadowSoftness: 0.5, aoStrength: 0.3 });
};
