// A scene is one function of the engine. See scripts/agent/agent.mjs for the tools
// that lint it, step through it and render contact sheets of it.
export default (engine) => {
  engine.reset(7);
  engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [8, 0.25, 8], color: 0x26344a });
  engine.material(1, { metallic: 0.1, roughness: 0.25, pattern: 2, patternScale: 1 });
  const core = engine.spawn({ shape: "orb", position: [0, 0.8, 0], scale: [0.6, 0.6, 0.6], color: 0xffb86b }).lastSpawned;
  const moon = engine.spawn({ shape: "orb", position: [2, 1, 0], scale: [0.2, 0.2, 0.2], color: 0xffffff }).lastSpawned;
  engine.material(moon, { metallic: 0, roughness: 0.3, emissive: 1.5 });
  engine.lamp({ target: moon, color: 0xcfe4ff, intensity: 1.2 });
  engine.track({ id: 1, target: moon, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [2, 2], period: 240, yaw: 0, phase: 0 });
  engine.track({ id: 2, target: core, property: "rotation", kind: "keys", mode: "loop", length: 240, keys: [[0, 0, 0, 0], [240, 0, 6.283185, 0]] });
  engine.track({ id: 3, target: core, property: "scale", kind: "noise", relative: true, mode: "loop", length: 240, base: [0, 0, 0], amplitude: [0.04, 0.04, 0.04], frequency: 1.2, octaves: 2, seed: 3 });
  // an emitter turns its entity into particles only, so the jet hangs on a
  // nozzle of its own and the core stays visible
  const nozzle = engine.spawn({ shape: "orb", position: [0, 0.8, 0], scale: [0.01, 0.01, 0.01] }).lastSpawned;
  engine.emitter({ target: nozzle, count: 96, speed: 1.8, spread: 0.3, tilt: 1.35, gravity: 3, life: 60, period: 150, seed: 5, floor: -0.3, trail: 1, burst: 90, stretch: 0.6, phase: 0 });
  engine.camera([4.5, 3.2, 6], [0, 0.6, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
  engine.environment({ skyStrength: 0.5, shadowSoftness: 0.5, aoStrength: 0.3 });
};
