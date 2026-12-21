# 更新记录

## 未发布

- 按 Agent Plugins 1.1.0 重排成标准插件：根上 `plugin.json`、`mcp.json`，技能在 `skills/`，发布时打成 `a3dfm-plugin-<发布>.zip`。
- 一条命令行 `bin/a3dfm.mjs`：原来散在各处的脚本收成一个入口，新增 `inspect`、`engine`、`doctor`、`version`。
- 插件不内置引擎，但绑定它的一个发布（`engine.json`：发布名、npm 版本、三种引入方式各一条地址、三个文件的 SHA-256），工具只在这个发布上运行。**项目怎么引入引擎，工具就怎么拿**——这就是普通的 web 依赖管理，没有一条“挨个试”的下载地址链：npm 工程读 `node_modules/a3dfm`，版本不对由工程自己的包管理器（npm / pnpm / yarn / bun）升级或降级，`a3dfm engine install` 替你跑那一行；页面从 CDN 引入，就用页面里那个地址（按 SHA-256 核对后缓存）；离线打进工程的，就读工程里的文件。工程里还没有引擎时工具不私自下载一份，而是拒绝并指路：`a3dfm engine install [--way npm|cdn|offline]` 按工程的方式把它集成进去。开发与离线另有 `A3DFM_ENGINE_HOME` 与检出里的 `_build`。
- 修掉一个 bug：`a3dfm engine forget` 此前只打印“已丢弃”，没有真的丢弃。
- 给 ZCode、Claude Code 这一类客户端的薄清单：`.claude-plugin/plugin.json`、`.mcp.json`、`hooks/hooks.json`。
- 流程层落地：`spec`（规范卡、轮次、R1–R3 递归；状态就是项目里的 `specs/<slug>/card.md`）、`hooks.json` 里的几道闸（没有规范卡不改 `packages/`、注册表要有带用户确认的修订、一轮没有带回执的通过不提交）、改引擎的技能 `a3dfm-engine-change`，MCP 多一个 `spec` 工具。

## 0.1.0（alpha-0.1）

- 第一个版本，随引擎的 `alpha-0.1` 发布：MCP 服务器（八个工具）、命令行、技能、判据注册表与示例场景，当时是自定义的“agent 套件”包，自带引擎的发布物。
