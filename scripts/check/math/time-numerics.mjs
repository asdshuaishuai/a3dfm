// Analytic readings of the engine's shading math, in double precision and without the engine
// or a GPU: the formulas as the shaders write them (packages/runtime/renderer/webgl2_shaders.mbt),
// integrated or tabulated. They are the evidence behind §20.1 of docs/design/engine-design.md and the
// references its oracles are written against. Nothing here reads the shaders: when a formula
// changes, change its copy here in the same commit.
//
//   node scripts/check/math/time-numerics.mjs
//
// The time structure read back through its public API and held against closed forms in double
// precision: what a fixed-point coordinate does to an authored value, how fast a keyed track
// moves at its keys, a spring against its differential equation, a noise track across the seam
// of its loop, and the speed a track reports where two keys meet. Needs a release build
// (`npm run build`); no browser and no GPU.
import { create_agent_field } from "../../../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "../../../tests/helpers.mjs";

const engine = create_agent_field(bytes);
const STEP = 1 / 65536;
const TAU = 2 * Math.PI;

// 1. a coordinate is Q16.16: what the world keeps of an authored value
{
  const values = [0.1, 0.2, 0.3, -0.3, 1 / 3, 0.7, 0.9, 1.0, 12.34];
  const worst = { absolute: 0 };
  const rows = [];
  for (const value of values) {
    const orb = engine.spawn({ shape: "orb", position: [value, value, value] });
    const kept = engine.observe().entities.find((entity) => entity.id === orb.lastSpawned).position.x;
    const error = kept - value;
    rows.push(`${value.toFixed(4)} -> ${kept.toFixed(6)} (${(error / STEP).toFixed(2)} steps)`);
    if (Math.abs(error) > Math.abs(worst.absolute)) worst.absolute = error;
  }
  engine.reset(7);
  console.log("1. a fixed-point coordinate against the value authored");
  console.log(`   ${rows.join("; ")}`);
  console.log(`   worst error ${(Math.abs(worst.absolute) / STEP).toFixed(2)} steps of ${STEP.toExponential(2)}: the nearest step, not the one below`);
}

// 2. keyed tracks: the speed at a key, for both interpolations
{
  console.log("2. keyed tracks along x, three keys at 0, 60 and 120 ticks, four units apart (four units in a second)");
  for (const interp of ["linear", "smooth"]) {
    engine.reset(7);
    const orb = engine.spawn({ shape: "orb" });
    engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "keys", mode: "clamp", interp, length: 120, keys: [[0, 0, 0, 0], [60, 4, 0, 0], [120, 8, 0, 0]] });
    const x = (tick) => engine.sampleTracks(tick)[0].value.x;
    const speed = (tick) => (x(tick + 1) - x(tick)) * 60;
    const at = [0, 30, 59, 60, 90, 119].map((tick) => `v(${tick}) = ${speed(tick).toFixed(4)}`);
    console.log(`   ${interp.padEnd(6)} units per second: ${at.join(", ")}; x(120) = ${x(120).toFixed(5)}, x(30) = ${x(30).toFixed(5)}`);
  }
  // a corner: two segments of different slope meeting at one key
  engine.reset(7);
  const orb = engine.spawn({ shape: "orb" });
  engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "keys", mode: "clamp", length: 120, keys: [[0, 0, 0, 0], [60, 6, 0, 0], [120, 8, 0, 0]] });
  const corner = engine.sampleTracks(60)[0];
  const near = engine.sampleTracks(61)[0];
  console.log(`   a corner (six units in a second, then two): the speed reported at the key is ${corner.velocity.x.toFixed(4)} units per second, one tick on ${near.velocity.x.toFixed(4)}; the two sides are 6 and 2, so the key reports their mean`);
}

// 3. a spring track against the closed form of its equation
{
  console.log("3. a spring from 0 to 1 against the equation's closed forms, the time in seconds = ticks / 60");
  const closed = (omega, damping, seconds) => {
    const z = damping, w = omega;
    if (z < 1) { const wd = w * Math.sqrt(1 - z * z); return 1 - Math.exp(-z * w * seconds) * (Math.cos(wd * seconds) + z * w / wd * Math.sin(wd * seconds)); }
    if (z === 1) return 1 - Math.exp(-w * seconds) * (1 + w * seconds);
    const rate = w * Math.sqrt(z * z - 1);
    return 1 - Math.exp(-z * w * seconds) * (Math.cosh(rate * seconds) + z * w / rate * Math.sinh(rate * seconds));
  };
  const critical = (omega, seconds) => 1 - Math.exp(-omega * seconds) * (1 + omega * seconds);
  for (const [omega, damping] of [[8, 0.25], [8, 1], [48, 0.5], [4, 2.5]]) {
    engine.reset(7);
    const orb = engine.spawn({ shape: "orb" });
    const set = engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "spring", length: 240, from: [0, 0, 0], to: [1, 0, 0], omega, damping });
    if (set.lastError !== 0) { console.log(`   omega ${omega} damping ${damping}: refused ${set.lastError}`); continue; }
    let worst = 0, worstTick = 0, worstCritical = 0, worstSpeed = 0;
    const at = [];
    for (let tick = 0; tick <= 240; tick += 1) {
      const sample = engine.sampleTracks(tick)[0];
      const error = Math.abs(sample.value.x - closed(omega, damping, tick / 60));
      worstCritical = Math.max(worstCritical, Math.abs(sample.value.x - critical(omega, tick / 60)));
      if (error > worst) { worst = error; worstTick = tick; }
      if ([10, 20, 40, 80].includes(tick)) at.push(`x(${tick}) = ${sample.value.x.toFixed(4)}`);
      if (tick > 0 && tick < 240) {
        const slope = (closed(omega, damping, (tick + 1) / 60) - closed(omega, damping, (tick - 1) / 60)) * 30;
        worstSpeed = Math.max(worstSpeed, Math.abs(sample.velocity.x - slope));
      }
    }
    const shape = damping > 1 ? `; against the critically damped shape at the same omega the worst error is ${(worstCritical / STEP).toFixed(2)} steps` : "";
    console.log(`   omega ${String(omega).padStart(2)} damping ${String(damping).padEnd(3)}: worst error over 240 ticks ${(worst / STEP).toFixed(2)} steps of the coordinate (${worst.toExponential(2)}, at tick ${worstTick})${shape}; the speed reported is a central difference, off the exact slope by at most ${worstSpeed.toFixed(5)} units per second; ${at.join(", ")}`);
  }
  console.log("   the closed forms at omega 4, damping 2.5: " + [10, 20, 40, 80].map((tick) => `x(${tick}) = ${closed(4, 2.5, tick / 60).toFixed(4)}`).join(", "));
}

// 4. a noise track across the seam of its loop
{
  console.log("4. a noise track in loop mode, amplitude one on x, across the seam of its loop at tick 240");
  for (const [frequency, octaves] of [[1, 1], [7.5, 1], [3, 4]]) {
    engine.reset(7);
    const orb = engine.spawn({ shape: "orb" });
    const set = engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "noise", mode: "loop", length: 240, base: [0, 0, 0], amplitude: [1, 0, 0], frequency, octaves, seed: 7 });
    if (set.lastError !== 0) { console.log(`   frequency ${frequency}: refused ${set.lastError}`); continue; }
    const sample = (tick) => engine.sampleTracks(tick)[0];
    const x = (tick) => sample(tick).value.x;
    let typical = 0, across = 0;
    for (let tick = 1; tick < 480; tick += 1) {
      const step = Math.abs(x(tick) - x(tick - 1));
      if (tick % 240 === 0) across = Math.max(across, step);
      else typical = Math.max(typical, step);
    }
    // the reported speed for a dozen ticks on either side of the seam, against the mean speed away from it
    let mean = 0;
    for (let tick = 24; tick < 216; tick += 1) mean += Math.abs(sample(tick).velocity.x);
    mean /= 192;
    const profile = [-6, -3, -2, -1, 0, 1, 2, 3, 6].map((offset) => `${offset > 0 ? "+" : ""}${offset}: ${(Math.abs(sample(240 + offset).velocity.x) / mean).toFixed(2)}`).join(", ");
    console.log(`   frequency ${String(frequency).padEnd(3)} octaves ${octaves}: the largest step away from the seam ${typical.toExponential(2)}, across it ${across.toExponential(2)}; x(240) = ${x(240).toFixed(5)} against x(0) = ${x(0).toFixed(5)}; the speed around the seam as a share of the mean speed away from it: ${profile}`);
  }
}

// 5. an orbit: its radius along the loop and where the loop closes
{
  engine.reset(7);
  const orb = engine.spawn({ shape: "orb" });
  engine.track({ id: 1, target: orb.lastSpawned, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 0, 0], radii: [2, 1], period: 240, yaw: 0 });
  let worst = 0, worstTick = 0;
  for (let tick = 0; tick < 240; tick += 1) {
    const { x, z } = engine.sampleTracks(tick)[0].value;
    const error = Math.abs((x / 2) ** 2 + z ** 2 - 1);
    if (error > worst) { worst = error; worstTick = tick; }
  }
  const close = Math.hypot(engine.sampleTracks(240)[0].value.x - 2, engine.sampleTracks(240)[0].value.z);
  console.log("5. an orbit of radii 2 and 1: (x/2)^2 + z^2 leaves 1 by at most " + `${worst.toExponential(2)} (tick ${worstTick}); the loop closes on its start within ${close.toExponential(2)}`);
}
