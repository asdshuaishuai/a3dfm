# 更新记录

引擎按年月日发布，版本号就是它的标签：`<阶段>.<年>.<月>.<日>`（`alpha.26.12.24`；同一天再发一次引擎是 `.2`）。本插件追随引擎，版本号是引擎版本加自己的序号：`<引擎版本>.ver<序号>`（`alpha.26.12.24.ver1`、`.ver2`）；两次引擎发布之间，每次发布插件序号加一，新的引擎版本发布时从 1 重新开始。写法的唯一来源是 `plugin/lib/versions.mjs`（`tests/versions.test.mjs`）。2026-12-23 之前的三次发布用的是另一套名字（`alpha-0.1`、`alpha-2026.12.23`、`alpha-2026.12.23.2`），按用户的决定连产物和标签一起删除、从头再来；它们改了什么记在下面，作为经过。

## alpha.26.12.25.ver1（追随引擎的 `alpha.26.12.25`）

用户 2026-12-24 定：“适配好firefox之后，适配moon 1.0之后可以直接发25版本哦，同时也归档25版本，目前也是阿尔法阶段和预发布版本，归档分支不要删除哦，这是存档的”。这次引擎有一处修动，是 `alpha.26.12.23` 以来第一次：

- **bundle 在任何帧大小下都能导入**（引擎 `alpha.26.12.25`；规范卡 `specs/bundle-frame`）。`bundle_commit` 此前连计划摘要也要求重现，而计划是帧的：只有帧大小恰好是 768×480（`npm run bake` 烤制时的尺寸）的引擎能导入，别的画布上页面下载了 bundle、被拒、再原地建模——Firefox 上 16 章都是这样，Chromium 上读起来正常只是无头窗口的画布恰好是 768×480。现在由世界摘要与安装摘要判定，计划摘要随 bundle 留作烤制方的记录。bundle 的格式不变，16 章烤出的字节不变，Protocol 74 / Plan 75 不变——不是破坏性改动。
- **绑定挪到 `alpha.26.12.25`**：`engine.json` 的顶层是新版本的三条地址与三个文件的 SHA-256；`alpha.26.12.24` 的记录挪进 `compatible` 的第一位——同一对 Protocol / Plan（74 / 75），窗口里是三个版本（跟随的加上更旧的，至多 5 个）。工程里是 `alpha.26.12.24` 或 `alpha.26.12.23` 的照常运行，`a3dfm engine install` 不会去动它。`a3dfm version` 报 `a3dfm alpha.26.12.25.ver1  plugin a3dfm alpha.26.12.25.ver1  follows engine alpha.26.12.25`。
- **说明与技能里的地址跟着换**：这份 `README.md`、技能 `a3dfm-scene-authoring` 与它的 `wiring-a-page.md` 里的 CDN 地址与 npm 的 archive 都指着 `alpha.26.12.25`。
- **工具链不变**：`moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`——MoonBit 1.0 目前最新的那一个（官方下载服务的 `version.json` 里 `latest` 就是它），钉在 `.toolchain-version`。
- **给 MoonBit 的包管理备好版本**：模块的 `moon.mod` 版本写成 `0.0.0-alpha.26.12.25`（与 npm 的写法相同），为推到 mooncakes.io 备好；引擎给 MoonBit 原生使用时只支持 wasm 目标。
- **归档分支**：每次发布一条、都留着，不删（`archive/alpha.26.12.25` 与 `archive/alpha.26.12.24`；按旧规矩删掉的 `archive/alpha.26.12.23` 从它的标签恢复）。

## alpha.26.12.24.ver1（追随引擎的 `alpha.26.12.24`）

用户 2026-12-24 定：“本次发布新的版本哦 24版本”。引擎的源码自 `alpha.26.12.23` 以来一行没动（Protocol 74 / Plan 75 不变）：三个文件与上一次发布的只差“对应源代码”那一行——标签换了——把那一行去掉之后逐字节相同；构建它的是同一个工具链（仓库的 `.toolchain-version`，`1.0.0-rc3+59b6157b9`）。页面层多了第 16 章「工业级法兰圈」。这份插件变的是：

- **绑定挪到 `alpha.26.12.24`**：`engine.json` 的顶层是新版本的三条地址与三个文件的 SHA-256；`alpha.26.12.23` 的记录挪进 `compatible` 的第一位——同一对 Protocol / Plan，不是破坏性改动，所以窗口里是两个版本（跟随的加上更旧的，至多 5 个）。工程里是 `alpha.26.12.23` 的照常运行。`a3dfm version` 报 `a3dfm alpha.26.12.24.ver1  plugin a3dfm alpha.26.12.24.ver1  follows engine alpha.26.12.24`。
- **成本预算里记上第 16 章**（`plugin/lib/criteria/cost-budget.json`）：`flange`，tick 240、768×480，模型 90 / 120，计划 30 / 60。
- **说明与技能里的地址跟着换**：这份 `README.md`、技能 `a3dfm-scene-authoring` 与它的 `wiring-a-page.md` 里的 CDN 地址与 npm 的 archive 都指着 `alpha.26.12.24`。

## alpha.26.12.23.ver1（追随引擎的 `alpha.26.12.23`）

第一个按新规则发布的版本（用户 2026-12-23 定的四条：引擎按年月日发布；插件追随当前最新的引擎版本，版本号是引擎版本加 `.ver1/2`；插件对过去的非破坏性改动兼容、兼容 5 个版本的引擎迭代，破坏性升级之后用插件做引擎开发时要提醒 agent 版本不兼容、去升级；版本号写成 `<阶段>.<年>.<月>.<日>`）。引擎的源码没有变（Protocol 74 / Plan 75）；三个文件这次由新工具链（`moon 0.1.20261218` / `moonc v1.0.0-rc3`）重新构建，字节与当天早些时候的发布不同，真机上的像素摘要逐个相同。变的是发布的说法与这份插件对自己和引擎的态度：

- **版本号**：`a3dfm version` 报 `a3dfm alpha.26.12.23.ver1  plugin a3dfm alpha.26.12.23.ver1  follows engine alpha.26.12.23`；MCP 服务器的 `serverInfo.version` 是插件的版本；`doctor` 与 `engine` 说出跟随的引擎版本（连同它发布时说的 Protocol / Plan）和窗口里的更旧版本。引擎的 `package.json` 写 `0.0.0-alpha.26.12.23`——npm 只认 semver，这是同一个版本号它能接受的唯一写法。
- **兼容窗口**：`engine.json` 的顶层是插件**跟随**的引擎版本，`compatible` 是它还能运行的更旧版本（最新在前，连同跟随的一起至多 5 个）；每个版本的记录带着三条地址、三个文件的 SHA-256 与它发布时说的 Protocol / Plan。窗口里的版本按三个文件的 SHA-256 认，工具都能跑；工程里的引擎比跟随的旧的，`a3dfm engine install` 按工程自己的方式把它升上去。**窗口外的拒绝并提醒 agent 该升级哪一边**：比窗口旧或跨过了一次破坏性改动——升级引擎，并给出这个工程引入引擎的那条路；比插件知道的还新——更新插件，引擎不降级；名字在窗口里但文件不是——改过了，或从别的源码构建的。命令行里是退出码 1 的一行 `error: …`。
- **检出里的 ABI 核对**：在引擎仓库自己的检出里，构建不是任何已发布的版本，工具加载它之后核对它说的 Protocol / Plan 与 `engine.json` 的 `abi`（这份插件的文字与工具所依据的那一对）。不等——引擎做了破坏性改动而插件没跟上——**每个工具都拒绝**，提醒把插件先跟上去（把构建现在说的那一对写进 `abi`，再 `npm run llms`），或者检出插件跟随的那个引擎版本。各版本记录里的 `protocol` / `plan` 是发布的事实，发布后不再改；发插件时 `abi` 必须就是跟随版本的那一对，打包脚本核对。
- **MCP**：引擎加载不了的时候（窗口外、工程里没有、ABI 动了），工具的回答是 `isError: true` 的结果，带着原话——此前这种情况是 JSON-RPC 的内部错误（`-32603`），有的客户端只给模型看一句“内部错误”。服务器也不再因此退出：此前在没有引擎的工程里启动的服务器，还没等到第一次调用就死了（加载引擎的那个承诺失败时没人在等它），客户端只看到服务器没了。服务器的使用说明里写明了窗口与拒绝。
- **发布工具**：`node scripts/dev/pack.mjs` 只在带着插件标签的提交上打包发布，并核对**提交说的和标签说的一致**——两份清单的 `version` 就是标签，`engine.json` 跟随的版本就是标签里的引擎版本，`abi` 是那个版本的一对，引擎自己的标签在，树里的 `dist/` 就是那个版本的文件——不一致就拒绝；zip 是 `a3dfm-plugin-<插件版本>.zip`。`npm run dist` 核对 `engine.json` 的 CDN 地址镜像的标签就是它说的版本号（标签就是版本），三个文件写的源代码也是这个标签。发布包里的文件带的是版本自己的日期，不是提交的时间，所以 zip 的字节只取决于插件的内容；归档程序按世界的时钟（UTC）启动——zip 条目里的时间是本地时钟，同一个提交在三个时区曾是三个 zip。
- **`help` 印的是敲命令时的写法**：`a3dfm lint scene.mjs …`，不再是仓库里的路径 `plugin/bin/a3dfm.mjs …`；入口在哪里，在用法清单末尾说一次。
- 技能 `a3dfm-scene-authoring` 的“准备”一节按窗口与 ABI 重写；技能 `a3dfm-engine-change` 多了一节“When the change moves the ABI”（把插件跟上去的顺序）。`references/wiring-a-page.md` 的地址换成新标签。

## alpha-2026.12.23.2（插件 0.1.0，绑定引擎的 `alpha-2026.12.23-engine` 不变）

同一天的第二次发布，所以是 `.2`。**只重发插件**：引擎的三个文件与 `alpha-2026.12.23` 逐字节相同，所以引擎不另打标签，`engine.json` 的绑定不动，只有插件标签 `alpha-2026.12.23.2-plugin`；发布页上除了 zip 与它的校验和，另挂这个提交的 `llms.txt`（插件的 `schema` 打印的就是它）。内容是一次对照标准原文的审查（2026-12-23，MCP 2026-07-28 与 Agent Plugins 1.1.0）：

- **MCP：必需字段**。2026-07-28 的每个请求都要带 `io.modelcontextprotocol/clientCapabilities`（`{}` 表示没有），缺了服务器必须以 `-32602` 拒绝——此前不查。
- **MCP：错误码**。握手之前发来的请求此前答 `-32002`；2026-07-28 把 `-32000`…`-32019` 划给旧实现，要求新实现不再用，改成标准的 `-32600`（客户端探测时代的回退不绑定任何一个码，所以不受影响）。
- **MCP：请求 id**。id 必须是字符串或整数、不得为 null（`-32600`）；`jsonrpc` 写了就必须是 `"2.0"`；通知一律不答。
- **MCP：输入校验**。`applyScene`、`tx`、`gym` 的 schema 补上闭合（`additionalProperties: false`，九个工具现在全部闭合），服务器按它拒绝工具不收的参数并点名；`observe` 与 `inspect` 标 `readOnlyHint`。清单 4760 字节（预算 4800），多出的字节从重复的描述句里省出来。
- **MCP：取消**。`notifications/cancelled` 此前读不到（一个请求跑完之前不读 stdin）。现在读线程一直读：还在排队的请求被取消就跳过，正在等引擎加载或等浏览器的请求被取消就不答。引擎本身是同步的，一次计算一旦开始会跑完——这一点如实写着。
- **MCP：说明文字**里去掉旧名，补上 `criteria` 与 `spec` 是干什么的。
- **命令行**：`a3dfm help <命令>`（或 `<命令> --help`）印出这条命令自己的说明；`--version`（`-v`）、`--help`（`-h`）；命令不收的参数被拒绝并给出最接近的那个（`--tickk` → `did you mean --tick?`）。说明只有一个来源（`lib/cli.mjs` 的头注释），并有一条测试钉住“代码读的参数”与“说明写的参数”是同一组——审查时发现七个参数代码在读而说明没写：`sheet --grid`，`diff`/`visual` 的 `--max-diff`、`--min-within16`、`--min-psnr`，`visual` 的 `--session`、`--width`、`--height`；`spec` 的一整组也没写出来。用法里补上一直缺着的 `tiers`。
- **技能**（`a3dfm-scene-authoring`）：去掉旧名；`engine install` 在 npm 工程里跑的是引擎标签 archive 的地址，不是 `a3dfm@<版本>`；轨道上限按预算档写全（默认档 128、主角档 500，此前只写了 128）；客户端配置四条从“把引擎接进页面”里挪出来，单独成节；说明里写清 `spec` 属于另一份技能。`references/wiring-a-page.md` 的 CDN 与离线片段补上后文用到的四个导入。
- **API 参考**（`llms.txt`）：标题去掉旧名；开头那句“坐标限制在 -16..16”是过时的（同一份文件后面就写着位置可达 ±2³⁰ 单位），改成“位置可达 ±2³⁰ 单位，运动与交互的部分留在锚点周围 -16..16”。
- 插件的 `README.md` 多了一节“MCP 服务器”：九个工具、两个时代各自的规则、闭合的输入、取消，以及“场景是进程的状态”这条边界。

## alpha-2026.12.23（插件 0.1.0，绑定引擎的 `alpha-2026.12.23-engine`）

- **标签改按日期命名，一次发布两个**（2026-12-23 定）：`alpha-2026.12.23-engine` 是引擎产物——三个文件与 `SHA256SUMS`（也在引擎标签的树里的 `dist/` 下）、`llms.txt`、许可与快速开始；`alpha-2026.12.23-plugin` 是本插件——`a3dfm-plugin-alpha-2026.12.23.zip`。`engine.json` 的发布名是 `alpha-2026.12.23`，三条地址（npm 的 archive、CDN、发布页）都指向引擎标签。三个文件里“对应源代码”一行写的就是引擎标签，所以在标签上重新构建得到的是同样的字节；`a3dfm engine install` 给出的地址随之更新。
- 修掉一个 bug：在引擎仓库自己的检出里，任何子工程都会被当成“装了 a3dfm 包”——Node 允许一个包按自己的名字引用自己，而发布的 `dist/` 从这次起提交在仓库里。现在只有包管理器装在工程里的才算，子工程按它自己的三种引入来判断。
- 按 Agent Plugins 1.1.0 重排成标准插件：根上 `plugin.json`、`mcp.json`，技能在 `skills/`，发布时打成 `a3dfm-plugin-<发布>.zip`。
- 一条命令行 `bin/a3dfm.mjs`：原来散在各处的脚本收成一个入口，新增 `inspect`、`engine`、`doctor`、`version`。
- 插件不内置引擎，但绑定它的一个发布（`engine.json`：发布名、npm 版本、三种引入方式各一条地址、三个文件的 SHA-256），工具只在这个发布上运行。**项目怎么引入引擎，工具就怎么拿**——这就是普通的 web 依赖管理，没有一条“挨个试”的下载地址链：npm 工程读 `node_modules/a3dfm`，版本不对由工程自己的包管理器（npm / pnpm / yarn / bun）升级或降级，`a3dfm engine install` 替你跑那一行；页面从 CDN 引入，就用页面里那个地址（按 SHA-256 核对后缓存）；离线打进工程的，就读工程里的文件。工程里还没有引擎时工具不私自下载一份，而是拒绝并指路：`a3dfm engine install [--way npm|cdn|offline]` 按工程的方式把它集成进去。开发与离线另有 `A3DFM_ENGINE_HOME` 与检出里的 `_build`。
- 修掉一个 bug：`a3dfm engine forget` 此前只打印“已丢弃”，没有真的丢弃。
- npm 工程不必等发包：`a3dfm engine install` 在 npm 工程里跑的是 `npm install <标签的 archive 地址>`（pnpm / yarn / bun 同理），纯 HTTPS；装进来的文件在 `node_modules/a3dfm/dist/`，工具从那里读。插件的 README 多了一节“把引擎接进页面”（三种引入与一帧三步的写法），技能多了一份 `references/wiring-a-page.md`。
- 发布的三个文件随发布的标签提交（`dist/`：`runtime.js`、`engine-gc.wasm`、`engine.wasm` 与 `SHA256SUMS`），镜像 GitHub 的 CDN（jsDelivr）直接取得到，页面可以 `import`，不依赖 npm。发版时 `npm run dist`（`scripts/dev/dist.mjs`）从构建写出 `dist/`，逐个文件对插件的绑定核对。alpha-0.1 的标签早于这个约定，当时补了第二个标签 `alpha-0.1-dist`（它的树加上 `dist/`）；从 `alpha-2026.12.23` 起，每个发布有自己的引擎标签。`a3dfm engine install --way cdn` 与 `--rewrite` 先核实这个地址真能取到绑定的发布，取不到就如实说，不给页面一行加载不了的 `import`，也不把页面改到那样的地址；能取到，页面指着别的地址（包括取不到的）时 `--rewrite` 就改成它。离线安装先用本地核对过的拷贝（`A3DFM_ENGINE_HOME` 指的目录，或工具为某个页面地址留下的），没有才去发布页取。
- 给 ZCode、Claude Code 这一类客户端的薄清单：`.claude-plugin/plugin.json`、`.mcp.json`、`hooks/hooks.json`。
- 流程层落地：`spec`（规范卡、轮次、R1–R3 递归；状态就是项目里的 `specs/<slug>/card.md`）、`hooks.json` 里的几道闸（没有规范卡不改 `packages/`、注册表要有带用户确认的修订、一轮没有带回执的通过不提交）、改引擎的技能 `a3dfm-engine-change`，MCP 多一个 `spec` 工具。

## 0.1.0（alpha-0.1）

- 第一个版本，随引擎的 `alpha-0.1` 发布：MCP 服务器（八个工具）、命令行、技能、判据注册表与示例场景，当时是自定义的“agent 套件”包，自带引擎的发布物。
