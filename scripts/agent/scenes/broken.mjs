// Every line here is a mistake an author is likely to make; `node scripts/agent/agent.mjs lint`
// names each one.
export default (engine) => {
  engine.reset(7);
  const orb = engine.spawn({ shape: "sphere", position: [0, 20, 0], scale: [0.5, 0.5, 0.5] }).lastSpawned;
  engine.lamp({ target: orb, intensity: 9, colour: 0xffd9a8 });
  engine.track({ id: 130, target: orb, property: "position", kind: "nois", length: 60 });
  engine.camera([0, 0, 5], [0, 0, 10]);
};
