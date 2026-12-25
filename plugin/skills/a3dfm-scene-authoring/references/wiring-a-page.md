# Wiring a page to the engine

The engine is a web dependency like any other. Bring it in one of three ways — nothing else
differs afterwards: the same `runtime.js`, the same two wasm builds, the same calls.

| Way | What a project does | Suits |
| --- | --- | --- |
| CDN | An import map in the page naming the engine tag's `dist/` on a CDN that mirrors GitHub | Plain HTML, nothing to install |
| npm | `npm install <the engine tag's archive on GitHub, or the npm package on its release page>` (pnpm, yarn and bun the same) | A bundler (Vite, webpack, …) |
| Offline | The three files in the project: `runtime.js`, `engine-gc.wasm`, `engine.wasm` | A WebView, an intranet, a page that must not reach out |

Which engine version, and the SHA-256 of its three files, is `plugin/engine.json`: the engine's
tag — the tag is the engine's version, `alpha.26.12.25` (the plugin's is that with `.ver1`
after it) — and its tree carries `dist/`, with its address on a CDN, its archive for npm and
its release page for downloads. The files name the tag as their source, so building the
engine's tag gives back what its `dist/` holds, byte for byte.

Let the command line do it, in the project: `node <plugin>/bin/a3dfm.mjs engine install
[--way cdn|npm|offline]` brings the engine version the plugin follows in the way the project manages its
dependencies — an npm project's own package manager is run, a page is given its import map, a
project with none of these gets the files in `engine/` — and prints the lines a page needs.
`a3dfm doctor` then says whether what the project holds is an engine version the plugin runs
on; an older one inside the window runs as it is, one outside it is refused with what to
upgrade.

## CDN

```html
<script type="importmap">{ "imports": { "a3dfm": "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.25/dist/runtime.js" } }</script>
<script type="module">
  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm";
  const base = "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.25/dist/";
  const engine = await load_agent_field(`${base}engine-gc.wasm`, `${base}engine.wasm`);
</script>
```

The CDN sends `Access-Control-Allow-Origin: *`, so any page may import it. The assets of the
release page do not: they are for downloads and tools.

## npm

```sh
npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.25.tar.gz
```

The archive is plain HTTPS: no git, no ssh, no registry. (The `github:` and `git+https:` forms
make npm probe GitHub over ssh first, which fails on a machine that has an ssh agent but no key
for GitHub.) The package lands with its files where the tag keeps them, under `dist/`; with Vite
the wasm files are asked for as addresses:

```js
import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm/dist/runtime.js";
import withGc from "a3dfm/dist/engine-gc.wasm?url";
import plain from "a3dfm/dist/engine.wasm?url";

const engine = await load_agent_field(withGc, plain);
```

From `alpha.26.12.25` on, the engine's release page also carries an npm package:
`npm install https://github.com/asdshuaishuai/a3dfm/releases/download/alpha.26.12.25/a3dfm-0.0.0-alpha.26.12.25.tgz`.
It holds the same three files under `dist/`, and `dist/a3dfm.js` — the runtime with the WasmGC
build embedded, as the entry `a3dfm/embedded`: one file, no wasm to place. The page gives the
loader the exported URL twice:

```js
import { load_agent_field, embedded_engine_url, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm/embedded";
const engine = await load_agent_field(embedded_engine_url, embedded_engine_url);
```

It loads only where WasmGC is — the loader falls back to the same bytes and refuses with a
`CompileError` — so a page that must run elsewhere takes the three files. `a3dfm engine install`
still installs the tag's archive.

## Offline

`a3dfm engine install` (or `--way offline`) puts the three files in `engine/`:

```js
import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "./engine/runtime.js";
const engine = await load_agent_field("./engine/engine-gc.wasm", "./engine/engine.wasm");
```

## Then, the same from every way

The five names are what a page draws a frame by: a loader, two renderers and the graph of a
frame. The loader picks the build the device can run (`engine-gc.wasm` where WasmGC is, else
`engine.wasm`). The renderer is WebGPU first and WebGL2 otherwise; a canvas that has been
offered to WebGPU and got nothing back has to be replaced by a fresh one before WebGL2 takes
it. A frame is three steps:

```js
let renderer = null;
try { renderer = await create_webgpu_renderer(canvas); } catch { /* no WebGPU */ }
if (!renderer) {
  const fresh = canvas.cloneNode();
  canvas.replaceWith(fresh);
  canvas = fresh;
  renderer = create_webgl2_renderer(canvas);
}
engine.setRenderer(renderer);
engine.frameSize(768, 480);
engine.reset(1);
engine.spawn({ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5], color: 0xe07030 });
engine.camera([2.4, 1.8, 3.2], [0, 0.4, 0]);

const plan = engine.renderAt(0);                  // the plan of this tick
renderer.render(plan, build_render_graph(plan));  // the graph of passes, submitted
await renderer.finish();                          // before timing or a screenshot
```

A module script, a `fetch` and a wasm file do not load from `file://`: serve the page. Every
command's parameters, ranges and rules are in `a3dfm schema` (the repository's `llms.txt`), by
topic through `a3dfm inspect <topic>`; the whole guide is `docs/usage.md` in the repository.
