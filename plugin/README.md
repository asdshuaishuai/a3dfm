# a3dfm 的 agent 插件

让 agent 用 a3dfm（Agent Operate 3D with Moon，一个跑在浏览器里的确定性 3D 引擎）干活的标准：一组使用说明、指导和管线规范——两份技能（搭场景、改引擎）与几个钩子——外加让它们可执行的一条命令行和一个 MCP 服务器。按 [Agent Plugins 1.1.0](https://agent-plugins.org/specification) 打包，零依赖，只要 Node.js 22 或更新。

**插件与引擎。** 引擎不需要插件；插件需要引擎——它的说明和能力都是引擎赋予的。所以插件**追随一个引擎版本**（`engine.json` 的顶层：版本、三种引入方式各一条地址、三个文件的 SHA-256、它发布时说的 Protocol / Plan），并**兼容窗口里更旧的几个**（`compatible`，连同跟随的一起至多 5 个引擎版本）；它的工具只在这些版本上运行，保证同一条命令对检查场景的工具和对画面的页面是同一个意思。引擎本身是个普通的 web 依赖包：**项目怎么引入引擎，工具就怎么拿引擎**，这是普通的依赖管理，没有第二份拷贝，也就没有“工具查的”和“页面跑的”不是同一个版本这回事：

| 项目怎么引入引擎 | 工具从哪里拿 | 版本不在窗口里，或还没有时 |
| --- | --- | --- |
| **npm**：工程里有 `package.json` | `node_modules/a3dfm/dist/`——从 GitHub 的标签或引擎发布页上的 npm 包装进来的，包管理器放哪儿就读哪儿 | `a3dfm engine install` 跑工程自己的包管理器（npm / pnpm / yarn / bun，按 `packageManager` 或锁文件认）：就是 `npm install <引擎标签的 archive 地址>` 这一行（`engine.json` 的 `npm`），把引擎带到跟随的版本；工程里的引擎比插件知道的还新时它不动——那时该更新的是插件 |
| **CDN**：页面里 `import … "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@<引擎版本>/dist/runtime.js"` 这样的地址 | **页面里那个地址**，不换成别的；网络断了同一个地址再试一次。取回后按 SHA-256 核对，缓存在 `PLUGIN_DATA` 下 | 指出页面引的是哪个版本；`a3dfm engine install --rewrite` 把地址改成跟随的版本（更新的不回退） |
| **离线**：三个文件打进工程里 | 工程里那三个文件 | `a3dfm engine install` 用跟随版本的文件原地替换；本地已有核对过的拷贝就先用它，没有才去发布页取 |

页面写了它加载什么，就以页面为准。工程里还没有引擎时，工具不偷偷下载一份自己用，而是拒绝并说清下一步：`a3dfm engine install` 按工程的方式把它集成进去——有 `package.json` 的走包管理器，没有的把发布页的三个文件放进 `engine/`（`--way cdn` 只给页面要加的几行）。这之前有两个例外，给开发和离线用：环境变量 `A3DFM_ENGINE_HOME` 指的目录（同样按窗口核对），和仓库检出里的 `_build`（插件和引擎一起开发的地方：构建不是任何已发布的版本，所以核对的是它的 ABI——见下）。

**版本不兼容时。** 窗口外的引擎，工具拒绝并提醒 agent 该升级哪一边：比窗口旧，或者跨过了一次引擎的破坏性改动——**升级引擎**，`a3dfm engine install` 按工程自己的方式升；比插件知道的还新——**更新插件**，引擎不降级；名字在窗口里但文件不是——它被改过，或者是从别的源码构建的。在引擎仓库自己的检出里开发引擎时，检出里的构建说的 Protocol / Plan 必须等于 `engine.json` 的 `abi`（这份插件的文字与工具所依据的那一对）：不等，就是引擎做了破坏性改动而插件没跟上，**每个工具都拒绝**，提醒把插件先跟上去（把构建现在说的那一对写进 `abi`，再 `npm run llms`），或者检出插件跟随的那个引擎版本。命令行里是退出码 1 的一行 `error: …`；MCP 里是工具的结果（`isError: true`），服务器照常活着。

> 三种引入都不经过 npm 仓库。**引擎按年月日发布，版本号就是标签**：`<阶段>.<年>.<月>.<日>`，月和日不补零——现在是 `alpha.26.12.29`（预发布；同一天再发一次引擎是 `alpha.26.12.29.2`）。**本插件追随引擎**，版本号是引擎版本加序号：`alpha.26.12.29.ver1`（引擎没变而插件又发了一次，序号加一；新的引擎版本发布时从 1 重新开始）。引擎的三个文件随引擎的标签提交在 `dist/` 里，文件里“对应源代码”一行写的也是这个标签，所以在标签上重新构建，得到的就是 `dist/` 里的字节：镜像 GitHub 的 CDN 直接取得到（`https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.29/dist/`），npm 工程装这个标签的 archive（`https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.29.tar.gz`，纯 HTTPS），或引擎发布页上的 npm 包（`a3dfm-0.0.0-alpha.26.12.29.tgz`，`alpha.26.12.25` 起有）。`a3dfm` 至今没有发到 npm 仓库——包的版本就是 `0.0.0-alpha.26.12.29`（npm 只认 semver，`package.json` 里就是这么写的）；不发也三种都能走。

**版本。** 插件的版本号（`plugin.json` 与 `.claude-plugin/plugin.json`）是它追随的引擎版本加自己的序号：引擎发布了，插件跟着发一个 `.ver1`；引擎没变而插件变了，序号加一。`a3dfm version` 把两样分开报：

```sh
$ node bin/a3dfm.mjs version
a3dfm alpha.26.12.29.ver1  plugin a3dfm alpha.26.12.29.ver1  follows engine alpha.26.12.29
```

## 把引擎接进页面

引擎是个普通的 web 依赖包，三种引入任选一种，接好以后写法完全一样。

| 方式 | 怎么做 | 适合 |
| --- | --- | --- |
| **CDN** | 页面里一行 import map，指向发布标签在 CDN 上的 `dist/` | 纯 HTML 页面，什么都不用装 |
| **npm** | `npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.29.tar.gz`（pnpm / yarn / bun 同理），或引擎发布页上的 npm 包 `a3dfm-0.0.0-alpha.26.12.29.tgz` | 有构建的工具链（Vite、webpack……） |
| **离线** | 三个文件（`runtime.js`、`engine-gc.wasm`、`engine.wasm`）放进工程 | WebView、内网、不能联网的页面 |

当前追随 `alpha.26.12.29`：引擎的标签就是它，插件的标签是 `alpha.26.12.29.ver1`（本插件的包挂在它的发布页上：`a3dfm-plugin-alpha.26.12.29.ver1.zip`，另挂这个提交的 `llms.txt`）。地址和三个文件的 SHA-256 都在 `engine.json` 里。**让 agent 替你接**：在工程里跑 `node bin/a3dfm.mjs engine install [--way cdn|npm|offline]`，它按工程自己的方式引入跟随的版本（npm 工程跑包管理器、CDN 给出 import map、离线把文件放进 `engine/`），并给出页面要加的几行。

**CDN**

```html
<script type="importmap">{ "imports": { "a3dfm": "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.29/dist/runtime.js" } }</script>
<script type="module">
  import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm";
  const base = "https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.29/dist/";
  const engine = await load_agent_field(`${base}engine-gc.wasm`, `${base}engine.wasm`);
</script>
```

**npm**：装好以后引擎在 `node_modules/a3dfm/dist/`；以 Vite 为例，两个 wasm 用 `?url` 取地址：

```js
import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "a3dfm/dist/runtime.js";
import withGc from "a3dfm/dist/engine-gc.wasm?url";
import plain from "a3dfm/dist/engine.wasm?url";

const engine = await load_agent_field(withGc, plain);
```

npm 包里还有一个把引擎嵌进去的单文件（入口 `a3dfm/embedded`），页面上不用再有 wasm 文件：`import { load_agent_field, embedded_engine_url } from "a3dfm/embedded"`，`load_agent_field(embedded_engine_url, embedded_engine_url)`。它只带 WasmGC 构建，没有 WasmGC 的浏览器上用三个文件。`engine install` 装的仍是标签的 archive。

**离线**：`import … from "./engine/runtime.js"`，两个 wasm 用 `./engine/engine-gc.wasm`、`./engine/engine.wasm`。

**然后三种方式是同一套写法**：加载器自己挑构建（有 WasmGC 的设备取 `engine-gc.wasm`，其余取 `engine.wasm`），渲染器 WebGPU 优先、WebGL2 回落，一帧是三步：

```js
let renderer = null;
try { renderer = await create_webgpu_renderer(canvas); } catch { /* 没有 WebGPU */ }
if (!renderer) {
  const fresh = canvas.cloneNode();        // 试过 WebGPU 的画布要换一张新的才能拿到 WebGL2
  canvas.replaceWith(fresh);
  canvas = fresh;
  renderer = create_webgl2_renderer(canvas);
}
engine.setRenderer(renderer);
engine.frameSize(768, 480);
engine.reset(1);
engine.spawn({ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5], color: 0xe07030 });
engine.camera([2.4, 1.8, 3.2], [0, 0.4, 0]);

const plan = engine.renderAt(0);                      // ① 这个 tick 的计划
renderer.render(plan, build_render_graph(plan));      // ② 通道图，提交
await renderer.finish();                              // 量时间或截图之前先等它
```

模块脚本、`fetch` 与 wasm 不能从 `file://` 加载，页面要过一个静态服务器。三种引入都在软件渲染的无头 Chromium（WebGL2）上照这段跑过：1 个实体、`stateHashHex` 是 `5288a5ed703e8e6c`、画面中央一个橙色的球。每条命令的参数、范围与规则在 `a3dfm schema`（仓库的 `llms.txt`），按专题读用 `a3dfm inspect <专题>`；完整的说明是仓库里的 `docs/usage.md`。

## 装

三种装法，装完都是同一套东西：

1. **支持 Agent Plugins 的客户端**：把这个目录（zip 解压出来的 `a3dfm/`）交给它。它读根上的 `plugin.json`，按 `mcp.json` 起服务器，按 `hooks.json` 跑钩子。
2. **ZCode、Claude Code 这一类**：它们读的是 `.claude-plugin/plugin.json` 与 `.mcp.json`，这个目录里也放了一份薄的，指向同一套技能和同一个入口；把目录（或放着它的仓库）添加为市场后安装。
3. **任何 MCP 客户端，手工配**（`<plugin>` 换成这个目录）：

   ```json
   { "mcpServers": { "a3dfm": { "command": "node", "args": ["<plugin>/bin/a3dfm.mjs", "mcp"] } } }
   ```

Windows 上命令行用 `node bin\a3dfm.mjs …`（入口是 `.mjs`，按扩展名就是 ESM，有没有 `package.json` 都一样）。

## 验证

```sh
node bin/a3dfm.mjs doctor          # 这份插件是什么、追随哪个引擎版本、窗口里还有哪些、项目里的引擎在不在窗口里、能不能加载
node bin/a3dfm.mjs engine           # 跟随的引擎版本与窗口、项目怎么引入引擎、对不对得上；engine install [--way npm|cdn|offline] 按工程的方式把它集成进去
node bin/a3dfm.mjs version         # 插件自己的版本，和它追随的引擎版本——两样
node bin/a3dfm.mjs lint scenes/orbital.mjs --tick 60
node bin/a3dfm.mjs mcp --tools     # MCP 的工具与它们的 token 估计
sha256sum -c SHA256SUMS            # 包里的每个文件
```

`doctor` 退出 0 就是装好了。

## MCP 服务器

`bin/a3dfm.mjs mcp` 是一个零依赖的 stdio 服务器，九个工具；工具清单合计约 1190 token（预算 1200），完整的 API 参考按专题由 `inspect(topic)` 渐进披露，不写进清单。

| 工具 | 做什么 | 改场景 | 需要仓库检出 |
| --- | --- | --- | --- |
| `applyScene` | 一次原子地搭或改场景：`ops` 是 `{ method, args }`；`mode: "replace"`（默认）先重置到 tick 0，`"patch"` 改当前场景。第一个被拒的 op 让整批回滚并被点名 | 是 | 否 |
| `observe` | 自上一次观察以来的增量（变化的实体与字段、相机、光、环境、哈希、tick）；`all: true` 列全部，`mesh: id` 列一个网格的顶点位置 | 否 | 否 |
| `inspect` | 按专题读 API（键、范围、规则）、写好的场景与修法，`lint` 是取景与物理发现 | 否 | 否 |
| `tx` | 暂存修订：`begin`，其间的 `applyScene` 都并入打开的修订，`commit` 发布、`rollback` 丢弃 | 是 | 否 |
| `gym` | 移动时间：`step` 前进 tick（负数后退）并报告什么动了，`reset` 回到 tick 0 的空场景 | 是 | 否 |
| `rsi` | 一次受控改进：给 `spec`（目标、指标、变异、预算、验收），或 `autoRepair: true` 修取景与物理发现 | 是 | 否 |
| `sheet` | 接触表：给定 tick 的画面，可选与参考图做像素比较与闸检查 | 否（写图片文件） | 是 |
| `criteria` | 四条基准线的编号判据：`list` 列、`run` 跑背后的测试与判据、`receipt` 出回执 | 否 | `run` 与 `receipt` 要 |
| `spec` | 改引擎的规范卡与轮次（技能 `a3dfm-engine-change`）；`project` 指明仓库目录 | 不改场景，改 `specs/` 下的卡 | 否 |

**协议**（MCP 2026-07-28，服务器同时说两个时代）：

- **2026-07-28**：没有握手。每个请求在 `params._meta` 里带 `io.modelcontextprotocol/protocolVersion` 与 `io.modelcontextprotocol/clientCapabilities`（客户端没有能力就传 `{}`）；缺后者是 `-32602`，不支持的版本是 `-32022`（`data.supported` 列出支持的版本）。`server/discover` 回它支持的版本、能力、身份和一段使用说明。
- **2025-11-25 及更早**：`initialize` 握手，之后 `tools/list`、`tools/call` 不带 `_meta`。

每个工具的输入 schema 都是闭合的（`additionalProperties: false`）：工具不收的参数会按名字拒绝，并列出它收什么，拼错的参数不会被静默忽略。`observe` 与 `inspect` 标了 `readOnlyHint`，会逐次确认的客户端不必为它们问。工具跑起来之后被拒（引擎拒绝、环境不具备）是 `isError: true` 的**结果**，带着模型能据此修正的诊断；未知工具、畸形的请求、id 为 null 的请求是 JSON-RPC 错误。取消（`notifications/cancelled`）：还在排队的请求被取消就跳过，正在等引擎加载或等浏览器的请求被取消就不答——引擎本身是同步的，一次计算一旦开始会跑完。

**场景是进程的状态。** 一个服务器进程就是一个场景会话（`observe` 的“自上一次以来”以进程为准）。协议本身是无状态的，不会替对话传上下文，所以不要让互不相干的几段对话共用一个进程：客户端给每处工作各起一个服务器。

`--log session.jsonl` 把每次调用连同哈希记下来，`--replay session.jsonl` 在新引擎里回放并核对（见《使用说明》7.3 节）。

## 目录

```text
a3dfm/
├── plugin.json                 Agent Plugins 清单
├── mcp.json                    MCP 服务器：./bin/a3dfm.mjs mcp
├── hooks.json                   钩子：./bin/a3dfm.mjs hook（PreToolUse、PostToolUse）
├── engine.json                 跟随的引擎版本与兼容窗口：每个版本三种引入方式各一条地址（npm、镜像 GitHub 标签的 CDN、发布页）与三个文件的 SHA-256；abi 是这份插件的文字与工具所依据的 Protocol / Plan
├── bin/a3dfm.mjs               命令行（唯一的入口）：把参数交给 lib/cli.mjs，进程只经 lib/exit.mjs 结束
├── lib/                        命令行、MCP 服务器、公共库、判据注册表、引擎定位、规范卡（spec.mjs）、钩子（hook.mjs）、退出（exit.mjs）
├── skills/
│   ├── a3dfm-scene-authoring/  搭场景：循环、读法、常见陷阱
│   └── a3dfm-engine-change/    改引擎：规范卡、方向闸、三层递归、穿模清单
├── scenes/                     示例场景（orbital、broken、lingering、unwrap，figures/ 与 forms/ 的形态资产）
├── .claude-plugin/plugin.json  另一族客户端的薄清单
├── .mcp.json                   同上：同一台服务器的 node 写法
├── hooks/hooks.json            同上：同一批钩子
├── README.md  CHANGELOG.md
└── SHA256SUMS
```

## 命令行

`bin/a3dfm.mjs <命令>`：`mcp`（服务器）、`schema`（API 规格，与仓库的 `llms.txt` 同一份）、`inspect [专题]`、`lint`、`observe`、`gym`、`rsi`、`sheet`、`diff`、`visual`、`repair`、`criteria list|run|receipt|doc`、`tiers`（页面质量档的 JSON）、`engine [install [--way npm|cdn|offline] [--dir D] [--rewrite] | forget]`、`spec open|status|round|revise|close`、`hooks status|off|on`、`doctor`、`version`（`hook` 是 `hooks.json` 起的那个进程，不直接用）。每条命令和每个参数写在 `lib/cli.mjs` 的头注释里，也只有那里：`node bin/a3dfm.mjs help <命令>`（或 `<命令> --help`）印出这条命令自己的那几行；命令不收的参数会被拒绝，并给出最接近的那个——所以没有哪个参数会被静默忽略。`--version`（`-v`）和 `--help`（`-h`）在任何命令之前就读。退出码：0 正常，1 有错误发现或场景失败，2 环境不可用或用法错误。写出的内容都落地了进程才退出（`lib/exit.mjs`）：经管道读它的脚本、测试和别的命令拿到的是整份回答；逃出命令的失败也在入口报成 `error:` 并返回 1。

## 这个插件里没有的

- **引擎**：见上——插件追随它的一个版本、兼容窗口里更旧的几个，不内置它，也不另留一份。
- **工程**：工具说的“工程”是它运行所在的目录（MCP 服务器的，是客户端给它的启动目录，通常是工作区）。客户端若在插件自己的目录里起服务器，工具会说没有工程：那时给服务器设 `cwd`，或在工程里用命令行，或用 `A3DFM_ENGINE_HOME` 指一个目录。
- **展厅页**：`sheet`（接触表）与 `visual`（和参考图对比）在仓库的展厅页里画，要仓库的一份构建、它的开发服务器（`npm run dev`）和一个带 DevTools 端口的浏览器；没有时它们明说。
- **判据背后的检查**：`criteria list` 到处都能列；`criteria run` 跑的是仓库自己的测试与解析判据，要在仓库里跑。
- **构建与门禁**：从源码构建、测试、两个后端的像素与物理解析判据，都在仓库里（<https://github.com/asdshuaishuai/a3dfm>）。

## 钩子

`hooks.json` 里是规范文档定下的强制点，跑的是同一个入口 `a3dfm hook`，只在实现了 Agent Plugins 钩子、并给出工具侧写（`tool_profile`）的客户端里生效：

- 引擎仓库里没有打开的规范卡时，拦下对 `packages/` 的改动；
- 判据注册表只在一次带用户确认的修订点名过判据之后才让改；
- 打开的卡这一轮没有以带回执的通过结束，或者那之后受管的文件又改过，就拦下 `git commit`。

强制的边界如实写：没有钩子机制的客户端、不给工具侧写的客户端、经 shell 命令做的改动、经别的工具做的提交，都拦不到——那里靠技能与命令约束。想关掉：`node bin/a3dfm.mjs hooks off`（它写 `specs/.hooks-off`，是给人用的开关，卡打开时 agent 不许自己关）。

## 许可

GNU AGPL v3（仅 v3），见仓库根目录的 `LICENSE`。
