# 更新记录

发布按日期命名，一次发布两个标签：`<阶段>-<年.月.日>-engine` 是引擎产物，`<阶段>-<年.月.日>-plugin` 是本插件；同一天再发一次，日期后面加点号加序号（`alpha-2026.12.23.2`；2026-12-23 之前约定的写法是 `-2`）。

## 0.1.1（未发布；绑定引擎的 `alpha-2026.12.23-engine` 不变）

**插件的版本号是它自己的**，不和引擎的同步：插件随时可以更新，每次发布插件都是一个新的插件版本；引擎发布时插件必然跟着升版本、换绑定；两次引擎发布之间，每个插件版本都绑定当前最新的引擎发布（用户 2026-12-23 定）。这条规则是在 `alpha-2026.12.23.2` 发出去之后定的，所以下面的两次发布带的都是 `0.1.0`（本该各有各的版本号）；从这一版起每个版本只发一次。

- **版本与绑定分开说**：`a3dfm version` 报 `a3dfm <插件版本>  plugin a3dfm <插件版本>  bound to the engine release <发布名> (a3dfm <引擎版本>)`；`a3dfm doctor` 第一行是插件的版本，绑定另起一行；MCP 服务器的 `serverInfo.version` 是插件的版本（此前在包里报的是引擎的发布名，在仓库里报的是引擎 `package.json` 的版本）。仓库里和包里一个样——此前插件被解压在某个工程下面两层时，会把那个工程的 `package.json` 当成自己的版本。
- **`help` 印的是敲命令时的写法**：`a3dfm lint scene.mjs …`，不再是仓库里的路径 `plugin/bin/a3dfm.mjs …`；入口在哪里，在用法清单末尾说一次。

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
