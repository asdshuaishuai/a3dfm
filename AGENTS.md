# AGENTS.md

Operating notes for AI agents working in this repository. **Start with `README.md`** for what the project is, then with `docs/README.md` for where every document lives and which names to use. This file says only what an agent needs in order to work here without breaking anything.

## What this is

a3dfm — an engine for AI agents to operate: a foundational, low-level 3D modelling, rendering and design engine with space-time structure as its base and diffusion fill as its core. It is deterministic: the same commands give the same tick, hashes and receipt on any machine. MoonBit only, compiled to WebAssembly, rendered through WebGPU with WebGL2 as the fallback. Not a game engine.

## Where to read

| Need | Read |
| --- | --- |
| The project, in plain words | `README.md` |
| Every document, its status, and the names to use | `docs/README.md` — the index and the glossary |
| A rule, a limit, a name, a gotcha of the engine | `docs/engine/README.md` — the engine reference, seven files by subject |
| Why a rule is as it is, what a change measured | §20.1 of `docs/design/engine-design.md` — the audit log |
| How to use the engine, wire it into a page, the JavaScript interface | `docs/usage.md` |
| Branches, versions, how a release is cut, the release history | `docs/releases.md` |
| The four baselines and the criteria register (`TM-`, `PH-`, `MO-`, `CC-`) | `docs/baselines-and-repair-workflow.md` |
| The three digests and how they are computed | `docs/design/deterministic-hash-spec.md` |
| What the user has decided | `docs/design/decisions.md` |
| The stage's plan: its work packages, what each looks like when it is done, what is still open | `docs/design/v2.2-dev-plan.md` |
| Milestone one as a brief for the model that develops it: the division of roles, the rules, each package's steps, the delivery note and the acceptance checklist | `docs/design/v2.2-milestone-1.md` |
| What was planned and never implemented | section 3 of `docs/design/v2.2-dev-plan.md`: 54 leftovers, each with its destination and trigger. The staging document that fed it is archived at `docs/design/archive/pending.md`; new leftovers are appended to the plan's section 3, not to a staging file |
| The API, command by command | `llms.txt` — generated from the schema table |

## Layout

| Path | What it is |
| --- | --- |
| `packages/core/` | The engine's core: MoonBit packages that know nothing about JS or the browser; Q16.16 fixed-point state |
| `packages/wasm/` | The core's only public surface; one host import, `agentfield.metric` |
| `packages/runtime/` | The JS-backend runtime: the FFI, the authoring schema and diagnostics, the two renderers |
| `demo/src/` | The showcase's page layer and its chapters; builds to `demo/web/demo.js` |
| `demo/web/` | The page. `index.html` and `style.css` are source; everything else there is generated |
| `plugin/` | The agent plugin (Agent Plugins 1.1.0): one entry, `plugin/bin/a3dfm.mjs`; it imports nothing from outside `plugin/` |
| `scripts/dev/`, `scripts/check/`, `scripts/agent/` | Toolchain only: build helpers, verification and release checks, the model benchmark |
| `tests/` | Node tests, one file per area, one process per file |
| `dist/` | An engine version's files as its tag carries them; written by `npm run dist`, never by hand |
| `docs/` | The documents — the table above |
| `.toolchain-version` | The one line that names the MoonBit toolchain everything builds with |

## Build, test, run

```sh
moon fmt                           # after edits — the gate starts with moon fmt --check
npm run check                      # moon check --target all
npm test                           # the full gate: fmt, MoonBit tests, release builds, Node tests on both engine builds
npm run build                      # release-build both wasm targets and the page → demo/web/
npm run dev                        # serve the showcase on this checkout's own build
npm run llms                       # regenerate llms.txt after changing the schema table or the criteria register
npm run embed                      # the engine in one file → demo/web/a3dfm.js (scripts/dev/embed.mjs)
node scripts/dev/npm-pack.mjs --tree <a release commit's checkout>   # the npm package its release page carries: a3dfm-0.0.0-<version>.tgz and .sha256
node scripts/check/toolchain.mjs   # is this machine on the toolchain .toolchain-version names
node plugin/bin/a3dfm.mjs doctor   # the plugin, the engine version it follows, the project's engine
```

- A release build has to exist before the Node tests or `scripts/check/gpu.mjs` mean anything; `npm test` makes one.
- `demo/web/` changes only when the copy step runs: rebuild before judging a change in the showcase.
- There is no linter and no TypeScript.

## Before you push

- Every commit must pass the gate. Run it in a clean worktree that is git's own checkout of the commit: `git worktree add --detach tmp/<name>/src <commit>`, then `npm run check` and `npm test` there (about 15 minutes). A mirror is not a checkout: the tests under `own()` are skipped in one.
- The readings to expect: 0 warnings; MoonBit 282/282 on both wasm targets, 33/33, 8/8; Node 568/568 (59 files) on both engine builds. When a count changes, change it here in the same commit.
- Push `dev` fast-forward only; a push of `dev` deploys the showcase. Read the remote back with `git ls-remote`, and read both workflow results after the push. Never trust a pushed command's echo: a pipe hides the exit code.
- Work on `dev`. Cut a short-lived branch when the work needs isolating, and fast-forward it back in the same piece of work. `main`, the archive branches and the tags move only in a release.

## Changing the engine

- An engine change goes through a spec card: `a3dfm spec open <slug>`, a round with its receipt, `a3dfm spec close`. The workflow and its stops are in `plugin/skills/a3dfm-engine-change/SKILL.md`. A change of direction is the user's to confirm.
- The hard rules, and what each one prevents, are in `docs/engine/hard-rules-and-abi.md`. The ones most easily broken: engine code is MoonBit only; `packages/core` knows nothing about JS or the browser; whatever feeds a hash is integer; time is structure sampled at integer ticks, never per-frame mutation; pixels come only through graphics APIs, WebGPU first and WebGL2 as a real fallback. A change to one backend is a change to both, and is checked on both: do not plan around one graphics API or one driver.
- An entity field, a command, an environment parameter or a header changed means `PROTOCOL_VERSION` and `PLAN_VERSION` move together, and the eight-place checklist in `docs/engine/hard-rules-and-abi.md` is walked to the end.
- A new effect is off by default and keeps the frame byte-identical. Its evidence — hashes, pixel digests, the GL error — goes into §20.1 of the engine design. A render change runs `compare` and `physics` on both backends: `node scripts/check/gpu.mjs` through a verification browser started with `node scripts/check/browser.mjs software|hardware|vulkan`.
- Nothing is released, tagged or deleted without the user's word. The procedure is `docs/releases.md`; its tool is `scripts/check/release.mjs`.

## Never edit by hand

`demo/web/engine.wasm`, `demo/web/engine-gc.wasm`, `demo/web/runtime.js`, `demo/web/demo.js`, `demo/web/a3dfm.js` (`npm run embed`) and everything else in `demo/web/` except `index.html` and `style.css`; `llms.txt` (`npm run llms`); `NOTICE` and `licenses/` (`npm run licenses -- --write`); the `pkg.generated.mbti` files (`moon fmt`); `dist/` (`npm run dist`).

## Writing rules

- Say the thing, not its history: a rule or a positioning is one sentence, in general terms, with no benchmark against a named product and no account of where the words came from. The same goes for replies to the user.
- Release notes carry four things — what it is, what changed, how to get it, what is not guaranteed. Verification steps, readings and CI run ids stay in `docs/releases.md`.
- Use the names in the glossary of `docs/README.md`. An older document may carry an older name; do not carry it forward.
- A document that stops changing moves into `docs/design/archive/` with a status line, and every link to it is rewritten in the same change. Audit logs are append-only.
- Documents and UI copy are Chinese; identifiers, code, test names and this file are English. Everything said to the user is Chinese.
