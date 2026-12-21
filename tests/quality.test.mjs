// The renderer's quality statement as the agent tools disclose it: one table names every lever,
// both renderers read exactly the levers the table names, and the reference's quality topic is
// written from the table and the page's tiers
import test from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { RUNTIME, TIERS, loadTiers, qualityText } from "../plugin/lib/lib.mjs";
import { quality_tier_config, quality_tier_resolution } from "../_build/js/release/build/demo/src/src.js";

const read = (path) => readFileSync(new URL(`../${path}`, import.meta.url), "utf8");
const renderer = "packages/runtime/renderer";
const levers = (await import(RUNTIME.href)).quality_levers();

test("both renderers read exactly the levers the table names, each by its kind, and no other", () => {
  const switched = new Set(levers.filter((lever) => lever.kind !== "level").map((lever) => `${lever.name}:${lever.kind === "flag" ? "flag" : "opt_in"}`));
  for (const backend of ["webgl2.mbt", "webgpu.mbt"]) {
    const source = read(`${renderer}/${backend}`);
    const readHere = new Set([...source.matchAll(/quality_(flag|opt_in)\(\s*config,\s*"([A-Za-z]+)"/g)].map((match) => `${match[2]}:${match[1]}`));
    assert.deepEqual(readHere, switched, backend);
  }
  // a level is read by a helper the two share: its key is quoted somewhere in the renderer's sources
  const sources = readdirSync(new URL(`../${renderer}/`, import.meta.url)).filter((name) => name.endsWith(".mbt")).map((name) => read(`${renderer}/${name}`));
  for (const lever of levers.filter((item) => item.kind === "level")) {
    assert.ok(sources.some((source) => source.includes(`"${lever.name}"`)), `no renderer source names ${lever.name}`);
  }
  // what a lever came to is read under its feature, where it has one
  for (const lever of levers.filter((item) => item.feature)) {
    assert.ok(sources.some((source) => source.includes(`"${lever.feature}"`)), `no renderer source writes features.${lever.feature}`);
  }
});

test("the page's tiers are whole statements, cheapest first, and the two that shade under the base size rebuild the frame", async () => {
  const tiers = await loadTiers();
  assert.deepEqual(tiers.map((tier) => tier.name), TIERS);
  for (const tier of tiers) {
    for (const lever of levers.filter((item) => item.kind !== "level")) {
      assert.equal(typeof tier.config[lever.name], "boolean", `${tier.name} does not name ${lever.name}`);
    }
    assert.equal(tier.config.temporalUp, tier.scale < 1, tier.name);
    assert.equal(quality_tier_config(tier.name).temporalUp, tier.config.temporalUp);
  }
  assert.deepEqual(tiers.map((tier) => tier.scale), [0.5, 0.75, 1]);
  // the copy the plugin keeps for where the page was never built (plugin/lib/tiers.json,
  // written by `npm run tiers`) is the page's own table
  assert.deepEqual(JSON.parse(read("plugin/lib/tiers.json")), tiers);
  // an unknown name is the final tier
  assert.equal(quality_tier_resolution("no-such-tier"), 1);
  assert.deepEqual(quality_tier_config("no-such-tier"), quality_tier_config("final"));
});

test("the reference's quality topic is written from the table and the tiers: every lever, every tier, and the rule of the history", async () => {
  const text = qualityText(levers, await loadTiers());
  assert.match(text, /^## quality: the renderer's statement, `renderer\.setQuality\(\{\.\.\.\}\)`/);
  for (const lever of levers) assert.ok(text.includes(`- ${lever.name} (`), lever.name);
  assert.match(text, /- temporalUp \(opt-in: off unless the statement says true\): the declared history/);
  assert.match(text, /- final: internal resolution 1, anisotropy 16, /);
  assert.match(text, /- interactive: internal resolution 0\.5, /);
  assert.match(text, /first frame of a film keeps nothing of the frames before it/);
});
