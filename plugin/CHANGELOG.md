# 更新记录

发布按日期命名，一次发布两个标签：`<阶段>-<年.月.日>-engine` 是引擎产物，`<阶段>-<年.月.日>-plugin` 是本插件；同一天再发一次，日期后面加序号（`alpha-2026.12.23-2`）。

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
