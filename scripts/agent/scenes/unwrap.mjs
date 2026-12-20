// A scene is one function of the engine. See scripts/agent/agent.mjs for the tools
// that lint it, step through it and render contact sheets of it.
export default (engine) => {
  engine.reset(7);
  // a sphere unwrapped under a stretch budget. Its one chart, solved as a conformal map,
  // brings a region down to almost nothing (its worst face reads 10000); polished on its own
  // it reads 3.2, and three seams by distortion bring every chart under 2. The seams split
  // the mesh, so the mesh to spawn is the one unwrap returns, not the one built
  const sphere = engine.buildMesh({ kind: "sphere", radius: 0.6, segments: 32, rings: 16 });
  const unwrapped = engine.unwrap({ meshId: sphere.id, margin: 0.01, iterations: 128, stretchBudget: 2 });
  const body = engine.spawnMesh({ meshId: unwrapped.meshId }).lastSpawned;
  engine.material(body, { roughness: 0.55, metallic: 0 });
  engine.camera([1.8, 1.2, 2.4], [0, 0, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
  engine.environment({ skyStrength: 0.5, shadowSoftness: 0.5, aoStrength: 0.3 });
};
