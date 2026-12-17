// The reference of buildMesh against its builders. The keys of a build depend on
// its kind, so the schema carries one list per kind, the rule text is written
// from that list, and a refused build names the key at fault out of it. These
// tests hold the three to each other and to the code that reads the keys: until
// 2026-12-17 the rule named keys the engine does not read (capsule(height),
// torus(radius, tube), lathe(points), sdf(ops)), a key of another kind was
// ignored without a word, and a refused build came back as a bare -5.
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { bytes } from "./helpers.mjs";

const buildEntry = (engine) => engine.apiSchema().find((entry) => entry.name === "buildMesh");

// the keys each builder reads, out of the code that reads them: every cfg_* or
// required call, every entry of the ripple field table and the one js_get of
// the ripple override, inside the builder's own block of mesh_build_spec
function keysReadByBuilders() {
  const source = readFileSync(new URL("../packages/runtime/mesh_build.mbt", import.meta.url), "utf8");
  const body = source.slice(source.indexOf("fn mesh_build_spec("), source.indexOf("fn sdf_tail("));
  const read = {};
  let kind;
  for (const line of body.split("\n")) {
    const head = line.match(/^    "(\w+)" => \{$/);
    if (head) {
      kind = head[1];
      read[kind] = [];
    } else if (/^    _ => return Err/.test(line)) {
      kind = undefined;
    }
    if (!kind) continue;
    const found = [...line.matchAll(/cfg_(?:fixed|int|flag)\(config, "(\w+)"|required\(config, "(\w+)"|^\s+\("(\w+)", |js_get\(to_js\(config\), "(\w+)"\)/g)];
    for (const match of found) {
      const key = match[1] ?? match[2] ?? match[3] ?? match[4];
      if (!read[kind].includes(key)) read[kind].push(key);
    }
  }
  return read;
}

test("the buildMesh reference names the keys its builders read, each kind its own, and no other", () => {
  const engine = create_agent_field(bytes);
  const entry = buildEntry(engine);
  // the rule's own list, read back out of the text an agent is given
  const span = entry.rule.slice("kinds & params: ".length);
  const listed = [...span.slice(0, span.indexOf(";")).matchAll(/(\w+)\(([^()]*)\)/g)].map(([, kind, keys]) => [kind, keys.split(", ")]);
  assert.deepEqual(listed.map(([kind]) => kind), entry.kinds.map((kind) => kind.name));
  for (const [kind, keys] of listed) {
    assert.deepEqual(keys, entry.kinds.find((item) => item.name === kind).params.map((param) => param.name), kind);
  }
  // the code: a key a builder reads and the reference does not name is a key no
  // agent can find, and a name without a reader is a shape built with its defaults
  const read = keysReadByBuilders();
  assert.deepEqual(Object.keys(read), entry.kinds.map((kind) => kind.name));
  for (const kind of entry.kinds) {
    assert.deepEqual(read[kind.name], kind.params.map((param) => param.name), kind.name);
  }
  // the keys every kind shares are the command's own
  assert.deepEqual(entry.params.map((param) => param.name), ["kind", "uvLayout"]);
});

test("every key of a buildMesh kind is read: another value makes another mesh, without a warning", () => {
  const engine = create_agent_field(bytes);
  engine.reset(13);
  const kinds = buildEntry(engine).kinds;
  // a mesh no other build of this test makes, so that it is not released under the merge
  const box = engine.buildMesh({ kind: "box", width: 1.25 });
  // what a kind needs besides the key under test; these keys are read by the build of the base
  const given = {
    lathe: { profile: [[0.2, 0], [0.6, 0.5], [0.2, 1]], sweep: 4 },
    tube: { path: [[0, 0, 0], [1, 0, 0], [1, 1, 0]] },
    extrude: { polygon: [[-0.5, -0.5], [0.5, -0.5], [0, 0.5]] },
    grid: { heights: [0, 0.2, 0.4, 0.6] },
    merge: { parts: [{ meshId: box.id, position: [0, 0, 0] }] },
    sdf: { bounds: [[-1, -1, -1], [1, 1, 1]], program: [{ op: "sphere", radius: 0.6 }] },
    polyline: { points: [[0, 0, 0], [1, 0, 0], [1, 1, 0]] },
    lines: { points: [[0, 0, 0], [1, 0, 0]] },
  };
  // the heights of a grid follow its columns and rows
  const build = (kind, config) => {
    const spec = { kind, ...given[kind], ...config };
    if (kind === "grid") spec.heights = Array.from({ length: (spec.columns ?? 2) * (spec.rows ?? 2) }, (_, index) => (index % 5) * 0.1);
    return engine.buildMesh(spec);
  };
  // values for a key, none the one it defaults to
  const values = (param) => {
    if (param.list) {
      return [Array.from({ length: 11 }, (_, index) => 0.1 * (index + 1))];
    }
    if (param.choices) return param.choices;
    if (param.low === undefined) return param.whole ? [7, 2] : [0.75, 0.3, 2.1];
    const step = param.whole ? 1 : Math.max(0.001, (param.high - param.low) / 3);
    const low = param.openLow ? param.low + step : param.low;
    const high = param.openHigh ? param.high - step : param.high;
    return [high, low, low + step];
  };
  let checked = 0;
  let expected = 0;
  for (const kind of kinds) {
    const plain = build(kind.name, {});
    assert.equal(plain.code, 0, `${kind.name}: ${plain.diagnostics.map((finding) => finding.message).join("; ")}`);
    assert.deepEqual(plain.diagnostics, [], kind.name);
    const built = [plain.id];
    for (const param of kind.params) {
      if (Object.hasOwn(given[kind.name] ?? {}, param.name)) continue;
      expected += 1;
      let read = false;
      let tried = [];
      for (const value of values(param)) {
        const result = build(kind.name, { [param.name]: value });
        tried.push(`${JSON.stringify(value)} -> ${result.code} ${result.diagnostics.map((finding) => finding.message).join("; ")}`);
        if (result.code !== 0 || result.diagnostics.length > 0) continue;
        built.push(result.id);
        if (result.hashHex !== plain.hashHex) {
          read = true;
          break;
        }
      }
      assert.ok(read, `${kind.name}.${param.name} built the mesh of its defaults; tried ${tried.join(" | ")}`);
      checked += 1;
    }
    for (const id of new Set(built)) assert.equal(engine.releaseMesh(id).code, 0, `release ${id}`);
  }
  assert.equal(checked, expected);
  engine.releaseMesh(box.id);
  // the shared key: an atlas layout is another mesh on the kinds that have one
  for (const kind of ["box", "cylinder"]) {
    const legacy = engine.buildMesh({ kind });
    const atlas = engine.buildMesh({ kind, uvLayout: "atlas" });
    assert.equal(atlas.code, 0);
    assert.notEqual(atlas.hashHex, legacy.hashHex, kind);
  }
});

test("a refused buildMesh names the key at fault, and a key the kind does not read is a warning", () => {
  const engine = create_agent_field(bytes);
  engine.reset(14);
  // the reference's old names: read by no builder, so the mesh is the default one and each is named
  const torus = engine.buildMesh({ kind: "torus", radius: 1, tube: 0.3 });
  assert.equal(torus.code, 0);
  assert.deepEqual(torus.diagnostics.map((finding) => [finding.code, finding.severity, finding.command, finding.param]), [["AF201", "warning", "buildMesh", "radius"], ["AF201", "warning", "buildMesh", "tube"]]);
  assert.equal(torus.hashHex, engine.buildMesh({ kind: "torus" }).hashHex);
  // a key of another kind is not the kind's, and a near miss is pointed at the right one
  const near = engine.buildMesh({ kind: "torus", majorRaduis: 2 });
  assert.match(near.diagnostics[0].message, /unknown key majorRaduis; it is ignored; did you mean majorRadius\?$/);
  const size = engine.buildMesh({ kind: "plane", width: 0 });
  assert.equal(size.code, -5);
  assert.deepEqual(size.diagnostics.map((finding) => [finding.code, finding.param]), [["AF202", "width"]]);
  assert.match(size.diagnostics[0].message, /^width must be above 0 and below 32768; got 0$/);
  assert.match(engine.buildMesh({ kind: "sphere", segments: 2 }).diagnostics[0].message, /^segments must be an integer from 3 to 256; got 2$/);
  // a list that is missing, of the wrong width, or too short
  assert.match(engine.buildMesh({ kind: "lathe" }).diagnostics[0].message, /^profile is missing: it must be a list of 2 to 256 profile points \[radius, y\]$/);
  const narrow = engine.buildMesh({ kind: "tube", path: [[0, 0], [1, 0]] });
  assert.deepEqual([narrow.code, narrow.diagnostics[0].code, narrow.diagnostics[0].param], [-5, "AF202", "path"]);
  assert.match(narrow.diagnostics[0].message, /^path must be a list of 2 to 1024 points \[x, y, z\]; got \[\[0, 0\], \[1, 0\]\]$/);
  assert.match(engine.buildMesh({ kind: "extrude", polygon: [[0, 0], [1, 0]] }).diagnostics[0].message, /^polygon must be a list of 3 to 256 points \[x, y\]; got 2 entries/);
  // the numbers of one key against another's
  const grid = engine.buildMesh({ kind: "grid", columns: 3, rows: 2, heights: [0, 0, 0, 0] });
  assert.deepEqual([grid.code, grid.diagnostics[0].param, grid.diagnostics[0].message], [-5, "heights", "heights holds one number for every vertex of the grid, columns times rows: 3 x 2 is 6; got 4"]);
  const flat = engine.buildMesh({ kind: "sdf", bounds: [[-1, -1, -1], [-1, 1, 1]], program: [{ op: "sphere", radius: 0.5 }] });
  assert.match(flat.diagnostics[0].message, /^bounds is the least corner and the greatest, \[\[x, y, z\], \[x, y, z\]\], and every axis of the second is above the first; on axis 0 the second is -1 against -1$/);
  assert.match(engine.buildMesh({ kind: "cylinder", radiusBottom: 0, radiusTop: 0 }).diagnostics[0].message, /^a cylinder needs a radius: radiusBottom and radiusTop are both 0; one of them above 0 is a cone$/);
  assert.deepEqual([engine.buildMesh({ kind: "ripple", ringWidth: 0 }).code, engine.buildMesh({ kind: "ripple", ringWidth: 0 }).diagnostics[0].param], [-5, "ringWidth"]);
  assert.match(engine.buildMesh({ kind: "ripple", ringWidth: 0 }).diagnostics[0].message, /^ringWidth is a size of the ripple's field and must be above 0; got 0$/);
  assert.match(engine.buildMesh({ kind: "ripple", noiseAmplitude: -0.1 }).diagnostics[0].message, /^noiseAmplitude is a size of the ripple's field and must be 0 or more; got -0.1$/);
  // a flag that is not 0 or 1 is refused and named, where it used to read as on
  assert.match(engine.buildMesh({ kind: "cylinder", caps: 2 }).diagnostics[0].message, /^caps must be an integer from 0 to 1; got 2$/);
  const layout = engine.buildMesh({ kind: "sphere", uvLayout: "atlas" });
  assert.deepEqual([layout.code, layout.diagnostics[0].code, layout.diagnostics[0].param], [-5, "AF202", "uvLayout"]);
  // a kind that does not exist, and a mesh past the budget
  const unknown = engine.buildMesh({ kind: "spheres" });
  assert.equal(unknown.code, -2);
  assert.match(unknown.diagnostics[0].message, /^kind must be one of plane, box, .*; got spheres; did you mean sphere\?$/);
  const fine = engine.buildMesh({ kind: "sphere", segments: 256, rings: 256 });
  assert.equal(fine.code, -3);
  assert.deepEqual([fine.diagnostics[0].code, fine.diagnostics[0].message], ["AF301", "the mesh this spec builds would pass the default asset budget, which holds a mesh of 8192 vertices and 49152 indices: lower the segment or point counts, or declare a larger assetBudget"]);
  // the tools that return what a build returns explain a refusal the same way
  const half = engine.buildMesh({ kind: "box" });
  const cut = engine.subdivide({ meshId: half.id, levels: 1.5 });
  assert.deepEqual([cut.code, cut.diagnostics[0].message], [-5, "levels must be an integer from 1 to 3; got 1.5"]);
  assert.match(engine.strand({ spine: [[0, 0, 0], [0, 1, 0]], sides: 3.5 }).diagnostics[0].message, /^sides must be an integer from 3 to 16; got 3.5$/);
  assert.match(engine.drape({ segmentsX: 2.5 }).diagnostics[0].message, /^segmentsX must be an integer from 2 to 64; got 2.5$/);
  // a build that needs nothing says nothing
  assert.deepEqual(engine.buildMesh({ kind: "lathe", profile: [[0.2, 0], [0.6, 0.5], [0.2, 1]] }).diagnostics, []);
  assert.equal(engine.meshInfo(1).diagnostics.length, 0);
});

test("a refused buildMesh rolls a transaction back quoting the key, and in a batch its finding carries the op", () => {
  const engine = create_agent_field(bytes);
  engine.reset(15);
  assert.throws(() => {
    engine.transact(() => {
      engine.spawn({ shape: "orb" });
      engine.buildMesh({ kind: "plane", width: 0 });
    });
  }, /width must be above 0 and below 32768; got 0/);
  assert.equal(engine.observe().entities.length, 0);
  const batch = engine.applyScene({ ops: [{ method: "buildMesh", args: [{ kind: "torus", radius: 1 }] }] });
  assert.equal(batch.code, 0);
  assert.deepEqual(batch.diagnostics.map((finding) => [finding.code, finding.command, finding.param, finding.op]), [["AF201", "buildMesh", "radius", 0]]);
  const refused = engine.applyScene({ ops: [{ method: "spawn", args: [{ shape: "orb" }] }, { method: "buildMesh", args: [{ kind: "grid", heights: [0, 0, 0] }] }] });
  assert.equal(refused.code, -5);
  assert.equal(refused.failedOp, 1);
  assert.ok(refused.diagnostics.some((finding) => finding.code === "AF202" && finding.param === "heights" && finding.op === 1));
  assert.equal(engine.observe().entities.length, 0);
});

// what a kind needs to be built at its smallest, so that the top of a count fits the budget
const SMALLEST = {
  cylinder: { segments: 3, rows: 1 },
  capsule: { segments: 3 },
  torus: { majorSegments: 3 },
  lathe: { profile: [[0.2, 0], [0.6, 0.5], [0.2, 1]] },
  tube: { path: [[0, 0, 0], [1, 0, 0]] },
  extrude: { polygon: [[-0.5, -0.5], [0.5, -0.5], [0, 0.5]] },
  sdf: { bounds: [[-1, -1, -1], [1, 1, 1]], program: [{ op: "sphere", radius: 0.2 }] },
  petal: { columns: 2, rows: 2 },
  ripple: { segments: 3, rings: 1 },
  // a closed line needs three points
  polyline: { points: [[0, 0, 0], [1, 0, 0], [1, 1, 0]] },
};

test("every bounded key of every buildMesh kind is what its builder accepts, at both ends", () => {
  const engine = create_agent_field(bytes);
  const build = (kindName, param, value) => {
    engine.reset(9);
    const config = { kind: kindName, ...SMALLEST[kindName], [param.name]: value };
    if (kindName === "grid") config.heights = Array.from({ length: (config.columns ?? 2) * (config.rows ?? 2) }, () => 0);
    return engine.buildMesh(config).code;
  };
  // the top of subdivide depends on the path: every segment of a path of three or
  // more points doubles per step, and 1024 points is the most a path may hold
  const relational = new Set(["tube.subdivide"]);
  let probed = 0;
  for (const kind of buildEntry(engine).kinds) {
    for (const param of kind.params) {
      const name = `${kind.name}.${param.name}`;
      if (param.low === undefined || param.list || relational.has(name)) continue;
      const step = param.whole ? 1 : Math.max(0.001, (param.high - param.low) / 2000);
      const upper = param.openHigh ? param.high - step : param.high;
      assert.equal(build(kind.name, param, upper), 0, `${name} rejected ${upper}, the most its range holds`);
      const past = param.openHigh ? param.high : param.high + step;
      assert.ok(build(kind.name, param, past) < 0, `${name} accepted ${past}, past its range`);
      if (param.openLow) {
        assert.ok(build(kind.name, param, param.low) < 0, `${name} accepted ${param.low} at its open lower bound`);
        assert.equal(build(kind.name, param, param.low + step), 0, `${name} rejected ${param.low + step} just above its lower bound`);
      } else {
        assert.equal(build(kind.name, param, param.low), 0, `${name} rejected its minimum ${param.low}`);
        assert.ok(build(kind.name, param, param.low - step) < 0, `${name} accepted ${param.low - step} below its minimum`);
      }
      probed += 1;
    }
  }
  const boundedTotal = buildEntry(engine).kinds.flatMap((kind) => kind.params.filter((param) => param.low !== undefined && !param.list).map((param) => `${kind.name}.${param.name}`)).filter((name) => !relational.has(name)).length;
  assert.equal(probed, boundedTotal, `probed ${probed} of ${boundedTotal} bounded keys`);
  // the reading is 57: every bounded key of the sixteen kinds but tube.subdivide
  assert.ok(probed >= 50, `${probed} keys probed`);
});
