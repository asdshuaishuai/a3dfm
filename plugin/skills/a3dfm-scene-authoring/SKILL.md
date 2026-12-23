---
name: a3dfm-scene-authoring
description: Author deterministic 3D scenes in a3dfm (Agent Operate 3D with Moon) through its MCP server with few tokens and few rounds - one atomic applyScene call per scene, delta observations, the API read by topic on demand, motion as time structure. Use when building, editing, animating, improving or checking a scene with the a3dfm tools applyScene, observe, inspect, tx, gym, rsi, sheet and criteria.
license: AGPL-3.0-only
compatibility: Requires Node.js 22+ and the a3dfm engine of a version this plugin runs on (plugin/engine.json — the one it follows and the older ones under compatible, five at most), taken from the project the way the project brings it in - the npm package under node_modules, the address its page loads, or the project's own files. sheet, visual and a criterion's checks need a checkout of the repository with the showcase page.
metadata:
  author: kelthas
  plugin: a3dfm
---

# a3dfm scene authoring

The engine is a space-time structure evaluator: a scene is state, motion is a track sampled at a tick, and
the same commands always give the same hashes. Work with it in rounds, not in edits.

## Setup

This skill is part of the `a3dfm` plugin: guidance, and the tools that carry it out. The engine
needs no plugin, but the plugin needs the engine, and it follows one engine version of it
(`engine.json`), running besides on the older versions that file lists: its tools run on those
and no other, so that a command means the same to the tool that checks a scene and to the page
that draws it. The engine is a web dependency like
any other, and a tool takes it from where the project has it — the way the project manages its
dependencies, never from a copy of the plugin's own:

1. `A3DFM_ENGINE_HOME`: a directory holding `runtime.js`, `engine-gc.wasm` and `engine.wasm`
   (offline); it is held to the engine versions the plugin runs on, too.
2. A checkout of the repository: its release build (`npm run build`), which is no released
   version — what is asked of it is the ABI the plugin is written against (`abi` in
   `engine.json`).
3. The project a command runs in. What a page says it loads decides first: a page that imports
   `runtime.js` from an address (a CDN) is the CDN way, and the tool takes the three files from
   that same address; one that loads them by a relative path names the project's own directory.
   Then the `a3dfm` package under `node_modules` (the npm way: npm, pnpm, yarn or bun put it
   there), then the three files anywhere in the project (offline).
4. None of these: the tool refuses, and the answer is the one thing to do — `a3dfm engine
   install`, which brings the engine version the plugin follows in the way the project manages
   its dependencies.

An engine version inside the window is used where it lies; an older one is brought up to the
version the plugin follows, by the way it came: `a3dfm engine install` runs the project's own
package manager with the address of the engine tag's archive on GitHub (the tag is the engine's
version — `alpha.26.12.23`, a day's second release `.2` — and its archive is plain HTTPS, so no
registry is needed), replaces the project's files with the followed version's from its release
page, or with `--rewrite` changes the address the page loads to it. `--way npm|cdn|offline` says
which when the project holds none; unsaid, a project with a package.json takes it from npm and
any other gets the files in `engine/`, with the lines a page loads them by; `--way cdn` only
prints those lines, once the address has been found to serve the engine version followed (its
files travel in its tag, so a CDN mirroring GitHub serves them with no npm).

An engine version outside the window is refused, and the refusal says which side is behind —
pass it on to the user as it stands, never work around it. An engine older than the window, or
from before a breaking change of the engine: upgrade the engine, the way above. An engine newer
than the versions the plugin knows: update the plugin — the engine is not turned back. In the
engine's own repository, a build whose Protocol and Plan differ from `abi` in `engine.json`: the
engine's ABI moved under a plugin not brought up to it (the `a3dfm-engine-change` skill says the
order) — bring the plugin up first, or check out the engine version the plugin follows.

Start in a project with `../../bin/a3dfm.mjs doctor` (two directories up from this skill): it
says what the project holds, whether that is an engine version the plugin runs on, and whether
the engine loads. When it says the project holds none, `a3dfm engine install` brings the engine
version the plugin follows in — by the way the project manages its dependencies — before
anything else.

## Reaching the tools

The same nine tools come four ways:

- **A client that loads Agent Plugins** reads the plugin's `plugin.json` and starts the server
  itself (`mcp.json`: `./bin/a3dfm.mjs mcp`), and the hooks the same way (`hooks.json`).
- **ZCode, Claude Code and the like** read `.claude-plugin/plugin.json` and `.mcp.json` in the same
  directory.
- **Any MCP client** can be told by hand, `<plugin>` being the plugin's directory:
  `{ "mcpServers": { "a3dfm": { "command": "node", "args": ["<plugin>/bin/a3dfm.mjs", "mcp"] } } }`.
  The server speaks MCP 2026-07-28 (every request carries its version and the client's
  capabilities in `params._meta`) and the revisions before it (an `initialize` handshake).
- **The command line** without a client: `node <plugin>/bin/a3dfm.mjs lint scene.mjs`; in a
  checkout `npm run agent -- lint plugin/scenes/orbital.mjs`. `a3dfm help <command>` (or
  `<command> --help`) prints what a command takes; a flag it does not take is refused.

This skill's tools are `applyScene`, `observe`, `inspect`, `tx`, `gym`, `rsi` and `sheet`.
`criteria` runs the numbered checks of the four baselines (below). `spec` is for a change to the
engine itself: the other skill, `a3dfm-engine-change`. `sheet` draws inside the showcase page,
and the checks behind the criteria are the repository's tests and oracles: both need the
checkout, and elsewhere they answer that they do (`criteria list` works everywhere). Everything
else — `inspect`, `applyScene`, `observe`, `tx`, `gym`, `rsi`, and `repair` on the command line —
runs headless anywhere. The complete guide (in Chinese) is `docs/usage.md` in the checkout, and
`a3dfm schema` prints the whole API reference.

## Wiring a page to the engine

When the project has no engine yet, or its page has to load it, `references/wiring-a-page.md`
in this directory has the three ways — an import map naming a CDN, an install of the engine
tag's archive on GitHub, the files in the project — the lines each needs, and the three steps of
a frame. `a3dfm engine install` does the bringing-in in the project; `a3dfm doctor` says whether
what the project holds is an engine version the plugin runs on.

## The loop

1. `inspect` once, without a topic: the list of what can be asked.
2. `inspect({ topic })` for what this scene needs, and only that. Read a topic before writing an op that
   uses it; never guess a key, an enum or a range. `examples` holds three complete scenes and the common
   repairs.
3. Send the whole scene in **one** `applyScene`: ops in dependency order (a mesh before what draws it, a
   lamp or track after its target, camera and light last).
4. Read the answer. It is the delta: `+` added, `~` changed, `-` removed, then camera, light, environment,
   counts, and `created:` with the id of everything the ops made. Then `inspect({ topic: "lint" })`.
5. Fix what the answer names, in one `applyScene` with `mode: "patch"`.
6. Motion: define tracks in the scene, then `gym` with `action: "step"` and read what moved.
7. `sheet` only to judge framing and light (seconds per frame). Pass `ref` (a reference PNG), optional `sideBySide` (a render|reference PNG), `diffOut`, and `gate` (`{ maxMean, minSsim, minSilhouetteIoU, minEdgeIoU }`) for deterministic pixel-level regression checks; the answer also reports edge density and tone distribution.

## What an op is

`{ method, args }` calls an engine command. A command that takes a config has it as the one argument
(`{ method: "material", args: [id, { roughness: 0.3 }] }`); a positional one lists its arguments in order
(`{ method: "camera", args: [[6, 4, 8], [0, 1, 0]] }`).

## Reading an answer

- The last word of the header is `state=<hash>`; the structured result also carries the plan and install
  hashes. The same ops with the same seed always give the same hashes, so a hash is the name of a scene.
- A receipt: `applyScene` with `canonical: true` adds three SHA-256 digests (`canonical.sha256: world …
  install … plan …`, and `canonical` in the structured result). `world` is the authored scene, `install`
  the scene with the bytes of every mesh and texture it draws, `plan` the frame at the current tick; the
  `state` hash is a 64-bit name, these are the ones to quote in a delivery. The call renders once, so ask
  for it at the end of a session and not per edit. `canonical.code` below 0 means the plan did not render
  (the diagnostic says why, usually `AF206`: step the time in smaller jumps first); quote only a receipt
  whose code is 0.
- A refused op rolls the whole batch back: nothing changed. The answer names the op, the code and the
  parameter: `error patchScene op 3 (lamp) (code -5)` and below it the diagnostic.
- `observe` is a delta against the previous answer. Pass `all: true` for the whole scene, or `mesh: id` for
  the vertex positions of a mesh an entity draws (what skin weights follow).

## Trying a change

`tx` with `action: "begin"`, then `applyScene` calls: they join the open revision and `observe` shows the
staged scene (`staged` in the header). `tx` with `action: "commit"` publishes it, `"rollback"` discards it.
A refused batch inside an open revision rolls the whole revision back and closes it.

## Improving a scene

When the goal can be written as numbers (the subject at the camera target, a roughness of 0.35, the
centre probe on the subject), let the engine search instead of looping by hand: `rsi` with `{ spec }`.
The spec names the `target` entity, the `metrics` (each a distance from its objective, with a `weight`
and a `goal`), the allowed `mutations`, a `budget` and an `acceptance`; `inspect({ topic: "authoring" })`
has all of it under `rsi`. A candidate is kept only when it scores better than what is there, so a run
never leaves the scene worse than it found it, and it stops at the goal, the threshold or the budget.
`history` says what each candidate did and why one was rejected (`score`, `pareto`, `hard: inView`,
`refused`); `best.planHash` is the plan hash the next `observe` reports. It scores structure (picking,
lint, physics), never pixels, so it needs no `sheet`. For quick deterministic repair of framing (`AF312`–`AF316`) and physics (`floating`/`overlap`) findings without writing a full spec, pass `{ autoRepair: true }`.

## Quality

`sheet` draws with the statement of a page tier, named by `quality`: `final` (the default: every
lever), `preview` (0.75x) or `interactive` (0.5x); the answer names the tier, its internal
resolution, and how many frames of history stand behind each frame (`history`). A tier that shades
under the base size shows the base size: its frames are rebuilt from the declared history, so use
`interactive` to iterate on framing and `final` to judge light or to run a `gate`. The first frame of
a film (after a seek, or a sheet's first tick) keeps nothing and is always the same frame; later ones
converge. `inspect({ topic: "quality" })` lists every lever a statement can name and what each tier
sets; a statement is whole, and it is renderer state: in no hash, kept by `engine.reset`.

## Criteria

The four baselines — time structure (`TM`), physics (`PH`), motion (`MO`), contact and collision (`CC`) —
are numbered criteria, each with a state: exists, partly there, to be added, red on purpose, absent or not
scheduled. `criteria` with `{ action: "list" }` names them (by `ids`, a family `prefix` or a `status`);
`{ action: "run" }` with the same names runs the tests and oracles behind them and answers `pass`, `fail`,
`todo` (red on purpose), `absent`, or `needs-browser` for a pixel criterion; `{ action: "receipt" }` runs
all of them and returns the reading with the commit, the tree and the environment. The command line is
`npm run agent -- criteria list|run|receipt|doc`. A `fail` is the engine, or a register that names a test
that is gone: neither is repaired by editing the register alone. Before a change that moves, collides or
brings two surfaces together, run the criteria it touches: clipping is the first thing to avoid, and a
scene that brings surfaces together is not done until its no-clipping criteria have run.

## Field textures

`bakeTexture({ width, height, program })` shades a texture inside the engine from a program of
words: a small expression language over the texel's place — constants, arithmetic, smooth steps,
tiling value noise, fbm, cellular plates, hashes — whose last four nodes are the channels. Write
a texture that is a pure function of its texel this way rather than looping over texels in the
page: it is a structure, the same program is the same bytes on every backend, and it is where
the engine does the work. `inspect({ topic: "field" })` lists the opcodes with their numbers and
what each takes. A pattern that is not a general primitive (a window, a tile course) is written
from the arithmetic and the masks, or left in the page.

## Stored scenes

A chapter that is expensive to model can be written out once and loaded afterwards:

- `engine.exportBundle(note)` returns `{ code, bytes, words, ms }`: `bytes` is what a file keeps, `note` a string that comes back on loading.
- `engine.importBundle(bytes)` returns `{ code, note, observation, ms, hostMs, diagnostics }`. It replaces the whole scene and refuses what is not the bundle it claims to be, working its digests out again; the scene then stays as it was.
- A loaded scene has the identity it had when the bundle was made: `canonicalDigest()`, `stateHashHex` and `installHashHex` are the modelled ones. `npm run bake` proves it for every chapter it writes, and a page loads a chapter from its bundle where one was baked (`agentfield.openScene`), modelling it where none was.
- Never edit a bundle, and bake again after a change to the chapter or to the engine: a bundle speaks the protocol and plan it was made under.

## Common pitfalls

- **Built-in shapes are two units wide.** A scale of 1 is a 2x2x2 cube, an orb of radius 1; a cylinder's
  radius is `scale.x = scale.z` and its half-height `scale.y`. A centred shape stands on the ground when its
  position is half its height.
- **Rotation is applied Z, then X, then Y** (`R = Ry * Rx * Rz`): `[0, yaw, 0]` turns about the vertical.
- **A child's pose is local.** `parent(id, parentId)` takes the child's position, rotation and scale in the
  parent's frame, the parent's scale included, so it follows every track that moves the parent.
- **World positions reach ±1073741824 units (2^30)** for entities, the camera and the light, in
  steps of 1/65536; a position outside the world is refused (AF202 / AF200), and a camera outside it
  with the same code as a camera that coincides with its target (AF203). What moves or interacts is
  still bounded by -16..16 around the world origin: tracks, emitters, colliders, lamps, fields.
- **A world holds 64 entities until you raise its budget.** Bones are entities, so a detailed skeleton can pass 64:
  call `engine.worldBudget({ entities: 300 })` first and the world takes the smallest tier that holds it (64, 256,
  1024 or 4096), inside `applyScene` or on its own. A full table is AF301 and its message says so; a budget smaller
  than the slots in use is AF202.
- **Particles, colliders and scatter fields live in a 32-bit frame around an anchor.** Anything that emits, collides
  or carries a field of its own particles — everywhere its position tracks can take it — has to stand within 16 units
  of `engine.anchor([x, y, z])` (the world origin until you call it). Far from the origin, call `anchor` first.
- **A plan is relative to `plan.origin`**: the world origin while the camera is within -16..16, and
  the camera's position snapped to the unit grid once it leaves. Add `plan.origin` to a plan's
  position for a world one; observations and manifests always carry world positions.
- **Ids.** After a replace, entity ids run 1, 2, ... in spawn order. Mesh and texture ids keep growing
  across scenes until one is released: read them from `created:` and draw them in a later op.
- **`releaseMesh` / `releaseTexture` free what nothing uses.** A mesh an entity draws or a texture an
  entity uses is `-7` (AF302, the finding names the entity): delete the entity or rebind it first. The next
  upload takes the lowest free id, so an id means whatever was put into it last.
- **`environment` replaces the whole set.** Keys left out return to their defaults, so send every key the
  scene relies on in the same call.
- **Tracks.** `id` is 1..128 under the default budget and 1..500 under the hero budget (`engine.worldBudget`), with at most 1024 keys each, every track needs `length`, and `mode: "loop"` keeps it going after that. An
  orbit's `phase` counts ticks (a quarter of the period is a quarter turn), not radians.
- **Integer parameters take integers.** A fraction is refused (`-5`) and the diagnostic names the parameter:
  `AF202 track: phase must be an integer; got 1.5707964`. Nothing is cut to a whole number.
- **A busy entity cannot be deleted** (`-7`, AF302): clear its track, lamp, emitter, collider, scatter
  field or skin first.
- **Limits.** 3 lamps with intensity 0..8, 2 scatter fields (each needs an emitter on its target), one
  space-time structure, 128 tracks (500 under the hero budget), 512 ops per batch.
- **`plane` lies in XZ.** A flat quad facing the camera needs a rotation or a mesh.
- **Nothing animates by moving entities per tick.** A moving entity is a track; `gym` moves time.
- **A field that carries is state time.** `scatter({ carry })` (from 0 and below 1) keeps a share of the
  field from tick to tick: `observe().timeMode` reads `"stateful"`, and a tick weighs more than one
  simulation step, so `renderAt`, `sampleScatter` and `still` throw `AF206` on a tick one call does
  not reach. Call `warmSimulation(tick)` until `done`, or let `gym`, `lint` and `sheet` do it;
  `plugin/scenes/lingering.mjs` in a checkout is the example.
- **A run owns its revisions.** `rsi` is refused while `tx` has a revision open: commit or roll back first.
- **A hard constraint needs a mutation that can repair it.** Each candidate is one mutation, so a
  constraint no single mutation can satisfy (the subject on the centre probe while two mutations are
  needed to get it there) leaves the run where it is: make it a metric instead.

## Sessions

Start the server with `mcp --log session.jsonl` and every call is recorded with its hashes;
`a3dfm mcp --replay session.jsonl` replays the calls that changed something into a fresh
engine and fails on the first hash that differs.
