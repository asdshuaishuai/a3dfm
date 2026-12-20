import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes, sameText } from "./helpers.mjs";

// The placing of seams by distortion. Without a stretch budget an unwrap is what it always
// was, to the bit (the first test pins it); with one, every chart is polished on as rigid a
// map as it can take (packages/runtime/uv_solver.mbt), and while a chart stretches past the
// budget the faces around its worst face are cut off as a chart of their own
// (packages/runtime/uv_distortion.mbt).

const shapes = {
  sphere: { kind: "sphere", radius: 0.6, segments: 32, rings: 16 },
  capsule: { kind: "capsule", radius: 0.35, length: 1, segments: 32, capSegments: 8 },
  tube: { kind: "tube", radius: 0.15, segments: 16, caps: 1, path: [[-1, 0, 0], [-0.4, 0.1, 0.2], [0, 0.6, 0.3], [0.5, 0.5, -0.2], [1, 1, 0]] },
  torus: { kind: "torus", majorRadius: 1, minorRadius: 0.4, majorSegments: 32, minorSegments: 16 },
};
const box = { kind: "box" };

// an engine holding the shape, built and spawned; the id is where the next mesh starts
function holding(spec) {
  const engine = create_agent_field(bytes);
  engine.reset(4);
  const mesh = engine.buildMesh(spec);
  engine.spawnMesh({ meshId: mesh.id });
  return { engine, mesh };
}

// a sphere closed with no seam vertex at all, as an upload brings one: one vertex at each
// pole and one wrap-around column, so its one chart is the whole closed surface
function seamlessSphere(engine) {
  const segments = 32, rings = 16, radius = 0.6;
  const vertices = [];
  const at = (ring, column) => {
    const theta = Math.PI * ring / rings, phi = (2 * Math.PI * column) / segments;
    return [radius * Math.sin(theta) * Math.cos(phi), radius * Math.cos(theta), radius * Math.sin(theta) * Math.sin(phi)];
  };
  for (let ring = 0; ring <= rings; ring++) {
    for (let column = 0; column < (ring === 0 || ring === rings ? 1 : segments); column++) {
      const [x, y, z] = at(ring, column);
      vertices.push(x, y, z, x / radius, y / radius, z / radius, 0, 0);
    }
  }
  const vertexAt = (ring, column) => (ring === 0 ? 0 : ring === rings ? 1 : 2 + (ring - 1) * segments + ((column + segments) % segments));
  const indices = [];
  for (let ring = 0; ring < rings; ring++) {
    for (let column = 0; column < segments; column++) {
      const a = vertexAt(ring, column), b = vertexAt(ring, column + 1), c = vertexAt(ring + 1, column), d = vertexAt(ring + 1, column + 1);
      if (ring === 0) indices.push(a, d, c);
      else if (ring === rings - 1) indices.push(a, b, c);
      else indices.push(a, b, c, b, d, c);
    }
  }
  const mesh = engine.uploadMesh(vertices, indices);
  engine.spawnMesh({ meshId: mesh.id });
  return mesh;
}

// a cylinder open at both ends, with no seam vertex: one chart with two boundaries
function seamlessTube(engine, height = 1.2, rows = 8) {
  const segments = 32, radius = 0.5;
  const vertices = [];
  for (let row = 0; row <= rows; row++) {
    for (let column = 0; column < segments; column++) {
      const angle = (2 * Math.PI * column) / segments;
      const x = radius * Math.cos(angle), z = radius * Math.sin(angle);
      vertices.push(x, (height * row) / rows, z, x / radius, 0, z / radius, 0, 0);
    }
  }
  const indices = [];
  for (let row = 0; row < rows; row++) {
    for (let column = 0; column < segments; column++) {
      const a = row * segments + column, b = row * segments + ((column + 1) % segments), c = a + segments, d = b + segments;
      indices.push(a, c, b, b, c, d);
    }
  }
  const mesh = engine.uploadMesh(vertices, indices);
  engine.spawnMesh({ meshId: mesh.id });
  return mesh;
}

// the built torus with the vertices a position shares welded into one, uploaded again: a
// closed surface with a handle and no seam vertex at all
function seamlessTorus(engine) {
  const built = engine.buildMesh(shapes.torus);
  engine.spawnMesh({ meshId: built.id });
  const { vertices, indices } = engine.installManifest().meshes.find((mesh) => mesh.id === built.id);
  const slot = new Map(), welded = [], map = new Int32Array(vertices.length / 8);
  for (let vertex = 0; vertex < vertices.length / 8; vertex++) {
    const place = [0, 1, 2].map((axis) => Math.fround(vertices[vertex * 8 + axis])).join(",");
    if (!slot.has(place)) {
      slot.set(place, welded.length / 8);
      for (let word = 0; word < 8; word++) welded.push(vertices[vertex * 8 + word]);
    }
    map[vertex] = slot.get(place);
  }
  const mesh = engine.uploadMesh(new Float32Array(welded), Array.from(indices, (index) => map[index]));
  engine.spawnMesh({ meshId: mesh.id });
  assert.equal(engine.meshTopology(mesh.id).genus, 1);
  return mesh;
}

// everything an unwrap under a budget comes to, for two of them to be compared
function outcome(engine, mesh, config) {
  const result = engine.unwrap({ meshId: mesh.id, margin: 0.01, iterations: 96, ...config });
  assert.equal(result.code, 0);
  const charts = engine.uvCharts({ meshId: result.meshId }).charts;
  return {
    mesh: [result.meshId, result.hashHex, result.sourceMeshId ?? null],
    table: [result.charts, result.cuts, result.areaStretch, result.utilization, result.roughCharts],
    charts: charts.map((chart) => [chart.faces, chart.stretch, chart.minU, chart.minV, chart.maxU, chart.maxV]),
  };
}

test("without a stretch budget an unwrap is what it was, to the bit", () => {
  // recorded on 2026-12-20 before the budget path was written, at 96 iterations
  const pinned = {
    box: "a500edb0032efb4f",
    sphere: "5296ab5d00a8011f",
    capsule: "16b8006077513a6e",
    tube: "9b253c01fc758459",
    torus: "df44782881fc3ab7",
  };
  const plain = { box, ...shapes };
  for (const [name, spec] of Object.entries(plain)) {
    const { engine, mesh } = holding(spec);
    const result = engine.unwrap({ meshId: mesh.id, margin: 0.01, iterations: 96 });
    assert.equal(result.code, 0, name);
    assert.equal(result.cuts, 0, name);
    assert.equal(result.hashHex, pinned[name], name);
    // with a budget of nothing the path is the same one
    const off = outcome(engine, mesh, { stretchBudget: 0 });
    assert.equal(off.table[1], 0, name);
  }
});

test("a stretch budget brings every chart of a sphere, a capsule, a bent tube and a torus within it", () => {
  // what the conformal maps alone read, and what the same meshes read under a budget of 2:
  // every chart polished, and seams where they still stretch
  // with no cut the polish reads: the sphere under 3.5, the capsule under 5, the torus under
  // 4 (it read 18 before the polish kept the best map of its rounds, not the last)
  const alone0 = { sphere: 3.5, capsule: 5, tube: 40, torus: 4 };
  for (const [name, spec] of Object.entries(shapes)) {
    const { engine, mesh } = holding(spec);
    const alone = outcome(engine, mesh, { stretchBudget: 2, maxCuts: 0 });
    assert.equal(alone.table[0], 1, `${name}: no cut is one chart`);
    assert.equal(alone.table[1], 0, name);
    assert.equal(alone.mesh[0], mesh.id, `${name}: with no seam the uv values are written back into the mesh`);
    assert.ok(alone.table[2] < alone0[name], `${name}: the polish alone reads ${alone.table[2]}`);
    const cut = outcome(engine, mesh, { stretchBudget: 2 });
    assert.ok(cut.table[2] < 2, `${name}: ${cut.table[2]}`);
    assert.ok(cut.table[1] > 0 && cut.table[1] <= 12, `${name}: ${cut.table[1]} cuts`);
    assert.equal(cut.table[0], cut.table[1] + 1, `${name}: each cut is one more chart`);
    assert.notEqual(cut.mesh[0], mesh.id, `${name}: a seam splits the mesh`);
    assert.equal(cut.mesh[2], mesh.id, `${name}: the mesh it came from is named`);
    assert.equal(cut.table[4], 0, `${name}: every chart is a disk`);
    for (const [faces, stretch] of cut.charts) {
      assert.ok(faces >= 3, `${name}: a chart of ${faces} faces`);
      assert.ok(stretch <= 2, `${name}: a chart stretches ${stretch} times`);
    }
  }
  // a mesh whose charts were flat all along is cut nowhere, and is left as it was
  const flat = holding(box);
  const kept = outcome(flat.engine, flat.mesh, { stretchBudget: 2 });
  assert.equal(kept.mesh[0], flat.mesh.id);
  assert.equal(kept.table[1], 0);
  assert.equal(kept.table[2], 1);
});

test("a tighter budget takes more cuts, and the cuts allowed bound how far it gets", () => {
  // at 1.2 the meshes come within a tenth of the budget or spend all twelve cuts, and each
  // takes at least the cuts the budget of 2 took
  const wide = {};
  for (const [name, spec] of Object.entries(shapes)) wide[name] = outcome(holding(spec).engine, holding(spec).mesh, { stretchBudget: 2 });
  for (const [name, spec] of Object.entries(shapes)) {
    const { engine, mesh } = holding(spec);
    const tight = outcome(engine, mesh, { stretchBudget: 1.2 });
    assert.ok(tight.table[2] < wide[name].table[2], `${name}: ${tight.table[2]} against ${wide[name].table[2]}`);
    assert.ok(tight.table[1] >= wide[name].table[1] && tight.table[1] <= 12, `${name}: ${tight.table[1]} cuts`);
    assert.ok(tight.table[2] <= 1.3 || tight.table[1] === 12, `${name}: ${tight.table[2]} after ${tight.table[1]} cuts`);
  }
  const { engine, mesh } = holding(shapes.sphere);
  // the budget is honoured only as far as the cuts allowed: two bring it part of the way
  const two = outcome(engine, mesh, { stretchBudget: 1.2, maxCuts: 2 });
  assert.equal(two.table[1], 2);
  assert.ok(two.table[2] > 2);
  // a tighter budget still is no worse: at 1.05 the square root of the budget is within a
  // fortieth of 1, so the first region of almost every chart (the ball of the faces
  // stretching past it) is the whole chart and has nothing to cut. That used to end the
  // chart's four attempts at once, and the bent tube stopped at 1.652 with seven cuts to
  // spare, worse than the 1.092 it reads under 1.2; the region is one attempt spent now,
  // and the tube reads 1.035. The torus is the honest case: 1.226 over its budget on the
  // best of its layouts, the twelfth cut having made the charts left to work on worse
  for (const [name, spec] of Object.entries(shapes)) {
    const { engine, mesh } = holding(spec);
    const tightest = outcome(engine, mesh, { stretchBudget: 1.05 });
    assert.ok(tightest.table[2] <= 1.3 || tightest.table[1] === 12, `${name}: ${tightest.table[2]} after ${tightest.table[1]} cuts`);
  }
});

test("a mesh with no seam vertex is opened: a closed one by a disk off it, a tube by a band across it", () => {
  // the closed sphere: without a budget it is what it was, one chart and no map; with no cut
  // allowed it is the same and says so — what a closed chart falls back to is a projection,
  // and a closed surface has none: its uv lies on one point, which the chart table says by a
  // stretch of nothing (the readiness ruler's first clause is what refuses it)
  const engine = create_agent_field(bytes);
  engine.reset(4);
  const sphere = seamlessSphere(engine);
  const plain = engine.unwrap({ meshId: sphere.id, margin: 0.01, iterations: 96 });
  assert.deepEqual([plain.charts, plain.roughCharts, plain.cuts], [1, 1, 0]);
  const held = outcome(engine, sphere, { stretchBudget: 2, maxCuts: 0 });
  assert.deepEqual(held.table.slice(0, 2), [1, 0]);
  assert.equal(held.table[4], 1, "a chart which is not a disk is counted rough");
  assert.equal(held.charts[0][1], 0, "no area in the uv square");
  assert.equal(held.mesh[0], sphere.id);
  // with cuts: a share of it is taken off as a disk, and the rest is a disk too; then it is
  // worked like any other chart, and no chart which is not a disk is left behind
  const cut = outcome(engine, sphere, { stretchBudget: 2 });
  assert.equal(cut.table[4], 0, `every chart is a disk after ${cut.table[1]} cuts`);
  assert.ok(cut.table[1] > 0 && cut.table[1] <= 12, `${cut.table[1]} cuts`);
  assert.equal(cut.table[0], cut.table[1] + 1, "each cut is one more chart");
  assert.notEqual(cut.mesh[0], sphere.id);
  for (const [faces, stretch] of cut.charts) {
    assert.ok(stretch <= 2, `a chart of ${faces} faces stretches ${stretch} times`);
  }
  // the open cylinder is one chart with two boundaries, and one band from a boundary to the
  // other cuts it into two disks: a long one the same (a band grown round a single face
  // wrapped a long tube before it reached its other end, and a ring is not a band)
  for (const [height, rows] of [[1.2, 8], [4.8, 32]]) {
    const tube = seamlessTube(engine, height, rows);
    const band = outcome(engine, tube, { stretchBudget: 1.2 });
    assert.deepEqual(band.table.slice(0, 2), [2, 1], `a tube ${height} high`);
    assert.equal(band.table[4], 0);
    assert.ok(band.table[2] < 1.01, `a tube ${height} high reads ${band.table[2]}`);
    assert.notEqual(band.mesh[0], tube.id);
    assert.deepEqual(outcome(engine, tube, { stretchBudget: 1.2 }).table, band.table);
  }
  // the torus with a handle and no seam: opened too, and every chart within the budget
  const torus = seamlessTorus(engine);
  const opened = outcome(engine, torus, { stretchBudget: 2 });
  assert.equal(opened.table[4], 0, `every chart is a disk after ${opened.table[1]} cuts`);
  assert.ok(opened.table[1] > 0 && opened.table[1] <= 12, `${opened.table[1]} cuts`);
  for (const [faces, stretch] of opened.charts) {
    assert.ok(stretch <= 2, `a chart of ${faces} faces stretches ${stretch} times`);
  }
});

test("the budget path is deterministic", () => {
  for (const [name, spec] of Object.entries(shapes)) {
    const first = holding(spec);
    const second = holding(spec);
    const one = outcome(first.engine, first.mesh, { stretchBudget: 1.5 });
    const other = outcome(second.engine, second.mesh, { stretchBudget: 1.5 });
    assert.equal(sameText(one.mesh, other.mesh), "", name);
    assert.equal(sameText(one.table, other.table), "", name);
    assert.equal(sameText(one.charts, other.charts), "", name);
  }
});

test("a budget or a cut count out of range is refused and leaves the mesh alone", () => {
  const { engine, mesh } = holding(shapes.sphere);
  const manifest = () => engine.installManifest().meshes.find((entry) => entry.id === mesh.id).hashHex;
  const before = manifest();
  for (const config of [{ stretchBudget: -1 }, { stretchBudget: 1001 }, { stretchBudget: 2, maxCuts: -1 }, { stretchBudget: 2, maxCuts: 33 }]) {
    const result = engine.unwrap({ meshId: mesh.id, ...config });
    assert.equal(result.code, -5, JSON.stringify(config));
    assert.ok(result.diagnostics.some((entry) => /stretchBudget|maxCuts/.test(entry.message)), JSON.stringify(config));
  }
  assert.equal(manifest(), before);
  // a budget without a value is the default, and a cut count of nothing asks for the polish only
  assert.equal(engine.unwrap({ meshId: mesh.id, stretchBudget: 2, maxCuts: 0 }).cuts, 0);
});

test("lint's uv ruler holds a chart's stretch to a budget when asked", () => {
  const ruler = (report) => report.readiness.find((entry) => entry.ruler === "uv");
  // a sphere unwrapped with seams is within a budget of 2 and over one of 1
  const cut = holding(shapes.sphere);
  const unwrapped = cut.engine.unwrap({ meshId: cut.mesh.id, margin: 0.01, iterations: 96, stretchBudget: 2 });
  // the mesh it came from leaves the scene: the ruler reads every mesh in it
  cut.engine.delete(cut.engine.observe().entities.find((entity) => entity.meshId === cut.mesh.id).id);
  cut.engine.spawnMesh({ meshId: unwrapped.meshId });
  const within = ruler(cut.engine.lint({ readiness: true, stretchBudget: 2 }));
  assert.equal(within.status, "present");
  assert.match(within.detail, /^no two vertex-connected charts share uv space, and no chart stretches more than the budget 2\.00 \(the worst 1\.\d\d\)$/);
  assert.equal(cut.engine.lint({ readiness: true, stretchBudget: 2 }).findings.some((finding) => finding.code === "AF319"), false);
  const over = cut.engine.lint({ readiness: true, stretchBudget: 1 });
  assert.equal(ruler(over).status, "missing");
  assert.match(ruler(over).detail, /^mesh \d+ has a chart stretched 1\.\d\d times, over the stretch budget 1\.00; run unwrap on it with stretchBudget$/);
  assert.ok(over.findings.some((finding) => finding.code === "AF319" && finding.message.includes("over the stretch budget 1")));
  // with no budget the ruler reads the uv square only, as it did
  const unbudgeted = ruler(cut.engine.lint({ readiness: true }));
  assert.equal(unbudgeted.status, "present");
  assert.match(unbudgeted.detail, /^no two vertex-connected charts share uv space; unwrap or an atlas layout supplies the parameter domain$/);
  // and without readiness a lint warns of no ruler: the rulers are there to be read, the
  // findings are not
  assert.equal(cut.engine.lint().findings.some((finding) => finding.code === "AF319"), false);
  assert.equal(cut.engine.lint({ readiness: true, stretchBudget: 1 }).findings.some((finding) => finding.code === "AF319"), true);
  // a chart over the budget in a mesh never unwrapped under one
  const plain = holding(shapes.sphere);
  plain.engine.unwrap({ meshId: plain.mesh.id, margin: 0.01, iterations: 96, stretchBudget: 2, maxCuts: 0 });
  const polished = ruler(plain.engine.lint({ readiness: true, stretchBudget: 2 }));
  assert.equal(polished.status, "missing");
  assert.match(polished.detail, /has a chart stretched 3\.\d\d times, over the stretch budget 2/);
});

test("the chart table carries each chart's stretch, and so does the schema", () => {
  const { engine, mesh } = holding(shapes.torus);
  const unwrapped = engine.unwrap({ meshId: mesh.id, margin: 0.01, iterations: 96, stretchBudget: 2 });
  const listed = engine.uvCharts({ meshId: unwrapped.meshId });
  assert.equal(listed.charts.length, unwrapped.charts);
  const worst = Math.max(...listed.charts.map((chart) => chart.stretch));
  assert.ok(Math.abs(worst - unwrapped.areaStretch) < 0.001, `${worst} against ${unwrapped.areaStretch}`);
  const unwrap = engine.apiSchema().find((command) => command.name === "unwrap");
  const params = Object.fromEntries(unwrap.params.map((param) => [param.name, param]));
  assert.deepEqual([params.stretchBudget.low, params.stretchBudget.high], [0, 1000]);
  assert.deepEqual([params.maxCuts.low, params.maxCuts.high], [0, 32]);
  assert.match(unwrap.rule, /stretchBudget 0\.\.1000/);
});

test("the agent's lint names the stretch of a chart against a budget", () => {
  const spawn = (...args) => spawnSync(process.execPath, ["scripts/agent/agent.mjs", ...args], { encoding: "utf8" });
  const run = (...args) => {
    const result = spawn(...args);
    assert.equal(result.status, 0, result.stderr);
    return result.stdout;
  };
  const scene = "scripts/agent/scenes/unwrap.mjs";
  // the scene is clean, and its charts are within the budget they were cut to
  const clean = JSON.parse(run("lint", scene, "--readiness", "--stretch-budget", "2", "--json"));
  assert.deepEqual(clean.failures, []);
  assert.equal(clean.lint.readiness.find((entry) => entry.ruler === "uv").status, "present");
  assert.match(run("lint", scene, "--readiness", "--stretch-budget", "2"), /readiness uv: present; no two vertex-connected charts share uv space, and no chart stretches more than the budget 2\.00 \(the worst 1\.\d\d\)/);
  // a budget the scene's charts do not meet is a finding, in the text and in the codes
  const tight = run("lint", scene, "--readiness", "--stretch-budget", "1");
  assert.match(tight, /readiness uv: missing; mesh \d+ has a chart stretched 1\.\d\d times, over the stretch budget 1\.00; run unwrap on it with stretchBudget/);
  // the finding is a warning, which leaves the exit code alone
  const warned = spawn("lint", scene, "--stretch-budget", "1", "--json");
  assert.equal(warned.status, 0, warned.stderr);
  assert.ok(JSON.parse(warned.stdout).lint.findings.some((finding) => finding.code === "AF319" && /over the stretch budget 1\.00/.test(finding.message)));
  // the budget alone asks for the rulers, and the plain lint is the text it was: the rulers
  // are listed, the uv one without a budget, and nothing is a finding
  assert.match(run("lint", scene, "--stretch-budget", "2"), /readiness uv: present; no two vertex-connected charts share uv space, and no chart stretches more than the budget 2\.00/);
  const plain = run("lint", scene);
  assert.match(plain, /readiness uv: present; no two vertex-connected charts share uv space; unwrap or an atlas layout supplies the parameter domain/);
  assert.match(plain, /no errors/);
  // a budget out of range is refused
  const outside = spawn("lint", scene, "--stretch-budget", "1001");
  assert.notEqual(outside.status, 0);
  assert.match(outside.stderr, /--stretch-budget must be a number from 0 to 1000/);
});
