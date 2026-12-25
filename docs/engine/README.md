# Engine reference for agents

The rules, the limits, the names and the gotchas of the engine, one file to a subject. Read the file that owns the job; the titles are greppable, so `grep -n '^## ' docs/engine/*.md` gives the line numbers.

| The job | Read |
| --- | --- |
| Where a file goes, what a command is | `layout-and-commands.md` |
| The engine's state, protocol, hashes, the wasm↔runtime ABI | `hard-rules-and-abi.md` |
| Time, the world frame, the entity budget, skinning, physics | `state-time-and-physics.md` |
| Shading, the two backends, the checks | `rendering.md` |
| Meshes, scatter, stored scenes, a chapter's page code | `modelling-and-content.md` — the rules that hold for every chapter come first, then one bullet a chapter |
| The agent surface, the cost model | `agent-surface-and-cost.md` |
| Why a rule is as it is, what it measured | §20.1 of `../design/engine-design.md` (the audit log); for what the engine defines, the file that defines it (`packages/core/abi.mbt` for the ABI, `packages/core/world.mbt` for the error codes) |
| Branches and releases | `../releases.md`, and the release bullets in `conventions-and-gotchas.md` |
| Anything else, and before touching anything | `conventions-and-gotchas.md` |

Two things to know about the text.

- The scenes named `plume`, `spray`, `splash`, `timeline` and `modeling` (and `runScatterDemo` and its like), which many a reading was taken on, are the demo suite the repository had before the chapters: the scenes are gone, the readings stand as evidence of the engine.
- Paths are the tree's since the reorganization of 2026-12-03 (`packages/core/`, `packages/wasm/`, `packages/runtime/`, `demo/src/`, `demo/web/`, `plugin/`). A document or a commit message older than that names the earlier layout — `packages/core/`, `packages/wasm/`, `packages/runtime/` and `demo/web/` at the root — and `demo/src/app_*.mbt` then are `demo/src/app_*.mbt` now.

A landed change writes what it measured into §20.1 of the engine design (`../design/engine-design.md`), with its evidence. A new rule is written in this reference's form: the rule, its limit, the failure it prevents — never as a story.
