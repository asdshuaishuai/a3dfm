// The cost model: its statement is whole, what it reads off a frame is what the frame shows,
// the table frozen in the engine is the fit of the calibration on record, the model meets its
// criterion on that calibration, and every chapter stays inside its recorded budgets
import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { CALIBRATION, calibrationScene } from "../scripts/check/cost_scenes.mjs";
import { BACKENDS, COST_LIKE, COST_TOLERANCE, calibrationLike, fitCostModel, frameErrors, frozenTables, tableLines } from "../scripts/check/cost_fit.mjs";
import { BUDGETS, judgeBudgets, loadCostTools, readBudgets } from "../scripts/check/cost_budget.mjs";

const CALIBRATION_RECORD = new URL("../scripts/check/cost-calibration.json", import.meta.url);
const tools = await loadCostTools();
const statement = tools.runtime.cost_statement();
// the page's final tier as the calibration was taken at it, the probe on a stride of one
const tier = { ssr: true, ao: true, bloom: true, softShadows: true, parallaxOcclusion: true, refraction: true, sceneIndirect: true, antialias: true, ssrDenoise: true, aoBilateral: true, volumeDenoise: true, anisotropy: 16, volumeResolution: 0.5, volumeSteps: 64, sceneIndirectStride: 1 };

// one calibration scene's statement, on a fresh engine at the verification size and its own tier
function statementOf(name) {
  const scene = CALIBRATION.find((item) => item.name === name);
  const engine = tools.runtime.create_agent_field(tools.bytes);
  calibrationScene(engine, name);
  engine.frameSize(768, 480);
  const plan = engine.renderPlan();
  return { cost: tools.runtime.frame_cost(plan, engine.installManifest(), { ...tier, ...(scene.tier ?? {}) }), plan };
}
const running = (cost, backend) => cost[backend].passes.map((pass) => pass.name);
const unit = (cost, backend, name) => cost[backend].units[name];
const near = (value, expected, share, what) => assert.ok(Math.abs(value - expected) <= Math.abs(expected) * share + 1e-6, `${what}: ${value} against ${expected} (${share * 100}%)`);

test("the cost model's statement is whole: every term reads a counted unit and has one coefficient, and every pass leaves a mark on both backends", () => {
  assert.equal(statement.version, 2);
  assert.deepEqual([...new Set(statement.units)], statement.units, "a unit is named once");
  const rows = statement.coefficients.map(([name]) => name);
  assert.deepEqual([...new Set(rows)], rows, "a coefficient is named once");
  assert.equal(rows.length, new Set(rows).size);
  for (const pass of statement.passes) {
    assert.equal(pass.profile.length, BACKENDS.length, pass.name);
    assert.ok(pass.profile.every((mark) => typeof mark === "string" && mark.length > 0), `${pass.name}: its marks`);
    assert.ok(rows.includes(pass.name), `${pass.name}: the pass's own cost`);
    assert.ok(pass.terms.length > 0, `${pass.name}: a pass with no term never runs`);
    for (const [unit, backends] of pass.terms) {
      assert.ok(statement.units.includes(unit), `${pass.name}: ${unit} is not a unit the model counts`);
      assert.ok(backends === 1 || backends === 2 || backends === 3, `${pass.name}: ${unit} names no backend`);
      for (const backend of backends === 3 ? [0, 1] : [backends - 1]) {
        // the term is read on the backends it names, and the pass runs there when it is above zero
        assert.ok(pass.profile[backend], `${pass.name}: no mark on backend ${backend}`);
      }
      assert.ok(rows.includes(`${pass.name}.${unit}`), `${pass.name}.${unit}: no coefficient`);
    }
  }
  // every coefficient belongs to a pass's own cost or to one of its terms
  const named = new Set(statement.passes.flatMap((pass) => [pass.name, ...pass.terms.map(([unit]) => `${pass.name}.${unit}`)]));
  assert.deepEqual(rows.filter((name) => !named.has(name)), []);
  assert.ok(statement.coefficients.every(([, gl, gpu]) => Number.isFinite(gl) && Number.isFinite(gpu) && gl >= 0 && gpu >= 0), "no unit costs less than nothing");
});

test("every calibration scene builds, and its statement says what the scene asks for", () => {
  for (const scene of CALIBRATION) {
    const { cost } = statementOf(scene.name);
    assert.ok(cost.cover.draws >= 1, `${scene.name}: nothing is drawn`);
    for (const backend of BACKENDS) assert.ok(running(cost, backend).includes("opaque"), `${scene.name}: no opaque pass on ${backend}`);
  }
  const bare = statementOf("bare").cost;
  for (const backend of BACKENDS) {
    assert.ok(running(bare, backend).includes("shadow"), backend);
    for (const pass of ["depth", "ao", "volume", "ssrTrace", "lampShadow", "transparent", "composite", "lensDepth", "bloom"]) assert.ok(!running(bare, backend).includes(pass), `${backend}: ${pass} runs on a bare scene`);
    // the page's tier keeps the scene's indirect light: a changed scene draws all six probe faces
    near(unit(bare, backend, "probeFaces"), 6, 0, `${backend}: probe faces`);
    // a wall without maps shades no textured megapixel
    assert.equal(unit(bare, backend, "shadedTextured"), 0);
  }
  // the wall fills the frame from both of its faces, and the depth test refuses the far one:
  // what is shaded is the near face, and what the probe's own views show of it
  const face = 0.36864;
  const probeOf = (cost) => cost.cover.probeScreens;
  // what is shaded is what the depth test leaves (read a place in 64, so to about a third of
  // a percent) and what the probe's own views show: the statement carries both
  const shadedOf = (cost) => cost.cover.seenScreens + probeOf(cost);
  near(bare.cover.seenScreens, face, 0.01, "the cover the depth test leaves");
  near(unit(bare, "webgl2", "shaded"), shadedOf(bare), 1e-5, "the near face of the wall and the probe's own cover");
  near(unit(bare, "webgl2", "rejected"), bare.cover.solidScreens - bare.cover.seenScreens, 1e-5, "the far face of the wall refused");
  // the probe stands where the camera does when the middle of the scene lies inside the wall,
  // and looks along six diagonals: two of its faces look at the wall and it fills them, the
  // far face of it refused at the probe's share; the other four see its edge or nothing
  near(probeOf(bare), 2 * 1.7 * 96 * 96 / 1e6, 0.1, "the probe's cover of one wall");
  // walls in front of the wall, the far ones drawn first: each is shaded whole and then
  // covered by the next; the nearest one drawn first: the rest are refused by its depth
  const far = statementOf("over8far").cost;
  const nearFirst = statementOf("over8near").cost;
  near(far.cover.seenScreens, 8 * face, 0.01, "eight walls shaded whole");
  near(unit(far, "webgl2", "shaded"), shadedOf(far), 1e-5, "them and the probe's own cover");
  near(unit(far, "webgl2", "rejected"), far.cover.solidScreens - far.cover.seenScreens, 1e-5, "the far face of each wall refused");
  near(nearFirst.cover.seenScreens, 2 * face, 0.01, "the nearest wall and the one behind it");
  near(unit(nearFirst, "webgl2", "shaded"), shadedOf(nearFirst), 1e-5, "them and the probe's own cover");
  near(unit(nearFirst, "webgl2", "rejected"), 14 * face, 0.01, "seven walls refused whole");
  // the probe stands in the middle of the stack and each of its faces sees the walls about it
  assert.ok(probeOf(far) > probeOf(bare) * 2, `eight walls fill more of the probe than one: ${probeOf(bare)} and ${probeOf(far)}`);
  // what a caster covers in the shadow map does not depend on the frame: eight walls cover more of it than one
  assert.ok(bare.cover.casterScreens > 0.1 && far.cover.casterScreens > 2 * bare.cover.casterScreens, `the shadow map's cover: ${bare.cover.casterScreens} and ${far.cover.casterScreens}`);
  const unprobed = statementOf("noindirect").cost;
  assert.equal(unit(unprobed, "webgl2", "probeFaces"), 0);
  assert.equal(unprobed.cover.probeScreens, 0);
  near(unit(unprobed, "webgl2", "shaded"), unprobed.cover.seenScreens, 1e-5, "without the scene's indirect light nothing is shaded for the probe");
  // a draw's depth is written over another's only where it is in front: the wall's own far
  // face is refused and overwrites nothing, the walls over the wall overwrite the whole frame
  assert.equal(unit(bare, "webgl2", "overwritten"), 0);
  near(unit(far, "webgl2", "overwritten"), Math.sqrt(0.36864 * 1000), 1e-5, "the side of the overwritten region");
  // on a stride of six a frame of a changed scene draws one face: a sixth of what the six shade
  const strided = statementOf("probe1").cost;
  near(unit(strided, "webgl2", "probeFaces"), 1, 0, "a probe on a stride of six");
  near(probeOf(strided), probeOf(bare) / 6, 1e-5, "a sixth of the probe");
  // a draw through a discard is a class of its own, and is read against the depths like any
  // other draw: its near face is shaded as cutout and not again as textured
  const cutout = statementOf("cutout").cost;
  near(unit(cutout, "webgl2", "shadedCutout"), face + probeOf(cutout), 0.01, "a cutout wall's near face is shaded as cutout");
  assert.equal(unit(cutout, "webgl2", "shadedTextured"), 0, "and not once more as textured");
  near(unit(cutout, "webgl2", "rejected"), face, 0.01, "its far face refused");
  assert.equal(unit(bare, "webgl2", "shadedCutout"), 0);
  // a depth pre-pass is drawn for the occlusion, and what is shaded is the same near face
  const occluded = statementOf("ao").cost;
  for (const backend of BACKENDS) {
    assert.ok(running(occluded, backend).includes("depth") && running(occluded, backend).includes("ao"), backend);
    near(unit(occluded, backend, "shaded"), shadedOf(occluded), 1e-5, `${backend}: one screen of the wall and the probe`);
    near(unit(occluded, backend, "rejected"), face, 0.02, `${backend}: the far face refused`);
    near(unit(occluded, backend, "depthScreens"), 2 * face, 0.02, `${backend}: the pre-pass reads both faces`);
  }
  // the main shader holds a discard, so a pre-pass refuses nothing more: behind one the
  // nearest wall and the wall it covers are shaded as without it
  const prePassed = statementOf("over8nearao").cost;
  near(prePassed.cover.seenScreens, 2 * face, 0.01, "the same two screens behind the pre-pass");
  near(unit(prePassed, "webgl2", "shaded"), shadedOf(prePassed), 1e-5, "them and the probe's own cover");
  near(unit(prePassed, "webgl2", "rejected"), 14 * face, 0.02, "the rest refused");
  // a shading model is a base and not an addition: a toon wall is shaded as toon alone
  const toon = statementOf("toon").cost;
  near(unit(toon, "webgl2", "shaded"), probeOf(toon), 1e-5, "nothing of a toon wall under the lit base");
  near(unit(toon, "webgl2", "shadedToon"), shadedOf(toon), 1e-4, "the toon wall and the probe");
  // a floor of roughness 0.6 is not glossy: nothing is traced for it
  const traced = statementOf("ssr0.1").cost;
  const untraced = statementOf("ssr0.6").cost;
  for (const backend of BACKENDS) {
    for (const pass of ["ssrParams", "ssrTrace", "ssrReplace"]) assert.ok(running(traced, backend).includes(pass) && !running(untraced, backend).includes(pass), `${backend}: ${pass}`);
    near(unit(traced, backend, "ssrTrace"), unit(traced, backend, "ssrParams") * 0.25, 1e-5, `${backend}: the trace at half the frame`);
  }
  near(unit(statementOf("lamp3shadow").cost, "webgpu", "lampShadowMaps"), 3 * 0.262144, 1e-5, "three lamps' shadow maps");
  // a field's march follows the tier's steps and the resolution it is drawn at
  const field = statementOf("volume").cost;
  // the samples a march takes up to the page's sixty-fourth step, dense and empty alike
  const marched = (cost, backend) => unit(cost, backend, "volumeSteps") + unit(cost, backend, "volumeEmpty");
  const fewer = statementOf("volume16").cost;
  const quarter = statementOf("volume-quarter").cost;
  for (const backend of BACKENDS) {
    near(unit(fewer, backend, "volumeSteps") / unit(field, backend, "volumeSteps"), 16 / 64, 1e-5, `${backend}: the steps`);
    near(unit(quarter, backend, "volumeSteps") / unit(field, backend, "volumeSteps"), 0.25, 1e-5, `${backend}: a quarter of the pixels`);
    near(unit(quarter, backend, "volumePixels") / unit(field, backend, "volumePixels"), 0.25, 1e-5, `${backend}: the target's pixels`);
    // the steps past sixty-four are counted apart, dense and empty alike
    const past = statementOf("volume128").cost;
    near(unit(past, backend, "volumeSteps"), unit(field, backend, "volumeSteps"), 1e-5, `${backend}: the first sixty-four steps`);
    near(unit(past, backend, "volumeStepsTail"), marched(field, backend), 1e-5, `${backend}: the sixty-four after them`);
    near(unit(field, backend, "volumeStepsTail"), 0, 0, `${backend}: the page's tiers stop at sixty-four`);
  }
  // a field is marched over the silhouette of its box on screen, the area its faces cover
  // between them: the calibration's box, which the eye stands on the boundary of, is the whole
  // view and not half of it; its samples are the dense ones and
  // the empty ones apart, by the recipe's coverage; and a weather's smooth cloud, which the
  // march skips through, is a unit of its own
  const slab = statementOf("volume-slab").cost;
  const sparse = statementOf("volume-sparse").cost;
  const dense = statementOf("volume-dense").cost;
  const weather = statementOf("volume-lowfreq").cost;
  const small = statementOf("volume-small").cost;
  for (const backend of BACKENDS) {
    near(unit(field, backend, "volumePixels"), 0.36864 * 0.25, 0.02, `${backend}: the box the eye stands on covers the view`);
    near(unit(slab, backend, "volumePixels"), unit(field, backend, "volumePixels") / 2, 0.06, `${backend}: the slab's target, the lower half of the view`);
    assert.ok(unit(small, backend, "volumePixels") < unit(field, backend, "volumePixels") / 3 && unit(small, backend, "volumePixels") > 0, `${backend}: a cloud in a corner of the view`);
    near(marched(sparse, backend), marched(field, backend), 1e-5, `${backend}: the same march over a sparse field`);
    near(unit(sparse, backend, "volumeSteps") / marched(sparse, backend), 0.2, 1e-4, `${backend}: a fifth of its samples are dense`);
    near(marched(dense, backend), marched(field, backend), 1e-5, `${backend}: the same march over a dense field`);
    near(unit(dense, backend, "volumeSteps") / marched(dense, backend), 0.85, 1e-4, `${backend}: most of its samples are dense`);
    assert.equal(unit(weather, backend, "volumeSteps"), 0, `${backend}: a smooth field has no dense and empty samples`);
    assert.equal(unit(weather, backend, "volumeEmpty"), 0, `${backend}: and no empty ones`);
    near(unit(weather, backend, "volumeSmooth"), marched(field, backend), 1e-5, `${backend}: the whole march is the smooth one`);
  }
  // an emitter's field is marched over the silhouette of its box and not over the whole frame
  const mist = statementOf("emitterfield").cost;
  assert.ok(unit(mist, "webgl2", "emitterPixels") > 0.05 && unit(mist, "webgl2", "emitterPixels") < 0.3, `the mist's box on screen: ${unit(mist, "webgl2", "emitterPixels")}`);
  // a mesh of many vertices is metered in vertex passes, over the frame's own pass and the
  // depth and shadow passes and not over the probe's faces; a mesh of few vertices in its
  // triangles; a particle's instance is the particle unit's whole; and a vertex pass costs
  // more in a larger frame (its own unit)
  const planes = statementOf("verts65k").cost;
  const edge = statementOf("verts65kedge").cost;
  const beside = statementOf("verts65kout").cost;
  const beads = statementOf("beads").cost;
  const beadsBeside = statementOf("beadsout").cost;
  for (const backend of BACKENDS) {
    // eight planes of eight thousand and a hundred and ninety vertices: their vertex passes
    // once in the frame's pass, once in the shadow map's, and once more where the backend
    // draws a depth pre-pass
    const passes = Math.round(unit(planes, backend, "vertices") / 65.52);
    assert.ok(passes >= 1 && passes <= 3, `${backend}: the planes are drawn in one to three passes, not ${passes}`);
    near(unit(planes, backend, "vertices"), passes * 65.52, 1e-5, `${backend}: the planes' vertices in every pass but the probe's`);
    near(unit(planes, backend, "shapeTriangles"), unit(bare, backend, "shapeTriangles"), 1e-5, `${backend}: the wall's twelve triangles are a few vertices'`);
    near(unit(edge, backend, "vertices"), unit(planes, backend, "vertices"), 1e-5, `${backend}: the same meshes at the frame's edge`);
    near(unit(beside, backend, "vertices"), unit(bare, backend, "vertices"), 1e-5, `${backend}: a mesh beside the frame is not in the plan`);
    assert.ok(unit(planes, backend, "edge") > 0, `${backend}: the planes' triangles have edges`);
    // a vertex pass in a frame of another size is its own unit: the frame's megapixels
    near(unit(planes, backend, "vertexFrame"), unit(planes, backend, "vertices") * 0.36864, 1e-5, `${backend}: at the whole size`);
    // three hundred and forty orbs of eighty triangles are a particle's instances alone: not
    // an uploaded mesh's vertices, not triangles again, in the frame or beside it, and the
    // probe's faces add nothing
    near(unit(beads, backend, "vertices"), unit(bare, backend, "vertices"), 1e-5, `${backend}: the beads are not metered in vertices`);
    near(unit(beads, backend, "shapeTriangles"), unit(bare, backend, "shapeTriangles"), 1e-5, `${backend}: nor counted again as triangles`);
    near(unit(beads, backend, "particles"), 0.34, 1e-5, `${backend}: three hundred and forty instances`);
    // their triangles are counted where they stand in the frame, and not beside it
    near(unit(beads, backend, "particleTriangles") - unit(bare, backend, "particleTriangles"), passes * 27.2, 1e-5, `${backend}: the orbs' triangles in every pass but the probe's`);
    near(unit(beadsBeside, backend, "particleTriangles"), unit(bare, backend, "particleTriangles"), 1e-5, `${backend}: none beside the frame`);
    near(unit(statementOf("beads6").cost, backend, "vertices"), unit(beads, backend, "vertices"), 1e-5, `${backend}: the probe's faces add nothing`);
    near(unit(beadsBeside, backend, "particles"), unit(beads, backend, "particles"), 1e-5, `${backend}: beside the frame their vertices are still drawn`);
    // the built-in orb itself has six hundred and forty-two vertices: its vertices are the
    // unit's, in every pass but the probe's
    const orbs = statementOf("orbs64").cost;
    near(unit(orbs, backend, "vertices") - unit(bare, backend, "vertices"), passes * 64 * 0.642, 1e-5, `${backend}: sixty-four orbs`);
    near(unit(orbs, backend, "shapeTriangles"), unit(bare, backend, "shapeTriangles"), 1e-5, `${backend}: and none of them a few vertices'`);
    near(unit(statementOf("orbs8big").cost, backend, "vertices") - unit(bare, backend, "vertices"), passes * 8 * 0.642, 1e-5, `${backend}: eight wide ones`);
  }
  // an orb's particles are drawn with the sphere of eighty triangles the renderers give them,
  // not with the orb's own of a thousand and two hundred and eighty: the physics chapter's
  // beads read sixteen times their triangles before the meter knew of it
  near(beads.cover.solidTriangles, 340 * 0.08, 0.001, "the particles' sphere");
  // a transmissive pane is drawn after the opaque batch, and on WebGL2 the far side of what it
  // refracts comes first
  const glass = statementOf("glass").cost;
  assert.ok(unit(glass, "webgl2", "alphaScreens") > 0.3 && unit(glass, "webgpu", "alphaScreens") > 0.3);
  assert.ok(running(glass, "webgl2").includes("transparent") && running(glass, "webgl2").includes("backDepth"));
  assert.ok(running(glass, "webgpu").includes("composite") && !running(glass, "webgpu").includes("transparent"));
  // a thousand and twenty-four particles are a thousand and twenty-four instances
  near(unit(statementOf("particles1024").cost, "webgl2", "particles"), 1.024, 1e-5, "particles in thousands");
  assert.ok(unit(statementOf("draws256").cost, "webgl2", "opaqueDraws") >= 2, "the cubes and the wall are two groups");
  // the energy model and parallax occlusion are read only where the scene asks for them
  assert.ok(unit(statementOf("energy").cost, "webgl2", "shadedEnergy") > 0 && unit(bare, "webgl2", "shadedEnergy") === 0);
  assert.ok(unit(statementOf("height").cost, "webgl2", "shadedParallaxOcclusion") > 0 && unit(statementOf("heightoff").cost, "webgl2", "shadedParallaxOcclusion") === 0);
  // the structure is its own pass on WebGL2 and joins the opaque pass on WebGPU; its probe faces are the larger ones
  const structure = statementOf("structure").cost;
  assert.ok(running(structure, "webgl2").includes("structure") && !running(structure, "webgpu").includes("structure"));
  assert.ok(unit(structure, "webgpu", "structure") > 0 && unit(structure, "webgl2", "shaded") > 6 * 352 * 352 / 1e6);
});

test("the projection measures what a draw covers on screen", () => {
  const engine = tools.runtime.create_agent_field(tools.bytes);
  // a fresh scene of one cube, which the camera on the z axis looks at from six units away
  const covered = (position, scale) => {
    engine.reset(9);
    engine.camera([0, 0, 6], [0, 0, 0]);
    if (position) engine.spawn({ shape: "cube", position, scale, color: 0x808080 });
    engine.frameSize(768, 480);
    const plan = engine.renderPlan();
    return { area: tools.runtime.frame_cost(plan, engine.installManifest(), tier).cover.solidScreens * 1e6, focal: plan.camera.focal };
  };
  const frame = 768 * 480;
  const empty = covered(null);
  // one world unit spans this many pixels, and this share of the frame's normalized width
  const unit = (focal) => focal / 6 * 240;
  const reach = (focal) => focal / 1.6 / 6;
  // the cube's front and back faces fill the same square, two units wide at six from the eye
  const whole = covered([0, 0, 0], [1, 1, 0.05]);
  near(whole.area - empty.area, 2 * (2 * unit(whole.focal)) ** 2, 0.02, "a facing cube");
  // moved to the frame's edge, the share of each face that is still inside is drawn: the
  // near face is cut deeper than the far one, each at its own depth; the cube's four thin
  // sides are left out of the expectation (under a twelfth of it)
  const partly = covered([7, 0, 0], [1, 1, 0.05]);
  const face = (depth) => (2 * unit(partly.focal) * 6 / depth) ** 2;
  const inside = (depth) => (depth / (6 * reach(partly.focal)) - 6) / 2;
  near(partly.area - empty.area, face(5.95) * inside(5.95) + face(6.05) * inside(6.05), 0.06, "a cube part out of the frame");
  // out of the frame, or behind the eye: nothing, however large
  near(covered([12, 0, 0], [1, 1, 0.05]).area - empty.area, 0, 1e-6, "a cube out of the frame");
  near(covered([0, 0, 8], [1, 1, 1]).area - empty.area, 0, 1e-6, "a cube behind the eye");
  // a cube the eye is inside: its faces cover the frame, and no face more than the frame
  const round = covered([0, 0, 5.5], [4, 4, 1]);
  assert.ok(round.area - empty.area >= 0.9 * frame && round.area - empty.area <= 6 * frame, `a cube round the eye: ${round.area - empty.area}`);
});

test("the table frozen in the engine is the fit of the calibration on record", async () => {
  const calibration = JSON.parse(await readFile(CALIBRATION_RECORD, "utf8"));
  assert.equal(calibration.model.version, statement.version, "the record was taken against another version of the model");
  const { table } = fitCostModel(calibration, statement);
  const fitted = new Map(tableLines(statement, table).map(([name, ...costs]) => [name, costs]));
  assert.equal(fitted.size, statement.coefficients.length);
  for (const [name, ...costs] of statement.coefficients) {
    const again = fitted.get(name);
    assert.ok(again, `${name}: the fit does not name it`);
    // the table is frozen at five decimals
    assert.ok(again.every((value, index) => Math.abs(value - costs[index]) <= 1.5e-5 + 1e-3 * Math.abs(value)), `${name}: frozen ${costs}, fitted again ${again}`);
  }
});

test("a record is read against the one before it wherever the two share a scene, and a run the machine did not hold still through is named", async () => {
  const calibration = JSON.parse(await readFile(CALIBRATION_RECORD, "utf8"));
  // the record on file reads like itself
  const alike = calibrationLike(calibration, calibration);
  // the closing lightest frame is read against the opening one of the other record
  assert.ok(alike.length >= 150 && alike.every((reading) => reading.share < (reading.scene === "bare-again" ? COST_LIKE : 1e-9)), `the record against itself: ${alike.length} readings`);
  // another record whose scenes read half again as dear from the second scene on, its
  // lightest frame the same at both ends as the record before it: what one run measured
  // while another session rasterised in software between its opening and its closing
  const restless = structuredClone(calibration);
  const ends = new Set(["bare", "bare-again"]);
  for (const scene of restless.scenes) {
    if (ends.has(scene.name)) continue;
    for (const size of scene.sizes) for (const backend of BACKENDS) size[backend].work *= 1.85;
  }
  const compared = calibrationLike(restless, calibration);
  const far = compared.filter((reading) => reading.share > COST_LIKE);
  const light = calibration.scenes.filter((scene) => ends.has(scene.name)).reduce((sum, scene) => sum + scene.sizes.length, 0);
  assert.equal(far.length, compared.length - light, "every reading but the lightest frame's, at both ends and every size");
  assert.ok(compared.every((reading) => reading.share <= COST_LIKE || Math.abs(reading.share - 0.85) < 1e-9), "a reading is the same as before or half again as dear");
  // a scene the record before it never measured is not compared, and the closing lightest
  // frame is read against the opening one of the record before it
  const before = { ...calibration, scenes: calibration.scenes.filter((scene) => scene.name !== "beads") };
  const fewer = calibrationLike(calibration, before);
  const beads = calibration.scenes.find((scene) => scene.name === "beads")?.sizes.length ?? 0;
  assert.ok(!fewer.some((reading) => reading.scene === "beads") && fewer.length === alike.length - beads, "a scene the record before it never measured is not compared");
  assert.ok(compared.filter((reading) => reading.scene === "bare-again").every((reading) => reading.share < COST_LIKE), "and the closing lightest frame is read against the opening one");
});

test("the model estimates the calibration's frames within a quarter of their measured work, on both backends", async () => {
  const calibration = JSON.parse(await readFile(CALIBRATION_RECORD, "utf8"));
  const errors = frameErrors(calibration, statement, frozenTables(statement));
  for (const backend of BACKENDS) {
    assert.ok(errors[backend].count >= 100, `${backend}: ${errors[backend].count} frames on record`);
    const outside = errors[backend].errors.filter((error) => Math.abs(error.share) > COST_TOLERANCE);
    assert.deepEqual(outside.map((error) => `${error.scene}@${error.scale}: ${error.measured.toFixed(3)} measured, ${error.estimate.toFixed(3)} estimated (${Math.round(error.share * 100)}%)`), [], backend);
  }
});

// every chapter once: the costs are shared by the two tests below, and by nothing else
const budgets = await readBudgets();
const judged = judgeBudgets(tools, budgets);

test("every chapter's frame stays inside its recorded budget by the cost model's estimate, on both backends", async () => {
  const { readings, again } = await judged;
  const ids = readings.map((reading) => reading.id);
  assert.ok(ids.length >= 14, `${ids.length} chapters`);
  assert.equal(budgets.model, statement.version, "the budgets were recorded for another version of the model; record them again");
  assert.deepEqual(ids.filter((id) => !budgets.chapters[id]), [], "a chapter without a budget");
  // the model's lines are one deterministic number, and a chapter is only ever read again for
  // its plan: a frame over its budget fails on the first reading, whatever the second says
  assert.ok(again.every((id) => readings.find((reading) => reading.id === id)?.lines.filter((line) => line.what !== "a new tick's plan").every((line) => line.ok)));
  const over = readings.filter((reading) => !reading.ok && (reading.reason || reading.lines.some((line) => !line.ok && line.what !== "a new tick's plan"))).map((reading) => `${reading.id}: ${reading.reason ?? reading.lines.filter((line) => !line.ok && line.what !== "a new tick's plan").map((line) => `${line.what} ${line.value.toFixed(3)} over ${line.recorded.toFixed(3)}`).join("; ")}`);
  assert.deepEqual(over, []);
});

test("a new tick of every chapter is planned inside its recorded budget, by the measure of a fixed load planned in the same process", async () => {
  const { readings, again } = await judged;
  // the load is the reference scene, planned in a block beside a block of the chapter's own
  // ticks, both cut to one length of about half a millisecond: a plan of the load costs a few
  // hundredths of a millisecond, the measure is the mean of the cleanest quarter of 240 pairs,
  // and the two stand in the same scheduler slices and are preempted alike, so the ratio of a
  // chapter to it holds on a contended machine (read around the chapters instead, it moved by
  // a fifth in three runs; as one cold tick each, by a sixth; with the two blocks of different
  // lengths, by half in a test run's own load). What is left is a moment of the machine's that
  // shows in one pass and not in the next, so a chapter over on its plan alone is read a
  // second time and that reading is the one judged; the plan's own share of the tolerance is a
  // quarter, set when the widest move read was a tenth
  const plans = readings.map((reading) => ({ id: reading.id, line: reading.lines?.find((line) => line.what === "a new tick's plan") })).filter((entry) => entry.line);
  assert.equal(plans.length, readings.length);
  assert.ok(plans.every((entry) => entry.line.value > 0 && Number.isFinite(entry.line.value)));
  // the share is the reading over the record, a ratio, so it needs no load of its own
  assert.deepEqual(plans.filter((entry) => !entry.line.ok).map((entry) => `${entry.id}: ${entry.line.share.toFixed(2)} of its record${again.includes(entry.id) ? ", on a second reading" : ""}`), []);
});
