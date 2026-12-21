# a3dfm 的 agent 插件

让 agent 用 a3dfm（Agent Operate 3D with Moon，一个跑在浏览器里的确定性 3D 引擎）干活的标准：一组使用说明、指导和管线规范——两份技能（搭场景、改引擎）与几个钩子——外加让它们可执行的一条命令行和一个 MCP 服务器。按 [Agent Plugins 1.1.0](https://agent-plugins.org/specification) 打包，零依赖，只要 Node.js 22 或更新。

**插件与引擎。** 引擎不需要插件；插件需要引擎——它的说明和能力都是引擎赋予的。所以插件**绑定一个引擎的发布**（`engine.json`：发布名、地址和三个文件的 SHA-256），它的工具只在这个发布上运行，保证同一条命令对检查场景的工具和对画面的页面是同一个意思。引擎本身是个普通的包，和 npm / WASM / JS 包没有区别，项目从 CDN、npm、GitHub 或直接下载引入。工具找引擎按这个顺序：

1. 环境变量 `A3DFM_ENGINE_HOME` 指的目录（同样按绑定的发布核对）；
2. 仓库检出里的 `_build`——插件和引擎一起开发的地方；
3. 命令运行的那个项目自己的引擎：`node_modules` 里的 `a3dfm` 包，或项目里放着那三个文件的目录。**和绑定的发布逐字节一样就原地用；不一样就拒绝**，`a3dfm engine install` 把项目升级或降级到绑定的发布（npm 依赖给出要改的版本，页面从 CDN 加载的给出要改的地址，`--rewrite` 直接改）；
4. 都没有：从发布页加载绑定的发布（`A3DFM_ENGINE_URL` 可以指一个镜像），逐个文件按 SHA-256 核对，留在 `PLUGIN_DATA/engine/`，之后不再联网；`a3dfm engine install` 把它放进项目的 `engine/`，并给出页面加载它的几行。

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
node bin/a3dfm.mjs doctor          # 这份插件是什么、绑定的发布、项目里的引擎一不一致、能不能加载
node bin/a3dfm.mjs engine           # 绑定的发布、项目里有什么、工具从哪里加载；engine install 把项目带到绑定的发布
node bin/a3dfm.mjs version
node bin/a3dfm.mjs lint scenes/orbital.mjs --tick 60
node bin/a3dfm.mjs mcp --tools     # MCP 的工具与它们的 token 估计
sha256sum -c SHA256SUMS            # 包里的每个文件
```

`doctor` 退出 0 就是装好了。

## 目录

```text
a3dfm/
├── plugin.json                 Agent Plugins 清单
├── mcp.json                    MCP 服务器：./bin/a3dfm.mjs mcp
├── hooks.json                   钩子：./bin/a3dfm.mjs hook（PreToolUse、PostToolUse）
├── engine.json                 绑定的引擎发布：名字、地址、三个文件的 SHA-256
├── bin/a3dfm.mjs               命令行（唯一的入口）
├── lib/                        命令行、MCP 服务器、公共库、判据注册表、引擎定位、规范卡（spec.mjs）、钩子（hook.mjs）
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

`bin/a3dfm.mjs <命令>`：`mcp`（服务器）、`schema`（API 规格，与仓库的 `llms.txt` 同一份）、`inspect [专题]`、`lint`、`observe`、`gym`、`rsi`、`sheet`、`diff`、`visual`、`repair`、`criteria list|run|receipt|doc`、`engine [install [--dir D] [--rewrite] | forget]`、`spec open|status|round|revise|close`、`hooks status|off|on`、`doctor`、`version`（`hook` 是 `hooks.json` 起的那个进程，不直接用）。每条命令和每个参数写在 `lib/cli.mjs` 的头注释里。

## 这个插件里没有的

- **引擎**：见上——插件绑定它的一个发布，不内置它。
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
