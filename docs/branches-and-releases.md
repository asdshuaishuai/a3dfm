# 分支与发布

> **2026-12-23 定（用户）**：远端只留四个长期分支——`main`、`dev`、发布线 `alpha-2`，和每个发布一个的归档分支 `archive/alpha-<年-月-日>`。本文是这条规范的正本；`AGENTS.md` 里的英文条目（“Four branches, four jobs”与两条讲发布的条目）说的是同一件事。

## 1. 四个长期分支

| 分支 | 放什么 | 规则 |
| --- | --- | --- |
| `main` | 当前版本与文档 | 推送即部署展厅、跑 CI。什么时候带上一次发布由用户定，没说就停在原地（2026-12-23：用户定 `alpha-2026.12.23` 是一个里程碑，`main` 从 `dev` 快进，展厅重新部署；同日下午定 `main`、`dev`、`alpha-2` 三个分支保持一致） |
| `dev` | 工作落的地方：集成分支 | 只快进推送，不强推；每次推送都应当过得了门禁 |
| `alpha-2` | alpha 的发布线 | 不在上面开发；每次发布从 `dev` 快进到它，发布的两个标签打在它的头上 |
| `archive/alpha-<年-月-日>` | 某一次发布的归档：打在那次发布的提交上，一个发布一个 | 只建一次，不移动，不合入。第一个是 `archive/alpha-2026-12-23`（与 `alpha-2` 一起在 `fd4138f` 上）；同日再发的发布带序号：`archive/alpha-2026-12-23.2` |

## 2. 工作怎么落到分支上

- 默认直接在 `dev` 上做：一个工作包一个或几个提交，每个提交都过得了门禁。
- 需要并行或需要隔离时，从 `dev` 切一个短命分支，做完快进合回 `dev`，**同一次工作里**把本地和远端的这个分支都删掉。远端不长期留工作分支。
- 不往分支上“封存”东西：不该合入的内容，要么是 `dev` 上一个带理由的提交，要么就丢掉。2026-12-23 之前仓库里封存过守望者与守灯人的源码（`archive/watcher`、`wip/watcher-2026-12-13`、`park/keeper-character`），那天按用户的决定全部放弃；设计文档与 V2.1 开发计划里写着“源码终态在 `archive/watcher`”的条目是当时的记录，那些分支已经不在了。
- 克隆的配置是标准的：`remote.origin.fetch` 取全部分支，`fetch.prune` 打开。`git fetch` 一次就能看到远端的全部分支，远端删掉的会自动从跟踪引用里消失。

## 3. 发布

**命名**：发布名是 `<阶段>-<年.月.日>`（点），例如 `alpha-2026.12.23`；标签是发布名加后缀——`<发布>-engine` 是引擎产物，`<发布>-plugin` 是 agent 插件的产物；同一天再发一次，日期后面加点号加序号：`alpha-2026.12.23.2`、`.3`（2026-12-23 定；在那之前约定的写法是 `-2`）。归档分支把日期里的点换成横线，同日再发时带上序号：`archive/alpha-2026-12-23`、`archive/alpha-2026-12-23.2`。**版本号（2026-12-23 用户定）。** 插件和引擎的版本号不同步，各走各的：引擎的版本是 `package.json` 里的（现在是 `0.1.0`），`plugin/engine.json` 的 `version` 报的就是它；插件的版本是 `plugin/plugin.json` 里的（连同 `.claude-plugin/plugin.json`），是它自己的版本线。插件随时可以更新，每次发布插件都是一个新的插件版本；引擎发布时插件必然跟着升版本、换绑定；下一次引擎发布之前，插件的每个版本都绑定当前最新的引擎发布。发布名（按日期）和版本号是两回事：发布名给标签和归档分支，版本号给清单、`a3dfm version` 和更新记录。一次发布之后第一次改到包里的东西，就把版本升上去，更新记录开一节“未发布”记下；发布时那一节改成发布名。规则定下之前发出的 `alpha-2026.12.23` 与 `alpha-2026.12.23.2` 带的都是插件的 `0.1.0`，所以那两个包自报相同；从 `0.1.1` 起每个版本只发一次——打包脚本在带着插件标签的提交上，遇到以前某个插件标签发过的版本号就拒绝打包。

**做法**（顺序）：

1. `alpha-2` 从 `dev` 快进。
2. 构建引擎的三个文件，声明里写引擎标签：`A3DFM_SOURCE_REF=<发布>-engine npm run build`（标签已经打上之后，普通的 `npm run build` 自己会认出来）。
3. 改绑 `plugin/engine.json`：发布名、三条指向引擎标签的地址（npm 的 archive、CDN、发布页）、三个文件的 SHA-256；`demo/web/index.html` 的 `<meta name="a3dfm-engine">` 改成新地址；`npm run dist` 写出 `dist/` 并核对（字节，以及每个文件写的源代码就是引擎标签）。
   **升插件的版本**：引擎发布了，插件跟着发一个新版本——`plugin/plugin.json` 与 `.claude-plugin/plugin.json` 的 `version` 升到下一个（修正与文档动补丁号；新的工具、参数或技能能力动次版本号），更新记录最上面的“未发布”一节改成这一版。
4. 更新写着发布名的文档：`README.md`、`docs/README.md`、`docs/usage.md`、`docs/agentfield-status-and-plan.md`、插件自己的 `README.md`、`CHANGELOG.md`（上一版的“未发布”一节改成这一版）与 `skills/a3dfm-scene-authoring/references/wiring-a-page.md`，以及 `AGENTS.md`。归档里的文档不跟着发版改。
5. 过门禁，做发布提交，推送 `dev` 与 `alpha-2`；两个标签**先只打在本地**。
6. 在标签的干净检出里（`git worktree add --detach tmp/release/src <提交>`，是 git 自己的检出）跑 `npm run check`、`npm test`，再 `npm run build`：三个文件必须与标签里的 `dist/` 逐字节相同。带着插件标签的提交上，打包脚本会核对插件版本号：和以前某个插件标签发过的相同就拒绝——所以漏升版本在这一步就会红，标签还没推。镜像（`tmp/shadow`）不是 git 自己的检出，`tests/plugin.test.mjs` 里 `own()` 之下的测试在镜像里被跳过，所以这一步不能省。
7. 全过之后推两个标签；在真机上过 `wgsl`、`physics`、`compare` 与快速开始（两个后端 × 两个引擎构建）。
8. 两个 GitHub 预发布，先存草稿。引擎的挂 `dist/` 的四个文件、`llms.txt`、三份许可文本（构建写出的 `NOTICE`）与 `quickstart.zip`；插件的挂 `a3dfm-plugin-<发布>.zip` 与它的校验和（`node scripts/dev/pack.mjs`，在标签的提交上打）。附件下载回空的目录逐字节核对，再发布为预发布。
9. 联网核对：jsDelivr 上三个文件的状态、跨域头与摘要；`a3dfm engine install` 的 CDN 与 npm 两条路；一个只放在本机静态服务器上的页面从 CDN 把引擎取来，在浏览器里读数。
10. 建归档分支：`git branch archive/alpha-<年-月-日> <发布提交>`，推送。
11. 读数写回文档（《发布记录》`docs/releases.md` 里这次发布的那一节——只追加，每次发布一节；`AGENTS.md` 的快照行；一页纸里的摘要），提交推送 `dev`。推完看 CI 两个工作流的结果，不只是 GPU 门禁那一个——2026-12-21 到 23 之间构建工作流在 `dev` 上一直红着，没有人读它。

`alpha-0.1`（2026-12-21）早于这套做法：它的树里没有 `dist/`，带着文件的是补的第二个标签 `alpha-0.1-dist`；它也没有归档分支，标签就是记录。

**只重发插件**（引擎没变）。引擎的三个文件与上一次发布逐字节相同——`packages/` 与两套着色器没动——而插件或文档变了时，只重发插件，不另给引擎打标签：

1. 在 `dev` 上做完，过门禁；`alpha-2` 从 `dev` 快进（这次 `main` 也一起，用户定三个分支保持一致），推送。
2. `plugin/engine.json` 不动：绑定还是上一次的引擎发布，三条地址与三个摘要都不变；`dist/` 不重写，`demo/web/index.html` 的 `<meta name="a3dfm-engine">` 不改。**版本要升**：这是插件的一次发布，`plugin/plugin.json` 与 `.claude-plugin/plugin.json` 的 `version` 必须是一个没发过的（见上面“版本号”）；更新记录最上面的“未发布”一节改成这一版。
3. 在发布提交上只打一个标签 `<发布>.<序号>-plugin`，**先只在本地**。在标签的干净检出里（同上面第 6 步）跑 `npm run check`、`npm test`，再 `node scripts/dev/pack.mjs` 打包：它从 HEAD 上的插件标签取发布名，zip 是 `a3dfm-plugin-<发布>.<序号>.zip`。
4. 推标签；建一个 GitHub 预发布，先存草稿：挂 `a3dfm-plugin-<发布>.<序号>.zip` 与它的校验和，另挂这个提交的 `llms.txt`——插件的 `schema` 打印的就是它，而引擎发布页上的那一份是引擎那次发布的。附件下载回空的目录逐字节核对，解压后 `bin/a3dfm doctor`、`version`、`lint`、`schema`、`mcp --tools` 各跑一遍，再发布为预发布。
5. 引擎与着色器没动，`wgsl` / `physics` / `compare` 不重跑；绑定没动，jsDelivr 上三个文件的状态与摘要再读一遍即可。**例外是工具链动了。** 站点的页面层由 CI 当天装的工具链构建，编译器换了版本就不算“没动”：GPU 门禁按路径过滤，不会为这样的推送醒来，要手动触发一次带上 `compare` 的（`gh workflow run gpu-gate.yml --ref dev -f run_compare=true`），绿了再推 `main`，真机上也重跑一遍（2026-12-23 发 `.2` 时就是这样）。
6. 建归档分支 `archive/alpha-<年-月-日>.<序号>`，推送。
7. 读数写回《发布记录》，提交推送 `dev`，`main` 与 `alpha-2` 跟上。

第一个这样发的是 `alpha-2026.12.23.2`（2026-12-23）。
