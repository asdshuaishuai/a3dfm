# AGENTS.md

Workspace for **AgentField-min**, a static 3D spatial engine written entirely in MoonBit that runs in a browser WebView. Nearly all work happens in `agentfield-min/`; run every command below from that directory.

Snapshot verified 2026-11-28: protocol 22 / plan 23, MoonBit tests 31/31, Node tests 38/38.

## Layout

| Path | Role |
| --- | --- |
| `agentfield-min/core/` | Backend-agnostic core: world state, command protocol, Q16.16 math, ray query, mesh/texture stores, ML diffusion. Target `wasm`. |
| `agentfield-min/wasm/` | `engine.mbt` is the core's only public surface: scalar exports, fixed linear-memory layout, host imports. Builds to `engine.wasm`. |
| `agentfield-min/runtime/` | JS-backend runtime (ESM): wasm bridge, `webgpu.mbt` + `webgl2.mbt` renderers, app/UI logic, instancing, installation cache. Builds to `runtime.js`. |
| `agentfield-min/web/` | Demo page. `index.html` and `style.css` are source; `engine.wasm` and `runtime.js` are **generated, never edit them**. |
| `agentfield-min/scripts/`, `agentfield-min/tests/` | Toolchain only: `copy-wasm.mjs`, `serve.mjs`, `engine.test.mjs`. |
| `docs/` | Design docs, written in Chinese. See "Read first". |
| `moonbit-smoke/` | Separate MoonBit project with its own git repo and `AGENTS.md`: a wasm host-import spike that reuses the `agentfield` import module name. |
| `reference/vork/` | Unmodified upstream clone of `voyager-so/vork` v0.6.3 (Rust). Read-only: `docs/vork-source-analysis.md` cites its file and line numbers, so don't update or edit it. |

`agentfield-min/` and `docs/` are **not under version control**, so there is no undo. Prefer targeted edits and avoid bulk rewrites (including project-wide `moon fmt`) unless that is the task.

## Commands

Verified with `moon 0.1.20261126` and Node 22:

```sh
cd agentfield-min
moon check                   # typecheck (currently clean)
moon test --target wasm      # 31 inline `test` blocks, all in core/ (there are no *_test.mbt files), <1 s
npm run build                # release-build both artifacts, then copy them into web/
npm test                     # full gate: moon test → release builds → node tests → copy (~1.5–2 min)
node --test --test-name-pattern "<part of a test name>" tests/*.test.mjs   # focused; needs a release build first
npm run dev                  # demo at http://127.0.0.1:4173 (override with PORT)
```

- There is no linter and no TypeScript.
- The Node tests import the release build from `_build/` directly, with no browser or GPU. The ML-diffusion tests account for most of the runtime.
- `web/` only changes when the copy step runs, so rebuild before judging a change in the demo.

## Hard rules

These are deliberate (see `docs/agentfield-engine-design.md` §4–§6, §9–§13 and §18.7):

- **Engine code is MoonBit only.** No hand-written runtime JS/TS, no TypeScript toolchain, no third-party engine or PBR/post-processing library, no Canvas2D. Browser APIs are reached through `#external` types and `extern "js"` FFI (arrow-function strings), declared in `runtime/browser.mbt` and at the top of `webgpu.mbt`/`webgl2.mbt`.
- **`core` knows nothing about JS or the browser.** `wasm` exports only scalars and linear-memory ranges; no GC objects cross into JS.
- **One authoritative world, inside `engine.wasm`.** The runtime reads it back through host-import callbacks and memory views and must never become a second source of truth. GPU resources are a cache.
- **Core state is Q16.16 fixed-point `Int32`** (`ONE = 65_536`, coordinates within ±`MAX_COORD` = ±16.0). Anything that feeds a state hash stays integer; `Float` is only for evaluated matrices and the ML network.
- **Commands are typed, atomic, and validated.** Unknown opcodes are rejected and out-of-range values return `ERR_INVALID_VALUE` (`-5`) without touching state. Error codes are the `ERR_*` constants in `core/world.mbt`; resource limits are the `MAX_*` constants.
- **Revisions are staged.** `begin_revision` makes commands apply to a candidate copy; `commit_revision` publishes it atomically and `rollback_revision` discards it. The same command sequence must always produce the same state, install, and plan hashes.
- **Backend differences are declared, never hidden.** Each renderer exposes a `features` object that ends up in the delivery receipt. WebGL2 must remain a real GPU fallback, with `preserveDrawingBuffer: false` and no per-frame `gl.finish()`.

## Changing the wasm↔runtime ABI

The layout is hand-defined on both sides, with no schema or codegen. Adding or changing an entity field, command, environment parameter, or header touches all of these:

1. `core/protocol.mbt` (opcode, `Command` variant, `decode`, `apply`) and `core/world.mbt` (field, setter with validation, `state_hash`).
2. `wasm/engine.mbt`: bump `PROTOCOL_VERSION` and `PLAN_VERSION` together; update the `*_WORDS` constants, the positional `host_metric` slots in `emit_observation`, the positional argument list of the `host_entity` import, and the word order in `emit_install` and `render`.
3. `runtime/model.mbt`: the mirrored constants (`ENTITY_WORDS`, `INSTALL_MAGIC`, addresses, …) and the positional offsets in `read_entity`.
4. `runtime/bridge.mbt`: `create_state` (metrics array size, `host_entity` callback signature), the slot indices in `observe_state`, the `*_command` encoders, `install_manifest`, `render_plan`, and the methods of `create_agent_field`.
5. `runtime/browser.mbt`: the callback signature in `wasm_instance`.
6. `runtime/instancing.mbt` `group_key`: every per-entity field that affects shading must join the key, or different materials get batched into one instanced draw.
7. Both shader sets. GLSL in `webgl2.mbt` and WGSL in `webgpu.mbt` are separate string constants with no shared IR, and the WebGPU uniform block is packed by hand at fixed offsets in `write_uniform`.
8. `tests/engine.test.mjs`: it pins `protocol_version()` and `plan_version()` (22 and 23 as of 2026-11-28) and should cover the new field.

Then record the feature in §20.1 of the design doc (see "Read first").

## Rendering and verification

- **The renderers have no automated tests.** `tests/engine.test.mjs` covers core, bridge, instancing, and render graph only, so shader or pipeline changes need a real browser check through `npm run dev`.
- **WebGPU has not been verified on real hardware here.** As of 2026-11-28 `requestAdapter()` returns `null` in this WebView, so WebGPU has only been exercised against a mock device and WebGL2 is the backend with real pixel evidence. Don't claim WebGPU parity, and keep `features` honest (`ssao`, `bloom`, and `absorption` are `false` on WebGPU today).
- **New effects are off by default and identity-preserving.** With default parameters the frame must stay byte-identical to before; §20.1 of the design doc records that evidence for the recent effects.
- WebGL2 renders through an offscreen 4× MSAA FBO whenever transmission, AO, bloom, or grading is active, because resolving a multisample default framebuffer fails in this WebView. Context-loss and device-lost recovery are implemented; keep them working.

## Read first

- `docs/agentfield-engine-design.md` is the authority. §4–§6 cover IR layers, authority, and lifecycle; §9 the Wasm/GPU boundary and the MoonBit-only rule; §10 the backend contract; §12–§13 determinism and security; §17 current gaps. **§20 is the running audit log:** each landed feature gets a bullet in §20.1 with its evidence (hashes, pixel readbacks, GL error), followed by §20.2 (not covered) and §20.3 (recovery order). Append in that style. The doc treats the overall goal as incomplete as long as §20.2 has items; don't flip that without evidence.
- `docs/agentfield-renderer-gap-analysis.md` is the renderer roadmap. Its §2 snapshot of current capability predates most of §20.1, so use it for direction only.
- `docs/vork-source-analysis.md` explains vork. vork is a philosophical reference only: never replicate its protocol, Slang, or native runtime.

## Conventions and gotchas

- Docs, UI copy, and the audit log are in **Chinese**; identifiers and test names are English. Keep that split.
- The `.mbt` sources have no comments beyond `///|` block separators; rationale lives in the design docs. Match that rather than adding narrative comments. Otherwise: 2-space indent, `snake_case` functions, `PascalCase` types, `priv` for package-private items.
- Fields of the JS-facing records in `runtime/model.mbt` look unused to the compiler because generated JS reads them by name (`runtime/moon.pkg` disables `-unused_field` for this). Don't delete them as dead code.
- The tree is **not `moon fmt`-clean** (all three packages drift), so `moon fmt --check` exits 255 and prints a misleading "failed to execute `git … diff`" error. Passing a `.mbt` path to `moon fmt` still formats its whole package. Match the surrounding formatting instead of reformatting.
- `pkg.generated.mbti` files are `moon info` output and are stale (they still say `PROTOCOL_VERSION = 4`). The `.mbt` sources are the truth.
- `runtime/app.mbt` looks up elements of `web/index.html` by string (`#stat-*`, `[data-stage]`, button ids), so rename them together.
