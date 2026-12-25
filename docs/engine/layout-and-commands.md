# Layout, commands and directory conventions

> Part of the engine reference for agents; `README.md` in this directory holds the map. The section titles are the ones the old `AGENTS.md` had, so a reference to a title still finds its section.

## Layout

| Path | Role |
| --- | --- |
| `packages/core/` | Backend-agnostic core, four MoonBit packages: `packages/core/fixed/` (Q16.16 math, `Vec3`, `Mat4`, `ERR_*`, hashing, `scatter_edge_rate`), `packages/core/assets/` (stores, procedural builders, `mesh_bvh.mbt`, `mesh_clusters.mbt`, `mesh_bake.mbt`, `mesh_paint.mbt`, `noise.mbt`, `field.mbt`), `packages/core/ml/` (`ml_diffusion.mbt`), and root `packages/core/` (authoritative `World`, `abi.mbt`, `protocol.mbt`, `world.mbt`, one file per mechanism — full list in the long form). Target `wasm`. |
| `packages/wasm/` | The core's only public surface, split by role: `engine.mbt`, `emit_observe.mbt`, `emit_plan.mbt`, `emit_clusters.mbt`, `bundle.mbt`. Single host import: `agentfield.metric`. One source built twice (see "One engine, two wasm builds"): `--target wasm-gc` → `demo/web/engine-gc.wasm`, `--target wasm` → `demo/web/engine.wasm`. |
| `packages/runtime/` | Pure JS-backend engine runtime (ESM, zero page/demo code), four packages: `ffi/` (`browser.mbt`, `model.mbt`), `authoring/` (`schema.mbt`, `diagnostics.mbt`, `lint.mbt`), `renderer/` (`webgpu*.mbt`, `webgl2*.mbt`, `instancing.mbt`, `clusters.mbt`, `render_graph.mbt`, `render_math.mbt`, `meshes.mbt`, `texture.mbt`, `installation.mbt`), and root (`bridge.mbt`, `bridge_plan.mbt`, `bridge_commands.mbt`, `exports.mbt`, the command modules — full list in the long form). Builds to `demo/web/runtime.js`. |
| `demo/src/` | Standalone showcase shell and the fifteen-chapter demo suite: `app*.mbt`, shared `scene_common.mbt` / `shape_common.mbt` / `skin_common.mbt` / `rig_common.mbt` / `scene_static.mbt` / `organic.mbt`, `scene_01_studio.mbt` .. `scene_15_rain.mbt` (13–15 in part files). Builds to `demo/web/demo.js`; the page takes `?scene=<id>`. |
| `demo/web/` | Demo page. Source: `index.html` (its `<meta name="a3dfm-engine">` names the wasm-build source: the `cdn` address in `plugin/engine.json`, the followed engine version's tag, swapped by the dev server for the checkout's build) and `style.css`. Everything else is **generated, never edit it**: the four artifacts, `a3dfm.js` (`npm run embed`), the six license/notice pages, `bundles/` (`npm run bake` writes them; the page loads them instead of modelling). GitHub Pages serves this directory. |
| `dist/` | An engine version's files as its tag carries them (`runtime.js`, `engine-gc.wasm`, `engine.wasm`, `SHA256SUMS`), written by `npm run dist`, committed with the version, served by a CDN mirroring the tag. Never edited or rebuilt by hand. |
| `.toolchain-version` | The MoonBit toolchain the repository builds with — the version the official installer takes (`1.0.0-rc3+59b6157b9`), one line. Both workflows install exactly it; `node scripts/check/toolchain.mjs` and `tests/toolchain.test.mjs` hold a machine to it. Moved by a commit that knows the engine's bytes move with it. |
| `.moonignore` | What `moon package` and `moon publish` leave out: everything but `moon.mod`, `README.md`, `LICENSE`, `NOTICE` and `packages/core` with `packages/wasm` — the registry package is the engine's wasm packages alone. `moon package --list` says what travels. |
| `scripts/` | Toolchain only: `dev/` (server, copy, licenses, bake, pack, dist), `check/` (verification and benchmarks, `release.mjs` among them — see "Rendering and verification", "How a release is cut, in order" and the Commands block), `agent/` (`bench.mjs`, the agent behaviour benchmark; it measures models, so it stays out of the plugin). |
| `plugin/` | The agent plugin ([Agent Plugins 1.1.0](https://agent-plugins.org/specification), uncompressed in the repository): `bin/a3dfm.mjs` the one entry, `lib/`, `skills/`, `scenes/`, `engine.json`, `README.md`. **The plugin imports nothing from outside `plugin/`; everything else may import from it.** No engine, no licence file, no repository document. `engine.json` is its compatibility: the engine version it follows, the older ones under `compatible` (five in all at most) and the `abi` it is written against, each version with its addresses and the SHA-256 of its three files (`plugin/lib/versions.mjs` reads the spellings); a tool takes the engine from where the project has it, never from the plugin's own copy — resolution starts at `A3DFM_ENGINE_HOME`, an engine outside the window is refused with what to upgrade (`a3dfm engine install` does it), and the checkout's build is held to `abi`. See "Versions" and "The compatibility window" under Conventions and gotchas. Details: "Agent authoring surface"; tested by `tests/plugin.test.mjs`. |
| `tests/` | Node tests, one file per area — `ls tests/*.test.mjs` names them (`state`, `time`, `physics`, `mcp`, `plugin`, `hooks`, `spec`, `authoring`, `scatter`, …) — plus `helpers.mjs` (the wasm bytes, the reference `scene`, the content-hash mirrors). One process per file: nothing shared between files through module state. |
| `llms.txt` | **Generated** by `npm run llms` from the schema table and the criteria register; a Node test fails when stale. Edit `packages/runtime/authoring/schema.mbt` or `plugin/lib/criteria/`, not this file. |
| `NOTICE`, `licenses/` | Generated reference copies of the third-party notices (`node scripts/dev/licenses.mjs --write`); `npm run licenses` checks them — see "Nothing is published without its licenses". |
| `docs/` | Chinese design docs; `docs/README.md` the index with each document's status; `usage.md` the user/agent guide; `releases.md` the branch model and release procedure; `releases.md` the append-only release log; `archive/` the closed documents (a stopped doc moves there, links rewritten in the same change). See "Read first". |

This directory (`/home/superShuai/code/3dEngie/a3dfm`) is the standalone root git repository for `https://github.com/asdshuaishuai/a3dfm`; work lands on `dev`, and the branches are `main`, `dev` and the archive branch of the release (`archive/<engine version>`), on one baseline while a stage lasts (see the release bullets under Conventions and gotchas, and `docs/releases.md`). Commit or push only when asked.

## Commands

Verified with the toolchain `.toolchain-version` names (`moon 0.1.20261218`, `moonc 1.0.0-rc3+59b6157b9`) and Node 22:

```sh
moon fmt                     # run after edits; the gate starts with moon fmt --check
npm run check                # moon check --target all; default target skips the js-only runtime
moon test --target wasm-gc   # the core's tests; --target wasm = the other build
moon test --target js -p asdshuaishuai/a3dfm/packages/core/fixed   # also on the JS backend (the gate runs it)
moon test --target js -p asdshuaishuai/a3dfm/packages/runtime  # also on the JS backend (the gate runs it)
npm run build                # release-build both wasm targets + runtime/demo → demo/web/
npm test                     # full gate: fmt --check → moon tests → builds → node tests on both engine builds → copy
ENGINE_TARGET=wasm node --test tests/*.test.mjs   # the other engine build; also switches a3dfm, gpu.mjs, plan-bench, budget, bake
node --test --test-name-pattern "<part of a test name>" tests/*.test.mjs   # focused; needs a release build
node scripts/check/plan-bench.mjs   # planning/pick cost; no browser
node scripts/check/reference.mjs <scene> <label[,label...]> --ref reference.png [--out tmp/reference/<scene>] [--tick N] [--frames full,half,face] [--views front,side] [--ref-crops "full=x,y,w,h;half=...;face=..."]   # the reference ruler; needs CDP_URL, DEMO_URL
node scripts/check/gaussian-bench.mjs --backend both --counts 100000   # splat sort/draw cost; needs CDP_URL, DEMO_URL, a build
node scripts/check/budget.mjs [--all]   # per-chapter store usage; caps on a fresh engine
node scripts/check/math/<reading>.mjs   # docs/graphics-math-research.md readings; no browser, no GPU
node scripts/check/browser.mjs software|hardware|vulkan [--stop]   # verification browser: SwiftShader 9333, GPU 9334, ANGLE/Vulkan 9335
node scripts/check/toolchain.mjs   # the moonc here is the one .toolchain-version names (--version prints it); npm test holds a machine to it
node scripts/check/native.mjs   # the registry package: what it holds, and — laid under a consumer's .mooncakes and named a workspace member, the way a consumer builds — the engine the repository builds, byte for byte, on both wasm backends (tests/mooncakes.test.mjs runs it); run it before moon publish
node scripts/check/release.mjs build|pack|assets|public|live|quickstart …   # what a release is checked by, stage by stage ("How a release is cut, in order"); live and quickstart speak to a Chromium (DevTools protocol) or a Firefox (WebDriver BiDi) at CDP_URL
CDP_URL=http://127.0.0.1:9334 node scripts/check/gpu.mjs cost [--soft 0,0.8] [--frames 300] [--limit webgl2=3.9,webgpu=5.3]   # frame cost per softness, after completion; --limit fails
CDP_URL=http://127.0.0.1:9334 node scripts/check/gpu.mjs cost --scene pelican   # chapter at its compareTick
CDP_URL=http://127.0.0.1:9334 node scripts/check/gpu.mjs cost --scene atrium --ablate   # same, features ablated
CDP_URL=http://127.0.0.1:9334 node scripts/check/gpu.mjs cost --scene yggdrasil --hook "agentfield.engine.exports.cluster_culling(0); agentfield.seek(361); agentfield.seek(360); return 'the blocks off';"   # one thing removed (--hook)
CDP_URL=http://127.0.0.1:9334 node scripts/check/gpu.mjs paired http://127.0.0.1:4174/ http://127.0.0.1:4173/ --pass volume --limit 10   # build vs build; on software --webgl2/--standin --rounds 5
npm run bake            # write demo/web/bundles, digests judged
npm run bake -- --check # judge existing bundles
npm run dev
npm run agent -- lint plugin/scenes/orbital.mjs --tick 60   # diagnostics, lint, physics; no browser
npm run agent -- observe plugin/scenes/orbital.mjs --tick 90  # the scene as observeText
npm run agent -- rsi plugin/scenes/orbital.mjs --spec spec.json --target 3   # improvement run (engine.rsi)
npm run agent -- gym reset|step --session ep.json ... [--compact]  # deterministic reset/step; --compact prints observeText
npm run agent -- sheet scene.mjs --ticks 0,60 --out sheet.png   # contact sheet; needs browser + demo server
node plugin/bin/a3dfm.mjs doctor     # this copy, the engine version it follows and its window, the project's engine, loads?
node plugin/bin/a3dfm.mjs engine      # bound vs held engine; engine install fixes
node plugin/bin/a3dfm.mjs spec status  # spec card and rounds
node plugin/bin/a3dfm.mjs hooks status # hooks on?; `hooks off` disables
node scripts/dev/pack.mjs --allow-dirty   # plugin package: tmp/pack/a3dfm/, a3dfm-plugin-<plugin version>.zip (a commit that carries the plugin's tag is held to it)
node scripts/dev/quickstart.mjs --out tmp/release   # quickstart.zip: the guide's §2.1 page beside dist/'s three files, what an engine release page carries
npm run embed                         # the engine in one file → demo/web/a3dfm.js: runtime.js, then the WasmGC build as a data: URL (scripts/dev/embed.mjs)
node scripts/dev/npm-pack.mjs --tree <a release commit's checkout>   # the npm package an engine release page carries: a3dfm-0.0.0-<version>.tgz and its .sha256
A3DFM_SOURCE_REF=<engine version> npm run build   # before the tag exists: notice names the tag, which is the version
npm run dist                         # dist/ of the engine version plugin/engine.json follows, held to it
npm run mcp -- [--log session.jsonl]   # stdio MCP server; --log, --replay, --tools
npm run agent -- criteria list|run|receipt|doc   # criteria register (TM|PH|MO|CC)
npm run licenses         # check NOTICE + licenses/; --write regenerates
npm run llms              # regenerate llms.txt; rebuild runtime first or npm test fails
npm run bench -- --selftest                # the twelve judges; no model, no network
npm run bench -- --list                     # the twelve tasks
npm run bench -- --models a,b [--surface mcp|raw|both] [--runs 3] [--config bench.json]   # A3DFM_BENCH_URL / A3DFM_BENCH_KEY; exit 1 on failure
```

- There is no linter and no TypeScript.
- The Node tests import the release build from `_build/` directly, with no browser or GPU.
- `demo/web/` only changes when the copy step runs, so rebuild before judging a change in the demo.

## Directory conventions

Put a new file where its job is, and keep the command entry points in exactly one place:

- `packages/core/`: modular packages — `fixed/`, `assets/`, `ml/`, root. A dedicated test file is `<mechanism>_tests.mbt`; everything else uses inline `test` blocks.
- `packages/wasm/`: built for both wasm targets — `moon.pkg` says `supported_targets = "wasm+wasm-gc"`; memory export and limits under each target's own key in the link options.
- `packages/runtime/`: `ffi/`, `authoring/`, `renderer/`, root (`bridge`, `exports`, command modules).
- `demo/src/`: page shell (`app*.mbt`) and demo scenes (`scene_*.mbt`). `shape_common.mbt` / `skin_common.mbt` are the shared procedural builders, `scene_common.mbt` the shared helpers and props (see "Products live in the app layer").
- `demo/web/`: static showcase page plus generated bundles.
- `scripts/<purpose>/`: `dev`, `check`, `agent`. Classify a new script before adding it; keep the usage text in its header in sync. The agent tools are not scripts: they are the plugin under `plugin/`.
- `tests/<area>.test.mjs`: `area` matches a mechanism of `core` or `runtime`. Shared fixtures and hash mirrors go into `tests/helpers.mjs` and nowhere else.
- `docs/<topic>.md`, in Chinese, indexed in `docs/README.md`.
- `tmp/` (repository root, git-ignored) is the session's scratch space: reference clones, logs, probe scripts. Don't use `/tmp` — shared tmpfs, fills up, loses command output. A cloned repository is read-only reference: never build or run it.
- Generated files are never edited by hand (full list in the long form): the `demo/web/` artifacts and license pages, `NOTICE`, `licenses/Apache-2.0.txt`, `llms.txt`, `pkg.generated.mbti`.
- When a script, test or doc moves, update `package.json`, the script headers' usage text, the tests that spawn it and every path in this file and in `docs/` in the same change.
