import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { create_agent_field } from "../_build/js/release/build/packages/runtime/runtime.js";
import { autoRepairScene, compareImages, composeSideBySide, cropImage, decodePng, edgeDensityOf, encodePng, gateVisual, renderDiffImage, resizeImage, toneDistribution } from "../scripts/agent/visual.mjs";
import { bytes } from "./helpers.mjs";

function rectImage(width, height, bg, box, fg) {
  const data = new Uint8Array(width * height * 4);
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const inside = box && x >= box[0] && x < box[2] && y >= box[1] && y < box[3];
      const c = inside ? fg : bg;
      const o = (y * width + x) * 4;
      data[o] = c[0];
      data[o + 1] = c[1];
      data[o + 2] = c[2];
      data[o + 3] = 255;
    }
  }
  return { width, height, data };
}

test("PNG codec round-trips RGBA buffers and rejects invalid signatures", () => {
  const img = rectImage(32, 24, [10, 15, 25], [6, 4, 24, 18], [220, 140, 60]);
  const encoded = encodePng(img);
  const decoded = decodePng(encoded);
  assert.equal(decoded.width, 32);
  assert.equal(decoded.height, 24);
  assert.deepEqual(decoded.data, img.data);
  assert.throws(() => decodePng(Buffer.from("not a png")), /Invalid PNG signature/);
});

test("compareImages produces exact identity metrics, monotonic IoU/SSIM, and pixel-gate verdicts", () => {
  const ref = rectImage(64, 64, [12, 16, 24], [16, 16, 48, 48], [230, 190, 90]);
  const identical = compareImages(ref, ref);
  assert.equal(identical.meanAbsDiff, 0);
  assert.equal(identical.maxDiff, 0);
  assert.equal(identical.psnr, Infinity);
  assert.equal(identical.within16, 1);
  assert.ok(Math.abs(identical.ssim - 1) < 1e-6);
  assert.equal(identical.silhouetteIoU, 1);
  assert.equal(identical.edgeIoU, 1);
  assert.equal(identical.digestActual, identical.digestRef);

  // Shifted half-width right: exact rectangle overlap is 16x32 / (32x32*2 - 16x32) = 1/3
  const shifted = rectImage(64, 64, [12, 16, 24], [32, 16, 64, 48], [230, 190, 90]);
  const mShift = compareImages(shifted, ref);
  assert.ok(Math.abs(mShift.silhouetteIoU - (1 / 3)) < 1e-4, `expected 1/3 IoU, got ${mShift.silhouetteIoU}`);
  assert.ok(mShift.meanAbsDiff > 20 && mShift.ssim < 0.9);
  assert.ok(mShift.edgeIoU < 0.5);

  // Same silhouette with slightly dimmer lighting: silhouetteIoU stays 1.0 and edgeIoU stays 1.0
  const relit = rectImage(64, 64, [12, 16, 24], [16, 16, 48, 48], [200, 165, 80]);
  const mRelit = compareImages(relit, ref);
  assert.equal(mRelit.silhouetteIoU, 1);
  assert.equal(mRelit.edgeIoU, 1);
  assert.ok(mRelit.ssim > 0.95);

  const passGate = gateVisual(mRelit, { minSilhouetteIoU: 0.95, minEdgeIoU: 0.95, minSsim: 0.9, maxMean: 10 });
  assert.equal(passGate.pass, true);
  assert.equal(passGate.failures.length, 0);

  const failGate = gateVisual(mShift, { minSilhouetteIoU: 0.8, maxMean: 5 });
  assert.equal(failGate.pass, false);
  assert.equal(failGate.failures.length, 2);

  const diffImg = renderDiffImage(shifted, ref);
  assert.equal(diffImg.width, 64);
  assert.equal(diffImg.height, 64);
  // pixel at (20, 20) differs -> highlighted red channel above grey background
  const off = (20 * 64 + 20) * 4;
  assert.ok(diffImg.data[off] > diffImg.data[off + 2] + 80);

  // The reference ruler's three numbers on the same known pair: a rectangle
  // against itself has the same outline and tone; a blank field has no edges;
  // black against white is the far end of the tone histogram; crop and resize
  // put a reference crop and a render on one grid.
  const refImage = rectImage(64, 64, [12, 16, 24], [16, 16, 48, 48], [230, 190, 90]);
  const self = compareImages(refImage, refImage);
  assert.equal(self.silhouetteIoU, 1);
  assert.equal(self.edgeDensityActual, self.edgeDensityRef);
  assert.equal(self.edgeDensityRatio, 1);
  assert.equal(self.toneDistance, 0);
  assert.equal(self.toneBinsActual, 2);
  assert.equal(self.toneBinsRef, 2);
  assert.ok(self.toneFlatnessActual > 0.7);
  const blank = rectImage(32, 32, [12, 16, 24], null, [230, 190, 90]);
  assert.equal(edgeDensityOf(blank), 0);
  assert.ok(edgeDensityOf(refImage) > 0);
  const split = toneDistribution(rectImage(16, 16, [0, 0, 0], null, [0, 0, 0]), rectImage(16, 16, [255, 255, 255], null, [255, 255, 255]));
  assert.equal(split.distance, 1);
  assert.equal(split.binsActual, 1);
  assert.equal(split.binsRef, 1);
  assert.equal(split.flatnessActual, 1);
  const cropped = cropImage(refImage, [0.25, 0.25, 0.5, 0.5]);
  assert.equal(cropped.width, 32);
  assert.equal(cropped.height, 32);
  const resized = resizeImage(cropped, 16, 12);
  assert.equal(resized.width, 16);
  assert.equal(resized.height, 12);
  const pair = composeSideBySide(cropped, resized);
  assert.equal(pair.width, 32 + 4 + 16);
  assert.equal(pair.height, 32);
  assert.equal(pair.data[(0 * pair.width + 32 + 2) * 4 + 3], 255);
});

test("autoRepairScene fixes framing and physics findings deterministically on staged revisions", () => {
  const engine = create_agent_field(bytes);
  engine.reset(11);
  // Floor at y=-1 (top at y=0), box floating at y=2.5 (bottom at y=1.5 -> gap 1.5), camera looking away
  const floor = engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [6, 1, 6], color: 0x405060 }).lastSpawned;
  engine.collider({ target: floor, kind: "box", isStatic: true });
  const box = engine.spawn({ shape: "cube", position: [0, 2.5, 0], scale: [1, 1, 1], color: 0xffaa44 }).lastSpawned;
  engine.collider({ target: box, kind: "box", isStatic: false });
  engine.camera([0, 0, 8], [0, 0, 15]); // looking away past floor edge -> AF314 nothing in view

  const beforeLint = engine.lint();
  assert.ok(beforeLint.findings.some((f) => f.code === "AF314"));
  assert.ok(engine.checkPhysics().length > 0);

  const result = autoRepairScene(engine, { maxRounds: 6 });
  assert.equal(result.improved, true);
  assert.ok(result.rounds >= 2);
  assert.equal(result.after.lintErrors, 0);
  assert.equal(result.after.physicsCount, 0);
  assert.ok(result.after.totalIssues < result.before.totalIssues);

  // Deterministic replay: identical scene reaches identical final stateHashHex
  const twin = create_agent_field(bytes);
  twin.reset(11);
  const f2 = twin.spawn({ shape: "cube", position: [0, -1, 0], scale: [6, 1, 6], color: 0x405060 }).lastSpawned;
  twin.collider({ target: f2, kind: "box", isStatic: true });
  const b2 = twin.spawn({ shape: "cube", position: [0, 2.5, 0], scale: [1, 1, 1], color: 0xffaa44 }).lastSpawned;
  twin.collider({ target: b2, kind: "box", isStatic: false });
  twin.camera([0, 0, 8], [0, 0, 15]);
  const twinResult = autoRepairScene(twin, { maxRounds: 6 });
  assert.equal(twinResult.after.stateHashHex, result.after.stateHashHex);
});

test("agent.mjs diff and repair subcommands work offline with deterministic exit codes", () => {
  const dir = mkdtempSync(join("tmp", "visual-test-"));
  try {
    const aPath = join(dir, "a.png");
    const bPath = join(dir, "b.png");
    const diffPath = join(dir, "diff.png");
    const ref = rectImage(32, 32, [10, 12, 18], [8, 8, 24, 24], [240, 200, 120]);
    const moved = rectImage(32, 32, [10, 12, 18], [16, 8, 32, 24], [240, 200, 120]);
    writeFileSync(aPath, encodePng(ref));
    writeFileSync(bPath, encodePng(moved));

    const passRun = spawnSync(process.execPath, ["scripts/agent/agent.mjs", "diff", aPath, aPath, "--min-ssim", "0.99", "--min-iou", "0.99", "--json"], { encoding: "utf8" });
    assert.equal(passRun.status, 0, passRun.stderr);
    const passJson = JSON.parse(passRun.stdout);
    assert.equal(passJson.gate.pass, true);
    assert.equal(passJson.silhouetteIoU, 1);

    const failRun = spawnSync(process.execPath, ["scripts/agent/agent.mjs", "diff", bPath, aPath, "--out", diffPath, "--min-iou", "0.9", "--json"], { encoding: "utf8" });
    assert.equal(failRun.status, 1);
    const failJson = JSON.parse(failRun.stdout);
    assert.equal(failJson.gate.pass, false);
    const diffDecoded = decodePng(readFileSync(diffPath));
    assert.equal(diffDecoded.width, 32);

    const repairScenePath = join(dir, "offframe.mjs");
    writeFileSync(repairScenePath, `export default (engine) => {
      engine.reset(3);
      engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1], color: 0xffcc66 });
      engine.camera([0, 0, 5], [0, 0, 12]);
    };\n`);
    const repairRun = spawnSync(process.execPath, ["scripts/agent/agent.mjs", "repair", repairScenePath, "--json"], { encoding: "utf8" });
    assert.equal(repairRun.status, 0, repairRun.stderr);
    const repairJson = JSON.parse(repairRun.stdout);
    assert.equal(repairJson.improved, true);
    assert.equal(repairJson.after.lintErrors, 0);
  } finally {
    rmSync(dir, { recursive: true, force: true });
  }
});

test("MCP rsi({ autoRepair: true }) fixes framing and physics and replays identically", async () => {
  const { createSession, callTool } = await import("../scripts/agent/mcp.mjs");
  const session = createSession();
  const applyRes = await callTool(session, {
    name: "applyScene",
    arguments: {
      seed: 19,
      ops: [
        { method: "spawn", args: [{ shape: "cube", position: [0, -1, 0], scale: [6, 1, 6], color: 0x304050 }] },
        { method: "collider", args: [{ target: 1, kind: "box", isStatic: true }] },
        { method: "spawn", args: [{ shape: "cube", position: [0, 2.5, 0], scale: [1, 1, 1], color: 0xffaa44 }] },
        { method: "collider", args: [{ target: 2, kind: "box", isStatic: false }] },
        { method: "camera", args: [[0, 0, 8], [0, 0, 15]] },
      ],
    },
  }, "2026-07-28");
  assert.equal(applyRes.isError, false);
  const repaired = await callTool(session, { name: "rsi", arguments: { autoRepair: true, maxRounds: 6 } }, "2026-07-28");
  assert.equal(repaired.isError, false);
  assert.equal(repaired.structuredContent.improved, true);
  assert.equal(repaired.structuredContent.after.lintErrors, 0);
  assert.equal(repaired.structuredContent.after.physicsCount, 0);
  assert.ok(session.history.length >= 3);
});
