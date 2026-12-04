// What the twelve judges share: reading the evaluated scene as the engine
// reports it, the closed forms of the time tracks, and the list of named checks
// a verdict is made of. A judge only reads (and, where it says so, perturbs a
// run that is over): it never looks at how the model got there, so any correct
// scene passes and a wrong one fails on a check that names what is wrong.

export const TAU = Math.PI * 2;
export const DEG = Math.PI / 180;

// a verdict in the making: every check runs, so the report says all that is wrong
export function collector() {
  const checks = [];
  const check = (name, ok, detail) => {
    checks.push({ name, ok: Boolean(ok), ...(detail === undefined ? {} : { detail }) });
    return Boolean(ok);
  };
  return { checks, check, verdict: () => ({ checks, passed: checks.every((item) => item.ok) }) };
}

export const near = (a, b, tolerance) => Math.abs(a - b) <= tolerance;
export const distance = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
export const round = (value, digits = 3) => Number(value.toFixed(digits));
export const show = (values, digits = 3) => `[${Array.from(values, (value) => round(value, digits)).join(", ")}]`;

const MISSING = "there is no entity labelled";

// sixteen floats, column-major: the columns are the images of the local axes
// with the scale on them (their lengths are the evaluated scale), the last
// column is the world position
export function place(draw) {
  const m = draw.model;
  const column = (index) => [m[index * 4], m[index * 4 + 1], m[index * 4 + 2]];
  const axes = [column(0), column(1), column(2)];
  return { id: draw.id, label: draw.label ?? "", position: [m[12], m[13], m[14]], axes, scale: axes.map((vector) => Math.hypot(...vector)), draw };
}

// the full size of a built-in shape along x, y and z: two units wide, so
// twice the scale
export const widths = (item) => item.scale.map((value) => 2 * value);

// the scene evaluated at a tick: every drawn entity with its world matrix
export function sceneAt(engine, tick) {
  engine.renderAt(tick);
  const plan = engine.renderPlan();
  const places = plan.draws.map(place);
  const labelled = (label) => places.find((item) => item.label === label);
  return { tick, plan, places, labelled };
}

// the install manifest: the authored pose of every alive entity (hidden ones
// too) and the data of the meshes an entity draws
export function manifestOf(engine) {
  const manifest = engine.installManifest();
  return {
    manifest,
    entity: (label) => manifest.entities.find((item) => item.label === label),
    at: (id) => manifest.entities.find((item) => item.id === id),
    mesh: (id) => manifest.meshes.find((item) => item.id === id),
  };
}

// R = Ry * Rx * Rz, the order the engine applies rotation in, then the scale
export function compose(position, rotation = [0, 0, 0], scale = [1, 1, 1]) {
  const [x, y, z] = rotation;
  const cx = Math.cos(x); const sx = Math.sin(x);
  const cy = Math.cos(y); const sy = Math.sin(y);
  const cz = Math.cos(z); const sz = Math.sin(z);
  const ry = [cy, 0, -sy, 0, 1, 0, sy, 0, cy];
  const rx = [1, 0, 0, 0, cx, sx, 0, -sx, cx];
  const rz = [cz, sz, 0, -sz, cz, 0, 0, 0, 1];
  const r = multiply3(multiply3(ry, rx), rz);
  const m = new Array(16).fill(0);
  for (let column = 0; column < 3; column += 1) {
    for (let row = 0; row < 3; row += 1) m[column * 4 + row] = r[column * 3 + row] * scale[column];
  }
  m[12] = position[0]; m[13] = position[1]; m[14] = position[2]; m[15] = 1;
  return m;
}

function multiply3(a, b) {
  const c = new Array(9).fill(0);
  for (let row = 0; row < 3; row += 1) {
    for (let column = 0; column < 3; column += 1) {
      for (let k = 0; k < 3; k += 1) c[column * 3 + row] += a[k * 3 + row] * b[column * 3 + k];
    }
  }
  return c;
}

export function multiply(a, b) {
  const c = new Array(16).fill(0);
  for (let column = 0; column < 4; column += 1) {
    for (let row = 0; row < 4; row += 1) {
      for (let k = 0; k < 4; k += 1) c[column * 4 + row] += a[k * 4 + row] * b[column * 4 + k];
    }
  }
  return c;
}

export function transformPoint(m, p) {
  return [
    m[0] * p[0] + m[4] * p[1] + m[8] * p[2] + m[12],
    m[1] * p[0] + m[5] * p[1] + m[9] * p[2] + m[13],
    m[2] * p[0] + m[6] * p[1] + m[10] * p[2] + m[14],
  ];
}

// the angle of a 3 by 3 rotation, column-major
export function rotationAngle(r) {
  return Math.acos(Math.max(-1, Math.min(1, (r[0] + r[4] + r[8] - 1) / 2)));
}

// the evaluated world matrix of any entity at a tick, hidden or drawn: its
// authored local pose with the tracks that reach it (the highest id wins per
// property, as in the engine), up the chain of its parents
export function evaluatedWorld(engine, scene, record, manifest = manifestOf(engine)) {
  const tracks = engine.sampleTracks(scene.tick).filter((track) => track.target === record.id && !track.relative);
  const won = (property) => tracks.filter((track) => track.property === property).sort((left, right) => left.id - right.id).at(-1)?.value;
  const position = won("position") ?? record.position;
  const rotation = won("rotation") ?? record.rotation;
  const scale = won("scale") ?? record.scale;
  const local = compose([position.x, position.y, position.z], [rotation.x, rotation.y, rotation.z], [scale.x, scale.y, scale.z]);
  const parent = record.parentId ? manifest.at(record.parentId) : undefined;
  return parent ? multiply(evaluatedWorld(engine, scene, parent, manifest), local) : local;
}

// the spring track of the engine, in closed form: a damped second-order step
// response from `from` to `to`, omega in rad/s, zeta the damping ratio
export function spring(from, to, omega, zeta, tick) {
  const t = tick / 60;
  const damped = omega * Math.sqrt(1 - zeta * zeta);
  const envelope = Math.exp(-zeta * omega * t);
  return from.map((value, axis) => to[axis] - (to[axis] - value) * envelope * (Math.cos(damped * t) + (zeta * omega / damped) * Math.sin(damped * t)));
}

// a skinned vertex's four bones and weights as they were set: two packed
// words per vertex, the indices in the first and the weights in the second
function skinOf(mesh, vertex) {
  const indices = mesh.skin[vertex * 2];
  const packed = mesh.skin[vertex * 2 + 1];
  const bones = [0, 1, 2, 3].map((slot) => (indices >>> (slot * 8)) & 255);
  const weights = [0, 1, 2, 3].map((slot) => (packed >>> (slot * 8)) & 255);
  const total = weights.reduce((sum, value) => sum + value, 0);
  return { bones, weights: weights.map((value) => (total ? value / total : 0)) };
}

// the share a vertex gives one bone of the mesh's bone list
export function weightOf(mesh, vertex, bone) {
  const { bones, weights } = skinOf(mesh, vertex);
  return weights.reduce((sum, value, slot) => sum + (bones[slot] === bone ? value : 0), 0);
}

// a vertex moved the way the shader moves it: `vertex` is its index into the
// skin, `bind` its position; the palette rides on the plan, sixteen floats per
// bone slot from the draw's boneBase
export function skinned(plan, draw, mesh, vertex, bind) {
  const { bones, weights } = skinOf(mesh, vertex);
  const out = [0, 0, 0];
  for (let slot = 0; slot < 4; slot += 1) {
    if (!weights[slot]) continue;
    const base = (draw.boneBase + bones[slot]) * 16;
    const m = plan.bones;
    for (let row = 0; row < 3; row += 1) {
      out[row] += weights[slot] * (m[base + row] * bind[0] + m[base + 4 + row] * bind[1] + m[base + 8 + row] * bind[2] + m[base + 12 + row]);
    }
  }
  return out;
}

// the bind positions of a mesh's vertices, eight floats per vertex
export function positions(mesh) {
  const out = [];
  for (let vertex = 0; vertex < mesh.vertexCount; vertex += 1) out.push([mesh.vertices[vertex * 8], mesh.vertices[vertex * 8 + 1], mesh.vertices[vertex * 8 + 2]]);
  return out;
}

export function physics(engine) {
  const raw = engine.checkPhysics();
  return Array.isArray(raw) ? raw : [];
}

// the physics findings while the scene is moved, with the scene put back
// afterwards: colliders are not in any observation, but a dynamic box lifted
// off its support is reported as floating, and that tells one from a shape
// that merely looks solid. Only for a judge, on a run that is over.
export function findingsAfter(engine, moves) {
  const before = engine.observe();
  const lift = moves.map(([id, position]) => ({ method: "move", args: [id, position] }));
  const back = moves.map(([id]) => {
    const entity = before.entities.find((item) => item.id === id);
    return { method: "move", args: [id, [entity.position.x, entity.position.y, entity.position.z]] };
  });
  const result = engine.patchScene({ ops: lift });
  const findings = result.code === 0 ? physics(engine) : [];
  engine.patchScene({ ops: back });
  return findings;
}

// the label a judge expects, or a failed check that says so
export function expect(check, labelled, label) {
  const found = labelled(label);
  check(`label ${label}`, found, found ? undefined : MISSING);
  return found;
}
