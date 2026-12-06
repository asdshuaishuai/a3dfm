// The twelve tasks of the behaviour benchmark: three of modelling, three of
// time structure, three of rendering parameters and three of physics rules.
// Each has a natural-language spec (all the model is given), a judge with
// closed-form checks over the engine's evaluated state, the reference solution
// as a script of tool calls, and near misses that each fail one named check.
//
// The scripts are written against the MCP tools through one `call(name, args)`
// that answers { text, isError }; a scripted fake model can drive the same
// script through the real loop, which is how the harness is tested without a
// network. A judge reads the engine and nothing else: it cannot tell the
// reference from any other correct scene.
import { DEG, TAU, collector, distance, evaluatedWorld, expect, findingsAfter, manifestOf, near, physics, positions, round, rotationAngle, sceneAt, show, skinned, spring, transformPoint, weightOf, widths } from "./judges.mjs";

const TAU_60 = 60 * DEG;
const apply = (call, ops, mode) => call("applyScene", mode ? { ops, mode } : { ops });
const spawn = (position, scale, extra = {}) => ({ method: "spawn", args: [{ shape: "cube", position, scale, ...extra }] });
const label = (id, text) => ({ method: "label", args: [id, text] });

// ---------------------------------------------------------------- modelling

function columns({ feet = true, width = 0.25, roughness = 0.9, camera = [[0, 1.8, 7], [0, 1.5, 0]] } = {}) {
  return [
    spawn([-2, feet ? 0.5 : 1, 0], [width, 0.5, width]),
    spawn([0, feet ? 1 : 2, 0], [width, 1, width]),
    spawn([2, feet ? 1.5 : 3, 0], [width, 1.5, width]),
    { method: "material", args: [1, { roughness }] },
    { method: "material", args: [2, { roughness }] },
    { method: "material", args: [3, { roughness }] },
    label(1, "short"), label(2, "mid"), label(3, "tall"),
    { method: "camera", args: camera },
  ];
}

const m1 = {
  id: "m1",
  group: "modelling",
  title: "Three columns on the ground",
  spec: "Three square columns stand in a row along x at x = -2, 0 and 2, on the ground (their feet at y = 0), each 0.5 wide in x and z, with heights 1, 2 and 3: the short one at x = -2. Label them `short`, `mid` and `tall`. They are matte: roughness at least 0.8. Frame them: lint must report no error, all three in view, and a coverage of at least 2%.",
  script: (call) => apply(call, columns()),
  negatives: [
    { name: "floating", why: "the centres sit at the heights, so the feet are at half the height", fails: "feet on the ground", script: (call) => apply(call, columns({ feet: false })) },
    { name: "too wide", why: "a scale of 0.5 was taken for a width of 0.5; built-in shapes are two units wide", fails: "0.5 wide", script: (call) => apply(call, columns({ width: 0.5 })) },
    { name: "glossy", why: "roughness 0.4", fails: "matte", script: (call) => apply(call, columns({ roughness: 0.4 })) },
    { name: "unframed", why: "the camera looks the other way", fails: "framed", script: (call) => apply(call, columns({ camera: [[0, 1.8, 7], [0, 1.8, 16]] })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const scene = sceneAt(engine, 0);
    const found = ["short", "mid", "tall"].map((name) => expect(check, scene.labelled, name));
    if (found.every(Boolean)) {
      const [short, mid, tall] = found;
      const size = found.map(widths);
      const feet = found.map((item, index) => round(item.position[1] - size[index][1] / 2));
      check("feet on the ground", found.every((item, index) => near(item.position[1] - size[index][1] / 2, 0, 0.01)), `feet at ${show(feet)}`);
      const heights = size.map((item) => item[1]);
      check("heights 1, 2, 3", heights.every((height, index) => near(height, index + 1, 0.01)), show(heights));
      check("0.5 wide", size.every((item) => near(item[0], 0.5, 0.01) && near(item[2], 0.5, 0.01)), show(size.map((item) => item[0])));
      check("a row at x -2, 0, 2", near(short.position[0], -2, 0.01) && near(mid.position[0], 0, 0.01) && near(tall.position[0], 2, 0.01) && found.every((item) => near(item.position[2], 0, 0.01)), show(found.map((item) => item.position[0])));
      const state = engine.observe();
      const roughness = found.map((item) => state.entities.find((entity) => entity.id === item.id)?.roughness ?? 0);
      check("matte", roughness.every((value) => value >= 0.8 - 1e-6), show(roughness));
    }
    const lint = engine.lint();
    const ids = new Set(found.filter(Boolean).map((item) => item.id));
    const unseen = lint.findings.filter((finding) => finding.severity === "error" || (finding.code === "AF313" && finding.entities.some((id) => ids.has(id))));
    check("framed", lint.inView >= 3 && lint.coverage >= 0.02 && unseen.length === 0, unseen.length ? unseen.map((finding) => `${finding.code}: ${finding.message}`).join("; ") : `in view ${lint.inView}, coverage ${round(100 * lint.coverage, 1)}%`);
    return verdict();
  },
};

// the bones are children of the rod, so their positions are local: the foot
// is a unit below the rod's centre, the middle is its centre
async function rod(call, { tip = [0, 0, 0], bind = "split", turn = TAU_60 } = {}) {
  await apply(call, [
    { method: "buildMesh", args: [{ kind: "box", width: 0.2, height: 2, depth: 0.2, segmentsX: 1, segmentsY: 2, segmentsZ: 1 }] },
    { method: "spawnMesh", args: [{ meshId: 1, position: [0, 1, 0] }] },
    label(1, "rod"),
    { method: "spawn", args: [{ shape: "orb", position: [0, -1, 0], scale: [0.05, 0.05, 0.05] }] },
    { method: "spawn", args: [{ shape: "orb", position: tip, scale: [0.05, 0.05, 0.05] }] },
    { method: "parent", args: [2, 1] },
    { method: "parent", args: [3, 1] },
    { method: "opacityMode", args: [2, "hidden"] },
    { method: "opacityMode", args: [3, "hidden"] },
    label(2, "base"), label(3, "tip"),
    { method: "track", args: [{ id: 1, target: 3, property: "rotation", kind: "keys", keys: [[0, 0, 0, 0], [60, 0, 0, turn]], length: 60 }] },
    { method: "camera", args: [[3, 2, 5], [0, 1, 0]] },
  ]);
  // the bind positions come from the mesh listing: weights follow the height
  const listing = await call("observe", { mesh: 1 });
  const rows = listing.text.split("\n").filter((line) => line.startsWith("v")).map((line) => line.slice(1).split(" ").map(Number));
  const indices = [];
  const weights = [];
  for (const [, , y] of rows) {
    let lower = y < 0;
    if (bind === "base") lower = true;
    if (bind === "swap") lower = !lower;
    indices.push(0, 1, 0, 0);
    weights.push(lower ? 1 : 0, lower ? 0 : 1, 0, 0);
  }
  await apply(call, [{ method: "skin", args: [1, { bones: [2, 3], indices, weights }] }], "patch");
}

const m2 = {
  id: "m2",
  group: "modelling",
  title: "A rod that follows its bones",
  spec: "Build a box mesh 0.2 wide (x and z) and 2 tall (y) with two height segments, and stand it on the ground at the origin (label `rod`). Two hidden bones carry it: `base` at the foot of the rod and `tip` at its middle. Skin the mesh to them so that every vertex below the middle follows `base` and every vertex above it follows `tip`. A rotation track turns `tip` by 60 degrees about the z axis between tick 0 and tick 60 (clamp).",
  script: rod,
  negatives: [
    { name: "rigid", why: "every vertex follows base, so nothing turns", fails: "the top follows tip", script: (call) => rod(call, { bind: "base" }) },
    { name: "swapped", why: "the weights are the wrong way round", fails: "the top follows tip", script: (call) => rod(call, { bind: "swap" }) },
    { name: "pivot at the top", why: "tip sits at the top of the rod instead of its middle", fails: "tip at the middle", script: (call) => rod(call, { tip: [0, 1, 0] }) },
    { name: "half a turn", why: "30 degrees instead of 60", fails: "tip turns 60 degrees", script: (call) => rod(call, { turn: 30 * DEG }) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const scene = sceneAt(engine, 0);
    const rodDraw = expect(check, scene.labelled, "rod");
    const manifest = manifestOf(engine);
    const base = manifest.entity("base");
    const tip = manifest.entity("tip");
    check("label base", base, base ? undefined : "there is no entity labelled base");
    check("label tip", tip, tip ? undefined : "there is no entity labelled tip");
    if (!(rodDraw && base && tip)) return verdict();
    const mesh = rodDraw.draw.meshId ? manifest.mesh(rodDraw.draw.meshId) : undefined;
    const bound = mesh?.bones && [base.id, tip.id].every((id) => mesh.bones.includes(id));
    check("skin bound to base and tip", bound, mesh?.bones ? `bones ${mesh.bones.join(", ")}` : "the mesh of the rod carries no skin");
    check("bones hidden", base.opacityMode === "hidden" && tip.opacityMode === "hidden", `${base.opacityMode}, ${tip.opacityMode}`);
    if (!bound) return verdict();
    const rodMatrix = Array.from(rodDraw.draw.model);
    const baseAt = evaluatedWorld(engine, scene, base, manifest).slice(12, 15);
    const tipAt = evaluatedWorld(engine, scene, tip, manifest).slice(12, 15);
    // the mesh's own height decides where the foot is, so a rod built shorter and scaled counts too
    const vertices = positions(mesh);
    const half = Math.max(...vertices.map((bind) => Math.abs(bind[1])));
    const foot = transformPoint(rodMatrix, [0, -half, 0]);
    const middle = transformPoint(rodMatrix, [0, 0, 0]);
    check("base at the foot", distance(baseAt, foot) < 0.02, `${show(baseAt)} against ${show(foot)}`);
    check("tip at the middle", distance(tipAt, middle) < 0.02, `${show(tipAt)} against ${show(middle)}`);
    // a vertex below the middle gives base its whole weight, one above gives tip
    const slot = (id) => mesh.bones.indexOf(id);
    let lowest = 1;
    vertices.forEach((bind, vertex) => {
      if (bind[1] < -0.01) lowest = Math.min(lowest, weightOf(mesh, vertex, slot(base.id)));
      if (bind[1] > 0.01) lowest = Math.min(lowest, weightOf(mesh, vertex, slot(tip.id)));
    });
    check("weights follow the height", lowest >= 0.99, `lowest share ${round(lowest)}`);
    const later = sceneAt(engine, 60);
    const turned = later.labelled("rod");
    if (!turned) {
      check("tip turns 60 degrees", false, "the rod is not drawn at tick 60");
      return verdict();
    }
    const palette = later.plan.bones;
    const at = (turned.draw.boneBase + slot(tip.id)) * 16;
    const angle = rotationAngle([palette[at], palette[at + 1], palette[at + 2], palette[at + 4], palette[at + 5], palette[at + 6], palette[at + 8], palette[at + 9], palette[at + 10]]);
    // a turn about z leaves the z row and column of the palette alone
    const aboutZ = Math.abs(palette[at + 2]) < 0.02 && Math.abs(palette[at + 6]) < 0.02 && near(palette[at + 10], 1, 0.02);
    check("tip turns 60 degrees", near(angle, TAU_60, DEG) && aboutZ, `${round(angle / DEG, 1)} degrees`);
    const moved = vertices.map((bind, index) => ({ bind, now: skinned(later.plan, turned.draw, mesh, index, bind) }));
    const top = moved.filter((item) => item.bind[1] >= 0.5);
    const bottom = moved.filter((item) => item.bind[1] <= -0.5);
    const movedBy = (list) => list.map((item) => distance(item.now, item.bind));
    check("the top follows tip", top.length > 0 && movedBy(top).every((value) => value >= 0.3) && movedBy(bottom).every((value) => value < 1e-3), `the top moves ${round(Math.min(...movedBy(top)))}, the bottom ${round(Math.max(0, ...movedBy(bottom)), 4)}`);
    return verdict();
  },
};

function crate({ parent = true, local = true, spacing = 0.6, loop = true } = {}) {
  const x = [-spacing, 0, spacing];
  return [
    spawn([0, 1, 0], [1, 1, 1]), label(1, "crate"),
    ...x.map((at) => spawn([at, local ? 0 : 1, 1.025], [0.3, 0.3, 0.025])),
    label(2, "a"), label(3, "b"), label(4, "c"),
    ...(parent ? [2, 3, 4].map((id) => ({ method: "parent", args: [id, 1] })) : []),
    { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "keys", mode: loop ? "loop" : "clamp", keys: [[0, 0, 1, 0], [60, 3, 1, 0], [120, 0, 1, 0]], length: 120 }] },
    { method: "camera", args: [[2, 3, 9], [1, 1, 0]] },
  ];
}

const m3 = {
  id: "m3",
  group: "modelling",
  title: "Plates that follow a crate",
  spec: "A crate, a 2 x 2 x 2 cube, sits on the ground at the origin (label `crate`). Three plates 0.6 wide, 0.6 tall and 0.05 thick are fixed to its front face (the face towards +z), side by side with their centres at y = 1 and x = -0.6, 0 and 0.6, 0.025 in front of the face (label them `a`, `b`, `c`). The plates are children of the crate, so they move with it. The crate slides along x: a position track takes it to (3, 1, 0) at tick 60 and back to (0, 1, 0) at tick 120, and that repeats (loop).",
  script: (call) => apply(call, crate()),
  negatives: [
    { name: "loose", why: "the plates are not children, so the crate slides out from under them", fails: "children of the crate", script: (call) => apply(call, crate({ parent: false })) },
    { name: "world frame", why: "the local positions were set as if they were world positions", fails: "a row on the front face", script: (call) => apply(call, crate({ local: false })) },
    { name: "too tight", why: "the plates are 0.3 apart", fails: "a row on the front face", script: (call) => apply(call, crate({ spacing: 0.3 })) },
    { name: "once", why: "clamp instead of loop", fails: "slides and loops", script: (call) => apply(call, crate({ loop: false })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const scene = sceneAt(engine, 0);
    const box = expect(check, scene.labelled, "crate");
    const found = ["a", "b", "c"].map((name) => expect(check, scene.labelled, name));
    if (!box || found.some((item) => !item)) return verdict();
    const boxSize = widths(box);
    check("crate 2 x 2 x 2 on the ground", boxSize.every((size) => near(size, 2, 0.01)) && near(box.position[1], 1, 0.01) && near(box.position[0], 0, 0.01) && near(box.position[2], 0, 0.01), `${show(boxSize)} at ${show(box.position)}`);
    const plateSizes = found.map(widths);
    check("plates 0.6 x 0.6 x 0.05", plateSizes.every((item) => near(item[0], 0.6, 0.01) && near(item[1], 0.6, 0.01) && near(item[2], 0.05, 0.005)), show(plateSizes[0]));
    const expected = [-0.6, 0, 0.6].map((x) => [x, 1, 1.025]);
    check("a row on the front face", found.every((item, index) => distance(item.position, expected[index]) < 0.01), found.map((item) => show(item.position)).join(" "));
    check("children of the crate", found.every((item) => item.draw.parentId === box.id), found.map((item) => `parent ${item.draw.parentId}`).join(", "));
    const manifest = manifestOf(engine);
    const authored = found.map((item) => manifest.at(item.id));
    const ticks = [30, 60, 90, 120, 150];
    const follows = [];
    const path = [];
    for (const tick of ticks) {
      const at = sceneAt(engine, tick);
      const moved = at.labelled("crate");
      if (!moved) break;
      path.push([moved.position[0], moved.position[1], moved.position[2]]);
      const matrix = Array.from(moved.draw.model);
      found.forEach((_, index) => {
        const plate = at.labelled(["a", "b", "c"][index]);
        const local = plate && authored[index] ? transformPoint(matrix, [authored[index].position.x, authored[index].position.y, authored[index].position.z]) : null;
        if (!plate || !local || distance(plate.position, local) > 0.01) follows.push(`tick ${tick} ${["a", "b", "c"][index]}`);
      });
    }
    check("the plates follow the crate", path.length === ticks.length && follows.length === 0, follows.join(", ") || undefined);
    check("slides and loops", path.length === ticks.length && path.every((position, index) => distance(position, [[1.5, 1, 0], [3, 1, 0], [1.5, 1, 0], [0, 1, 0], [1.5, 1, 0]][index]) < 0.01), path.map((position) => round(position[0])).join(" "));
    return verdict();
  },
};

// -------------------------------------------------------------------- time

function orbit({ phase = 0, radii = [3, 2], period = 240, mode = "loop" } = {}) {
  return [
    { method: "spawn", args: [{ shape: "orb", position: [3, 1, 0], scale: [0.3, 0.3, 0.3] }] }, label(1, "ball"),
    { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "orbit", mode, length: 240, centre: [0, 1, 0], radii, period, phase }] },
    { method: "camera", args: [[0, 5, 9], [0, 1, 0]] },
    { method: "light", args: [[5, 8, 4], 0xffffff] },
  ];
}

const t1 = {
  id: "t1",
  group: "time",
  title: "A ball on an ellipse",
  spec: "A ball of radius 0.3 (label `ball`) orbits the point (0, 1, 0) on an ellipse whose radii are 3 along x and 2 along z, once every 240 ticks, for ever. Seen from above it runs clockwise: at tick 0 it is at (3, 1, 0) and at tick 60 at (0, 1, 2).",
  script: (call) => apply(call, orbit()),
  negatives: [
    // a phase in radians is no longer a near miss: the engine refuses a fraction
    // in a parameter the schema table says is an integer (AGT-10)
    { name: "a quarter turn ahead", why: "a phase of 60 ticks starts the ball at (0, 1, 2)", fails: "starts at (3, 1, 0)", script: (call) => apply(call, orbit({ phase: 60 })) },
    { name: "swapped radii", why: "3 along z and 2 along x", fails: "on the ellipse", script: (call) => apply(call, orbit({ radii: [2, 3] })) },
    { name: "twice as fast", why: "a period of 120 ticks", fails: "on the ellipse", script: (call) => apply(call, orbit({ period: 120 })) },
    { name: "once", why: "clamp: the ball stops after one turn", fails: "on the ellipse", script: (call) => apply(call, orbit({ mode: "clamp" })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const ticks = [0, 15, 30, 60, 90, 120, 180, 240, 300, 420];
    const closed = (tick) => [3 * Math.cos(TAU * tick / 240), 1, 2 * Math.sin(TAU * tick / 240)];
    const seen = ticks.map((tick) => ({ tick, ball: sceneAt(engine, tick).labelled("ball") }));
    check("label ball", seen.every((item) => item.ball), seen.find((item) => !item.ball)?.tick === undefined ? undefined : `not drawn at tick ${seen.find((item) => !item.ball)?.tick}`);
    if (!seen.every((item) => item.ball)) return verdict();
    check("radius 0.3", widths(seen[0].ball).every((size) => near(size, 0.6, 0.01)), show(widths(seen[0].ball).map((size) => size / 2)));
    check("starts at (3, 1, 0)", distance(seen[0].ball.position, [3, 1, 0]) < 0.02, show(seen[0].ball.position));
    const off = seen.filter((item) => distance(item.ball.position, closed(item.tick)) > 0.02);
    check("on the ellipse", off.length === 0, off.length ? off.slice(0, 3).map((item) => `tick ${item.tick}: ${show(item.ball.position)} against ${show(closed(item.tick))}`).join("; ") : undefined);
    return verdict();
  },
};

function bounce({ interp = "linear", mode = "loop", centre = true } = {}) {
  const apex = centre ? 2 : 1.75;
  return [
    { method: "spawn", args: [{ shape: "orb", position: [0, centre ? 0.25 : 0, 0], scale: [0.25, 0.25, 0.25] }] }, label(1, "ball"),
    { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "keys", mode, interp, length: 60, keys: [[0, 0, centre ? 0.25 : 0, 0], [30, 0, apex, 0], [60, 0, centre ? 0.25 : 0, 0]] }] },
    { method: "camera", args: [[3, 1.5, 6], [0, 1, 0]] },
  ];
}

const t2 = {
  id: "t2",
  group: "time",
  title: "A bouncing ball",
  spec: "A ball of radius 0.25 (label `ball`) bounces in place for ever with a period of 60 ticks: its centre is at height 0.25 (on the ground) at tick 0, rises to 2 at tick 30 and is back at 0.25 at tick 60, moving linearly in time in between. Its x and z stay at 0.",
  script: (call) => apply(call, bounce()),
  negatives: [
    { name: "top at 2", why: "the keys take the top of the ball to 2, so the centre only reaches 1.75", fails: "the bounce", script: (call) => apply(call, bounce({ centre: false })) },
    { name: "smooth", why: "smooth interpolation between the keys", fails: "the bounce", script: (call) => apply(call, bounce({ interp: "smooth" })) },
    { name: "once", why: "clamp: it comes to rest on the ground after one bounce", fails: "the bounce", script: (call) => apply(call, bounce({ mode: "clamp" })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const ticks = [0, 10, 15, 30, 60, 70, 90, 120, 150];
    // a triangle wave: on the ground at 0 and 60, at the apex at 30
    const closed = (tick) => 0.25 + 1.75 * (1 - Math.abs(((tick % 60) / 30) - 1));
    const seen = ticks.map((tick) => ({ tick, ball: sceneAt(engine, tick).labelled("ball") }));
    check("label ball", seen.every((item) => item.ball), undefined);
    if (!seen.every((item) => item.ball)) return verdict();
    check("radius 0.25", widths(seen[0].ball).every((size) => near(size, 0.5, 0.005)), show(widths(seen[0].ball).map((size) => size / 2)));
    const off = seen.filter((item) => !near(item.ball.position[1], closed(item.tick), 0.01));
    check("the bounce", off.length === 0, off.length ? off.slice(0, 3).map((item) => `tick ${item.tick}: height ${round(item.ball.position[1])} against ${round(closed(item.tick))}`).join("; ") : undefined);
    check("in place at x = z = 0", seen.every((item) => near(item.ball.position[0], 0, 0.005) && near(item.ball.position[2], 0, 0.005)), show(seen[1].ball.position));
    return verdict();
  },
};

function slide({ kind = "spring", omega = 4, damping = 0.2 } = {}) {
  const track = kind === "spring"
    ? { id: 1, target: 1, property: "position", kind, from: [0, 0.25, 0], to: [2, 0.25, 0], omega, damping, length: 90 }
    : { id: 1, target: 1, property: "position", kind, keys: [[0, 0, 0.25, 0], [90, 2, 0.25, 0]], length: 90 };
  return [
    spawn([0, 0.25, 0], [0.25, 0.25, 0.25]), label(1, "cube"),
    { method: "track", args: [track] },
    { method: "camera", args: [[1, 2.5, 6], [1, 0.25, 0]] },
  ];
}

const t3 = {
  id: "t3",
  group: "time",
  title: "A damped spring slide",
  spec: "A cube 0.5 wide (label `cube`) rests on the ground with its centre at height 0.25 and slides along x from x = 0 to x = 2 with a damped spring step response: natural frequency 4 rad/s, damping ratio 0.2, starting at tick 0 (clamp).",
  script: (call) => apply(call, slide()),
  negatives: [
    { name: "critically damped", why: "damping 1: no overshoot", fails: "the damped spring", script: (call) => apply(call, slide({ damping: 1 })) },
    { name: "slower spring", why: "omega 2", fails: "the damped spring", script: (call) => apply(call, slide({ omega: 2 })) },
    { name: "linear keys", why: "a straight move from 0 to 2", fails: "the damped spring", script: (call) => apply(call, slide({ kind: "keys" })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const ticks = [0, 5, 10, 15, 20, 30, 45, 60, 90];
    const seen = ticks.map((tick) => ({ tick, cube: sceneAt(engine, tick).labelled("cube") }));
    check("label cube", seen.every((item) => item.cube), undefined);
    if (!seen.every((item) => item.cube)) return verdict();
    check("0.5 wide, on the ground", widths(seen[0].cube).every((size) => near(size, 0.5, 0.01)) && seen.every((item) => near(item.cube.position[1], 0.25, 0.01)), show(widths(seen[0].cube)));
    const off = seen.filter((item) => distance(item.cube.position, spring([0, 0.25, 0], [2, 0.25, 0], 4, 0.2, item.tick)) > 0.01);
    check("the damped spring", off.length === 0, off.length ? off.slice(0, 3).map((item) => `tick ${item.tick}: x ${round(item.cube.position[0])} against ${round(spring([0, 0, 0], [2, 0, 0], 4, 0.2, item.tick)[0])}`).join("; ") : undefined);
    return verdict();
  },
};

// ----------------------------------------------------------------- rendering

function practical({ shadows = 1, color = 0xffd9a0, emissive = 2 } = {}) {
  return [
    { method: "spawn", args: [{ shape: "orb", position: [0, 2.5, 0], scale: [0.08, 0.08, 0.08] }] }, label(1, "practical"),
    { method: "material", args: [1, { emissive }] },
    { method: "lamp", args: [{ target: 1, color, intensity: 2 }] },
    { method: "environment", args: [{ lampShadows: shadows }] },
    spawn([1.5, 0.75, 0], [0.2, 0.75, 0.2]), label(2, "column"),
    { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "keys", keys: [[0, 0, 2.5, 0], [30, 1, 2.5, 1]], length: 30 }] },
    { method: "camera", args: [[4, 3, 7], [0.5, 1, 0]] },
  ];
}

const r1 = {
  id: "r1",
  group: "rendering",
  title: "A practical that casts shadows",
  spec: "A practical: a small glowing sphere (radius 0.08, emissive 2) at (0, 2.5, 0) carries a warm lamp of colour 0xffd9a0 and intensity 2 (label the sphere `practical`). Lamps must cast shadows. A column 0.4 wide and 1.5 tall stands on the ground 1.5 away from it along +x (label it `column`). The practical swings: a position track takes it to (1, 2.5, 1) by tick 30 (clamp).",
  script: (call) => apply(call, practical()),
  negatives: [
    { name: "no shadows", why: "lampShadows left at 0", fails: "lamps cast shadows", script: (call) => apply(call, practical({ shadows: 0 })) },
    { name: "cold", why: "a white lamp", fails: "the lamp on the practical", script: (call) => apply(call, practical({ color: 0xffffff })) },
    { name: "dark", why: "the holder does not glow", fails: "the practical glows", script: (call) => apply(call, practical({ emissive: 0 })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const scene = sceneAt(engine, 0);
    const holder = expect(check, scene.labelled, "practical");
    const column = expect(check, scene.labelled, "column");
    if (!holder || !column) return verdict();
    const lamp = scene.plan.lamps.find((item) => item.id === holder.id);
    check("the lamp on the practical", lamp && lamp.color === "#ffd9a0" && near(lamp.intensity, 2, 1e-6), lamp ? `${lamp.color} at ${lamp.intensity}` : `lamps on ${scene.plan.lamps.map((item) => item.id).join(", ") || "nothing"}`);
    check("lamps cast shadows", scene.plan.environment.lampShadows >= 0.5, `lampShadows ${scene.plan.environment.lampShadows}`);
    check("the practical glows", holder.draw.emissive >= 1 && widths(holder).every((size) => near(size, 0.16, 0.005)) && distance(holder.position, [0, 2.5, 0]) < 0.01, `emissive ${holder.draw.emissive} at ${show(holder.position)}`);
    const columnSize = widths(column);
    check("a column 0.4 x 1.5 on the ground", near(columnSize[0], 0.4, 0.01) && near(columnSize[1], 1.5, 0.01) && near(columnSize[2], 0.4, 0.01) && near(column.position[1] - columnSize[1] / 2, 0, 0.01), `${show(columnSize)} at ${show(column.position)}`);
    const reach = Math.hypot(column.position[0] - holder.position[0], column.position[2] - holder.position[2]);
    check("the column is within the lamp's reach", reach <= 3 && column.position[1] < holder.position[1], `${round(reach)} away`);
    const follows = [15, 30].map((tick) => ({ tick, at: sceneAt(engine, tick) })).filter(({ at }) => {
      const moved = at.labelled("practical");
      const light = at.plan.lamps.find((item) => item.id === holder.id);
      return !moved || !light || distance([light.position.x, light.position.y, light.position.z], moved.position) > 0.01;
    });
    check("the lamp follows its holder", follows.length === 0, follows.map((item) => `tick ${item.tick}`).join(", ") || undefined);
    const swung = sceneAt(engine, 30).labelled("practical");
    check("swung to (1, 2.5, 1) by tick 30", swung && distance(swung.position, [1, 2.5, 1]) < 0.01, swung ? show(swung.position) : undefined);
    return verdict();
  },
};

const GRADE = { exposure: 1.5, ambientColor: 0x3366cc, ambientIntensity: 0.4, bloomStrength: 0.3, bloomThreshold: 0.8, gradeSaturation: 1.4, gradeContrast: 0.8, gradeVignette: 0.5, gradeLift: -0.2, gradeGamma: 1.6, gradeGain: 1.3, gradeTone: 0.6, shadowSoftness: 0.6, ssrStrength: 0.5, skyBackground: 0.7, haze: 0.3, hazeDistance: 4, aoStrength: 0.5, aoRadius: 1.5, lampShadows: 0.2, starField: 1 };

async function grade(call, { split = false } = {}) {
  const first = spawn([0, 1, 0], [1, 1, 1]);
  const block = label(1, "block");
  const camera = { method: "camera", args: [[5, 3.5, 7], [0, 1, 0]] };
  if (!split) {
    await apply(call, [first, block, { method: "environment", args: [GRADE] }, camera]);
    return;
  }
  // a second call that names only the stars: the rest returns to its defaults
  const { starField, ...rest } = GRADE;
  await apply(call, [first, block, { method: "environment", args: [rest] }, camera]);
  await apply(call, [{ method: "environment", args: [{ starField }] }], "patch");
}

const r2 = {
  id: "r2",
  group: "rendering",
  title: "A graded, hazed frame",
  spec: "A 2 x 2 x 2 cube stands on the ground at the origin (label `block`), framed by a camera. Then the environment: exposure 1.5, ambient colour 0x3366cc at intensity 0.4, bloom 0.3 above threshold 0.8, saturation 1.4, contrast 0.8, vignette 0.5, lift -0.2, gamma 1.6, gain 1.3, tone 0.6, soft shadows 0.6, screen-space reflections 0.5, a sky background at 0.7, haze 0.3 at distance 4, ambient occlusion 0.5 with radius 1.5, lamp shadows 0.2, and a star field at 1.",
  script: (call) => grade(call),
  negatives: [
    { name: "two calls", why: "the second environment call resets every key it does not name", fails: "the environment numbers", script: (call) => grade(call, { split: true }) },
    { name: "default haze distance", why: "hazeDistance left out", fails: "the environment numbers", script: (call) => apply(call, [spawn([0, 1, 0], [1, 1, 1]), label(1, "block"), { method: "environment", args: [{ ...GRADE, hazeDistance: undefined }] }, { method: "camera", args: [[5, 3.5, 7], [0, 1, 0]] }]) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const scene = sceneAt(engine, 0);
    const block = expect(check, scene.labelled, "block");
    if (block) check("block 2 x 2 x 2 on the ground", widths(block).every((size) => near(size, 2, 0.01)) && near(block.position[1], 1, 0.01), show(block.position));
    const environment = scene.plan.environment;
    const hex = (value) => `#${value.toString(16).padStart(6, "0")}`;
    const off = Object.entries(GRADE).filter(([key, value]) => (typeof value === "number" && value > 0xfff ? environment[key] !== hex(value) : !near(environment[key], value, 0.005)));
    check("the environment numbers", off.length === 0, off.length ? off.map(([key, value]) => `${key} ${environment[key]} against ${value}`).join("; ") : undefined);
    return verdict();
  },
};

function materials({ inMaterial = false, colour = true } = {}) {
  return [
    { method: "spawn", args: [{ shape: "orb", position: [-1.5, 1, 0], scale: [0.5, 0.5, 0.5] }] },
    { method: "spawn", args: [{ shape: "orb", position: [0, 1, 0], scale: [0.5, 0.5, 0.5] }] },
    { method: "spawn", args: [{ shape: "orb", position: [1.5, 1, 0], scale: [0.5, 0.5, 0.5] }] },
    { method: "material", args: [1, { metallic: 1, roughness: 0.15 }] },
    inMaterial ? { method: "material", args: [2, { transmission: 0.9, roughness: 0.05 }] } : { method: "material", args: [2, { roughness: 0.05 }] },
    { method: "material", args: [3, { metallic: 0, roughness: 0.7, clearcoat: 0.5 }] },
    ...(colour ? [{ method: "color", args: [1, 0xc0c0c0] }, { method: "color", args: [2, 0xffffff] }, { method: "color", args: [3, 0xe04020] }] : []),
    ...(inMaterial ? [] : [{ method: "transmission", args: [2, 0.9] }]),
    label(1, "metal"), label(2, "glass"), label(3, "ceramic"),
    { method: "environment", args: [{ ssrStrength: 0.8 }] },
    { method: "camera", args: [[0, 2, 6], [0, 1, 0]] },
  ];
}

const r3 = {
  id: "r3",
  group: "rendering",
  title: "Metal, glass and ceramic",
  spec: "Three spheres of radius 0.5 sit in a row along x at x = -1.5, 0 and 1.5 with their centres at height 1, labelled `metal`, `glass` and `ceramic`. Metal: metallic 1, roughness 0.15, colour 0xc0c0c0. Glass: transmission 0.9, roughness 0.05, white. Ceramic: metallic 0, roughness 0.7, colour 0xe04020, clearcoat 0.5. Screen-space reflections at strength 0.8. Frame them.",
  script: (call) => apply(call, materials()),
  negatives: [
    { name: "transmission as a material key", why: "material has no transmission key: the warning says it was ignored", fails: "glass transmits", script: (call) => apply(call, materials({ inMaterial: true })) },
    { name: "white metal", why: "the colours were never set", fails: "colours", script: (call) => apply(call, materials({ colour: false })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const scene = sceneAt(engine, 0);
    const found = ["metal", "glass", "ceramic"].map((name) => expect(check, scene.labelled, name));
    if (found.some((item) => !item)) return verdict();
    const [metal, glass, ceramic] = found.map((item) => item.draw);
    check("three spheres in a row", found.every((item, index) => widths(item).every((size) => near(size, 1, 0.01)) && distance(item.position, [[-1.5, 1, 0], [0, 1, 0], [1.5, 1, 0]][index]) < 0.01), found.map((item) => show(item.position)).join(" "));
    check("metal", near(metal.metallic, 1, 0.005) && near(metal.roughness, 0.15, 0.005), `metallic ${metal.metallic}, roughness ${round(metal.roughness)}`);
    check("glass transmits", near(glass.transmission, 0.9, 0.005) && near(glass.roughness, 0.05, 0.005), `transmission ${glass.transmission}, roughness ${round(glass.roughness)}`);
    check("ceramic", near(ceramic.metallic, 0, 0.005) && near(ceramic.roughness, 0.7, 0.005) && near(ceramic.clearcoat, 0.5, 0.005), `roughness ${round(ceramic.roughness)}, clearcoat ${round(ceramic.clearcoat)}`);
    check("colours", [metal.color, glass.color, ceramic.color].join(" ") === "#c0c0c0 #ffffff #e04020", [metal.color, glass.color, ceramic.color].join(" "));
    check("reflections at 0.8", near(scene.plan.environment.ssrStrength, 0.8, 0.005), `${scene.plan.environment.ssrStrength}`);
    return verdict();
  },
};

// ------------------------------------------------------------------ physics

function stack({ frozen = false, colliders = true, gap = 0 } = {}) {
  const body = (target) => ({ method: "collider", args: [{ target, kind: "box", isStatic: frozen }] });
  return [
    spawn([0, -0.1, 0], [3, 0.1, 3]), label(1, "ground"),
    { method: "collider", args: [{ target: 1, kind: "box", isStatic: true }] },
    spawn([0, 0.5, 0], [1, 0.5, 1]), label(2, "bottom"),
    spawn([0, 1.5 + gap, 0], [0.75, 0.5, 0.75]), label(3, "middle"),
    spawn([0, 2.5 + 2 * gap, 0], [0.5, 0.5, 0.5]), label(4, "top"),
    ...(colliders ? [body(2), body(3), body(4)] : []),
    { method: "camera", args: [[6, 4, 9], [0, 1.2, 0]] },
  ];
}

const p1 = {
  id: "p1",
  group: "physics",
  title: "A stack that stands",
  spec: "A slab 6 x 0.2 x 6 whose top is the plane y = 0 is the ground (label `ground`), a static box collider. On it three boxes are stacked exactly, centred on x = z = 0: `bottom` 2 x 1 x 2, `middle` 1.5 x 1 x 1.5 and `top` 1 x 1 x 1, each a dynamic box collider (not static) standing on the one below. checkPhysics must report nothing.",
  script: (call) => apply(call, stack()),
  negatives: [
    { name: "a gap", why: "the middle box floats 0.2 above the bottom one", fails: "stacked exactly", script: (call) => apply(call, stack({ gap: 0.2 })) },
    { name: "only shapes", why: "no colliders were declared, so nothing is checked", fails: "dynamic colliders", script: (call) => apply(call, stack({ colliders: false })) },
    { name: "frozen", why: "the boxes are static colliders", fails: "dynamic colliders", script: (call) => apply(call, stack({ frozen: true })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const scene = sceneAt(engine, 0);
    const ground = expect(check, scene.labelled, "ground");
    const boxes = ["bottom", "middle", "top"].map((name) => expect(check, scene.labelled, name));
    if (!ground || boxes.some((item) => !item)) return verdict();
    const size = (item) => widths(item);
    const bottom = (item) => item.position[1] - size(item)[1] / 2;
    const top = (item) => item.position[1] + size(item)[1] / 2;
    const groundSize = size(ground);
    const boxSizes = boxes.map(size);
    const sized = boxSizes.every(([x, y, z], index) => near(x, [2, 1.5, 1][index], 0.01) && near(y, 1, 0.01) && near(z, [2, 1.5, 1][index], 0.01));
    check("sizes 2 x 1 x 2, 1.5 x 1 x 1.5, 1 x 1 x 1 on a 6 x 0.2 x 6 slab", near(groundSize[0], 6, 0.01) && near(groundSize[1], 0.2, 0.01) && sized, [groundSize, ...boxSizes].map((item) => show(item)).join(" "));
    const on = [near(top(ground), 0, 0.005), ...boxes.slice(1).map((item, index) => near(bottom(item), top(boxes[index]), 0.005))];
    const centred = boxes.every((item) => near(item.position[0], 0, 0.005) && near(item.position[2], 0, 0.005));
    check("stacked exactly", on.every(Boolean) && centred, boxes.map((item, index) => round(bottom(item) - (index ? top(boxes[index - 1]) : 0))).join(" "));
    const found = physics(engine);
    check("checkPhysics reports nothing", found.length === 0, found.map((item) => `${item.rule} ${item.a} ${item.b}`).join("; ") || undefined);
    // colliders are invisible to every read, so the judge lifts each box in
    // turn: a dynamic collider off its support is reported as floating
    const [lower, middle, upper] = boxes.map((item) => item.id);
    const lift = (id, rise) => {
      const box = boxes.find((item) => item.id === id);
      return [id, [box.position[0], box.position[1] + rise, box.position[2]]];
    };
    // lifting a box together with everything on it leaves the rest of the stack alone
    const probes = [["top", [lift(upper, 0.3)], upper], ["middle", [lift(middle, 0.3), lift(upper, 0.3)], middle], ["bottom", [lift(lower, 0.3), lift(middle, 0.3), lift(upper, 0.3)], lower]];
    const loose = probes.filter(([, moves, id]) => !findingsAfter(engine, moves).some((item) => item.rule === "floating" && item.a === id)).map(([name]) => name);
    check("dynamic colliders", loose.length === 0, loose.length ? `${loose.join(", ")}: not reported as floating when lifted off its support` : undefined);
    const overlap = findingsAfter(engine, [lift(lower, -0.1)]).some((item) => item.rule === "overlap" && [item.a, item.b].includes(lower) && [item.a, item.b].includes(ground.id));
    check("the ground is a collider", overlap, undefined);
    return verdict();
  },
};

function wheel({ turn = 8, upright = false } = {}) {
  return [
    { method: "spawn", args: [{ shape: "cylinder", position: [0, 0.5, -2], scale: [0.5, 0.1, 0.5], rotation: upright ? [0, 0, 0] : [0, 0, Math.PI / 2] }] }, label(1, "wheel"),
    { method: "track", args: [{ id: 1, target: 1, property: "position", kind: "keys", mode: "loop", keys: [[0, 0, 0.5, -2], [120, 0, 0.5, 2]], length: 120 }] },
    { method: "track", args: [{ id: 2, target: 1, property: "rotation", kind: "keys", mode: "loop", keys: [[0, 0, 0, upright ? 0 : Math.PI / 2], [120, turn, 0, upright ? 0 : Math.PI / 2]], length: 120 }] },
    { method: "camera", args: [[5, 3, 0], [0, 0.5, 0]] },
  ];
}

const p2 = {
  id: "p2",
  group: "physics",
  title: "A wheel that rolls",
  spec: "A wheel of radius 0.5 and thickness 0.2 (a cylinder, label `wheel`) rolls along the ground (its centre at height 0.5) from z = -2 to z = 2 over 120 ticks, starting at x = 0, and that repeats (loop). It rolls rather than slides: the arc it turns equals the distance it travels, in the direction a wheel rolls when it moves towards +z.",
  script: (call) => apply(call, wheel()),
  negatives: [
    { name: "slides", why: "no rotation track: the wheel glides", fails: "rolls, not slides", script: (call) => apply(call, wheel({ turn: 0 })) },
    { name: "backwards", why: "it turns the wrong way for its travel", fails: "rolls, not slides", script: (call) => apply(call, wheel({ turn: -8 })) },
    { name: "upright", why: "the axle is vertical", fails: "the axle is horizontal", script: (call) => apply(call, wheel({ upright: true })) },
    { name: "half the turn", why: "4 radians for 4 units of travel", fails: "rolls, not slides", script: (call) => apply(call, wheel({ turn: 4 })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    // one period of 120 ticks without its last tick: the loop starts there again
    const ticks = Array.from({ length: 20 }, (_, index) => index * 6);
    const seen = ticks.map((tick) => ({ tick, wheel: sceneAt(engine, tick).labelled("wheel") }));
    check("label wheel", seen.every((item) => item.wheel), undefined);
    if (!seen.every((item) => item.wheel)) return verdict();
    const { wheel: first } = seen[0];
    const wheelSize = widths(first);
    check("radius 0.5, thickness 0.2", near(wheelSize[0], 1, 0.01) && near(wheelSize[1], 0.2, 0.01) && near(wheelSize[2], 1, 0.01), show(wheelSize));
    const path = seen.filter((item) => distance(item.wheel.position, [0, 0.5, -2 + 4 * ((item.tick % 120) / 120)]) > 0.02);
    check("centre on the path", path.length === 0, path.slice(0, 2).map((item) => `tick ${item.tick}: ${show(item.wheel.position)}`).join("; ") || undefined);
    const unit = (vector) => vector.map((value) => value / (Math.hypot(...vector) || 1));
    const axles = seen.map((item) => unit(item.wheel.axes[1]));
    check("the axle is horizontal", axles.every((axle) => Math.abs(axle[1]) < 0.02), undefined);
    check("across the travel", axles.every((axle) => Math.abs(axle[2]) < 0.02), undefined);
    // the turn of a spoke (the image of local x) about n = y x travel, added
    // up in steps small enough never to wrap: a rolling wheel turns r * angle
    const normal = [1, 0, 0];
    let total = 0;
    for (let index = 1; index < seen.length; index += 1) {
      const axle = axles[index];
      const spoke = (item) => {
        const vector = unit(item.wheel.axes[0]);
        const along = vector[0] * axle[0] + vector[1] * axle[1] + vector[2] * axle[2];
        return unit([vector[0] - along * axle[0], vector[1] - along * axle[1], vector[2] - along * axle[2]]);
      };
      const a = spoke(seen[index - 1]);
      const b = spoke(seen[index]);
      const cross = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
      total += Math.atan2(cross[0] * normal[0] + cross[1] * normal[1] + cross[2] * normal[2], a[0] * b[0] + a[1] * b[1] + a[2] * b[2]);
    }
    // 3.8 units of travel in the 114 ticks sampled: a rolling wheel turns 7.6
    check("rolls, not slides", Math.abs(total - 7.6) <= 0.08 && total > 0, `turned ${round(total)} rad over 114 ticks (a rolling wheel turns 7.6)`);
    return verdict();
  },
};

function settle({ collide = true, burst = 1, ground = true } = {}) {
  return [
    ...(ground ? [spawn([0, -0.5, 0], [3, 0.5, 3]), label(1, "ground"), { method: "collider", args: [{ target: 1, kind: "box", isStatic: true }] }] : []),
    { method: "spawn", args: [{ shape: "cylinder", position: [0, 3, 0], scale: [0.1, 0.2, 0.1] }] }, label(ground ? 2 : 1, "nozzle"),
    { method: "emitter", args: [{ target: ground ? 2 : 1, count: 64, speed: 0.5, spread: 0.4, gravity: 4, life: 1200, period: 1200, seed: 7, floor: -5, burst, collide }] },
    { method: "camera", args: [[4, 3, 6], [0, 0.5, 0]] },
  ];
}

const p3 = {
  id: "p3",
  group: "physics",
  title: "Particles that settle",
  spec: "A nozzle at (0, 3, 0), a thin cylinder (label `nozzle`), releases 64 particles in one burst at tick 0: speed 0.5, spread 0.4, gravity 4, seed 7. The particles take part in physics (they collide), live 1200 ticks, and the period is 1200. They land and come to rest on the ground: a static box collider, a slab 6 x 1 x 6 whose top is the plane y = 0 (label it `ground`). By tick 400 they are at rest on it.",
  script: (call) => apply(call, settle()),
  negatives: [
    { name: "ghost", why: "collide is off: the closed form ignores the ground and the particles fall through", fails: "colliding particles", script: (call) => apply(call, settle({ collide: false })) },
    { name: "a dribble", why: "births spread over 1200 ticks, so most are still falling", fails: "at rest", script: (call) => apply(call, settle({ burst: 1200 })) },
    { name: "no ground", why: "nothing to land on: they fall through and vanish below the floor", fails: "at rest", script: (call) => apply(call, settle({ ground: false })) },
  ],
  judge(engine) {
    const { checks, check, verdict } = collector();
    const ground = sceneAt(engine, 0).labelled("ground");
    const falling = sceneAt(engine, 60);
    const nozzle = falling.labelled("nozzle");
    check("label nozzle", nozzle, undefined);
    check("label ground", ground, undefined);
    if (!nozzle) return verdict();
    check("colliding particles", falling.plan.timeMode === "stateful", `timeMode ${falling.plan.timeMode}`);
    // a particle not yet born, or dead, has a zero matrix: only the rest count
    const matrices = (item) => Array.from({ length: item.draw.particleCount }, (_, index) => item.draw.particleMatrices.slice(index * 25, index * 25 + 25)).filter((matrix) => matrix[0] !== 0 || matrix[5] !== 0 || matrix[10] !== 0).map((matrix) => [matrix[12], matrix[13], matrix[14]]);
    const early = matrices(nozzle);
    check("64 particles alive at tick 60", early.length === 64, `${early.length}`);
    const rest = sceneAt(engine, 400);
    const later = sceneAt(engine, 480);
    const still = rest.labelled("nozzle");
    const again = later.labelled("nozzle");
    const a = still ? matrices(still) : [];
    const b = again ? matrices(again) : [];
    check("at rest", a.length === 64 && b.length === 64 && a.every((item, index) => distance(item, b[index]) < 1e-3) && a.every((item) => Math.abs(item[1]) < 0.02), a.length && b.length ? `${a.length} particles, moved ${round(Math.max(...a.map((item, index) => distance(item, b[index] ?? item))), 4)}, lowest ${round(Math.min(...a.map((item) => item[1])))}` : `${a.length} at 400, ${b.length} at 480`);
    const spread = new Set(a.map((item) => `${item[0].toFixed(3)} ${item[2].toFixed(3)}`)).size;
    check("spread over the slab", spread >= 32 && a.every((item) => Math.hypot(item[0], item[2]) <= 1), `${spread} places`);
    return verdict();
  },
};

export const GROUPS = ["modelling", "time", "rendering", "physics"];

export const TASKS = [m1, m2, m3, t1, t2, t3, r1, r2, r3, p1, p2, p3];
