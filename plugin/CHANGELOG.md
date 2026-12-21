# 更新记录

## 未发布

- 按 Agent Plugins 1.1.0 重排成标准插件：根上 `plugin.json`、`mcp.json`，技能在 `skills/`，发布时打成 `a3dfm-plugin-<发布>.zip`。
- 一条命令行 `bin/a3dfm.mjs`：原来散在各处的脚本收成一个入口，新增 `inspect`、`engine`、`doctor`、`version`。
- 插件不内置引擎，但绑定它的一个发布（`engine.json`：发布名、地址、三个文件的 SHA-256），工具只在这个发布上运行：项目里是它就原地用，是别的发布就拒绝并由 `a3dfm engine install` 升级或降级，项目里没有就从发布页加载（`A3DFM_ENGINE_URL` 可指镜像）并可以放进项目；离线用 `A3DFM_ENGINE_HOME` 指一个目录。
- 给 ZCode、Claude Code 这一类客户端的薄清单：`.claude-plugin/plugin.json`、`.mcp.json`、`hooks/hooks.json`。
- 流程层落地：`spec`（规范卡、轮次、R1–R3 递归；状态就是项目里的 `specs/<slug>/card.md`）、`hooks.json` 里的几道闸（没有规范卡不改 `packages/`、注册表要有带用户确认的修订、一轮没有带回执的通过不提交）、改引擎的技能 `a3dfm-engine-change`，MCP 多一个 `spec` 工具。

## 0.1.0（alpha-0.1）

- 第一个版本，随引擎的 `alpha-0.1` 发布：MCP 服务器（八个工具）、命令行、技能、判据注册表与示例场景，当时是自定义的“agent 套件”包，自带引擎的发布物。
