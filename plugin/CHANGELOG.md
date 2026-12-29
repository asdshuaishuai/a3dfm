# 更新记录

这是 agent 插件每个版本改了什么的摘要。**发布流程、版本号的写法与兼容窗口**在仓库的《发布说明》（[`docs/releases.md`](https://github.com/asdshuaishuai/a3dfm/blob/dev/docs/releases.md)），每一次发布的完整读数也在那里；这里不复述规则。

## alpha.26.12.29.ver1（追随引擎的 `alpha.26.12.29`）

- 绑定挪到 `alpha.26.12.29`；`alpha.26.12.25`、`alpha.26.12.24` 与 `alpha.26.12.23` 在兼容窗口里（同一对 Protocol / Plan，74 / 75）。
- 引擎随之生效的修复：Safari（WebKit）上 WebGPU 后端交得出帧；旧的 Dawn（Chrome 131）上开着天光背景的章交得出帧；展厅页在 WebGPU 交不出头几帧时自己退到 WebGL2 并写明原因。
- 工具：规范卡开一轮之前要写齐五个字段（与 `spec open` 同一组），卡上的日期按本地时钟；命令行在 macOS 上经管道输出不再被截断（`lib/exit.mjs`）；校验浏览器的启动器找得到 macOS 上的浏览器与真机的 GPU。
- 说明里写明引擎发布页上的 npm 包与把引擎嵌进去的单文件；工具链不变（`moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`）。

## alpha.26.12.25.ver1（追随引擎的 `alpha.26.12.25`）

- 绑定挪到 `alpha.26.12.25`；`alpha.26.12.24` 与 `alpha.26.12.23` 在兼容窗口里（同一对 Protocol / Plan，74 / 75）。
- 引擎的一处修动随之生效：bundle 在任何帧大小下都能导入。
- 说明与技能里的地址跟着换；工具链不变（`moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`）。

## alpha.26.12.24.ver1（追随引擎的 `alpha.26.12.24`）

- 绑定挪到 `alpha.26.12.24`；引擎的源码自 `alpha.26.12.23` 没动，变的是名字、地址、展厅的第 16 章与发布的做法（核对入库、工具链钉版本）。
- 成本预算里记上第 16 章（`flange`）；说明与技能里的地址跟着换。

## alpha.26.12.23.ver1（追随引擎的 `alpha.26.12.23`）

- 第一个按新规则发布的版本：`a3dfm version` 报插件版本与它追随的引擎版本；兼容窗口；检出里的 ABI 核对；MCP 在引擎加载不了时答 `isError`；`pack.mjs` 核对提交说的和标签说的一致；`help` 印的是敲命令时的写法。

## alpha-2026.12.23.2（插件 0.1.0，绑定引擎的 `alpha-2026.12.23-engine`）

- 只重发插件。MCP 按 2026-07-28 的原文逐条核对：必需字段、错误码、请求 id、闭合的输入校验、取消。
- 命令行多了 `help <命令>`、`--version`、`--help`；技能、`llms.txt` 与 `README.md` 去掉旧名、补上新工具的说明。

## alpha-2026.12.23（插件 0.1.0，绑定引擎的 `alpha-2026.12.23-engine`）

- 按 Agent Plugins 1.1.0 重排成标准插件；一条命令行 `bin/a3dfm.mjs`（新增 `inspect`、`engine`、`doctor`、`version`）。
- 插件不内置引擎，绑定一个发布（`engine.json`）；npm 工程从标签的 archive 安装；给 ZCode、Claude Code 这一类客户端的薄清单；流程层落地（`spec`、钩子）。
- 修掉两个 bug：在引擎仓库的检出里子工程被当成“装了包”；`a3dfm engine forget` 没有真的丢弃。

## 0.1.0（alpha-0.1）

- 第一个版本，随引擎的 `alpha-0.1` 发布：MCP 服务器（八个工具）、命令行、技能、判据注册表与示例场景。
