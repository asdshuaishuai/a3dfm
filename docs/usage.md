# 使用说明（引擎 `alpha.26.12.29`）

> **给谁**：想把引擎接进网页的开发者，和用引擎搭场景的 agent（以及写 agent 的人）。这一份只讲**怎么用**：拿到什么、怎么接、接口是什么、规则是什么、工具怎么使、哪里会出问题。为什么这样设计、量出来的数与证据在别处（见文末“去处”）。
>
> **对应的版本**：引擎 `alpha.26.12.29`，Protocol 74 / Plan 75，2026-12-29 发布（**预发布**的 alpha：API 会变，性能与兼容性没有保证）。**引擎按年月日发布，版本号就是标签**：[`alpha.26.12.29`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.29) 是引擎的发布物；**agent 插件追随引擎**，版本号是引擎版本加序号：[`alpha.26.12.29.ver1`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.29.ver1)（同一天再发一次引擎是 `alpha.26.12.29.2`，插件再发一次是 `.ver2`）。标签打在发布提交上。规则（版本号、兼容窗口、做法）在[《发布说明》](releases.md)；此前的几次发布按用户的决定删除、从头再来，记在[《发布说明》](releases.md)。

## 0. 三十秒版

**a3dfm** 是一套完全用 MoonBit 从零写的 3D 空间引擎，面向 AI Agent 操控：静态的内容是空间结构，动态的内容是时空结构。它跑在浏览器里（WebAssembly + WebGPU，没有 WebGPU 时回落到 WebGL2），不依赖任何第三方 3D 渲染库。

这个 alpha 只承诺三件事：

1. **确定性**：用命令与轨道搭出的场景，同样的输入在任何机器、任何后端上得到同样的 tick、哈希与回执。
2. **两个后端**：WebGPU 优先，WebGL2 自动降级；两个后端的着色由同一份光照核心生成，被同一组判据守着。
3. **回执可复现**：三份 SHA-256（世界、安装、计划）。

你要做的三件事：

| 你是 | 做什么 | 读哪一节 |
| --- | --- | --- |
| 把引擎接进网页 | 下载三个文件，照最小示例写 | 第 1、2、3 节 |
| 写场景（人或 agent） | 用 agent 插件：`inspect` 读规格，一次 `applyScene` 发整张场景，读它指名的毛病 | 第 7 节，配合 `llms.txt` 与 `plugin/skills/a3dfm-scene-authoring/SKILL.md` |
| 改引擎 | 克隆仓库，构建，跑门禁 | 第 8 节，配合 `AGENTS.md` |

## 1. 拿到引擎

### 1.1 下载发布物

引擎标签的发布页上有这些文件，`sha256sum -c SHA256SUMS` 校验三个引擎文件：

| 文件 | 作用 | 要不要 |
| --- | --- | --- |
| `engine-gc.wasm` | 引擎内核，需要 WasmGC（当前的 Chrome / Edge 都有） | 带 |
| `engine.wasm` | 同一个引擎，普通 WebAssembly，给没有 WasmGC 的设备 | 带 |
| `runtime.js` | 运行时（ESM）：加载器、命令的桥接、两个渲染器 | 带 |
| `llms.txt` | API 规格：每条命令的参数、范围与规则（插件里 `node bin/a3dfm.mjs schema` 打印的是同一份，逐字节相同） | 用 agent 时 |
| `quickstart.zip` | 最小示例（`index.html`——第 2.1 节的原文——加上面三个文件） | 可选 |
| `a3dfm-0.0.0-alpha.26.12.29.tgz` | npm 包（1 580 694 字节）：上面的三个文件与 `SHA256SUMS`、把引擎嵌进去的单文件 `a3dfm.js`（第 2.5 节）、`README.md`、`LICENSE`、`NOTICE`；与它的 `.sha256` 一起挂 | npm 工程、只要一个文件的页面 |
| `a3dfm-plugin-alpha.26.12.29.ver1.zip` | agent 插件（Agent Plugins 标准：命令行、MCP 服务器、技能、钩子、判据、示例场景；API 规格用它的 `schema` 命令打印；第 7 节）。**它不在这个发布页上**：插件是另一个标签 [`alpha.26.12.29.ver1`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.29.ver1) 的发布物，也不内置引擎——引擎就用本页的三个文件 | 用 agent 时 |
| `LICENSE`、`NOTICE`、`Apache-2.0.txt`、`SHA256SUMS` | AGPL 全文、第三方声明、Apache-2.0 全文（发布页上是平铺的文件名，仓库里它在 `licenses/` 下）、三个引擎文件的校验和 | 再分发时带上 |

三个发布物自身带着许可声明：两个 `engine*.wasm` 的末尾各有一个名为 `license` 的自定义节（引擎忽略自定义节），`runtime.js` 的开头是一段许可注释。**不要剥掉。**声明里“对应源代码”一行写的是引擎标签：在它的检出里 `npm run build`，得到的就是这三个文件，逐字节相同。

**或者不下载。** 这三个文件也随发布的标签提交在 `dist/` 里：页面可以直接从一个镜像 GitHub 的 CDN 加载它们；npm 工程装发布页上的 npm 包，或者这个标签的 archive——`npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.29.tar.gz`（都是纯 HTTPS，不需要发包，装好后在 `node_modules/a3dfm/dist/`）。写法都在第 2.1 节末尾。发布页上附件的地址不带跨域头，只给下载和工具用，页面不能直接 `import` 它。

### 1.2 从源码构建

环境：**MoonBit CLI**（`moon`）与 **Node.js 22 或更新**。

```sh
git clone https://github.com/asdshuaishuai/a3dfm.git
cd a3dfm && git checkout alpha.26.12.29
npm run check      # 全目标类型检查，0 警告
npm run build      # 编译两个引擎构建、runtime.js 与演示页，发布物写进 demo/web/
```

工具链钉在 `.toolchain-version`：装它写的那一版（`node scripts/check/toolchain.mjs` 核对本机）。换了编译器，三个文件的字节与 `NOTICE` 就不同——那是一次新的引擎发布；哈希与像素不应变。

仓库的开发服务器（`npm run dev`）跑的是你这次检出的构建：它把页面里的引擎地址换成了本地的。提交的页面本身从引擎版本的标签在 CDN 上的 `dist/` 取两个 wasm 构建——地址写在页面的 `<meta name="a3dfm-engine">` 里，和插件 `engine.json` 的 `cdn` 是同一个，发新的引擎版本时一起改。

### 1.3 两个构建怎么选

同一份源码构建两次。`engine-gc.wasm` 需要 WasmGC，是给当前的浏览器的；`engine.wasm` 在任何 WebAssembly 实现上都能跑。两者给出的摘要、计划与固化的场景逐字节相同，所以选哪个是设备的事：`load_agent_field(gcUrl, plainUrl)` 自己判断；在 Node 里（agent 插件就是这么做的）`plugin/lib/engine.mjs` 的 `engineBytes()` 用同一条规则——这个运行时跑不了 WasmGC 就回落，并说一声。

### 1.4 给 MoonBit 工程用（wasm）

引擎本身是 MoonBit 写的，它的 wasm 包在 MoonBit 的包管理（[mooncakes.io](https://mooncakes.io)）上：`asdshuaishuai/a3dfm`，版本号与引擎是同一个写法——`0.0.0-alpha.26.12.29`，预发布（推上去与从登记表取回的读数在《发布说明》的历史 7）。在你的工程里三步：

```
# 1. moon.mod 的 import 段里写上依赖（moon add asdshuaishuai/a3dfm 写的就是这一行）：
#   import {
#     "asdshuaishuai/a3dfm@0.0.0-alpha.26.12.29",
#   }
# 2. 工程根上加一个 moon.work，把登记表下来的那份变成工作区成员：
#   members = [ ".", ".mooncakes/asdshuaishuai/a3dfm" ]
# 3. 构建一次：
moon build --target wasm-gc --release
# 引擎：_build/wasm-gc/release/build/asdshuaishuai/a3dfm/packages/wasm/wasm.wasm
#（--target wasm 是另一个构建；接法与第 2 节一样）
```

第 2 步不能省。不写 `moon.work`，登记表来的依赖不会被构建成产物（`moon build` 只给出你的工程自己的东西）；把引擎链接进你自己的模块也不行——wasm-gc 上引擎的导出被裁掉，只剩 `_start`；wasm 上依赖包的链接选项到不了最终的模块，内存从 1 页起，而引擎自己构建时是 2562 页（它按固定的地址读写线性内存）。这是 `moon 0.1.20261218` / `moonc v1.0.0-rc3` 上的做法；工具链换了，以 `node scripts/check/native.mjs` 为准——它就是按一个登记表用户的做法核的。

**顺序照 1、2、3 来。** `moon add` 把包取到工程的 `.mooncakes/` 里，第 2 步指的成员才在。import 段是手写的话，`moon add` 不会再取包（它说这个依赖已经在），`.mooncakes/` 里还没有那个目录——这时先 `moon build` 或 `moon check` 一次把依赖取下来，再加 `moon.work`；反过来，第一次构建报的是 `failed to resolve workspace member .mooncakes/asdshuaishuai/a3dfm`（2026-12-29 实测）。

- **只支持 wasm**（`wasm` 与 `wasm-gc`）：包里是 `packages/core`（`fixed`、`assets`、`ml`）与 `packages/wasm`，wasm 包声明的是 `wasm+wasm-gc`。JavaScript 后端与原生后端都不在支持里——接网页用的 `runtime.js` 是给 JavaScript 后端的桥，不在包里，仍从发布页、CDN、npm 的 archive 或 npm 包取。
- **同一份引擎**：用仓库钉住的同一套工具链（`.toolchain-version`）构建，得到的 wasm 与仓库自己构建的同一个包逐字节相同；经仓库的运行时跑同一批命令，状态哈希与计划哈希也相同（2026-12-24 从登记表取包实测，两个目标都是）。发布页上的那两个文件比它多一个写着许可的自定义节。
- **从 MoonBit 里直接调**：`packages/wasm` 导出的就是第 3.4 节那组函数，线性内存的布局在 `packages/core/abi.mbt`。做法就是上面这三步——让引擎作为它自己的模块构建出来，再从 JavaScript 那一侧按第 2 节接。

## 2. 接进网页

### 2.1 最小示例

要什么：一个带 WebGPU 或 WebGL2 的浏览器（验证过 Chromium 内核：Chrome / Edge；Firefox 161 与 162 在 WebGL2 上也读过展厅，见第 9 节），一个静态服务器（模块脚本、`fetch` 与 wasm 不能从 `file://` 加载）。把 `engine-gc.wasm`、`engine.wasm` 与 `runtime.js` 放在同一个目录：

```html
<!doctype html>
<html lang="zh-CN">
  <head><meta charset="utf-8"><title>a3dfm 最小示例</title></head>
  <body>
    <canvas id="view" width="768" height="480" style="width:768px;height:480px"></canvas>
    <script type="module">
      import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "./runtime.js";

      let canvas = document.querySelector("#view");
      // 引擎有两个构建：有 WasmGC 的设备取 engine-gc.wasm，其余取 engine.wasm，加载器自己判断
      const engine = await load_agent_field("./engine-gc.wasm", "./engine.wasm");

      // WebGPU 优先。没有 WebGPU 时它不报错、而是回一个空值；试过 WebGPU 的画布要换一张新的才能拿到 WebGL2
      let renderer = null;
      try {
        renderer = await create_webgpu_renderer(canvas);
      } catch (error) {
        /* 没有 WebGPU */
      }
      if (!renderer) {
        const fresh = canvas.cloneNode();
        canvas.replaceWith(fresh);
        canvas = fresh;
        renderer = create_webgl2_renderer(canvas);
      }
      if (!renderer) throw new Error("这个浏览器既没有 WebGPU 也没有 WebGL2");

      engine.setRenderer(renderer);
      engine.frameSize(768, 480);
      engine.reset(1);
      engine.spawn({ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5], color: 0xE07030 });
      engine.camera([2.4, 1.8, 3.2], [0, 0.4, 0]);

      // 一帧是三步：renderAt 给出计划，build_render_graph 给出通道图，render 提交；量时间或截图之前先等 finish
      const plan = engine.renderAt(0);
      renderer.render(plan, build_render_graph(plan));
      await renderer.finish();
      console.log(engine.observe());
    </script>
  </body>
</html>
```

这次的发布物在两个后端、两个构建上照着它跑过：四种组合都是 1 个实体、`stateHashHex` 是 `5288a5ed703e8e6c`、画面中央一个橙色的球。看到别的，先查文件是不是齐的、有没有被改过。

**直接从 CDN 引入。** 不想把三个文件放进工程，就让页面从一个 CDN 加载它们。发布的三个文件随发布的标签提交在 `dist/` 里，镜像 GitHub 的 jsDelivr 直接取得到，并带着跨域头；最小示例只改三处地址：

```html
<script type="importmap">{ "imports": { "a3dfm": "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.29/dist/runtime.js" } }</script>
<script type="module">
  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm";
  const base = "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.29/dist/";
  const engine = await load_agent_field(`${base}engine-gc.wasm`, `${base}engine.wasm`);
  // 其余与上面相同
</script>
```

地址里是引擎的标签 `alpha.26.12.29`——标签就是版本号：三个文件随它提交在 `dist/` 里，字节与发布页相同，文件里“对应源代码”一行写的也是它。这样接出来的页面在软件渲染的无头 Chromium（WebGL2）上跑过：1 个实体、`stateHashHex` 是 `5288a5ed703e8e6c`，画面中央一个橙色的球。

**通过 npm 和构建工具。** 有构建的工具链（Vite、webpack……）就装发布页上的 npm 包，不需要发包：

```sh
npm install https://github.com/asdshuaishuai/a3dfm/releases/download/alpha.26.12.29/a3dfm-0.0.0-alpha.26.12.29.tgz
```

纯 HTTPS：不用 git、不用 ssh、不用 npm 仓库（`github:…` 简写和 `git+https://…` 会让 npm 先用 ssh 去探 GitHub，在有 ssh agent 却没有 GitHub 公钥的机器上直接失败）。装好以后引擎在 `node_modules/a3dfm/dist/`；以 Vite 为例，两个 wasm 用 `?url` 取地址：

```js
import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm/dist/runtime.js";
import withGc from "a3dfm/dist/engine-gc.wasm?url";
import plain from "a3dfm/dist/engine.wasm?url";

const engine = await load_agent_field(withGc, plain);
```

其余与上面相同。这样接出来的工程（Vite 8，装的就是这个包）构建后在真机浏览器里跑过，读数相同。想要页面上没有 wasm 文件，用包里的单文件：第 2.5 节。agent 替你接的话是 `node plugin/bin/a3dfm.mjs engine install`：它在 npm 工程里跑的是同一个标签的 archive（`…/archive/refs/tags/alpha.26.12.29.tar.gz`），装出来的三个文件相同；单文件照第 2.5 节自己装包（第 7.1 节）。

### 2.2 一帧是三步

```js
const plan = engine.renderAt(tick);               // 这个 tick 的计划：求值轨道、剔除、排好绘制
renderer.render(plan, build_render_graph(plan));  // 按通道图提交给 GPU
await renderer.finish();                           // 等 GPU 做完
```

- **时间由你推进**：引擎不自己走。播放时把墙上时钟换算成整数 tick，每个新 tick 调一次 `renderAt`；同一个 tick 调两次得到同一份计划。
- **量时间、截图之前先 `await renderer.finish()`**：`render()` 返回只说明命令提交了。WebGL2 上 `finish()` 是一次像素读回，WebGPU 上是等队列排空。
- **`renderer.backend`** 是 `"webgpu"` 或 `"webgl2"`；`renderer.features` 声明这个渲染器有什么、缺什么，两个后端声明同一组键。

### 2.3 帧尺寸与质量

- `engine.frameSize(width, height)`：计划按哪个尺寸排（64 的倍数，最大 1920×1080，默认 768×480）。它是运行时状态，不进状态哈希，`reset` 也不动它；画布显示多大由 CSS 决定，所以小的帧尺寸就是内部降分辨率。
- `renderer.setQuality({ ... })`：渲染器的质量声明，是渲染器状态而不是场景状态。它是**整份**的：没点名的开关保持原样，所以一次把要靠的都写上。能用哪些杠杆、各是什么意思，`quality_levers()` 列出来，`llms.txt` 的 `quality` 专题写成文字；`inspect({ topic: "quality" })` 是同一份。

展厅页的三档（`agentfield.setQuality(name)`，是页面层的；接进自己的网页时可以照它写自己的声明）：

| 档 | 内部分辨率 | 关着的 | 体积 | 各向异性 |
| --- | --- | --- | --- | --- |
| `interactive` | 0.5 | SSR、AO、bloom、软阴影、视差遮挡、折射、场景间接光 | 0.25 倍分辨率，28 步 | 2 |
| `preview` | 0.75 | SSR、软阴影、场景间接光 | 0.5 倍，48 步 | 8 |
| `final` | 1 | — | 0.5 倍，64 步 | 16 |

内部分辨率低于显示尺寸时，帧由一份**声明式的跨帧渲染历史**重建到显示尺寸：同样的帧序列永远给出同样的帧；一段影片的第一帧（seek 之后的头一帧）不留之前的东西，永远相同。

### 2.4 加载固化的场景

程序化建模贵的场景可以写出去一次、以后直接加载：

```js
const { code, bytes } = engine.exportBundle("暮光港湾");   // 存成文件
const loaded = engine.importBundle(bytes);                 // 整个替换当前场景
```

- 一个 bundle 是世界、网格与贴图存储的内容、tick、三份规范化摘要与标签。读回时引擎把摘要重算一遍：不是 bundle、被截短、对着别的协议或计划号、或者算不出自己的**世界摘要与安装摘要**的，一律拒绝（`ERR_MALFORMED`），场景原样不动；计划摘要随 bundle 留作固化方的记录，不要求重现——计划是帧的，导入方的帧是导入方自己的。（`alpha.26.12.24` 及之前的引擎连计划摘要也要求重现，所以只有帧大小恰好是 768×480 的引擎能导入；`alpha.26.12.25` 起改掉。）
- 加载来的场景保有它被写出时的身份：`stateHashHex`、`installHashHex` 与世界、安装两份规范化摘要都是建模当时的，与帧大小无关；计划摘要在固化时的那个帧里也是。
- **不要手改 bundle**；引擎或场景变了之后重新烘焙。它说的是制作它时的协议与计划号。
- 仓库的 `npm run bake` 给展厅的每一章写 bundle（逐章读回校验后才落盘），线上页面从产物加载（世界树在页面里 9.7 s → 1.85 s）。自己的网页要缓存，自己存（页面用的是 Cache Storage）。

### 2.5 只用一个文件

包里的 `dist/a3dfm.js`（入口 `a3dfm/embedded`）把引擎嵌在运行时里：`runtime.js` 原样在前，末尾多一个导出 `embedded_engine_url`——WasmGC 构建的 `data:` 地址。页面只取这一个文件，不用再说 wasm 在哪：

```html
<script type="importmap">{ "imports": { "a3dfm/embedded": "./node_modules/a3dfm/dist/a3dfm.js" } }</script>
<script type="module">
  import { load_agent_field, embedded_engine_url, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm/embedded";
  const engine = await load_agent_field(embedded_engine_url, embedded_engine_url);
  // 其余与上面相同
</script>
```

有构建工具的工程不用 import map，`import … from "a3dfm/embedded"` 打出来是一个脚本块，构建产物里没有 wasm 文件。这样接出来的工程（Vite 8）在真机上跑过，读数与三个文件相同。

- **只带 WasmGC 构建**：有 WasmGC 的浏览器才加载得了（第 1.3 节）；没有的地方用三个文件，它们会回落到 `engine.wasm`。
- **加载仍走引擎自己的加载器**：`fetch` 读 `data:` 地址，WasmGC 的探测与报错和取文件时一样。Node 的 `fetch` 不读 `data:` 地址：在 Node 里从 `embedded_engine_url` 解出字节，交给 `create_agent_field`。
- **体积**：`a3dfm.js` 4 656 037 字节，gzip 后 711 278 字节，一个请求；`runtime.js` 与 `engine-gc.wasm` 分开传是 667 198 字节、两个请求。经 Vite 8.4.6 打包后 gzip 分别是 510 596 字节（一个脚本块）与 465 821 字节（脚本块 331 527 加 `engine-gc.wasm` 134 294）。多的那一份是 base64，gzip 压回了大半。
- 它不在标签的树里，CDN 上没有，只在 npm 包里；`alpha.26.12.25` 起有这个包。给自己检出的构建要一份：`npm run embed` 写出 `demo/web/a3dfm.js`。

照这一节接出来的页面（最小示例改两行——import 的来源、`load_agent_field` 的两个地址——再加一行 import map）在真机上跑过：Intel UHD 730 上的 Chromium 131（WebGPU）与 Firefox 161（WebGL2）都是 1 个实体、`stateHashHex` 是 `5288a5ed703e8e6c`、画面中央一个橙色的球，网络上只取了页面和 `a3dfm.js`。

## 3. 引擎的 JavaScript 接口

### 3.1 每条命令返回什么

```js
const result = engine.spawn({ shape: "orb", position: [0, 0.5, 0] });
// { lastError: 0, lastSpawned: 1, diagnostics: [], stateHashHex: "...", tick: 0, ... } —— 一份观察
```

命令返回的是**观察**：`lastError`（0 成功，否则是下面的错误码）、`diagnostics`（`{ code, severity, command, param, message }`，警告也在里面）、三个哈希、计数、相机与环境。被拒绝的命令**不碰状态**。

| `lastError` | 常量 | 意思 |
| --- | --- | --- |
| 0 | `ERR_NONE` | 成功 |
| −1 | `ERR_MALFORMED` | 命令的形状不对 |
| −2 | `ERR_UNKNOWN_COMMAND` | 没有这条命令、种类或属性 |
| −3 | `ERR_CAPACITY` | 某个存储满了（实体表、网格、贴图……） |
| −4 | `ERR_NOT_FOUND` | 没有这个 id 的实体或资源 |
| −5 | `ERR_INVALID_VALUE` | 值超出范围、不是数、不是整数、枚举里没有 |
| −6 | `ERR_CAMERA` | 相机位置与目标重合，或者离开了世界 |
| −7 | `ERR_BUSY` | 仍被引用着（删一个带轨道的实体、修订开着时导出……） |
| −8 | `ERR_SIM_BUDGET` | 一次调用跨不过去这么多仿真步（先 `warmSimulation`） |

### 3.2 两种写法

带配置的命令收一个对象，键见规格（`engine.material(id, { roughness: 0.3 })`）；位置参数的命令按顺序列（`engine.camera([6, 4, 8], [0, 1, 0])`）。通过 `applyScene`、`patchScene` 与 MCP 的 `applyScene` 工具，同一条命令是一个 op `{ method, args }`：配置就是那一个参数，位置参数依次排。

### 3.3 十个专题

规格表共 90 条命令，`engine.apiSchema()` 给出结构，`llms.txt` 是它的文字。先按专题找到要的那几条，再读它的 `Keys:` 与规则：

| 专题 | 条数 | 管什么 | 代表命令 |
| --- | --- | --- | --- |
| `scene` | 10 | 实体：形状、变换、父子、标签、碰撞体、锚 | `spawn`、`spawnMesh`、`move`、`parent`、`collider`、`anchor` |
| `camera` | 2 | 从哪里看 | `camera`、`cameraFocal` |
| `material` | 21 | 表面：PBR 参数、不透明度、贴图、视差、风格化 | `material`、`texture`、`normalTexture`、`transmission`、`shell`、`outline`、`ior` |
| `light` | 4 | 主光、补光、环境 | `light`、`lamp`、`environment` |
| `time` | 7 | 运动：轨道、发射器、状态时间、逆运动学 | `track`、`emitter`、`warmSimulation`、`solveIK`、`bakeIK` |
| `volume` | 2 | 散点场：云、羽流、雾 | `scatter`、`clearScatter` |
| `spacetime` | 4 | 引力透镜与吸积盘 | `spaceTime`、`celestial` |
| `mesh` | 21 | 程序化网格、烘焙、蒙皮、雕刻、UV、填色、上传与释放 | `buildMesh`、`uploadMesh`、`bakeMesh`、`paint`、`bakeTexture`、`subdivide`、`unwrap`、`sculpt`、`skeleton`、`bind` |
| `authoring` | 12 | 批量、紧凑观察、静帧、帧尺寸、预算、改进循环、固化 | `applyScene`、`patchScene`、`observeText`、`canonicalDigest`、`still`、`frameSize`、`worldBudget`、`assetBudget`、`rsi`、`exportBundle`、`importBundle` |
| `diffusion` | 7 | 实验性的学习式扩散网络，不参与渲染 | `diffusion…`（实验性，不在稳定范围里） |

### 3.4 规格表之外的核心方法

引擎对象上共 132 个方法，规格表之外的这些是日常要用的；没点到的按不稳定对待。

| 方法 | 做什么 |
| --- | --- |
| `observe()` / `observeText()` | 完整的观察 / 只回报变化的紧凑文本 |
| `reset(seed)` | 清空场景，回到 tick 0；贴图与网格的存储保留 |
| `renderAt(tick)` / `renderPlan()` | 某个 tick 的计划 / 当前 tick 的计划 |
| `tick()` / `tickRate()` | 当前 tick / 60 |
| `sampleTracks(tick)` | 每条轨道在某 tick 的值、速度与循环位置 |
| `transact(fn)` | 包一段命令：里面任何一条失败就回滚并抛出 |
| `beginRevision()` / `commitRevision()` / `rollbackRevision()` / `observeActive()` | 暂存一个修订、发布它、丢掉它 / 看现在是不是暂存态 |
| `installManifest()` | 安装清单：实体、网格（顶点与索引）、贴图、补光、环境 |
| `lint()` / `checkPhysics()` / `motionReport()` | 取景与就绪的发现 / 物理规则发现 / 运动报告。都是建议式的，不拦命令 |
| `query()` | 拾取：屏幕坐标打到哪个实体 |
| `apiSchema()` / `diagnosticCodes()` / `fieldOpcodes()` | 规格表 / 诊断码 / `bakeTexture` 程序的操作码 |
| `setRenderer(renderer)` | 绑定渲染器；`still` 与拾取要它 |
| `canonicalDigest()` | 三份 SHA-256 的回执 |

### 3.5 批量：`applyScene` 与 `patchScene`

```js
const result = engine.applyScene({
  ops: [
    { method: "worldBudget", args: [{ entities: 300 }] },
    { method: "buildMesh", args: [{ kind: "plane", width: 12, depth: 12 }] },
    { method: "spawnMesh", args: [{ meshId: 1, color: 0x26344a }] },
    { method: "spawn", args: [{ shape: "orb", position: [0, 1, 0], scale: [0.8, 0.8, 0.8] }] },
    { method: "camera", args: [[0, 3.5, 6], [0, 1, 0]] },
  ],
  seed: 1,
  canonical: true,   // 要回执时才加：它会渲染一次
});
// { code, ops, failedOp, failedMethod, created: [{ op, method, id }], diagnostics, state, canonical }
```

- `applyScene` 替换整张场景（先 `reset`，从 tick 0 开始）；`patchScene` 只改当前的。
- 整批在**一个事务**里：第一个被拒绝的 op 让整批回滚（原场景、tick、标签都留着），结果点名它是第几个、带了它的诊断。
- 一次最多 512 个 op；只收会改动场景的命令，不收 `reset`、`frameSize`、`updateMesh`、`still` 和任何读取。
- `created` 列出每个 op 造出了什么（实体的 id、网格或贴图的 id）——后面的 op 就用这里的 id。
- 依赖顺序写：网格在画它的实体之前，补光与轨道在它们的目标之后，相机与光最后。

### 3.6 诊断码

| 码 | 级别 | 意思 |
| --- | --- | --- |
| `AF101` | 错误 | 未知的命令、种类或属性 |
| `AF102` | 错误 | 命令的形状不对 |
| `AF200` | 错误 | 有一个值在命令接受的范围之外 |
| `AF201` | 警告 | 配置对象里有不认识的键（被忽略，命令照跑） |
| `AF202` | 错误 | 某个参数超出范围或不在枚举里（消息点名参数与范围；拼错的键与枚举值带“你是不是想写”） |
| `AF203` | 错误 | 相机位置与目标重合，或离开世界（每边 2^30 单位） |
| `AF204` | 错误 | 没有这个 id 的实体或资源 |
| `AF205` | 错误 | 回放时外部喂进来的网格摘要与记录的不一致 |
| `AF206` | 错误 | 仿真一次跨不过去这么多步；先 `warmSimulation` |
| `AF207`–`AF209` | 警告 | 上传的网格有零面积的三角形、非流形的边或顶点、绕向相反的面（`uploadMesh` 的 `strict` 下是错误） |
| `AF210` | 警告 | 一个读数没有覆盖场景开着的效果：辐射度的量尺读的是主着色器的默认路径 |
| `AF301` | 错误 | 某个资源上限满了（消息说怎么提） |
| `AF302` | 错误 | 实体仍被轨道、发射器、碰撞体、补光、散点场或黑洞引用；网格或贴图仍被实体使用 |
| `AF311`–`AF316` | lint | 没有东西可画；相机在实体里面；实体在视锥外；什么也看不见；画面覆盖率太低；相机离得太近 |
| `AF317` | 警告 | 时空结构的载体被画成了一个实体：用 `opacityMode: "hidden"` 藏起它 |
| `AF318` | 警告 | 一个网格超出了声明的资产预算：释放它，或声明更大的 `assetBudget` |

### 3.7 这个 alpha 算稳定的

改名或改语义时，留一个版本的兼容并在发布说明里写。

- 规格表十个专题里的八个：`scene`、`camera`、`light`、`material`、`mesh`、`time`、`volume`、`spacetime`。
- `authoring` 专题里的 `applyScene`、`patchScene`、`observeText`、`canonicalDigest`、`frameSize`、`worldBudget`、`assetBudget`。
- 规格表之外的 `observe`、`reset`、`transact`、`beginRevision`、`commitRevision`、`rollbackRevision`、`renderAt`、`sampleTracks`、`lint`、`checkPhysics`、`query`。
- `runtime.js` 的 39 个导出里接进网页用的 5 个：`load_agent_field`、`create_agent_field`、`create_webgpu_renderer`、`create_webgl2_renderer`、`build_render_graph`。
- agent 插件：MCP 的 9 个工具、命令行的子命令、规范卡与轮次的命令、场景文件的形状、判据的编号。

**不算稳定**：协议号与计划号（会升）；线性内存的布局与 `abi_constants`；`diffusion` 专题；`still` 与 `rsi` 的参数细节；`renderer.*` 的内部方法与质量杠杆；其余 34 个 `runtime.js` 导出；页面层的 `agentfield.*`（那是演示页的接口）。

## 4. 确定性、时间与修订

### 4.1 时间是结构

- **整数 tick**，每秒 60 个；`renderAt(tick)` 给出那个 tick 精确的计划，越界会抛。渲染器从不自己推进 tick。
- **运动是轨道，不是逐帧挪实体**：`engine.track({ id, target, property, kind, mode, length, ... })` 把一条轨道绑在一个实体 id 上，引擎在任意 tick 求值。`kind` 有 `keys`（关键帧，线性或平滑）、`orbit`（椭圆；`phase` 是 tick 数不是弧度）、`spring`（闭式的二阶响应）、`noise`（多倍频的值噪声），以及 `oscillate`、`rate`、`pattern`。`mode` 是 `clamp`、`loop` 或 `pingpong`；`relative: true` 让轨道加上去而不是替换。同一个 id 被几条轨道驱动时 id 最大的赢。
- **状态时间**：碰撞粒子（`emitter({ collide: true, ... })`）与跨 tick 延续的散点场（`scatter({ carry })`）走一套确定性的迭代，带指数间距的检查点。一次调用最多跨 3600 步：跨不过去返回 `AF206` 且 tick 不动，用 `warmSimulation(tick, budgetSteps)` 一段一段走过去。`observe().timeMode` 告诉你场景是 `analytic`、`stateful` 还是 `mixed`。
- **世界是 Q16.16 定点数**：喂进哈希的东西都是整数，浮点只在求值后的矩阵、网格数据与场上出现。所以整数参数就要整数（`phase: 1.5707964` 被拒绝，不会被截断）。

### 4.2 三层哈希与回执

| 名字 | 是什么 | 用来 |
| --- | --- | --- |
| `stateHashHex` | 作者写下的世界（命令写下的东西，不含 tick） | 场景的名字；变更检测 |
| `installHashHex` | 安装区加上每个被引用的网格与贴图的内容 | GPU 资源的缓存键 |
| `planHashHex` | 当前 tick 的计划（tick 混在里面） | 这一帧的名字 |
| `canonicalDigest()` | 三份 SHA-256：`worldSha256`、`installSha256`、`planSha256` | **交付时引用的回执**，跨平台同一条字节流 |

前三者是 64 位的名字，不是密码学签名；交付时引用后三者。`canonicalDigest()` 会渲染一次（小场景几毫秒，每 MiB 被引用的贴图字节约 50 ms），在会话末尾要，不要每改一次要一次；`code` 低于 0 的回执不要引用（诊断说原因）。流的定义见 [`deterministic-hash-spec.md`](design/deterministic-hash-spec.md) §5。

### 4.3 修订

- `engine.transact(fn)`：`beginRevision` → 跑 `fn` → 任何一条命令失败就回滚并抛出，否则提交。
- 自己管：`beginRevision()` 之后的命令作用在候选副本上，`observe()` 看到的是暂存态（`observeActive().staged`），`commitRevision()` 原子发布，`rollbackRevision()` 丢掉。开着修订时 `applyScene` / `patchScene` 加入这个修订而不是自己开一个；里面有一条失败，整个修订回滚并关掉。
- 回滚覆盖世界状态、标签与事务内新建的网格 / 贴图的配额；两个渲染器的 GPU 缓存按内容哈希跟随安装清单。

### 4.4 重放

同一串命令、同一个种子、同一个 tick 永远是同一份计划与同一组哈希，所以一个会话可以原样重放：MCP 的 `--log session.jsonl` 记下每次调用与它的三个哈希，`--replay session.jsonl` 在一个新引擎上重放并核对；`gym` 的会话文件每次调用都从 tick 0 重放场景与记下的步骤，观察因此是确定的。

## 5. 预算、上限与坐标

预算由作者声明，不进任何哈希（所以同一份内容在任何档位上哈希相同），`reset` 回到默认。

| 声明 | 档位 | 说明 |
| --- | --- | --- |
| `worldBudget({ entities })` | 64（默认）/ 256 / 1024 / 4096 | 世界取能装下它的最小一档；骨骼也是实体，一个细的骨架可能超过 64 |
| `assetBudget({ tier })` | `default`（默认）/ `hero` | 默认档：每个网格 8192 个顶点、贴图 1024² 以内、64 根骨骼、128 条轨道；主角档：60000 个顶点、4096²、150 根、500 条。先于它保护的资产发出（`applyScene` 里放在第一个 op） |

不随档位变的上限：128 个网格、64 张贴图（默认档合计 8 MiB）；每条轨道 1024 个键；3 盏补光（强度 0–8）；2 个散点场；一个时空结构；全场景 1024 个粒子（每个发射器 256 个）；一帧最大 1920×1080；一次批量 512 个 op。

- **满了会怎样**：`ERR_CAPACITY`（−3 / `AF301`）。网格与贴图可以释放：`releaseMesh(id)` / `releaseTexture(id)` 释放没有实体再引用的，下一次上传取最低的空闲 id；仍被引用的是 −7（`AF302`，消息点名那个实体）。删一个带轨道、补光、发射器、碰撞体、散点场或蒙皮的实体也是 −7：先清掉它们。
- **坐标**：实体、相机与主光的世界位置量程 ±2^30 单位（步长 1/65536）；计划里的位置是相对 `plan.origin` 的（相机在 ±16 内时是世界原点，否则是吸附到整单位的相机位置），要世界位置就加上它。会动、会碰、会发射的东西（轨道能带到的地方、发射器、碰撞体、补光、场）住在一个**锚**的 ±16 盒子里，`engine.anchor([x, y, z])` 把锚放在世界任何地方，一个世界只有一个。

## 6. 画面与性能

- **两个后端由同一份光照核心生成**（GLSL 与 WGSL 各一份，孪生测试逐语句守着）。`compare` 守着两个后端的成片：无贴图的场景平均差不超过 0.5 级且 99% 的像素在 16 级以内，带贴图的不超过 8 级且 88%（两个软件光栅器在缩小贴图时 mip 的舍入不同），相差超过 48 级的像素占比逐章只降不升；物理与光照另有 127 条解析判据，在两个后端上各判一遍，共 254 条判定。
- **帧时间的读法**：`renderer.render()` 返回只说明提交了，`await renderer.finish()` 之后才是做完了；真机上 WebGPU 一帧多数时间在等 GPU。
- **WebGPU 交不出帧时，展厅页自己退到 WebGL2**：这是页面层的判断（`demo/src/app_guard.mbt`），不在运行时里。一个渲染器交不交得出帧，只看设备的回答——不看适配器名，不看浏览器名，不做特性探测。WebGPU 渲染器装上之后、每次切章之后（一章的管线在它第一次被画时才建）的头三帧，`render` 包在设备的 `pushErrorScope("validation")` 里：`popErrorScope()` 给出错误，或这段时间里设备自己报了 `uncapturederror`，就是这一帧没交出来——页面换成 WebGL2 渲染器，把这一帧重画一遍，状态栏写成“WebGL2 · GPU 降级”，适配器一行的末尾写 ` · WebGPU fallback: 第一帧没有交出来，设备拒绝了它：<设备的话的第一行>`，控制台得到整段。过了头三帧，设备再报校验错误先记在适配器一行上（` · WebGPU 校验错误 N 次：…`），满三次同样退到 WebGL2。设备丢失仍走它原来那条恢复的路。浏览器没有 WebGPU、或这台机器拿不出适配器时，页面同样是 WebGL2，适配器一行写 ` · WebGPU fallback: 没有可用的 WebGPU 适配器`。自己接引擎的网页要同样的行为，照它写。
- **成本模型**：`runtime.frame_cost(plan, manifest, tier)` 不渲染就估一帧的账（26 个通道、72 个单位，在一块核显上标定过）；`agentfield.profile()` 是展厅页的逐通道计时，自己的网页要自己计时。
- **真机上的读数**（Intel UHD 730 核显，`final` 档，一帧的毫秒数，WebGL2 / WebGPU，2026-12-18 记录）：

  | 章 | 帧尺寸 | 一帧 |
  | --- | --- | --- |
  | 静态构图 `studio` | 768×480 | 8.3 / 10.4 |
  | 炉房 `forge`、物理 `physics`、太阳系仪 `orrery`、大气 `atmosphere`、太阳系 `solar` | 768×480 | 4–12 |
  | 画廊 `gallery`、鹈鹕 `pelican`、幻想城市 `city` | 768×480 | 14–23 |
  | 中庭 `atrium` | 768×480 | 17.9 / 20.6 |
  | 世界树 `yggdrasil` | 768×480 | 34.6 / 40.7 |
  | 雨夜高架桥 `rain` | 768×480 | 32.9 / 42.8（2026-12-21，机器比上面那天慢约四分之一） |
  | 透镜 `lens`、装配 `assembly` | 1536×960 | 56–75 |

  离核显上 60 fps 还远；重场景最大的一笔是不透明通道（几何与着色），`gallery`、`atrium`、`lens` 的屏幕空间反射与 `atrium`、`city`、`yggdrasil` 的体积各占一成到四成。1080p 没有在这个版本上重测。

## 7. agent 插件

### 7.1 它是什么

agent 插件是 agent 使用引擎的标准：一组使用说明、指导和管线规范（两份技能）、几个钩子，外加让它们可执行的一条命令行和一个 MCP 服务器，按 [Agent Plugins 1.1.0](https://agent-plugins.org/specification) 打包。源码项目里它就是 `plugin/` 目录（不压缩的版本），发布时打成 `a3dfm-plugin-<插件版本>.zip`。

| 件 | 是什么 | 给谁 |
| --- | --- | --- |
| `plugin.json`、`mcp.json` | 标准的清单：插件叫什么、服务器怎么起（`./bin/a3dfm.mjs mcp`） | 客户端 |
| 命令行 `bin/a3dfm.mjs` | `mcp`、`schema`、`inspect`、`lint`、`observe`、`gym`、`rsi`、`sheet`、`diff`、`visual`、`repair`、`criteria`、`tiers`、`engine`、`spec`、`hooks`、`doctor`、`version`、`help` | 写脚本的人、CI |
| MCP 服务器（`bin/a3dfm.mjs mcp`） | 9 个工具，stdio 上的 JSON-RPC 2.0，零依赖 | 模型 |
| `skills/a3dfm-scene-authoring/SKILL.md` | 搭场景的工作流与常见陷阱（英文，Agent Skills 规范） | 模型 |
| `skills/a3dfm-engine-change/SKILL.md` | 改引擎：规范先行、方向闸、三层递归、穿模清单 | 模型 |
| `hooks.json` | 《基准线》 §4 的几道闸：没有规范卡不改 `packages/`，没有带回执的通过不提交 | 客户端 |
| [`llms.txt`](../llms.txt)（仓库根） | API 规格（与 `inspect` 同源；`a3dfm schema` 打印的就是它） | 模型 |
| 判据注册表 `plugin/lib/criteria/` | 四条基准线的 60 条判据、它们的状态与背后的测试 | 人与 agent |
| [四条基准线](baselines-and-repair-workflow.md) | 基准线与属于插件的强制流程（规范） | 人 |
| 本说明 | 怎么用 | 人 |

**插件与引擎。** 插件是一组使用说明、指导和管线规范（技能），外加让它们可执行的命令行与 MCP 服务器。引擎不需要插件，插件需要引擎——它的说明和能力都是引擎赋予的，所以**插件追随一个引擎版本**（`plugin/engine.json` 的顶层：版本、三种引入方式各一条地址、三个文件的 SHA-256、它发布时说的 Protocol / Plan），并**兼容窗口里更旧的几个**（`compatible`，连同跟随的一起至多 5 个引擎版本），它的工具只在这些版本上运行：同一条命令，对检查场景的工具和对画面的页面必须是同一个意思。引擎本身是个普通的 web 依赖包，这就是普通的依赖管理——**项目怎么引入引擎，工具就怎么拿引擎**，没有第二份拷贝：

| 项目怎么引入引擎 | 工具从哪里拿 | 版本不在窗口里，或还没有时 |
| --- | --- | --- |
| **npm**：工程里有 `package.json` | `node_modules/a3dfm/dist/`，从 GitHub 的标签或引擎发布页上的 npm 包装进来的，包管理器放哪儿就读哪儿 | `a3dfm engine install` 跑工程自己的包管理器（npm / pnpm / yarn / bun，按 `packageManager` 或锁文件认），把引擎带到跟随的版本；工程里的引擎比插件知道的还新时它不动——那时该更新的是插件 |
| **CDN**：页面里 `import … "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@<引擎版本>/dist/runtime.js"` 这样的地址 | 页面里那个地址，不换成别的，网络断了同一个地址再试一次；取回后按 SHA-256 核对，缓存在 `PLUGIN_DATA` 下（没有 `PLUGIN_DATA` 就在系统临时目录）；地址里没写版本的，每次工具启动都重新取 | 指出页面引的是哪个版本；`a3dfm engine install --rewrite` 把地址改成跟随的版本（更新的不回退） |
| **离线**：三个文件打进工程里 | 工程里那三个文件 | `a3dfm engine install` 用跟随版本的文件原地替换；本地已有核对过的拷贝就先用它，没有才去发布页取 |

页面写了它加载什么，就以页面为准。工程里还没有引擎时，工具**不私自下载一份自己用，而是拒绝并说清下一步**：`a3dfm engine install` 按工程的方式把它集成进去——有 `package.json` 的走包管理器；没有的从发布页取三个文件放进 `engine/`，并给出页面加载它的几行；`--way cdn` 只给页面要加的几行（import map 与 wasm 的地址）。这之前有两个例外，给开发和离线用：环境变量 `A3DFM_ENGINE_HOME` 指的目录（里面放着 `runtime.js`、`engine-gc.wasm`、`engine.wasm`，同样按窗口核对），和仓库检出里的 `_build`（`npm run build` 之后，插件和引擎一起开发的地方）。

**版本不兼容时**（用户 2026-12-23 定：插件兼容 5 个版本的引擎迭代，破坏性升级之后要提醒 agent 去升级）。窗口外的引擎，工具拒绝并提醒该升级哪一边：比窗口旧或跨过了一次引擎的破坏性改动——**升级引擎**，`a3dfm engine install` 按工程自己的方式升；比插件知道的还新——**更新插件**，引擎不降级；名字在窗口里但文件不是——改过了，或从别的源码构建的。检出里的 `_build` 不是任何已发布的版本，所以核对的是它的 ABI：构建说的 Protocol / Plan 必须等于 `engine.json` 的 `abi`（这份插件的文字与工具所依据的那一对）；不等——引擎做了破坏性改动而插件没跟上——每个工具都拒绝，提醒把插件先跟上去（把构建现在说的那一对写进 `abi`，再 `npm run llms`），或者检出插件跟随的那个引擎版本。命令行里是退出码 1 的一行 `error: …`；MCP 里是工具的结果（`isError: true`），服务器照常活着，模型读得到、转述得出。

> 三种引入都不经过 npm 仓库。引擎的三个文件随引擎的标签提交在 `dist/` 里：镜像 GitHub 的 CDN 直接取得到（`https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.29/dist/`），npm 工程装这个标签的 archive（`https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.29.tar.gz`，纯 HTTPS），或引擎发布页上的 npm 包（`a3dfm-0.0.0-alpha.26.12.29.tgz`，`alpha.26.12.25` 起有）。在标签上重新构建得到的是同样的字节。`a3dfm` 至今没有发到 npm 仓库——包的版本就是 `0.0.0-alpha.26.12.29`（npm 只认 semver，`package.json` 里就是这么写的）；不发也三种都能走。

`node bin/a3dfm.mjs doctor` 说这份插件追随哪个引擎版本、窗口里还有哪些、项目里的引擎在不在窗口里、引擎能不能加载，退出 0 就是好了。

**还在路上的**：60 条判据里 18 条有检查，其余是先红、需补或现无（`criteria list` 看每一条的状态）。强制流程那一层（规范卡、方向闸、三层递归、钩子）在插件里，第 7.11 节。

### 7.2 安装

三种装法，装完是同一套东西：

1. **支持 Agent Plugins 的客户端**：把插件目录（zip 解压出来的 `a3dfm/`，或仓库里的 `plugin/`）交给它。它读 `plugin.json`，按 `mcp.json` 起服务器，按 `hooks.json` 跑钩子，`skills/` 里的技能按 Agent Skills 规范加载。
2. **ZCode、Claude Code 这一类**：它们读的是 `.claude-plugin/plugin.json` 那一套，插件目录里放了一份薄的（`.claude-plugin/plugin.json`、`.mcp.json` 与 `hooks/hooks.json`），指向同一套技能、同一个入口、同一批钩子。
3. **任何 MCP 客户端，手工配**（`<plugin>` 换成插件目录）：

   ```json
   { "mcpServers": { "a3dfm": { "command": "node", "args": ["<plugin>/bin/a3dfm.mjs", "mcp"] } } }
   ```

要 Node.js 22 或更新，零依赖。Windows 上命令行写 `node bin\a3dfm.mjs …`。

**用仓库**：克隆并 `npm run build`，然后 `npm run agent -- <子命令>`、`npm run mcp`。仓库里多两样：展厅页（`sheet` 与 `visual` 要在它里面画）与判据背后的检查（`criteria run`）。`node scripts/dev/pack.mjs` 把 `plugin/` 里已提交的文件打成 `a3dfm-plugin-<插件版本>.zip`（名字就是 HEAD 上插件的标签），挂在插件标签的发布页上。

三步验证（插件或仓库都一样；示例场景在插件里是 `scenes/orbital.mjs`，在仓库里是 `plugin/scenes/orbital.mjs`）：

```sh
node bin/a3dfm.mjs doctor
node bin/a3dfm.mjs engine
node bin/a3dfm.mjs lint scenes/orbital.mjs --tick 60
node bin/a3dfm.mjs mcp --tools
```

### 7.3 MCP

手工配置时在客户端里加一个服务器（7.2 的第 3 种）；走插件的客户端不用配，它按 `mcp.json` 自己起。

服务器同时说两个时代的协议（2026-12-23 对着 MCP 2026-07-28 的原文逐条核对过）：

- **2026-07-28**：没有握手。每个请求在 `params._meta` 里带两个必需的字段——`io.modelcontextprotocol/protocolVersion` 与 `io.modelcontextprotocol/clientCapabilities`（客户端没有能力就传 `{}`）；缺后者是 `-32602`，不支持的版本是 `-32022`（`data.supported` 列出支持的版本）。`server/discover` 回它支持的版本、能力、身份和一段使用说明。
- **2025-11-25 及更早**：`initialize` 握手，之后 `tools/list`、`tools/call` 不带 `_meta`；握手之前发来的请求是 `-32600`（标准的 JSON-RPC 码：这一版把 `-32000`…`-32019` 划给旧实现，要求新实现不再用），探测 `server/discover` 是 `-32601`——两个都不是“现代错误”，所以同时会两个时代的客户端据此回退到握手。

id 必须是字符串或整数、不得为 `null`（`-32600`）；通知一律不答。被引擎拒绝的工具调用是 `isError: true` 加诊断——模型能照着修；协议错误才是 JSON-RPC 错误。**取消**（`notifications/cancelled`）：还在排队的请求被取消就跳过，正在等引擎加载或等浏览器的请求被取消就不答；引擎本身是同步的，一次计算一旦开始会跑完。

**场景是进程的状态。** 一个服务器进程就是一个场景会话（`observe` 的“自上一次以来”以进程为准）。协议本身是无状态的，不会替对话传上下文，所以不要让互不相干的几段对话共用一个进程。

| 工具 | 参数 | 做什么 |
| --- | --- | --- |
| `inspect` | `topic?` | 不带专题：能问什么。带专题：那一段规格（键、范围、规则）。另有 `examples`、`diagnostics`、`lint`、`criteria`、`field`、`quality` |
| `applyScene` | `ops`，`mode`，`seed`，`canonical` | 建或改场景：`replace`（默认）先清空、从 tick 0 开始；`patch` 改当前的。整批原子，第一个被拒的 op 让整批回滚并被点名 |
| `observe` | `all?`，`mesh?` | 相对上一次观察的变化；`all` 列全部，`mesh` 列一个网格的顶点位置（蒙皮权重跟着它） |
| `tx` | `action` | `begin` → `applyScene`（加入开着的修订）→ `commit` 或 `rollback` |
| `gym` | `action`，`ticks`，`seed` | `step` 推进 tick（负数回退）并报告什么动了；`reset` 清空 |
| `rsi` | `spec?`，`autoRepair?`，`maxRounds?` | 一次受控改进：给 `spec`，或 `autoRepair: true` 修取景与物理的发现 |
| `sheet` | `ticks`，`out?`，`image?`，`backend?`，`quality?`，`ref?`，`sideBySide?`，`diffOut?`，`gate?` | 接触表；给 `ref` 就做像素对比。**慢**（一帧几秒），要展厅页与验证浏览器 |
| `criteria` | `action`，`ids?`，`prefix?`，`status?` | `list`、`run`、`receipt` |
| `spec` | `action`，`project`，`slug?`，`options?` | 改引擎的规范卡与轮次：`open`、`status`、`start`、`end`、`revise`、`close`（第 7.11 节）；`project` 是仓库的绝对路径 |

**读一份回答**：头一行 `ok seq=… rev=… tick=… entities=… state=<哈希>`，下面是变化（`+` 加了、`~` 变了、`-` 删了）、相机、光、环境、计数，最后 `created:` 列出每个 op 造出的 id。开着修订时头一行有 `staged`。`sheet` 与像素判据在仓库之外回答“这里没有展厅页”，`criteria run` 回答“检查在仓库里”——都是 `isError`，不是崩溃。

**会话日志**：`node bin/a3dfm.mjs mcp --log session.jsonl` 把每次调用连同它的三个哈希记下（文件已存在则拒绝）；`mcp --replay session.jsonl` 在新引擎上重放改动了东西的调用，第一个哈希不同就失败。

每个工具的输入 schema 都是闭合的（`additionalProperties: false`）：工具不收的参数会按名字拒绝，并列出它收什么——拼错的参数不会被静默忽略。`observe` 与 `inspect` 标了 `readOnlyHint`，会逐次确认的客户端不必为它们问。

### 7.4 命令行

每条命令和每个参数写在 `plugin/lib/cli.mjs` 的头注释里，也只有那里：`node bin/a3dfm.mjs help <命令>`（或 `<命令> --help`）印出这条命令自己的那几行；不带参数运行打印用法，`--version`（`-v`）印版本。命令不收的参数会被拒绝并给出最接近的那个（`--tickk` → `did you mean --tick?`），所以没有哪个参数会被静默忽略；一条测试钉住“代码读的参数”与“说明写的参数”是同一组。

```sh
node bin/a3dfm.mjs mcp [--log session.jsonl] | --replay session.jsonl | --tools   # MCP 服务器
node bin/a3dfm.mjs schema [--json]             # 规格（与 llms.txt 同一份）或 JSON
node bin/a3dfm.mjs inspect [topic]             # 按专题读规格，与 MCP 的 inspect 同一份文本
node bin/a3dfm.mjs lint scene.mjs [--tick N] [--readiness] [--stretch-budget N] [--json]
node bin/a3dfm.mjs observe scene.mjs [--tick N] [--json]
node bin/a3dfm.mjs gym reset scene.mjs --session ep.json [--ticks N] [--watch id,id] [--compact]
node bin/a3dfm.mjs gym step --session ep.json --ticks N [--actions '<json>'] [--watch id,id] [--compact]
node bin/a3dfm.mjs rsi scene.mjs --spec spec.json [--target N] [--tick N] [--tier interactive|preview|final] [--json]
node bin/a3dfm.mjs sheet scene.mjs --ticks 0,30,60 [--out file.png] [--backend webgl2|webgpu] [--session ep.json]
                                         [--quality final|preview|interactive] [--grid] [--width 768] [--height 480] [--columns 3]
node bin/a3dfm.mjs diff actual.png reference.png [--out diff.png] [--max-mean N] [--max-diff N] [--min-within16 N]
                                         [--min-ssim N] [--min-psnr N] [--min-iou N] [--min-edge-iou N] [--json]
node bin/a3dfm.mjs visual scene.mjs --ref reference.png [--tick N] [--backend webgl2|webgpu] [--session ep.json] [--out frame.png] [--diff-out diff.png]
                                         # 阈值与 diff 相同
node bin/a3dfm.mjs repair scene.mjs [--tick N] [--max-rounds N] [--json]
node bin/a3dfm.mjs criteria list [TM|PH|MO|CC] [--status 现有] [--json]
node bin/a3dfm.mjs criteria run <id|TM|PH|MO|CC|all> [--status 现有] [--browser] [--json]
node bin/a3dfm.mjs criteria receipt [--out file.json] [--browser]
node bin/a3dfm.mjs criteria doc
node bin/a3dfm.mjs tiers                    # 页面的质量档，JSON
node bin/a3dfm.mjs engine [install [--way npm|cdn|offline] [--dir D] [--rewrite] | forget]   # 跟随的引擎版本与窗口、项目里有什么、工具从哪里加载；install 把项目带到跟随的版本
node bin/a3dfm.mjs spec open|status|round|revise|close …   # 改引擎的规范卡与轮次（第 7.11 节）
node bin/a3dfm.mjs hooks status|off|on       # 钩子在不在管；off 是给人的开关
node bin/a3dfm.mjs doctor [--json]             # 这份插件是什么、追随的引擎版本、项目里的引擎在不在窗口里、能不能加载
node bin/a3dfm.mjs version [--json]
node bin/a3dfm.mjs help <命令>              # 这条命令自己的说明；不带命令印用法。--version 与 --help 在任何命令之前就读
```

退出码：0 正常；1 有错误的发现或场景失败；2 环境不可用或用法错误（没有命令、命令或参数不存在）。`schema`、`inspect`、`lint`、`observe`、`gym`、`rsi`、`repair`、`diff` 与判据的 Node 那一半只要 Node 和引擎（引擎从哪里来见 7.1）；`sheet`、`visual` 与像素判据还要展厅服务器（`DEMO_URL`，默认 `http://127.0.0.1:4173/`）和一个带 DevTools 端口的浏览器（`CDP_URL`，默认 `http://127.0.0.1:9333`；`node scripts/check/browser.mjs software` 起一个）。

### 7.5 场景文件

一个场景文件默认导出一个以引擎为参数的函数：

```js
// plugin/scenes/orbital.mjs
export default (engine) => {
  engine.reset(7);
  engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [8, 0.25, 8], color: 0x26344a });
  const core = engine.spawn({ shape: "orb", position: [0, 0.8, 0], scale: [0.6, 0.6, 0.6], color: 0xffb86b }).lastSpawned;
  const moon = engine.spawn({ shape: "orb", position: [2, 1, 0], scale: [0.2, 0.2, 0.2], color: 0xffffff }).lastSpawned;
  engine.lamp({ target: moon, color: 0xcfe4ff, intensity: 1.2 });
  engine.track({ id: 1, target: moon, property: "position", kind: "orbit", mode: "loop", length: 240, centre: [0, 1, 0], radii: [2, 2], period: 240 });
  engine.camera([4.5, 3.2, 6], [0, 0.6, 0]);
  engine.light([-4, 8, 5], 0xfff1d6);
  engine.environment({ skyStrength: 0.5, shadowSoftness: 0.5, aoStrength: 0.3 });
};
```

仓库里带六个示例：`orbital.mjs`（轨道与发射器）、`lingering.mjs`（跨 tick 延续的场）、`unwrap.mjs`（UV 参数域）、`forms/`（七类形态的参照）、`figures/`，以及 `broken.mjs`（各种写错的目录，测试拿它对照）。`llms.txt` 的 `## Worked scenes` 有三个写成 op 的完整场景，`## Self-repair` 是常见的诊断与修法。

`lint` 与 `observe` 的样子：

```text
$ node plugin/bin/a3dfm.mjs lint plugin/scenes/orbital.mjs --tick 60
tick 60: 4 entities, 4 in view, frame coverage 100.0%
readiness topology: not-applicable; no meshes to report
…
no errors

$ node plugin/bin/a3dfm.mjs gym reset plugin/scenes/orbital.mjs --session ep.json --ticks 60 --compact
ok seq=15 rev=30 tick=60 entities=4 state=365d02e455b8662f
~ e2 scale=[0.6029, 0.6184, 0.5963] rotation=[0.0000, 1.5708, 0.0000]
~ e3 position=[0.0000, 1.0000, 2.0000]
unchanged: 2 entities and world
```

### 7.6 工作流

`plugin/skills/a3dfm-scene-authoring/SKILL.md` 是给模型读的完整版。循环是：

1. `inspect` 一次不带专题：看能问什么。
2. `inspect({ topic })` 读这个场景要的那几段，**只读那几段**；写一个 op 之前先读它的专题，不猜键、枚举与范围。
3. **一次** `applyScene` 发整张场景，按依赖顺序。
4. 读回答：它点名了什么，就 `inspect({ topic: "lint" })`。
5. 一次 `applyScene`（`mode: "patch"`）修掉它指名的。
6. 运动写进场景的轨道里，然后 `gym` 的 `step` 看什么动了。
7. `sheet` 只用来判断取景与光（一帧几秒），不要每改一次就画。

**硬规矩**（引擎与插件一起守的）：

- 没有什么是逐 tick 挪实体做出来的动画；会动的东西是轨道，`gym` 走时间。
- 一条被拒绝的命令什么也不改，诊断点名参数与范围；修那一个参数，不要绕。
- **穿模是接触标准的头一条**：要移动、碰撞、把两个表面凑到一起的改动之前，跑它涉及的判据；把表面凑到一起的场景，在它的不穿模判据跑过之前不算做完（`baselines.md` §2.4 的七对、§4.8 的规避清单）。
- 交付时引用 `canonical: true` 的回执里的三份 SHA-256，不引用 64 位的名字。

### 7.7 `gym`：确定性的观察循环

```sh
node plugin/bin/a3dfm.mjs gym reset scene.mjs --session ep.json --ticks 60
node plugin/bin/a3dfm.mjs gym step --session ep.json --ticks 60 --actions '[{ "method": "camera", "args": [[6, 4, 8], [0, 1, 0]] }]'
```

会话文件记下场景与每一步（tick 数、动作）。**每次调用都从 tick 0 重放场景与记下的步骤**，所以同一个会话永远给出同样的观察。观察带 `replayEnvelope`：`timeMode`、`simDigestHex`、`externalFeedDigest`（外部推进来的网格内容的滚动摘要，没有就是 `null`）。一步可以带 `expectedFeedDigest`，与重放对不上是 `AF205` 错误（退出 1）；第一次见到的摘要会写回会话文件。`--compact` 打 `observeText` 的文本，`--watch id,id` 只看几个实体。

### 7.8 `rsi`：受控改进

目标能写成数的时候（主体在相机的目标上、粗糙度 0.35、中央探针落在主体上），让引擎搜而不是手工循环：

```json
{ "target": 3, "metrics": [{ "kind": "distance", "from": "target", "to": "cameraTarget", "goal": 0, "weight": 1 }],
  "mutations": [{ "op": "camera", … }], "budget": { "rounds": 40 }, "acceptance": { "threshold": 0.01 } }
```

候选一律在暂存修订上求值，分数更好才提交，所以一次运行不会把场景弄得更差；它在目标、阈值或预算处停下。它给结构打分（拾取、lint、物理、成本模型、解析辐射度），**从不读像素**，所以不需要 `sheet`。取景（`AF312`–`AF316`）与物理（`floating` / `overlap`）的发现不想写完整 spec，就 `repair scene.mjs` 或 `rsi({ autoRepair: true })`。Spec 的全貌在 `inspect({ topic: "authoring" })` 的 `rsi` 下。开着修订时 `rsi` 被拒绝：先提交或回滚。

### 7.9 视觉闭环

- `sheet scene.mjs --ticks 0,30,60 --out sheet.png [--quality interactive]`：接触表。`--quality` 用页面一档的声明画（默认 `final`）；内部分辨率低于基准尺寸的档位把基准尺寸显示出来，所以取景用 `interactive` 迭代，判断光与跑门禁用 `final`。
- `diff actual.png reference.png`：两张图逐像素比（PSNR、SSIM、剪影 IoU、边缘 IoU、差异热图），可以给阈值。
- `visual scene.mjs --ref reference.png`：渲染一帧并与参考图比；`--max-mean`、`--min-ssim`、`--min-iou`、`--min-edge-iou` 四个阈值是确定性的像素回归门禁（不给阈值只报告不判定）。两个后端之间不是逐位相同的，阈值要按容差给。
- `repair scene.mjs [--tick N] [--max-rounds N]`：在 lint 与物理的发现上自动修复，走的是 `rsi` 的 `autoRepair`，所以不要页面、不要浏览器，插件里也能用；修完仍有 lint 错误或物理发现时退出 1。

### 7.10 判据与规范

四条基准线各有编号的判据：`TM` 时空结构、`PH` 物理规则、`MO` 运动规则、`CC` 接触与碰撞。每一条有状态——`现有`（有检查守着）、`部分`、`需补`、`先红`（故意红：测试标着 todo，机制没做）、`现无`、`不排`。

```sh
node plugin/bin/a3dfm.mjs criteria list                 # 全部，带状态
node plugin/bin/a3dfm.mjs criteria run TM               # 时空结构这一族背后的测试与判据；失败退出 1
node plugin/bin/a3dfm.mjs criteria run all --browser    # 连像素判据一起（要验证浏览器）
node plugin/bin/a3dfm.mjs criteria receipt --out r.json # 全部跑一遍，带提交、工作树与环境
```

判据背后的检查是仓库自己的：`node --test` 的测试（按名）、`scripts/check/gpu.mjs physics` 的解析判据、真机上 `gpu.mjs cost --scene all` 的帧（TM-12）。注册表点名了一个测试文件里没有的测试，是一条失败——注册表不能指向空处。一个 `fail` 是引擎的事（或者注册表点名了已经不在的测试），只改注册表修不好它。

`baselines.md` 是规范：四条基准线要什么、接触标准与穿模的七对、属于插件的强制流程（规范卡、方向闸、三层递归）、规避清单，以及插件可以调用的引擎能力。

### 7.11 改引擎：规范卡、轮次与钩子

改引擎自己的代码（`packages/`、判据注册表）有它的一份技能 `plugin/skills/a3dfm-engine-change/SKILL.md`，规范在[四条基准线](baselines-and-repair-workflow.md) §4：规范先行、方向闸、三层递归。状态只有一个文件——项目里的 `specs/<slug>/card.md`——工具读它、写它，钩子也读它。

```sh
node bin/a3dfm.mjs spec open <slug>             # 从模板写下规范卡；目标、方向、层级、不变量、穿模、预算空着就不打开
node bin/a3dfm.mjs spec round start --direction "<方向闸三问的答案>"    # 开一轮（R1；R2、R3 用 --layer）
node bin/a3dfm.mjs criteria receipt --out tmp/receipt.json              # 门禁：跑全部判据，写回执
node bin/a3dfm.mjs spec round end --gate pass --receipt tmp/receipt.json --changed "改了什么"
node bin/a3dfm.mjs spec round end --gate fail --worst <判据编号>         # 不过：点名最差的那一条
node bin/a3dfm.mjs spec revise --reason "…" [--criteria <编号,…> --confirmed-by-user]
node bin/a3dfm.mjs spec status                  # 这张卡说到哪了，下一轮是什么
node bin/a3dfm.mjs spec close [--summary "…"]
node bin/a3dfm.mjs hooks status|off|on
```

- 一轮只改一个因果；过门必须带 `criteria receipt` 的回执且没有不通过的判据（需要浏览器的判据记数、不判）。MCP 里是 `spec` 工具，多一个必填的 `project`（仓库的绝对路径），回执可以直接给对象。
- §4.4 的参数由命令执行：同一条判据连续 3 轮不通过，第 4 次 R1 被拒并指向 R2；R2 两轮不收敛指向 R3；R3 的一轮是一次修订，`spec revise` 结束它；到预算的上限再开一轮被拒。
- 判据只能通过一次带用户确认的修订来退役、放宽或改基线（`--criteria … --confirmed-by-user`），这是钩子放行注册表改动的唯一凭据。
- **钩子**（`plugin/hooks.json`，`a3dfm hook`）只在实现了 Agent Plugins 钩子并给出工具侧写的客户端里生效（ZCode、Claude Code 一类经 `hooks/hooks.json`）：没有打开的规范卡，拦下对 `packages/` 的改动；没有那样的修订，拦下对判据注册表的改动；这一轮没有以带回执的通过结束、或那之后受管的文件又改过，拦下 `git commit`。拦不到的如实说：没有钩子的客户端、不给侧写的客户端、经 shell 命令做的改动、经别的工具做的提交。`hooks off` 是给人的开关（写 `specs/.hooks-off`），卡打开时 agent 不许自己关。

## 8. 从源码构建、测试与门禁

```sh
npm run check        # moon check --target all，0 警告
npm run build        # 两个引擎构建、runtime.js、演示页；发布物写进 demo/web/
npm test             # 完整门禁：fmt --check → MoonBit 测试（两个 wasm 目标与 JS 目标）→ release 构建 → Node 测试（两个引擎构建各一遍）→ 复制
npm run dev          # 本地展厅：http://127.0.0.1:4173/
npm run bake         # 把每一章写成 bundle（demo/web/bundles/），逐章读回校验
npm run llms         # 从规格表重新生成 llms.txt（测试守着它与规格表同步）
npm run agent -- …   # 第 7.4 节的命令行
npm run mcp          # MCP 服务器
node scripts/dev/pack.mjs [--out tmp/pack] [--no-zip] [--allow-dirty]   # 把 agent 插件打成 zip
node scripts/dev/quickstart.mjs [--out tmp/release]   # 引擎发布页上的快速开始 quickstart.zip
npm run embed                                          # 引擎并成一个文件：demo/web/a3dfm.js（第 2.5 节）
node scripts/dev/npm-pack.mjs [--tree <发布提交的检出>] [--out tmp/release]   # 引擎发布页上的 npm 包 a3dfm-0.0.0-<版本>.tgz 与它的 .sha256
node scripts/check/toolchain.mjs                      # 本机的 moonc 是不是 .toolchain-version 说的那一个
```

**工具链钉在 `.toolchain-version`。** 仓库用哪一个 MoonBit 工具链构建，只有这一处正本，写的是官方安装脚本认的版本号（`moonc` 的标签，不带 `v`）。CI 的两个工作流按它装；`npm test` 里的 `tests/toolchain.test.mjs` 核对本机的 `moonc`，不是那一个就红，并给出两条路——装回仓库说的那一个：

```sh
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- "$(cat .toolchain-version)"
```

或者改这个文件，把仓库挪到新的编译器上：挪过去，引擎三个文件的字节就跟着变。为什么要钉：三个文件是“某个版本的文件”，只对编出它的那个编译器成立；以前 CI 每次装当天最新的，哪天跑的 CI 就决定页面由哪个编译器构建，换编译器也只是一次没人看见的日期变化。现在换编译器是一次提交，GPU 门禁会为它醒来。

发布时的核对由 `scripts/check/release.mjs` 执行（《发布说明》第 8 节的第 7、10、11、12 步）。退出码：0 全部成立，1 有不成立的（逐条打印读到的是什么），2 用法或环境不可用。

```sh
node scripts/check/release.mjs build [--tree <发布提交的检出>] [--no-build]   # 这个提交构建出来就是那个版本：工具链对、三个文件逐字节等于 dist/、dist/ 符合 engine.json
node scripts/check/release.mjs pack [--tree <检出>] [--out tmp/release]       # 插件 zip 打两遍是同一份、quickstart.zip 做两遍是同一份；列出两个发布页各挂什么
node scripts/check/release.mjs npm [--tree <检出>] [--out tmp/release]        # npm 包打两遍是同一份、包里只有这个版本的文件与单文件、装进空工程（不联网）带来的是这个版本的；列出引擎页挂什么
node scripts/check/release.mjs assets <检出> <out> <引擎附件目录> <插件附件目录>   # 附件下载回来逐项核对；解压后的插件对着下载回来的引擎跑一遍
node scripts/check/release.mjs public <插件附件目录>                             # 公开地址：CDN 上的三个文件，engine install 的 CDN 与 npm 两条路
node scripts/check/release.mjs live <站点> [--against <读数.json>] [--reading <读数.json>]   # 展厅读回，CDP_URL 指向浏览器
node scripts/check/release.mjs quickstart <quickstart.zip>   # 快速开始自己那一页在两个后端 × 两个引擎构建上跑通
```

`live` 读的是访客看到的页面：每处停下、走到同一个 tick、读状态哈希，外加控制台、网络和引擎的来源。推送之前，先在发布提交自己的检出上（`npm run build`、`npm run bake` 之后起 `npm run dev`）取一份读数（`--reading`）；部署之后对着它读线上（`--against`）——线上等于发布的那一份，是这样说的。

门禁在这个版本上的读数：MoonBit 282 项（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33 项、`packages/runtime` 8 项），Node 568 项（59 个文件，两个引擎构建各一遍）。着色器与两个后端的像素、物理验证没有自动化测试，要浏览器：

```sh
node scripts/check/browser.mjs software        # SwiftShader 的验证浏览器（DevTools 端口 9333）
node scripts/check/browser.mjs hardware        # 真机（9334）：Linux 上是桌面 GL 加 Dawn 的 Vulkan，macOS 上是 Metal
node scripts/check/browser.mjs vulkan          # 真机经 Vulkan（9335）；macOS 上没有这条路，拒绝
CDP_URL=http://127.0.0.1:9333 node scripts/check/gpu.mjs wgsl      # 每个着色器常量编译通过
CDP_URL=http://127.0.0.1:9333 node scripts/check/gpu.mjs compare   # 十六章两个后端逐章一致，打印像素摘要；重复与次序在软件环境上判，真机上是读数（--judge-repeat 才判）
CDP_URL=http://127.0.0.1:9333 node scripts/check/gpu.mjs physics   # 190 条判定 × 两个后端
CDP_URL=http://127.0.0.1:9334 node scripts/check/gpu.mjs fallback  # 页面自检（第 6 节）：WebGPU 的提交被设备拒绝时，页面退到 WebGL2、画布有画面、状态栏写明原因；两个读数
node scripts/check/budget.mjs                  # 十六章逐一打开后的存储预算
```

浏览器由启动器找：`CHROME` 指的路径，PATH 上的名字，`/Applications` 里装的 Google Chrome、Chromium、Canary，安装器放在缓存里的 Chrome for Testing 与 Playwright Chromium，取最新的。真机的模式起来之后，启动器问浏览器拿到了哪块 GPU、WebGL 可不可用——没有 GPU 的不算起来（退出码 2），就绪的一行写着它。`fallback` 要在真机上跑：SwiftShader 交不出 WebGPU 的帧，之后连 WebGL2 的上下文也建不出来，那上面的读数是“未测”。`gpu.mjs` 的退出码：0 过，1 不过，2 环境不可用。

推送 `dev` 与 `main` 都跑 CI（构建、测试、SwiftShader 上的着色器与物理判据）；推送 `dev` 另外部署展厅（随 `94ad327`，只从 `dev` 发布）——线上展厅的页面层跟 `dev` 的头，引擎取自 `plugin/engine.json` 指的标签。仓库只有三个长期分支：`main`、`dev`，和发布自己的归档分支 `archive/<版本>`，当前基线是一条；发布只在用户允许的时候做——什么时候三个分支达到一致的基线，什么时候才算当前阶段正式结束；做法见[《发布说明》](releases.md)。

## 9. 兼容性与已知问题

1. **帧率**：核显上离 60 fps 远（第 6 节）；页面有自动质量档。
2. **浏览器与硬件**：Chromium 内核上验证过（SwiftShader 软件实现，与 Intel UHD 730 的 GL 和 Vulkan 两条路）。Firefox 161 与 162（无头、软件 WebGL、WebGL2 后端）上读过本机的展厅，162.0.2 上读过线上：展厅能开、能播。2026-12-24 在 Firefox 上读出的两件都已查清（《发布说明》历史 4“两件查清”）：`solar` 的 `a5909506e8f3eb8d` 是命令计数多一条的样子（自动质量档降一级时发了一条 `frameSize`，而 `sequence` 在摘要里），不是浏览器之间的差别；bundle 被拒是 `alpha.26.12.24` 的引擎只认 768×480 的帧，`alpha.26.12.25` 起修好。**访客看到的状态哈希随命令计数变**：改窗口大小、切质量档都会让面板上的哈希换一个，这是《哈希规范》5.7 写明的现行语义。Firefox 上的 WebGPU、手机 WebView、其他显卡、D3D 都没有验证。Metal 上有一台 Apple M4 的读数：Safari 27.4（WebKit，macOS 27.4）上两个后端都读过本机展厅的 16 章，能开、能播；**`alpha.26.12.25` 的引擎在 Safari 的 WebGPU 后端上不交帧，展厅是黑的；`alpha.26.12.29` 起修好**（纯深度通道的颜色槽写法，见《引擎设计》§20.1 的 `webkit-depth-pass`），这个版本的展厅页在 WebGPU 交不出头几帧时也会自己退到 WebGL2 并写明原因（第 6 节；Chrome 与 Safari 27.4 上都读过）。同一类还有一处：旧的 Dawn（Chrome 131）上开着天光背景的五章，WebGPU 的帧被判无效，`alpha.26.12.25` 的发布物里就有，`alpha.26.12.29` 起修好（《引擎设计》§20.1 的 `sky-bg-bind-groups`）；iOS 27.2 的模拟器（iPhone 17，Safari 27.2）上 `navigator.gpu` 在而 `requestAdapter()` 是空，页面走 WebGL2 回退，16 章都有画面、页面错误 0——模拟器给不出 WebGPU 适配器，iOS 上的 WebGPU 要真机才读得到；更早的 Safari 与 iOS 真机没有读。WasmGC 构建在 Chrome 158、Firefox 162、Safari 27.4 与 Node 22 上跑过。
3. **两个后端之间有差异**：真机上像素相差超过 48 级的份额，`pelican` 1.6%、`gallery` 0.5%、`atrium` 0.3%，其余在 0.1% 以下；真机上 `solar` 的 WebGL2 有一个像素在跳。Apple M4 上（Chrome，Metal）另有一件：WebGPU 的同一帧重复画不保证逐位相同——切到 `rain`、`yggdrasil` 两章时第一帧与第二帧差几十到几百个像素（雨夜章 37 个，最大 76 级），之后几十帧里约有一帧换成另一张固定的画面（123 个像素，最大 49 级），再回到原来那一幅；画面不同的那一帧，页面对设备说过的每一条调用都与前后的帧逐行相同，成因在 WebGPU 接口之下，页面一侧能排除的都排除了。Safari 27.4 上同样有（雨夜章 18 个新设备个个偏，12–198 个像素，多为一两级）。所以真机上的 `compare` 只判定两个后端的一致性：“同一帧画两遍相同、倒序画相同”两项读数打印出来、不判定，这两项在软件环境（SwiftShader）上判定（《引擎设计》§20.1 的“compare 的重复与次序规则”一条、§20.2）。
4. **没有资产导入**：网格与贴图只能在引擎里程序化生成，或逐顶点、逐像素上传。
5. **角色建模到不了参考图的精度**：能出人形，做不了游戏级的主角；人物建模暂停。
6. **没有输入系统与存档**：键盘、指针、手柄的事件进不了命令序列——这是定位决定的，不是缺陷；场景由命令与轨道搭成，自己序列化（或者用 bundle）。
7. **渲染历史的界限**：没有逐像素的速度；运动的东西上历史被它周围 3×3 个着色纹素夹住再混合，拖影最多一个着色纹素，运动的边上也就没有历史可平均。
8. **没有 LOD**：按距离换网格与自动简化都没有；不改画面的块级剔除有。
9. **判据大半没有检查**：60 条里 18 条有；接触与碰撞那一族几乎都是需补或现无（第 7.10 节）。
10. **API 会变**（第 3.7 节）。
11. **单文件只带 WasmGC 构建**：`a3dfm/embedded`（第 2.5 节）在没有 WasmGC 的浏览器上加载不了——加载器回落到的地址还是 WasmGC 那份字节，`load_agent_field` 以 `CompileError` 拒绝；那里用三个文件。CDN 上没有它，只在 npm 包里，`alpha.26.12.25` 起有。

## 10. 反馈

**报缺陷**请附：浏览器与版本、操作系统、显卡（`renderer.adapterInfo`，或展厅页左下角的适配器信息）；最小复现（`applyScene` 的 `ops` JSON，或一个场景文件）；回执（`engine.canonicalDigest()` 与 `observe()` 的哈希部分）；期望与实际，截图或一段录屏。

**问用法**：先看 `llms.txt` 与 `plugin/skills/a3dfm-scene-authoring/SKILL.md`，再问。

**许可**：GNU AGPL v3（仅 v3）。发布物含 MoonBit 标准库（Apache-2.0）与 MoonBit 编译器运行时的声明，见 `NOTICE`。

## 去处

- **规格**：`engine.apiSchema()`、`engine.diagnosticCodes()`、`llms.txt`（同一份的三种呈现）。
- **设计与证据**：[`docs/README.md`](README.md) 是索引。权威设计在 [`engine-design.md`](design/engine-design.md)（§20 是审计日志）；这个阶段的终态与读数在 [`archive/v2.1-dev-plan.md`](design/archive/v2.1-dev-plan.md) 第十一节；进度与计划在 [`decisions.md`](design/decisions.md)。
- **规范**：[`baselines-and-repair-workflow.md`](baselines-and-repair-workflow.md)。
- **哈希**：[`deterministic-hash-spec.md`](design/deterministic-hash-spec.md)。
- **发布**：引擎按年月日发布，版本号就是标签；agent 插件追随它，版本号是引擎版本加序号（`alpha.26.12.29.ver1`）；标签打在发布提交上。这次是 [`alpha.26.12.29`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.29)（引擎）与 [`alpha.26.12.29.ver1`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.29.ver1)（插件）。怎么做在[`releases.md`](releases.md)，每次发布了什么、量到了什么在[`releases.md`](releases.md)。
