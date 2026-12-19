// The cost model's fit, from a calibration the check tool wrote: `gpu.mjs cost --calibrate
// --json <file>` measures every scene of cost_scenes.mjs on both backends with its passes and
// records what the model counts for it (the units `runtime.frame_cost` reads off the plan).
// This reads that file and solves, for each backend and each pass, what a unit costs: the
// least squares over the scenes and sizes the pass runs in, with the pass's own cost as the
// constant term.
//
// usage: node scripts/check/cost_fit.mjs <calibration.json> [--rows] [--table] [--frame-weight 5]
//   --rows          every scene and size with the model's estimate against the measured frame
//   --table         the coefficient table in the form cost.mbt freezes it in
//   --frame-weight  what a frame's reading counts for against a pass's (default 5)
//   --ridge         how firmly units the rows vary together are held apart (default 1e-4)
//   --pass-weight   what the profiler's reading of a pass counts for, WebGL2 then WebGPU
//                   (default 0.5,0; 0,0 fits the frames alone)
//   --allow-drift   fit a calibration whose machine did not hold still, and say so
//   --like <file>   a record taken before on the same machine: every scene and size the two
//                   share must read within a fifth of it (the lightest frame at the two ends
//                   of a run does not see a user of the GPU that came and went between them)
// exit codes: 0 the fit is within the model's criterion on the calibration itself and the
// machine held still while it was measured, 1 one of the two is not so, 2 the file cannot
// be read

import { readFile } from "node:fs/promises";
import { pathToFileURL } from "node:url";

export const BACKENDS = ["webgl2", "webgpu"];

// the model's criterion: an estimate within this share of the measurement
export const COST_TOLERANCE = 0.25;

// how far the lightest frame may move between the opening and the closing of a calibration:
// no fit holds over a run that crossed a change of the machine's state
export const COST_DRIFT = 0.15;

// how far a scene and size may read from the same one in a record taken before on the same
// machine, and the share of the shared readings that may sit outside it
export const COST_LIKE = 0.2;
export const COST_UNLIKE = 0.02;

// the statement the calibration was taken against, or the build's when the file has none
export async function loadStatement(calibration, root = new URL("../../", import.meta.url)) {
  if (calibration?.model) return calibration.model;
  const runtime = await import(pathToFileURL(new URL("_build/js/release/build/packages/runtime/runtime.js", root).pathname).href);
  return runtime.cost_statement();
}

// a frame's passes by the name the profiler leaves, summed where a name comes more than once
export function measuredPasses(frame) {
  const sums = new Map();
  for (const pass of frame?.passes ?? []) sums.set(pass.name, (sums.get(pass.name) ?? 0) + pass.ms);
  return sums;
}

// A frame's work, the quantity the model estimates: what a frame costs while the GPU is kept
// busy, which is what its pixels, triangles and steps explain. On WebGL2 it is the time of a
// frame in a run of frames closed by one readback. On WebGPU it is the profiler's frame less
// what an empty one costs to submit and hear back from, for the profiler's runs carry no
// per-frame completion callback and so pipeline, while a frame submitted alone pays a round
// trip and an idle GPU's low clocks that are no work of its own. A record without the reading
// falls back to the frame alone, and on WebGPU to the passes' sum
export function frameWork(size, backend) {
  const frame = size[backend];
  if (Number.isFinite(frame.work)) return frame.work;
  if (backend === "webgl2") return frame.median;
  return Math.max(0, [...measuredPasses(frame).values()].reduce((sum, ms) => sum + ms, 0));
}

// One least-squares solve over the free columns of normal equations, by Gauss with partial
// pivoting, the columns first scaled to unit length. A column that never varies decides
// nothing, and one a linear combination of the others decides nothing new: both are given back
// as `dependent`, to be held at zero while the rest are solved again
function solveFree(normal, target, free, ridge) {
  const width = normal.length;
  const kept = [];
  for (const column of free) if (normal[column][column] > 0) kept.push(column);
  if (kept.length < free.length) return { dependent: free.find((column) => !(normal[column][column] > 0)) };
  const scale = kept.map((column) => Math.sqrt(normal[column][column]));
  const size = kept.length;
  if (size === 0) return { solution: new Float64Array(width) };
  const scaled = Array.from({ length: size }, () => new Float64Array(size));
  const moved = new Float64Array(size);
  for (let row = 0; row < size; row += 1) {
    moved[row] = target[kept[row]] / scale[row];
    for (let column = 0; column < size; column += 1) scaled[row][column] = normal[kept[row]][kept[column]] / (scale[row] * scale[column]);
    // a ridge in the scaled columns: two that the rows always vary together are then split
    // evenly instead of arbitrarily, and one that never varies alone stays near its prior
    scaled[row][row] += ridge;
  }
  for (let pivot = 0; pivot < size; pivot += 1) {
    let best = pivot;
    for (let row = pivot + 1; row < size; row += 1) if (Math.abs(scaled[row][pivot]) > Math.abs(scaled[best][pivot])) best = row;
    if (Math.abs(scaled[best][pivot]) < 1e-9) return { dependent: kept[pivot] };
    [scaled[pivot], scaled[best]] = [scaled[best], scaled[pivot]];
    [moved[pivot], moved[best]] = [moved[best], moved[pivot]];
    for (let row = pivot + 1; row < size; row += 1) {
      const factor = scaled[row][pivot] / scaled[pivot][pivot];
      if (factor === 0) continue;
      for (let column = pivot; column < size; column += 1) scaled[row][column] -= factor * scaled[pivot][column];
      moved[row] -= factor * moved[pivot];
    }
  }
  // the solve is in the scaled columns; each comes back to its own unit at the end
  const scaledSolution = new Float64Array(size);
  for (let row = size - 1; row >= 0; row -= 1) {
    let sum = moved[row];
    for (let column = row + 1; column < size; column += 1) sum -= scaled[row][column] * scaledSolution[column];
    scaledSolution[row] = sum / scaled[row][row];
  }
  const solution = new Float64Array(width);
  kept.forEach((column, position) => { solution[column] = scaledSolution[position] / scale[position]; });
  return { solution };
}

// Least squares through the normal equations over rows of `{ x, y }`, built once for every
// column. A unit that never varies, or that the rows always vary with others in the same
// proportions, costs nothing here: it is held at zero and the rest solved again. With
// `nonNegative` a column that comes out below zero is held at zero too, until none does:
// nothing a frame asks for can cost less than nothing
export function solveLeastSquares(rows, { nonNegative = false, ridge = 1e-4 } = {}) {
  const width = rows[0].x.length;
  const normal = Array.from({ length: width }, () => new Float64Array(width));
  const target = new Float64Array(width);
  for (const { x, y } of rows) {
    for (let column = 0; column < width; column += 1) {
      const value = x[column];
      if (value === 0) continue;
      target[column] += value * y;
      for (let other = 0; other < width; other += 1) normal[column][other] += value * x[other];
    }
  }
  let free = Array.from({ length: width }, (_, column) => column);
  const held = [];
  for (;;) {
    const outcome = solveFree(normal, target, free, ridge);
    if (outcome.dependent !== undefined) {
      held.push(outcome.dependent);
      free = free.filter((column) => column !== outcome.dependent);
    } else if (nonNegative) {
      const below = outcome.solution.findIndex((value) => value < -1e-12);
      if (below < 0) {
        for (let column = 0; column < width; column += 1) outcome.solution[column] = Math.max(0, outcome.solution[column]);
        outcome.held = held;
        return outcome;
      }
      held.push(below);
      free = free.filter((column) => column !== below);
    } else {
      outcome.held = held;
      return outcome;
    }
  }
}

// the model's passes of one frame as the fit reads them: name, the units with their values
export function modelPasses(size, backend) {
  return (size.cost?.[backend]?.passes ?? []).map((pass) => {
    const terms = [];
    for (let at = 0; at + 1 < pass.terms.length; at += 2) terms.push([pass.terms[at], pass.terms[at + 1]]);
    return { name: pass.name, terms };
  });
}

// What every unit costs, per backend: { webgl2: Map<name, ms>, webgpu: Map<name, ms> }, and
// per pass how well the result fits the frames it runs in.
//
// The frames decide and the profiler only shares them out. A frame's work is the one reading
// that is taken without a sync inside the frame, so every frame is an equation on its own,
// weighted `frameWeight`; what the profiler read for each pass of that frame is an equation
// on that pass alone, at `passWeights` (WebGL2's marks half: every mark waits for the GPU,
// which makes a profiled frame slower than the frame; WebGPU's none: its prefix differences
// on an integrated GPU are noise of the size of the passes). Where neither decides (a unit
// two scenes always vary together), WebGL2's table, times the ratio of the two backends'
// frames, is what WebGPU's is held to at weight one. Nothing a frame asks for can cost less
// than nothing
export function fitCostModel(calibration, statement, { frameWeight = 5, ridge = 1e-4, passWeights = { webgl2: 0.5, webgpu: 0 } } = {}) {
  const marks = new Map(statement.passes.map((pass) => [pass.name, pass.profile]));
  const names = tableNames(statement);
  const slot = new Map(names.map((name, index) => [name, index]));
  const table = {};
  const reports = {};
  for (const backend of BACKENDS) {
    const index = BACKENDS.indexOf(backend);
    const rows = [];
    for (const scene of calibration.scenes) {
      for (const size of scene.sizes) {
        if (size.error || !size.cost || !size[backend]) continue;
        const mine = modelPasses(size, backend);
        const measured = passReadings(size, backend, statement);
        // the frame: every pass's terms in their own place
        const x = new Float64Array(names.length);
        for (const pass of mine) {
          x[slot.get(pass.name)] = 1;
          for (const [unit, value] of pass.terms) x[slot.get(`${pass.name}.${unit}`)] = value;
        }
        rows.push({ kind: "frame", scene: scene.name, scale: size.scale, x, y: frameWork(size, backend), weight: frameWeight });
        for (const pass of mine) {
          const read = measured.get(pass.name);
          if (read === undefined || !(passWeights[backend] > 0)) continue;
          const own = new Float64Array(names.length);
          own[slot.get(pass.name)] = 1;
          for (const [unit, value] of pass.terms) own[slot.get(`${pass.name}.${unit}`)] = value;
          rows.push({ kind: "pass", name: pass.name, scene: scene.name, scale: size.scale, x: own, y: read, weight: passWeights[backend] ?? 0 });
        }
      }
    }
    // the other backend's table, times the ratio of the frames, where this one's readings
    // leave a unit undecided
    let scale = 1;
    if (backend !== BACKENDS[0]) {
      const first = table[BACKENDS[0]];
      const ratios = rows.filter((row) => row.kind === "frame").map((row) => row.y / Math.max(1e-6, row.x.reduce((sum, value, column) => sum + value * (first.get(names[column]) ?? 0), 0)));
      scale = ratios.sort((a, b) => a - b)[Math.floor(ratios.length / 2)] ?? 1;
      for (const name of names) {
        const own = new Float64Array(names.length);
        own[slot.get(name)] = 1;
        rows.push({ kind: "prior", name, x: own, y: scale * (first.get(name) ?? 0), weight: 1 });
      }
    }
    const weighted = rows.map((row) => ({ x: [...row.x].map((value) => value * row.weight), y: row.y * row.weight }));
    const { solution, held } = solveLeastSquares(weighted, { nonNegative: true, ridge });
    const coefficients = new Map();
    const report = [];
    {
      names.forEach((name, column) => coefficients.set(name, solution[column]));
      for (const pass of statement.passes) {
        const equations = rows.filter((row) => row.kind === "pass" && row.name === pass.name);
        if (equations.length === 0) { report.push({ name: pass.name, rows: 0 }); continue; }
        let square = 0;
        let worst = null;
        for (const row of equations) {
          const estimate = row.x.reduce((sum, value, column) => sum + value * solution[column], 0);
          const error = Math.abs(estimate - row.y) / Math.max(row.y, 0.05);
          square += (estimate - row.y) ** 2;
          if (!worst || error > worst.error) worst = { scene: row.scene, scale: row.scale, measured: row.y, estimate, error };
        }
        report.push({ name: pass.name, rows: equations.length, rms: Math.sqrt(square / equations.length), worst });
      }
    }
    table[backend] = coefficients;
    reports[backend] = { passes: report, scale, held: held.map((column) => names[column]), frames: rows.filter((row) => row.kind === "frame").length };
  }
  return { table, reports };
}

// every coefficient's name, in the order the statement freezes them
function tableNames(statement) {
  return tableLines(statement, Object.fromEntries(BACKENDS.map((backend) => [backend, new Map()]))).map(([name]) => name);
}

// what the profiler read for each of the model's passes in one frame: on WebGPU the pass's
// own time; on WebGL2 the pass's mark scaled, with every modelled mark of the frame, to sum
// to the frame's work (the marks the model has no pass for are the frame's own overheads)
export function passReadings(size, backend, statement) {
  const index = BACKENDS.indexOf(backend);
  const marks = measuredPasses(size[backend]);
  const readings = new Map();
  let total = 0;
  for (const pass of statement.passes) {
    const read = marks.get(pass.profile[index]);
    if (read !== undefined) { readings.set(pass.name, read); total += read; }
  }
  if (backend !== "webgl2" || total <= 0) return readings;
  const scale = frameWork(size, backend) / total;
  for (const [name, read] of readings) readings.set(name, read * scale);
  return readings;
}

// the model's estimate of one frame pass by pass, from a fitted or a frozen table
export function estimateFrame(size, backend, table) {
  const values = table instanceof Map ? table : new Map(table);
  let total = 0;
  const passes = [];
  for (const pass of modelPasses(size, backend)) {
    let ms = values.get(pass.name) ?? 0;
    for (const [unit, value] of pass.terms) ms += (values.get(`${pass.name}.${unit}`) ?? 0) * value;
    passes.push({ name: pass.name, ms });
    total += ms;
  }
  return { total, passes };
}

// the frozen table of a statement as the fit's shape: Map per backend
export function frozenTables(statement) {
  const out = {};
  for (const backend of BACKENDS) {
    const index = BACKENDS.indexOf(backend);
    out[backend] = new Map(statement.coefficients.map(([name, ...costs]) => [name, costs[index]]));
  }
  return out;
}

// the largest share of the calibration a table misses the frame by, and the median one
export function frameErrors(calibration, statement, tables) {
  const out = {};
  for (const backend of BACKENDS) {
    const errors = [];
    for (const scene of calibration.scenes) {
      for (const size of scene.sizes) {
        if (size.error || !size.cost || !size[backend]) continue;
        const estimate = estimateFrame(size, backend, tables[backend]).total;
        const work = frameWork(size, backend);
        errors.push({ scene: scene.name, scale: size.scale, measured: work, frame: size[backend].median, estimate, share: (estimate - work) / work });
      }
    }
    const shares = errors.map((error) => Math.abs(error.share)).sort((a, b) => a - b);
    out[backend] = {
      count: errors.length,
      median: shares[Math.floor(shares.length / 2)] ?? NaN,
      worst: errors.reduce((worst, error) => (!worst || Math.abs(error.share) > Math.abs(worst.share) ? error : worst), null),
      within: shares.filter((share) => share <= COST_TOLERANCE).length,
      errors,
    };
  }
  return out;
}

// how far the bare frame moved between the opening and the closing of a calibration, on the
// backend it moved most on: the check tool reads the lightest frame again at the end because
// a frame with nothing in it but the passes is where a change in the machine's state shows
// whole. A record that does not close with one says nothing
export function calibrationDrift(calibration) {
  const opening = calibration.scenes.find((scene) => scene.name === "bare");
  const closing = calibration.scenes.find((scene) => scene.name === "bare-again");
  if (!opening || !closing) return null;
  const whole = (scene) => {
    const size = scene.sizes.at(-1);
    return size && !size.error && BACKENDS.every((backend) => Number.isFinite(frameWork(size, backend))) ? size : null;
  };
  const first = whole(opening);
  const last = whole(closing);
  if (!first || !last) return null;
  const backends = BACKENDS.map((backend) => ({ backend, opened: frameWork(first, backend), closed: frameWork(last, backend) }));
  return { backends, share: Math.max(...backends.map((entry) => Math.abs(entry.closed / entry.opened - 1))) };
}

// Every scene and size a record shares with one taken before on the same machine, read
// against it. The two readings of the lightest frame see the machine as a run opens and as it
// closes, and nothing of what came between: one run opened and closed at 2.46 ms and read
// every scene between them 1.85 times what the record before it had, another session
// rasterising in software from twenty seconds after it opened until it closed. A record is
// trusted when it reads like the one before wherever the two share a scene
export function calibrationLike(calibration, reference) {
  const work = (record, name, scale) => {
    const scene = record.scenes.find((item) => item.name === name);
    const size = scene?.sizes.find((entry) => entry.scale === scale);
    return size && !size.error ? BACKENDS.map((backend) => frameWork(size, backend)) : null;
  };
  const readings = [];
  for (const scene of calibration.scenes) {
    for (const size of scene.sizes) {
      if (size.error) continue;
      const before = work(reference, scene.name === "bare-again" ? "bare" : scene.name, size.scale);
      if (!before) continue;
      const now = BACKENDS.map((backend) => frameWork(size, backend));
      readings.push({ scene: scene.name, scale: size.scale, share: Math.max(...now.map((value, index) => Math.abs(value / before[index] - 1))) });
    }
  }
  return readings;
}

// the table in the form cost.mbt freezes it in
export function tableLines(statement, table) {
  const lines = [];
  for (const pass of statement.passes) {
    lines.push([pass.name, ...BACKENDS.map((backend) => table[backend].get(pass.name) ?? 0)]);
    for (const [unit] of pass.terms) {
      const name = `${pass.name}.${unit}`;
      if (lines.some(([other]) => other === name)) continue;
      lines.push([name, ...BACKENDS.map((backend) => table[backend].get(name) ?? 0)]);
    }
  }
  return lines;
}

const fixed = (value, digits = 3) => `${value >= 0 ? "" : "-"}${Math.abs(value).toFixed(digits)}`;

async function main(argv) {
  const file = argv.find((argument) => !argument.startsWith("--"));
  const showRows = argv.includes("--rows");
  const allowDrift = argv.includes("--allow-drift");
  const likeAt = argv.indexOf("--like");
  const showTable = argv.includes("--table");
  const weightAt = argv.indexOf("--frame-weight");
  const frameWeight = weightAt >= 0 ? Number(argv[weightAt + 1]) : 5;
  const ridgeAt = argv.indexOf("--ridge");
  const ridge = ridgeAt >= 0 ? Number(argv[ridgeAt + 1]) : 1e-4;
  const passesAt = argv.indexOf("--pass-weight");
  const passList = passesAt >= 0 ? argv[passesAt + 1].split(",").map(Number) : [0.5, 0];
  const passWeights = Object.fromEntries(BACKENDS.map((backend, index) => [backend, passList[index]]));
  if (!file || !Number.isFinite(frameWeight) || frameWeight <= 0 || !Number.isFinite(ridge) || ridge <= 0 || passList.length !== BACKENDS.length || passList.some((value) => !(value >= 0))) {
    console.error("usage: node scripts/check/cost_fit.mjs <calibration.json> [--rows] [--table] [--frame-weight 5] [--like <record>]");
    return 2;
  }
  let calibration;
  try {
    calibration = JSON.parse(await readFile(file, "utf8"));
  } catch (error) {
    console.error(`cost_fit: cannot read ${file}: ${error.message}`);
    return 2;
  }
  if (!Array.isArray(calibration.scenes)) { console.error(`cost_fit: ${file} holds no calibration`); return 2; }
  let before = null;
  if (likeAt >= 0) {
    try {
      before = JSON.parse(await readFile(argv[likeAt + 1], "utf8"));
      if (!Array.isArray(before.scenes)) throw new Error("it holds no calibration");
    } catch (error) {
      console.error(`cost_fit: cannot read the record to compare with: ${error.message}`);
      return 2;
    }
  }
  const statement = await loadStatement(calibration);
  const drift = calibrationDrift(calibration);
  const drifted = drift !== null && drift.share > COST_DRIFT;
  if (drift) {
    console.log(`the bare frame opened the run at ${drift.backends[0].opened.toFixed(2)} ms and closed it at ${drift.backends[0].closed.toFixed(2)} ms on WebGL2 (${Math.round((drift.backends[0].closed / drift.backends[0].opened - 1) * 100)}%), ${drift.backends[1].opened.toFixed(2)} → ${drift.backends[1].closed.toFixed(2)} ms on WebGPU (${Math.round((drift.backends[1].closed / drift.backends[1].opened - 1) * 100)}%)`);
    if (drifted) console.error(`cost_fit: the machine did not hold still while the calibration ran: the bare frame moved by more than ${Math.round(COST_DRIFT * 100)}%${allowDrift ? " (fitted all the same)" : ""}`);
  }
  // the scenes the record shares with the one before it, read against it
  const shared = before ? calibrationLike(calibration, before) : [];
  const unlike = shared.filter((reading) => reading.share > COST_LIKE);
  const unlikeMost = unlike.length > Math.max(2, Math.ceil(shared.length * COST_UNLIKE));
  if (before) {
    if (!shared.length) console.error(`cost_fit: the record shares no scene and size with ${argv[likeAt + 1]}`);
    else {
      const worst = shared.reduce((most, reading) => (reading.share > most.share ? reading : most));
      console.log(`${shared.length - unlike.length} of ${shared.length} readings the record shares with ${argv[likeAt + 1]} are within ±${Math.round(COST_LIKE * 100)}% of it; the farthest ${worst.scene}@${worst.scale} ${Math.round(worst.share * 100)}%`);
      if (unlikeMost) console.error(`cost_fit: the machine did not hold still through the run: ${unlike.length} of the ${shared.length} readings it shares with the record before it are more than ${Math.round(COST_LIKE * 100)}% from it${allowDrift ? " (fitted all the same)" : ""}`);
    }
  }
  const { table, reports } = fitCostModel(calibration, statement, { frameWeight, ridge, passWeights });
  const frozen = frozenTables(statement);
  const fitted = frameErrors(calibration, statement, table);
  const asFrozen = frameErrors(calibration, statement, frozen);
  console.log(`cost model version ${statement.version}: ${statement.passes.length} passes, ${statement.units.length} units; ${calibration.scenes.length} scenes, ${calibration.frames} frames a measurement`);
  console.log(`tier ${JSON.stringify(calibration.tier ?? {})}`);
  for (const backend of BACKENDS) {
    console.log("");
    console.log(`${backend}: every pass, what it costs and how well that fits the scenes it runs in`);
    console.log(`  ${reports[backend].frames} frames on record${backend !== BACKENDS[0] ? `, held to the other backend's table times ${reports[backend].scale.toFixed(3)}` : ""}; ${reports[backend].held.length} units the rows leave undecided, at zero: ${reports[backend].held.join(", ")}`);
    for (const pass of reports[backend].passes) {
      if (!pass.rows) { console.log(`  ${pass.name.padEnd(14)} never runs`); continue; }
      if (pass.singular) { console.log(`  ${pass.name.padEnd(14)} ${String(pass.rows).padStart(3)} rows: singular, ${pass.unmeasured} unmeasured`); continue; }
      const worst = pass.worst ? `worst ${pass.worst.scene}@${pass.worst.scale} ${fixed(pass.worst.measured)} measured, ${fixed(pass.worst.estimate)} estimated (${Math.round(pass.worst.error * 100)}%)` : "";
      console.log(`  ${pass.name.padEnd(14)} ${String(pass.rows).padStart(3)} rows${pass.unmeasured ? `, ${pass.unmeasured} unmeasured` : ""}: rms ${fixed(pass.rms)} ms, ${worst}`);
    }
    console.log(`  the frame, fitted:   median miss ${Math.round(fitted[backend].median * 100)}%, ${fitted[backend].within}/${fitted[backend].count} within ±${COST_TOLERANCE * 100}%, worst ${fitted[backend].worst.scene}@${fitted[backend].worst.scale} ${fixed(fitted[backend].worst.measured)} measured against ${fixed(fitted[backend].worst.estimate)} (${Math.round(fitted[backend].worst.share * 100)}%)`);
    const frozenUsed = statement.coefficients.some(([, gl, gpu]) => gl !== 0 || gpu !== 0);
    console.log(`  the frame, frozen:   ${frozenUsed ? `median miss ${Math.round(asFrozen[backend].median * 100)}%, ${asFrozen[backend].within}/${asFrozen[backend].count} within` : "no table is frozen yet"}`);
  }
  if (showRows) {
    for (const backend of BACKENDS) {
      console.log("");
      console.log(`${backend}: every scene and size, the fitted estimate against the frame's work (on WebGPU the frame less its round trip)`);
      for (const error of fitted[backend].errors) console.log(`  ${error.scene.padEnd(16)} ${error.scale.toFixed(2)}  work ${fixed(error.measured)}${Number.isFinite(error.frame) ? ` (frame ${fixed(error.frame)})` : ""}  fitted ${fixed(error.estimate)}  ${Math.round(error.share * 100) > 0 ? "+" : ""}${Math.round(error.share * 100)}%`);
    }
  }
  if (showTable) {
    console.log("");
    console.log("the fitted table as cost.mbt freezes it:");
    for (const [name, ...costs] of tableLines(statement, table)) console.log(`  ("${name}", ${costs.map((cost) => `${fixed(cost, 5)}F`).join(", ")}),`);
  }
  const misses = BACKENDS.filter((backend) => fitted[backend].within !== fitted[backend].count);
  console.log("");
  if ((drifted || unlikeMost || (before && !shared.length)) && !allowDrift) return 1;
  console.log(misses.length ? `cost_fit: the fit misses the frame by more than ±${COST_TOLERANCE * 100}% on ${misses.map((backend) => `${backend} (${fitted[backend].count - fitted[backend].within} of ${fitted[backend].count})`).join(", ")}` : `cost_fit: every scene and size is within ±${COST_TOLERANCE * 100}% on both backends`);
  return misses.length ? 1 : 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exit(await main(process.argv.slice(2)));
}
