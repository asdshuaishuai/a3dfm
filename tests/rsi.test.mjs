import test from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdir, unlink, writeFile } from "node:fs/promises";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

const fresh = () => create_agent_field(bytes);

// the known scene the runs start from: a floor, a small orb off the camera
// target, a camera and a key light
function orbScene(engine) {
  const built = engine.applyScene({ ops: [
    { method: "spawn", args: [{ shape: "cube", position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a }] },
    { method: "spawn", args: [{ shape: "orb", position: [2, 0.7, 1], scale: [0.5, 0.5, 0.5], roughness: 0.9, color: 0xff8552 }] },
    { method: "camera", args: [[4, 3, 7], [0, 0.5, 0]] },
    { method: "light", args: [[-4, 8, 5], 0xfff1d6] },
  ] });
  assert.equal(built.code, 0, built.error);
  const target = built.created[1].id;
  assert.equal(engine.material(target, { roughness: 0.9 }).lastError, 0);
  return target;
}

// framing the orb: the objective the page's button runs
const framing = (target) => ({
  target,
  metrics: [
    { kind: "distance", goal: 0.001 },
    { kind: "field", field: "roughness", to: 0.35 },
    { kind: "picking" },
    { kind: "coverage", min: 0.02 },
  ],
  hard: ["inView"],
  mutations: [
    { op: "cameraFocus", rate: 0.5 },
    { op: "move", rate: 0.5 },
    { op: "material", roughness: 0.35 },
    { op: "sweep", field: "scaleAverage", from: 0.5, to: 2, steps: 3 },
    { op: "jitter", field: "rotationY", amount: 0.4, steps: 3 },
  ],
  budget: { candidates: 12 },
});

const lines = (result) => JSON.stringify(result.history);
const entity = (state, id) => state.entities.find((item) => item.id === id);
const near = (actual, expected, tolerance = 1e-3) => assert.ok(Math.abs(actual - expected) <= tolerance, `${actual} is not ${expected}`);
const vec = (value) => [value.x, value.y, value.z];

test("the same spec and seed give the same history and best hash on a fresh engine", () => {
  const first = fresh();
  const second = fresh();
  const a = first.rsi(framing(orbScene(first)));
  const b = second.rsi(framing(orbScene(second)));
  assert.equal(a.code, 0, a.error);
  assert.ok(a.accepted > 0 && a.candidates <= 12);
  assert.equal(lines(a), lines(b));
  assert.equal(JSON.stringify(a.best), JSON.stringify(b.best));
  assert.equal(a.best.stateHash, b.best.stateHash);
  // the best and the baseline carry the hash of the published plan, so they compare with renderPlan()
  assert.equal(a.best.planHash, first.renderPlan().hashHex);
  assert.equal(a.best.stateHash, first.observe().stateHashHex);
  assert.equal(first.lastCode, 0);
  // a different seed is a different search: the jitter candidates are drawn again
  const third = fresh();
  const c = third.rsi({ ...framing(orbScene(third)), seed: 7 });
  assert.notEqual(lines(c), lines(a));
  // a run costs no revision of its own: the next one opens as before
  assert.equal(first.beginRevision(), 0);
  assert.equal(first.rollbackRevision(), 0);
});

test("a known scene reaches its threshold within the declared candidates", () => {
  const engine = fresh();
  const target = orbScene(engine);
  const before = engine.renderPlan().hashHex;
  const result = engine.rsi({ ...framing(target), acceptance: { threshold: 98_500 } });
  assert.equal(result.stopped, "threshold");
  assert.ok(result.baseline.score < 98_500 && result.best.score >= 98_500);
  assert.ok(result.candidates <= 4, `${result.candidates} candidates`);
  assert.equal(result.baseline.planHash, before);
  assert.notEqual(result.best.planHash, before);
  // every metric moved towards its objective
  for (const [index, metric] of result.baseline.metrics.entries()) assert.ok(result.best.metrics[index].term <= metric.term, metric.name);
});

test("a rejected candidate leaves the published state, the plan and the selection as they were", () => {
  const engine = fresh();
  const target = orbScene(engine);
  // a selection of the page's own, and a tick the page is at
  const picked = engine.query(384, 240).id;
  assert.ok(picked > 0);
  engine.renderAt(90);
  const before = engine.observe();
  const plan = engine.renderPlan();
  const result = engine.rsi({
    target,
    tick: 60,
    metrics: [{ kind: "distance" }, { kind: "picking" }],
    mutations: [
      { op: "move", to: [8, 8, 8], rate: 1 },
      { op: "set", ops: [{ method: "move", args: [target, [2_000_000_000, 0, 0]] }] },
      { op: "set", ops: [] },
      { op: "set", ops: [{ method: "delete", args: [target] }] },
    ],
  });
  assert.equal(result.code, 0, JSON.stringify(result.diagnostics));
  assert.equal(result.candidates, 4);
  assert.equal(result.accepted, 0);
  assert.deepEqual(result.history.map((entry) => entry.rejected), ["score", "refused", "score", "invalid"]);
  assert.equal(result.history[1].code, -5);
  assert.match(result.history[1].message, /move was refused/);
  assert.match(result.history[3].message, /no entity/);
  assert.equal(result.best.score, result.baseline.score);
  const after = engine.observe();
  assert.equal(after.stateHashHex, before.stateHashHex);
  assert.equal(after.planHashHex, before.planHashHex);
  assert.equal(after.sequence, before.sequence);
  assert.equal(after.tick, 90);
  assert.equal(engine.renderPlan().hashHex, plan.hashHex);
  assert.equal(engine.renderPlan().selectedId, picked);
  assert.equal(engine.lastCode, 0);
});

test("the candidate budget stops the run, and rounds only repeat the schedule", () => {
  const engine = fresh();
  const target = orbScene(engine);
  const metrics = [{ kind: "distance" }, { kind: "picking" }];
  const mutations = [{ op: "cameraFocus" }, { op: "move" }, { op: "material", roughness: 0.35 }, { op: "scale", to: 1.5 }];
  const short = engine.rsi({ target, metrics, mutations, rounds: 5, budget: { candidates: 3 } });
  assert.equal(short.stopped, "budget");
  assert.equal(short.candidates, 3);
  assert.equal(short.rounds, 1);
  assert.deepEqual(short.history.map((entry) => entry.op), ["cameraFocus", "move", "material"]);
  // no budget declared: sixteen candidates, which is three rounds of five and one more
  const other = fresh();
  const full = other.rsi({
    target: orbScene(other),
    metrics: [{ kind: "distance" }],
    mutations: [{ op: "jitter", field: "position", steps: 4 }, { op: "cameraFocus" }],
    rounds: 9,
  });
  assert.equal(full.stopped, "budget");
  assert.equal(full.candidates, 16);
  assert.equal(full.rounds, 4);
  // the schedule run out is the end, with candidates to spare
  const spare = fresh();
  const done = spare.rsi({ target: orbScene(spare), metrics: [{ kind: "distance" }], mutations: [{ op: "scale", to: 2 }, { op: "rotate" }] });
  assert.equal(done.stopped, "done");
  assert.equal(done.candidates, 2);
});

test("a time budget ends the run between two candidates", () => {
  const engine = fresh();
  const target = orbScene(engine);
  const mutations = Array.from({ length: 8 }, () => ({ op: "jitter", field: "position", amount: 0.3, steps: 32 }));
  const result = engine.rsi({
    target,
    metrics: [{ kind: "picking", columns: 5, rows: 5 }, { kind: "distance" }, { kind: "lint" }, { kind: "physics" }],
    mutations,
    budget: { candidates: 512, ms: 40 },
  });
  assert.equal(result.stopped, "time");
  assert.ok(result.candidates > 0 && result.candidates < 256, `${result.candidates} candidates`);
  assert.equal(result.ms < 5_000, true);
});

test("the run stops at the goal once every metric is there", () => {
  const engine = fresh();
  const target = orbScene(engine);
  const result = engine.rsi({
    target,
    metrics: [{ kind: "field", field: "roughness", to: 0.5 }],
    mutations: [{ op: "material", roughness: 0.5, rate: 1 }, { op: "scale", to: 2 }],
    budget: { candidates: 4 },
  });
  assert.equal(result.stopped, "goal");
  assert.equal(result.candidates, 1);
  assert.equal(result.history[0].metrics[0].term, 0);
  assert.equal(entity(engine.observe(), target).roughness, 0.5);
});

test("a hard constraint rejects a candidate that scores higher, and repairing one is taken at a lower score", () => {
  // the light sits behind the camera: an entity on it is out of view
  const build = (engine, at) => {
    const built = engine.applyScene({ ops: [
      { method: "spawn", args: [{ shape: "orb", position: at, scale: [0.5, 0.5, 0.5], color: 0xff8552 }] },
      { method: "camera", args: [[4, 3, 7], [0, 0.5, 0]] },
      { method: "light", args: [[12, 0.5, 7], 0xfff1d6] },
    ] });
    assert.equal(built.code, 0, built.error);
    return built.created[0].id;
  };
  const metrics = [{ kind: "distance", to: "light" }];
  const loose = fresh();
  const target = build(loose, [0, 0.5, 0]);
  const greedy = loose.rsi({ target, metrics, mutations: [{ op: "move", to: "light", rate: 1 }] });
  assert.equal(greedy.accepted, 1);
  assert.equal(greedy.best.metrics[0].term, 0);
  const strict = fresh();
  const other = build(strict, [0, 0.5, 0]);
  const kept = strict.rsi({ target: other, metrics, hard: ["inView"], mutations: [{ op: "move", to: "light", rate: 1 }] });
  assert.equal(kept.accepted, 0);
  assert.equal(kept.history[0].rejected, "hard: inView");
  assert.ok(kept.history[0].score > kept.baseline.score);
  near(entity(strict.observe(), other).position.y, 0.5);
  // the incumbent itself breaks the constraint: the candidate that repairs it wins although it scores lower
  const broken = fresh();
  const lost = build(broken, [12, 0.5, 7]);
  const repaired = broken.rsi({ target: lost, metrics, hard: ["inView"], mutations: [{ op: "move", to: "cameraTarget", rate: 1 }] });
  assert.equal(repaired.stopped, "done");
  assert.equal(repaired.accepted, 1);
  assert.ok(repaired.best.score < repaired.baseline.score);
});

test("pareto keeps a candidate from trading one metric for another", () => {
  const scene = (engine) => {
    const target = orbScene(engine);
    assert.equal(engine.material(target, { roughness: 0.5 }).lastError, 0);
    return {
      target,
      metrics: [{ kind: "distance", weight: 2 }, { kind: "field", field: "roughness", to: 0.5 }],
      // nearer to the camera target (worth 2 x 2245) at the price of the roughness (worth 500)
      mutations: [{ op: "set", ops: [
        { method: "move", args: [target, [0, 0.5, 0]] },
        { method: "material", args: [target, { roughness: 1 }] },
      ] }],
    };
  };
  const greedy = fresh();
  const first = scene(greedy);
  const taken = greedy.rsi(first);
  assert.equal(taken.history[0].accepted, true);
  assert.ok(taken.history[0].metrics[1].term > taken.baseline.metrics[1].term);
  const careful = fresh();
  const second = scene(careful);
  const guarded = careful.rsi({ ...second, acceptance: { policy: "pareto" } });
  assert.equal(guarded.accepted, 0);
  assert.equal(guarded.history[0].rejected, "pareto");
  // the slack is how far one metric may slip
  const lenient = fresh();
  const third = scene(lenient);
  const allowed = lenient.rsi({ ...third, acceptance: { policy: "pareto", slack: 600 } });
  assert.equal(allowed.history[0].accepted, true);
  // and the tolerance is how much better a candidate must be to be worth a revision
  const steady = fresh();
  const fourth = scene(steady);
  const untouched = steady.rsi({ ...fourth, mutations: [{ op: "cameraFocus" }], acceptance: { tolerance: 10_000 } });
  assert.equal(untouched.accepted, 0);
  assert.equal(untouched.history[0].rejected, "score");
});

test("every mutation operator makes the candidate it says", () => {
  // one candidate and a metric it moves: the candidate is taken, and the scene shows what the operator says
  const run = (mutation, metric, prepare, budget = 1, seed = 1) => {
    const engine = fresh();
    const target = orbScene(engine);
    if (prepare) prepare(engine, target);
    const result = engine.rsi({ target, seed, metrics: [metric], mutations: [mutation], budget: { candidates: budget } });
    assert.equal(result.code, 0, JSON.stringify(result.diagnostics));
    return { engine, target, result, state: engine.observe() };
  };
  const taken = (result, index = 0) => assert.equal(result.history[index].accepted, true, JSON.stringify(result.history[index]));
  const at = (actual, expected) => { for (const axis of [0, 1, 2]) near(actual[axis], expected[axis]); };
  const roughness = (to) => ({ kind: "field", field: "roughness", to });

  {
    const { result, state, target } = run({ op: "cameraFocus", rate: 1 }, { kind: "distance" });
    taken(result);
    at(vec(state.camera.target), vec(entity(state, target).position));
    at(vec(state.camera.position), [4, 3, 7]);
  }
  {
    const { result, state, target } = run({ op: "move", rate: 1 }, { kind: "distance" });
    taken(result);
    at(vec(entity(state, target).position), [0, 0.5, 0]);
  }
  {
    // a literal destination and an offset on the metric
    const { result, state, target } = run({ op: "move", to: [1, 1, 1], offset: [0, 0.5, 0], rate: 1 }, { kind: "distance", to: [1, 1.5, 1] });
    taken(result);
    at(vec(entity(state, target).position), [1, 1.5, 1]);
    assert.equal(result.best.metrics[0].term, 0);
  }
  {
    // the rate is the share of the way
    const { result, state, target } = run({ op: "move", rate: 0.25 }, { kind: "distance" });
    taken(result);
    at(vec(entity(state, target).position), [1.5, 0.65, 0.75]);
  }
  {
    const { result, state, target } = run({ op: "scale", to: 1, rate: 1 }, { kind: "field", field: "scaleAverage", to: 1 }, (engine, id) => engine.scale(id, [0.5, 1, 2]));
    taken(result);
    at(vec(entity(state, target).scale), [3 / 7, 6 / 7, 12 / 7]);
  }
  {
    const { result, state, target } = run({ op: "rotate", to: 1, rate: 1 }, { kind: "field", field: "rotationY", to: 1 });
    taken(result);
    at(vec(entity(state, target).rotation), [0, 1, 0]);
  }
  {
    const { result, state, target } = run({ op: "rotate", to: [0.2, 0.3, 0.4], rate: 1 }, { kind: "field", field: "rotationY", to: 0.3 });
    taken(result);
    at(vec(entity(state, target).rotation), [0.2, 0.3, 0.4]);
  }
  {
    // the short way round: -3 rad to 3 rad passes through pi, not through zero
    const { result, state, target } = run({ op: "rotate", to: 3, rate: 1 }, { kind: "field", field: "rotationY", to: 3 }, (engine, id) => engine.rotate(id, [0, -3, 0]));
    taken(result);
    // the same angle as 3 rad, reached by going down through -pi rather than up through zero
    const yaw = entity(state, target).rotation.y;
    near(Math.atan2(Math.sin(yaw - 3), Math.cos(yaw - 3)), 0, 1e-4);
    assert.ok(yaw < -3);
  }
  {
    // a material op carries every parameter, so the others keep their values
    const { result, state, target } = run({ op: "material", roughness: 0.2, rate: 1 }, roughness(0.2), (engine, id) => engine.material(id, { metallic: 0.7, roughness: 0.9, emissive: 0.3, patternScale: 2.5 }));
    taken(result);
    const orb = entity(state, target);
    for (const [actual, expected] of [[orb.roughness, 0.2], [orb.metallic, 0.7], [orb.emissive, 0.3], [orb.patternScale, 2.5], [orb.pattern, 0], [orb.clearcoat, 0]]) near(actual, expected);
  }
  {
    // the pattern is an integer and moves one step
    const { result, state, target } = run({ op: "material", pattern: 2 }, { kind: "field", field: "pattern", to: 2 });
    taken(result);
    assert.equal(entity(state, target).pattern, 1);
  }
  {
    // the light goes to where it lights the target, and keeps its colour
    const { engine, result, target } = run({ op: "light", rate: 1 }, { kind: "distance", from: "light", to: "target", offset: [-3, 6, 4] });
    taken(result);
    at(vec(engine.renderPlan().light.position), [-1, 6.7, 5]);
    assert.equal(engine.renderPlan().light.color, "#fff1d6");
  }
  {
    // an environment op carries every key of the plan's environment
    const { engine, result } = run({ op: "environment", exposure: 1.5, rate: 1 }, { kind: "field", of: "environment", field: "exposure", to: 1.5 }, (engine) => engine.environment({ bloomStrength: 0.4, ambientColor: 0x112233, ambientIntensity: 0.7 }));
    taken(result);
    const plan = engine.renderPlan();
    assert.equal(plan.environment.ambientColor, "#112233");
    near(plan.environment.bloomStrength, 0.4);
    near(plan.environment.exposure, 1.5);
    near(plan.environment.ambientIntensity, 0.7);
  }
  {
    const { engine, result } = run({ op: "environment", ambientIntensity: 0.5, ambientColor: 0x445566, rate: 1 }, { kind: "field", of: "environment", field: "ambientIntensity", to: 0.5 }, (engine) => engine.environment({ ambientIntensity: 0.8 }));
    taken(result);
    const plan = engine.renderPlan();
    assert.deepEqual([plan.environment.ambientColor, plan.environment.exposure], ["#445566", 1]);
    near(plan.environment.ambientIntensity, 0.5);
  }
  {
    // a sweep is one candidate per grid value, in order
    const { result, state, target } = run({ op: "sweep", field: "scaleAverage", from: 0.5, to: 2, steps: 4 }, { kind: "field", field: "scaleAverage", to: 1.25 }, undefined, 4);
    assert.deepEqual(result.history.map((entry) => [entry.step, entry.accepted]), [[0, false], [1, true], [2, false], [3, false]]);
    at(vec(entity(state, target).scale), [1, 1, 1]);
  }
  {
    const { engine, result } = run({ op: "sweep", field: "exposure", of: "environment", from: 1, to: 0.5, steps: 3 }, { kind: "field", of: "environment", field: "exposure", to: 0.6 }, undefined, 3);
    assert.deepEqual(result.history.map((entry) => entry.accepted), [false, true, true]);
    assert.equal(engine.renderPlan().environment.exposure, 0.5);
  }
  {
    // a jitter is drawn from the seed and the candidate's place, and stays within the amount
    const draw = (seed) => {
      // moving away from a far point is progress for this metric: the weight is negative
      const { result, state, target } = run({ op: "jitter", field: "position", amount: 0.5, steps: 6 }, { kind: "distance", to: [16, 0.7, 1], weight: -1 }, undefined, 6, seed);
      assert.equal(result.candidates, 6);
      return { history: lines(result), moved: vec(entity(state, target).position).map((value, axis) => Math.abs(value - [2, 0.7, 1][axis])) };
    };
    const first = draw(3);
    assert.equal(first.history, draw(3).history);
    assert.notEqual(first.history, draw(4).history);
    assert.ok(first.moved.every((value) => value <= 3 + 1e-6), `${first.moved}`);
    assert.ok(first.moved.some((value) => value > 1e-6));
  }
  {
    const { result, state, target } = run({ op: "jitter", field: "rotationY", amount: 0.4, steps: 8 }, { kind: "field", field: "rotationY", to: 5 }, undefined, 8);
    const yaw = entity(state, target).rotation.y;
    assert.ok(Math.abs(yaw) > 1e-6 && Math.abs(yaw) <= 3.2 + 1e-6, `${yaw}`);
    assert.equal(result.accepted > 0, true);
  }
  {
    // an explicit candidate: scene commands with the ids the caller knows, as in a batch
    const engine = fresh();
    const target = orbScene(engine);
    const result = engine.rsi({ target, metrics: [{ kind: "distance" }], mutations: [{ op: "set", ops: [
      { method: "move", args: [target, [0, 0.5, 0]] },
      { method: "scale", args: [target, [2, 2, 2]] },
    ] }] });
    assert.equal(result.history[0].accepted, true);
    const orb = entity(engine.observe(), target);
    at(vec(orb.position), [0, 0.5, 0]);
    at(vec(orb.scale), [2, 2, 2]);
  }
});

test("the metrics read the structure they name", () => {
  const engine = fresh();
  const target = orbScene(engine);
  // a candidate that changes nothing: only the baseline is read
  const idle = { op: "set", ops: [] };
  const one = (metric) => engine.rsi({ target, metrics: [metric], mutations: [idle] }).baseline.metrics[0];
  const thousandths = (...rest) => Math.round(Math.hypot(...rest) * 1000);
  // the distance between any two named points, literal ones too, plus an offset
  assert.equal(one({ kind: "distance", from: "camera", to: "light" }).term, thousandths(8, 5, 2));
  assert.equal(one({ kind: "distance", to: "cameraTarget", offset: [1, 0, 0] }).term, thousandths(1, 0.2, 1));
  assert.equal(one({ kind: "distance", from: [0, 0, 0], to: [0, 4, 3] }).term, 5000);
  assert.equal(one({ kind: "distance" }).term, thousandths(2, 0.2, 1));
  // a field of the target, or of the environment; an angle takes the short way
  near(one({ kind: "field", field: "roughness", to: 0.5 }).value, 0.4);
  assert.equal(one({ kind: "field", field: "roughness", to: 0.5 }).name, "target.roughness");
  near(one({ kind: "field", field: "rotationY", to: 6 }).value, 2 * Math.PI - 6, 1e-6);
  assert.equal(one({ kind: "field", field: "rotationY", to: 6 }).name, "target.rotationY");
  assert.equal(one({ kind: "field", of: "environment", field: "exposure", to: 0.75 }).value, 0.25);
  assert.equal(one({ kind: "field", of: "environment", field: "exposure", to: 0.75 }).name, "environment.exposure");
  // the probes: a small orb off the centre misses and is missed; one that fills the frame is hit everywhere
  assert.ok(one({ kind: "picking" }).term > 1000);
  const wide = fresh();
  const big = orbScene(wide);
  wide.move(big, [0, 0.5, 0]);
  wide.scale(big, [6, 6, 6]);
  assert.equal(wide.rsi({ target: big, metrics: [{ kind: "picking" }], mutations: [idle] }).baseline.metrics[0].term, 0);
  // lint counts the error findings and the entities out of view: one per unit
  assert.equal(one({ kind: "lint" }).value, 0);
  engine.move(target, [12, 0.5, 7]);
  assert.equal(one({ kind: "lint" }).value, 1);
  // physics counts the findings of the declared colliders, and a candidate that clears them is taken
  const solid = fresh();
  const built = solid.applyScene({ ops: [
    { method: "spawn", args: [{ shape: "cube", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5] }] },
    { method: "spawn", args: [{ shape: "cube", position: [0.25, 0.5, 0], scale: [0.5, 0.5, 0.5] }] },
    { method: "collider", args: [{ target: 1, kind: "box", isStatic: true }] },
    { method: "collider", args: [{ target: 2, kind: "box", isStatic: true }] },
    { method: "camera", args: [[4, 3, 7], [0, 0.5, 0]] },
  ] });
  assert.equal(built.code, 0, built.error);
  assert.equal(solid.checkPhysics().length, 1);
  const overlap = solid.rsi({ target: 2, metrics: [{ kind: "physics" }], mutations: [{ op: "set", ops: [{ method: "move", args: [2, [1.5, 0.5, 0]] }] }] });
  assert.equal(overlap.baseline.metrics[0].value, 1);
  assert.equal(overlap.history[0].accepted, true);
  assert.equal(overlap.best.metrics[0].value, 0);
  // clearance is the shortfall of the gap between the target and every other entity
  const pair = fresh();
  assert.equal(pair.applyScene({ ops: [
    { method: "spawn", args: [{ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5] }] },
    { method: "spawn", args: [{ shape: "orb", position: [1, 0.5, 0], scale: [0.5, 0.5, 0.5] }] },
    { method: "camera", args: [[4, 3, 7], [0, 0.5, 0]] },
  ] }).code, 0);
  const gap = (min) => pair.rsi({ target: 1, metrics: [{ kind: "clearance", min }], mutations: [idle] }).baseline.metrics[0].term;
  assert.equal(gap(0), 0);
  assert.equal(gap(1), 1000);
  // coverage is the shortfall of the frame's coverage under the minimum
  const cover = (min) => pair.rsi({ target: 1, metrics: [{ kind: "coverage", min }], mutations: [idle] }).baseline.metrics[0].term;
  assert.ok(cover(0.9) > 0);
  assert.equal(cover(0.001), 0);
  // a metric can be watched without counting: a weight of zero leaves the score to the others
  const watched = fresh();
  const watchedResult = watched.rsi({ target: orbScene(watched), metrics: [{ kind: "distance" }, { kind: "physics", weight: 0 }], mutations: [{ op: "scale", to: 2 }] });
  assert.equal(watchedResult.accepted, 0);
  assert.equal(watchedResult.baseline.score, 100_000 - thousandths(2, 0.2, 1));
});

test("the run leaves the tick and the selection where they were, and evaluates at the tick it names", () => {
  const build = (engine) => {
    const target = orbScene(engine);
    // the camera starts aimed at the orb and looks elsewhere by tick 60
    assert.equal(engine.track({ id: 1, target: 0, property: "cameraTarget", kind: "keys", mode: "clamp", length: 60, keys: [[0, 2, 0.7, 1], [60, -6, 0.5, -3]] }).lastError, 0);
    return target;
  };
  const spec = (target) => ({ target, metrics: [{ kind: "picking" }, { kind: "coverage", min: 0.001 }], mutations: [{ op: "set", ops: [] }] });
  const engine = fresh();
  const target = build(engine);
  const now = engine.rsi(spec(target));
  const later = engine.rsi({ ...spec(target), tick: 60 });
  assert.equal(now.code, 0, JSON.stringify(now.diagnostics));
  assert.equal(later.code, 0, JSON.stringify(later.diagnostics));
  assert.equal(now.accepted + later.accepted, 0);
  // the track moved the camera target by tick 60, so the frame and the probes differ
  assert.notEqual(now.baseline.planHash, later.baseline.planHash);
  assert.ok(now.baseline.metrics[0].term < 1000 && later.baseline.metrics[0].term >= 1000, `${now.baseline.metrics[0].term} vs ${later.baseline.metrics[0].term}`);
  // ... and the tick the engine is at did not move
  assert.equal(engine.observe().tick, 0);
  assert.equal(engine.renderPlan().selectedId, 0);
  // at the tick the engine is at when no tick is named
  engine.renderAt(60);
  assert.equal(engine.rsi(spec(target)).baseline.planHash, later.baseline.planHash);
  assert.equal(engine.observe().tick, 60);
});

test("a run is refused, with a diagnostic, when its spec is wrong or a revision is open", () => {
  const engine = fresh();
  const target = orbScene(engine);
  const before = engine.observe();
  const simple = { metrics: [{ kind: "distance" }], mutations: [{ op: "move" }] };
  const refused = (spec, code, param) => {
    const result = engine.rsi(spec);
    assert.equal(result.code, code, JSON.stringify(result.diagnostics));
    assert.equal(result.stopped, "refused");
    assert.equal(result.candidates, 0);
    assert.equal(result.history.length, 0);
    assert.ok(result.diagnostics.some((finding) => finding.severity === "error" && finding.param === param), JSON.stringify(result.diagnostics));
    assert.equal(engine.lastCode, code);
    return result;
  };
  refused({}, -5, "metrics");
  refused({ metrics: [{ kind: "pixels" }], mutations: [{ op: "move" }] }, -2, "kind");
  refused({ metrics: [{ kind: "field", field: "roughness" }], mutations: [{ op: "move" }] }, -5, "to");
  refused({ ...simple, mutations: [{ op: "teleport" }] }, -2, "op");
  refused({ ...simple, mutations: [{ op: "sweep", field: "bloomStrength", from: 0, to: 1 }] }, -2, "field");
  refused({ ...simple, mutations: [{ op: "jitter", field: "position", of: "environment" }] }, -5, "field");
  refused({ ...simple, mutations: [{ op: "material", rate: 2 }] }, -5, "rate");
  refused({ ...simple, mutations: [{ op: "set", ops: [{ method: "frameSize", args: [64, 64] }] }] }, -2, "mutations[0].ops");
  refused({ ...simple, mutations: [{ op: "set" }] }, -5, "mutations[0].ops");
  refused({ ...simple, budget: { candidates: 0 } }, -5, "candidates");
  refused({ ...simple, tick: 5_184_001 }, -5, "tick");
  refused({ ...simple, metrics: [{ kind: "picking", columns: 3 }, { kind: "picking" }] }, -5, "metrics");
  refused({ metrics: [{ kind: "field", field: "roughness", to: 0.5 }], mutations: [{ op: "move" }] }, -5, "target");
  refused({ ...simple, target: 40 }, -4, "target");
  refused({ metrics: Array.from({ length: 17 }, () => ({ kind: "lint", name: "same" })) , mutations: [{ op: "move" }] }, -3, "metrics");
  refused({ metrics: "distance", mutations: [{ op: "move" }] }, -5, "metrics");
  refused(["not", "an", "object"], -5, "metrics");
  // the refusal quotes the first mistake and still names the parameter
  const explained = refused({ ...simple, target: 40 }, -4, "target");
  assert.match(explained.diagnostics[0].message, /there is no entity 40/);
  // unknown keys are warnings, and the run still goes on
  const warned = engine.rsi({ ...simple, target, budgt: {}, metrics: [{ kind: "distance", colour: 1 }], mutations: [{ op: "set", ops: [] }] });
  assert.equal(warned.code, 0);
  assert.deepEqual(warned.diagnostics.map((finding) => [finding.code, finding.param]), [["AF201", "budgt"], ["AF201", "colour"]]);
  // an open revision belongs to its owner
  assert.equal(engine.beginRevision(), 0);
  const busy = engine.rsi({ ...simple, target });
  assert.equal(busy.code, -7);
  assert.equal(busy.diagnostics[0].code, "AF302");
  assert.match(busy.diagnostics[0].message, /a revision is open/);
  assert.equal(engine.rollbackRevision(), 0);
  // inside a transaction the refusal is the transaction's to quote
  assert.throws(() => engine.transact(() => engine.rsi({ ...simple, target })), /command failed inside the transaction: a revision is open/);
  assert.equal(engine.lastCode, 0);
  const after = engine.observe();
  assert.equal(after.stateHashHex, before.stateHashHex);
  assert.equal(engine.beginRevision(), 0);
  engine.rollbackRevision();
});

test("the agent CLI runs a spec against a scene file without a browser", async () => {
  // scratch files live in the repository's tmp
  await mkdir("tmp", { recursive: true });
  const scene = `tmp/rsi-scene-${process.pid}.mjs`;
  const spec = `tmp/rsi-spec-${process.pid}.json`;
  await writeFile(scene, [
    "export default (engine) => {",
    "  engine.reset(9);",
    "  engine.spawn({ shape: 'cube', position: [0, -0.75, 0], scale: [12, 0.5, 12], color: 0x26344a });",
    "  const orb = engine.spawn({ shape: 'orb', position: [2, 0.7, 1], scale: [0.5, 0.5, 0.5], color: 0xff8552 }).lastSpawned;",
    "  engine.camera([4, 3, 7], [0, 0.5, 0]);",
    "  console.error(`target ${orb}`);",
    "};",
    "",
  ].join("\n"));
  await writeFile(spec, JSON.stringify({ metrics: [{ kind: "distance" }, { kind: "picking" }], mutations: [{ op: "cameraFocus", rate: 0.5 }, { op: "move", rate: 0.5 }], acceptance: { threshold: 99_000 } }));
  const run = (args) => new Promise((resolve, reject) => {
    const child = spawn(process.execPath, ["scripts/agent/agent.mjs", ...args], { stdio: ["ignore", "pipe", "pipe"] });
    let out = "";
    let err = "";
    child.stdout.on("data", (chunk) => { out += chunk; });
    child.stderr.on("data", (chunk) => { err += chunk; });
    child.on("close", (code) => resolve({ code, out, err }));
    child.on("error", reject);
  });
  const target = Number((await run(["observe", scene, "--tick", "0"])).err.match(/target (\d+)/)?.[1]);
  assert.equal(target, 2);
  const ok = await run(["rsi", scene, "--spec", spec, "--target", String(target)]);
  assert.equal(ok.code, 0, ok.err);
  assert.match(ok.out, /^rsi threshold: \d+ candidates, \d+ accepted, 1 round\(s\), \d+ ms\nbaseline \d+: distance [\d.]+, picking [\d.]+\nbest +\d+: distance [\d.]+, picking [\d.]+\n +0 cameraFocus accepted \d+\n +1 move accepted \d+$/m);
  const inline = await run(["rsi", scene, "--spec", '{"target":2,"metrics":[{"kind":"distance"}],"mutations":[{"op":"move"}]}']);
  assert.equal(inline.code, 0, inline.err);
  const json = JSON.parse((await run(["rsi", scene, "--spec", spec, "--target", String(target), "--json"])).out);
  assert.equal(json.stopped, "threshold");
  assert.equal(json.history.length, json.candidates);
  const refused = await run(["rsi", scene, "--spec", '{"metrics":[{"kind":"distance"}],"mutations":[{"op":"move"}]}']);
  assert.equal(refused.code, 1);
  assert.match(refused.out, /AF202 rsi target: spec: target is missing/);
  const missing = await run(["rsi", scene]);
  assert.equal(missing.code, 1);
  assert.match(missing.err, /--spec/);
  const usage = await run(["nope"]);
  assert.equal(usage.code, 2);
  await Promise.all([unlink(scene), unlink(spec)]);
});
