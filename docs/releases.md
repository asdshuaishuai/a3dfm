# 发布记录

> **只追加。** 每一次发布一节：定下的事、做法上改了什么、标签落在哪个提交、门禁与读数、每个文件的 SHA-256、发布之后联网核对到的结果。怎么发是规范，在《分支与发布》（[`branches-and-releases.md`](branches-and-releases.md)）；这里只记发了什么、量到了什么。
>
> 这里的记录原先夹在 V2.1 开发计划的 §11.5 与 §11.6 里。发布是只追加的记录，不该跟着一份已经闭合的计划走，2026-12-23 文档归档时挪到这里；那两节只留一行指向这里。`main` 的合入、`tmp/` 的清空这类随发布发生的事，记在当次发布那一节的末尾。

| 发布 | 日期 | 标签 | 提交 | 归档分支 | 一句话 |
| --- | --- | --- | --- | --- | --- |
| `alpha-0.1` | 2026-12-21 | `alpha-0.1`，补的 `alpha-0.1-dist` | `ce5a342`（`alpha-0.1`）、`4c92dd6`（`alpha-0.1-dist`） | 没有（早于这套做法，标签就是记录） | 第一个预发布；agent 套件当时是自带引擎的包 |
| `alpha-2026.12.23` | 2026-12-23 | `alpha-2026.12.23-engine`、`alpha-2026.12.23-plugin` | `fd4138f` | `archive/alpha-2026-12-23` | 从这次起按日期命名、一次两个标签；里程碑，`main` 随之合入并部署展厅 |
| `alpha-2026.12.23.2` | 2026-12-23 | `alpha-2026.12.23.2-plugin`（引擎的标签不动） | `91dea52` | `archive/alpha-2026-12-23.2` | 同日再发，只重发插件；`.N` 的写法从此定下；途中 MoonBit 发了新版工具链，参考 `NOTICE` 重写，本机与 CI 一起升到它 |
| `alpha.26.12.23` | 2026-12-23 | `alpha.26.12.23`（引擎）、`alpha.26.12.23.ver1`（插件） | 发布提交（`git rev-parse --short alpha.26.12.23`） | `archive/alpha.26.12.23`（同一个提交） | 版本号换一套写法后的第一次发布：引擎按年月日、标签就是版本，插件追随引擎；插件多了兼容窗口与检出里的 ABI 核对；旧的三个发布页与四个标签按用户的话删除（`alpha-2026.12.23-engine` 留到 `main` 改指新地址） |

## 1. 引擎测试版本的准备与 `alpha-0.1`（2026-12-21）

### 1.1 测试版本的准备

**源码与版本号**。测试版本的源码是 GM-19 那个提交（`8b1e26b`，`dev`）；其后的提交只加了文档、检查工具与演示页面（`scripts/check/budget.mjs` 改成像页面那样逐章打开；第 15 章「雨夜高架桥」加入展厅，只在页面层），引擎三个包的源码相同。版本号建议 `v0.1.0-alpha.1`：沿用 `package.json` 的 0.1.0，仓库从未打过标签，V2 是阶段的代号、不是版本号。

**发布物**从这个提交的一次干净构建取：独立的工作树（没有未提交的改动），`npm run check` 0 警告，`npm test` 在那里跑了一遍——MoonBit 282/282（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33/33，`packages/runtime` 8/8），Node 487/487（50 个文件，两个引擎构建各一遍）——与 V2.1 开发计划 §11.2 的读数相同。工具链是 `moon 0.1.20261207` 与 Node `v22.23.3`（工具链没有钉版本：换一个版本编出的字节会不同，哈希与像素应当相同）。每个文件的 SHA-256：

| 文件 | 大小 | SHA-256 |
| --- | --- | --- |
| `engine-gc.wasm` | 343 KiB | `d1b9ca85244487775f1bd7c22744913eefb733d7475b9366c92be31515d2948d` |
| `engine.wasm` | 562 KiB | `3c35d44bc137caa89999f480dd0b0eaa8728cd55835d749e81bcbf4630568f36` |
| `runtime.js` | 4091 KiB | `aa4e0ae5dbdb856f51be4bd2b1b0e672b3157150ffbbbb6f4bb3eb1a11e73550` |
| `llms.txt` | 78 KiB | `0addb55616f70ae2ad16420a3bbcabca065c9c4df0351a940d899e9e4a3b14fd` |
| `LICENSE` | 34 KiB | `8d56b405468aad11f87ab5763f901e276e08d9646ff5c8481b1762b6b789e9ed` |
| `NOTICE` | 14 KiB | `8582de820e20c040ea31a549856b89caf35f407535598b62a5680c71b7cfceb1` |
| `licenses/Apache-2.0.txt` | 11 KiB | `86460c45017ffacb9aa9e18850fa9fdb036339dc8851125465f4a3f3442fc894` |

发布物本身又在这台机器的真机上过了一遍：`wgsl` 14 个着色器模块有效，`physics` 254 条判定 × 两个后端全过、0 条 WebGPU 报错，`compare` 十四章两个后端逐章一致、像素摘要 14/14 与记录的相同。检查单里的存储预算工具 `scripts/check/budget.mjs` 那时已经过期（还按 2026-12-13 之前的方式把十四章堆进同一个引擎不释放，在城市一章顶满 128 个网格），改成像页面那样逐章打开：十四章打开到最后一章时是 43 / 128 个网格、31 / 64 张贴图、43.9 MB / 96 MiB（它在主角档上）。

**随发布物备好的**（本地目录 `tmp/release/v0.1.0-alpha.1/`，不入库）：发布物与 `SHA256SUMS`、构建信息与那个工作树上的门禁日志、在两个后端上照着快速开始跑通的读数（WebGPU 与 WebGL2 两个后端、`engine-gc.wasm` 与 `engine.wasm` 两个构建，四种组合都是 1 个实体、状态哈希 `5288a5ed703e8e6c`、画面中央像素 `[200, 77, 14]`（橙色的球））、发布说明的草稿（能力、发布物、已知问题、接入、反馈模板）。

**没有做的**。非 Chromium 浏览器的冒烟：这台机器上只有 Chromium 内核的浏览器，发布说明里写明“只验证过 Chrome / Edge”。旧分支 `release/alpha` 上的《发布注意事项》对着的是旧的 `main`（`29902a7`，Protocol 62 / Plan 66）；发布 `alpha-0.1` 时它按用户的指示随分支删掉了（提交 `536ba48`），以发布的材料与《使用说明》为准。

**对外的三步等用户确认**：打标签并推送、建 GitHub 预发布（先存草稿）、把 `dev` 合回 `main`（推送即部署展厅；`main` 现在是 `7503f27`，`dev` 比它多 46 个提交）。 **2026-12-21 的决定。** 用户看了测试版本的材料后定：展厅先发布到 GitHub Pages——切一个新的分支 `alpha-2`（从 `dev`），`dev` 快进合并到 `main` 并推送（推送即部署），不打标签、不建 GitHub Release；第 15 章合入之后才合并，所以线上是十五章。

### 1.2 发布与读回

**2026-12-21 发布 `alpha-0.1`。** 用户更正：`alpha-2` 是真正的 alpha 发布线，标签叫 `alpha-0.1`，GitHub 上标为预发布，`release/alpha` 删掉。发布的做法：发布线从 `dev` 快进，标签打在它的头上；发布物从标签那次构建取——独立的工作树里 `npm run check` 与 `npm test` 过一遍，带上 `SHA256SUMS`；agent 套件打成一个独立的包（`node scripts/dev/pack.mjs`：命令行、MCP 服务器、引擎的发布物、`SKILL.md`、`llms.txt`、《使用说明》、规范与许可），它带着引擎，不用克隆、不用构建。完整的《使用说明》是[`usage.md`](usage.md)。工具上为此改了三处：agent 工具找引擎字节、运行时与页面档数时各有“独立包”的回落（仓库里的行为不变），需要展厅页的工具在包里明说；新测试在仓库外运行打好的包，钉住它与仓库里的引擎哈希相同、与 `llms.txt` 逐字节相同。打包的脚本在干净的工作树里接连抓到自己的三处错：打包曾从 `demo/web/` 取发布物，而 `npm test` 要到最后一步才写它（镜像里躺着旧的发布物，所以那里是碰巧过的）；`--out` 的参数解析漏了跳过取值；未跟踪的 `node_modules` 符号链接被当成了工作树里的改动。三处都改在标签之前，各有测试。

**发布 `alpha-0.1` 的读回。** 标签在 `ce5a342`（`alpha-2` 的头）。发布物从它的一次干净构建取：独立的工作树，`npm run check` 0 警告，`npm test` 全过（MoonBit 282/282（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33/33，`packages/runtime` 8/8），Node 494/494（51 个文件，两个引擎构建各一遍））；工具链 `moon 0.1.20261207`、Node v22.23.3。引擎的代码与测试版本的发布物（`8b1e26b`）逐字节相同——把许可节剥掉之后两个 wasm 与 `runtime.js` 都相同，差的只是声明里“对应源代码”那一行的提交号；所以 V2.1 开发计划 §11.2 三环境的像素读数对这份代码仍然成立。

| 文件 | 大小 | SHA-256 |
| --- | --- | --- |
| `engine-gc.wasm` | 343 KiB | `86b4422a3f191cf229ecd0789c5b2412091a28dbc3326fa856d3cac4553a8802` |
| `engine.wasm` | 562 KiB | `00095ea10e809790db47e4f3ce05aef30f1b01cf184aaa26a4d4d05da313374f` |
| `runtime.js` | 4091 KiB | `c22fbc350245f279f59517b7cd9c36da45ca78bcc01470982767fc52e630b584` |
| `llms.txt` | 78 KiB | `0addb55616f70ae2ad16420a3bbcabca065c9c4df0351a940d899e9e4a3b14fd` |
| `LICENSE` | 34 KiB | `8d56b405468aad11f87ab5763f901e276e08d9646ff5c8481b1762b6b789e9ed` |
| `NOTICE` | 14 KiB | `cc1dfc25fbe0afe85f8b7dba56073748b11313d8e894b33e5aacff36276a5618` |
| `Apache-2.0.txt` | 11 KiB | `86460c45017ffacb9aa9e18850fa9fdb036339dc8851125465f4a3f3442fc894` |
| `quickstart.zip` | 0.89 MiB | `257efeb9be1027ae080dde25ccea8da133a46295827c2d6de1e1ffa940c43b15` |
| `a3dfm-agent-suite-alpha-0.1.zip` | 1.06 MiB | `1185e780eb8927fa7b222c8a813dc997e29f375a51b7d0ce760ac285f47a6d50` |

这次构建在这台机器的真机（Intel UHD 730 的 GL）上过了一遍：`wgsl` 14 个着色器模块有效；`physics` 127 条解析判据在两个后端上全过（254 条判定，0 条 WebGPU 报错）；`compare` 十五章两个后端逐章一致，重复与次序 60/60。快速开始（带读数的探针版页面）在 webgpu + `engine-gc.wasm`、webgl2 + `engine-gc.wasm`、webgpu + `engine.wasm`、webgl2 + `engine.wasm` 四种组合上都是 1 个实体、状态哈希 `5288a5ed703e8e6c`、画面中央像素 `[200, 77, 14]`（橙色的球）。发布之后把发布页上的九个文件重新下载到一个空的目录：`sha256sum -c SHA256SUMS` 九个全对，与构建出来的逐字节相同；下载的套件解压后它自己的校验和全对，命令行 `lint` 示例场景无错误，它的 MCP 服务器与仓库里的服务器对同一批 ops 给出同一个状态哈希 `f932403e7cf9912b`、同样八个工具，`sheet` 在包里明说要展厅页；下载的快速开始页面照原样打开，两个后端上画面中央都是橙色的球——经合成器截图读到的中央像素是 `[236, 140, 40]`（WebGPU）与 `[236, 140, 40]`（WebGL2），带读数的探针页走同一条截图路径读到的也是它；页面自己从画布读到的是 `[200, 77, 14]`（发布页不带探针，它的三个引擎文件与构建逐字节相同，`index.html` 就是《使用说明》第 2.1 节的原文）。SwiftShader 与 Vulkan 两个环境这次没有重跑。

### 1.3 此后的做法，与补的标签

**下一个发布的附件（2026-12-21 起）。**（已在 `alpha-2026.12.23` 上照此落地，见第 2 节；标签的命名从那次起改为按日期、一次两个。）agent 套件不再是自带引擎的 `a3dfm-agent-suite-<标签>.zip`，而是 Agent Plugins 标准的插件 `a3dfm-plugin-<标签>.zip`（`node scripts/dev/pack.mjs`，在标签的提交上打）。它不内置引擎：`plugin/engine.json` 写明绑定的发布，所以发版多一步——把 `plugin/engine.json` 里的发布名和三个文件的 SHA-256（取自那次构建的 `SHA256SUMS`）改成新发布的，再打插件的包。`engine.json` 里除了发布名和三个文件的 SHA-256，还有 npm 版本和跟着这两个名字写的三条地址（`npm`、`cdn`、`github`，各对应一种引入方式），测试钉着它们和清单、版本的关系。**从下一个发布起，三个引擎文件随发布的标签提交。** 在干净的检出里构建、把 `plugin/engine.json` 改好之后跑 `npm run dist`（`scripts/dev/dist.mjs`）：它从 `demo/web/` 把三个文件和 `SHA256SUMS` 写进 `dist/`，逐个对绑定核对，别的字节一个都不写；把 `dist/` 连同改过的 `engine.json` 放进发布提交——页面的 `<meta name="a3dfm-engine">` 也在这一次改成新标签的地址（测试钉着它等于 `engine.json` 的 `cdn`）——再打标签。这样镜像 GitHub 的 CDN 直接取得到，`cdn` 就是 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@<发布>/dist/`，页面可以 `import`，不依赖 npm；npm 工程装的是同一个标签的 archive（`engine.json` 的 `npm`：`https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/<发布>.tar.gz`，纯 HTTPS，不需要发包），装进来在 `node_modules/a3dfm/dist/`。仓库的 `package.json` 从这次起写明 `main`、`exports`（`dist/runtime.js`）与 `files: ["dist"]`，所以从下一个发布的标签装进来的包能按名字 `import`（alpha-0.1-dist 的树里还是旧的 `package.json`，按路径 `a3dfm/dist/runtime.js` 引）。

alpha-0.1 的标签早于这个约定（2026-12-21 晚上才定），树里没有 `dist/`，所以当晚补了第二个标签 `alpha-0.1-dist`：不检出、不动工作树，用 git 对象直接在 `alpha-0.1` 的树（`ce5a342`）上加 `dist/` 四个文件（与发布页逐字节相同），做成提交 `4c92dd6` 并打注释标签，只推了这一个标签，`alpha-0.1` 没有动；插件的 `cdn` 指向它。证据：jsDelivr 上三个文件都是 200、带 `Access-Control-Allow-Origin: *`，`engine-gc.wasm` 的类型是 `application/wasm`，摘要等于绑定；一个只放在本机静态服务器上的页面把引擎全部从这个地址取来，在软件渲染的无头 Chromium（WebGL2）上是 1 个实体、状态哈希 `5288a5ed703e8e6c`、画面中央像素 `[206, 83, 17]`，浏览器日志里没有跨域或网络错误。发布页上附件的地址不带跨域头，页面不能 `import`，只给下载和工具用。`a3dfm` 至今没有发到 npm，发不发由你定；三种引入都不经过 npm 仓库。实测（2026-12-21 夜）：`npm install <archive 地址>` 在一个空工程里成功，`package.json` 记下这个地址，`node_modules/a3dfm/dist/` 里三个文件的摘要等于绑定；把它做成 Vite 8 工程（按路径 `a3dfm/dist/runtime.js` 引，两个 wasm 用 `?url` 取地址）构建后在软件渲染的无头 Chromium（WebGL2）里读数与 CDN 那页相同。`github:…` 简写与 `git+https://…#标签` 两种形式在这台机器上失败：npm 对 GitHub 先走 ssh，这里有 ssh agent 却没有授权的公钥，报 `Permission denied (publickey)` 后不回退 HTTPS——所以插件替用户跑的是 archive 地址。引擎的发布物、快速开始与校验和照旧。

## 2. `alpha-2026.12.23`（2026-12-23）：按日期命名，一次两个标签

**用户定**：“提交推送，同时构建两个新的tag，后面也是这么搞：本次还是阿尔法测试tag，但是按照时间进行打tag，第一个tag是引擎产物，第二个tag是agent plugin 的产物，这么划分”。

**命名**：发布名是 `<阶段>-<年.月.日>`，这次是 `alpha-2026.12.23`；标签是发布名加后缀——`alpha-2026.12.23-engine` 是引擎产物，`alpha-2026.12.23-plugin` 是 agent 插件的产物；同一天再发一次，日期后面加序号（`alpha-2026.12.23-2`）。两个标签打在同一个提交上，都在 GitHub 上标为预发布。清单元数据里的版本号（`package.json`、`plugin/plugin.json` 的 `0.1.0`）不随标签走：这次和 `alpha-0.1` 都算 `0.1.0` 的预发布；要不要让版本号也动，由用户定。早先的 `alpha-0.1` 与 `alpha-0.1-dist` 两个标签不动。

**做法**（工具上为此改了三处，各有测试）：

1. 引擎的三个文件先按引擎标签构建：`A3DFM_SOURCE_REF=alpha-2026.12.23-engine npm run build`。发布物的许可声明里“对应源代码”一行从这次起写引擎标签，不再写提交号——提交装不下自己的构建，写提交号的文件在标签上重新构建永远差那一行（这次量到：三个文件各差 36 个字节，其余逐字节相同）。标签打上之后，`copy-wasm.mjs` 自己认出 HEAD 上的引擎标签；GitHub Actions 里照旧写检出的提交号。
2. 把 `plugin/engine.json` 改绑：发布名 `alpha-2026.12.23`，三条地址（npm 的 archive、CDN、发布页）都指向引擎标签，三个文件的 SHA-256 取自这次构建。`npm run dist` 把三个文件与 `SHA256SUMS` 写进 `dist/`，除了核对字节，还核对每个文件写的源代码就是引擎标签；`dist/` 随发布提交进仓库，所以引擎标签的树里带着它自己的发布物。
3. 发布提交、推送之后打两个标签。`pack.mjs` 从 HEAD 上的插件标签取发布名（去掉 `-plugin`），zip 叫 `a3dfm-plugin-alpha-2026.12.23.zip`。两个发布页：引擎的挂三个文件、`SHA256SUMS`、许可与快速开始；插件的挂 zip 与它的校验和。

顺带修掉一个只有提交了 `dist/` 之后才会出现的问题：Node 允许一个包按自己的名字引用自己，引擎仓库检出里的任何子工程因此会被插件当成“装了 a3dfm 包”；现在只有包管理器装在工程里的才算。

测试跟着绑定走：`tests/plugin.test.mjs` 里原来手写的发布名（`alpha-0.1`，二十来处）改成从 `engine.json` 读，并钉住发布名的形状（阶段加日期）与“三条地址指向引擎标签”——下次发版不用再改测试。

**标签在 `fd4138f`**（发布提交 `33471d8`，加一个修正 `fd4138f`，两个标签都打在它上面）。第一次在标签的干净检出里跑门禁时失败了一项：`tests/plugin.test.mjs` 的“a file that was never committed under plugin/ does not travel with it”。查下去是 12-21 留下的问题：`pack.mjs` 带 `--allow-dirty` 时悄悄丢掉 `plugin/` 下没提交过的文件，而测试一直期望它被带上。镜像（`tmp/shadow`）是仓库里的一个拷贝，不是 git 自己的检出，这条测试和另外两条同类的（`own()` 之下的）在镜像里被跳过；CI 的构建工作流在 `dev` 上从 `043b77b` 起每次推送都红着，只有 GPU 门禁的结果被读了。修正之后标签移到 `fd4138f`，AGENTS.md 的发版做法里写明：标签先只在本地打，在干净检出里全过之后才推。

**读回。** 标签的干净检出（独立的工作树，是 git 自己的检出）：`npm run check` 0 警告，`npm test` 全过——MoonBit 282/282（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33/33，`packages/runtime` 8/8），Node 515/515（53 个文件，两个引擎构建各一遍），只在 git 检出里跑的三条也过了；在标签上重新 `npm run build`，三个文件与标签里的 `dist/` 逐字节相同，`SHA256SUMS` 成立。工具链 `moon 0.1.20261207`、Node v22.23.3。

| 文件 | 大小 | SHA-256 |
| --- | --- | --- |
| `engine-gc.wasm` | 343 KiB | `2b4931c67c593b3b41f9fe0188bca036fe5d501f3ea9b698e580de4d34361dca` |
| `engine.wasm` | 562 KiB | `32dfd3de007936da49585b8950cbbed263b323a007b96b62b11823b48ab4d531` |
| `runtime.js` | 4091 KiB | `1da20e24cb8417965cb3efc6c0e17164d8e4f9bf48f7e7a74e4ec73c3fc1864b` |
| `llms.txt` | 78 KiB | `0addb55616f70ae2ad16420a3bbcabca065c9c4df0351a940d899e9e4a3b14fd` |
| `LICENSE` | 34 KiB | `8d56b405468aad11f87ab5763f901e276e08d9646ff5c8481b1762b6b789e9ed` |
| `NOTICE` | 14 KiB | `60d01f0e7a9b062d8bfbf45664a1eb9232f76491d6ff0e8561f0bb881a76322d` |
| `Apache-2.0.txt` | 11 KiB | `86460c45017ffacb9aa9e18850fa9fdb036339dc8851125465f4a3f3442fc894` |
| `quickstart.zip` | 914 KiB | `1ef32f2a93799d0cf0a8cbd194083a012cec7e034d868ba9b7e482675da74d0e` |
| `a3dfm-plugin-alpha-2026.12.23.zip` | 132 KiB | `aaa61da0cf00fe094d48c5a6e58ccc316dc2203f235fdb0bfd0fee73ef095e4e` |

发布物去掉许可声明后与 `alpha-0.1` 的逐字节相同（两个 wasm 去掉末尾的 `license` 自定义节，`runtime.js` 去掉开头的五行注释）：引擎的三个包自那个发布以来一行没动。差的只有声明里“对应源代码”那一行，现在写的是引擎标签。

这次构建在这台机器的真机（Intel UHD 730 的 GL）上，从标签的检出过了一遍：`wgsl` 14 个着色器模块有效；`physics` 254 条判定全过（GL error 0，WebGPU 报错 0）；`compare` 十五章两个后端逐章一致，重复与次序 60/60，第 15 章的像素摘要是 `383a63e49c9cc9da / fa1ccafa5df7ff90`，与 `a287ee5` 上量到的相同。快速开始（带读数的探针页）在 webgpu + `engine-gc.wasm`、webgl2 + `engine-gc.wasm`、webgpu + `engine.wasm`、webgl2 + `engine.wasm` 四种组合上都是 1 个实体、状态哈希 `5288a5ed703e8e6c`、画面中央像素 `[200, 77, 14]`。SwiftShader 与 Vulkan 两个环境没有在标签上重跑：CI 的 SwiftShader 门禁在发布提交 `33471d8` 上通过，`fd4138f` 只动了打包脚本、一条测试的注释和 AGENTS.md，不触发它；引擎的三个包与两套着色器自 `a287ee5` 三环境全过以来一行没动。

发布之后联网核对。两个发布页先存草稿，附件下载回空的目录：引擎的九个文件 `sha256sum -c SHA256SUMS` 成立、逐字节等于构建；插件的 zip 校验和成立、等于构建。下载的插件解压后，它自己的校验和 37 个文件全对，`bin/a3dfm.mjs` 的可执行位还在；`version` 报 `a3dfm 0.1.0 (the release alpha-2026.12.23)`；`doctor` 认出绑定的 `alpha-2026.12.23` 并把引擎加载起来；`lint` 示例场景无错误；`schema` 与引擎发布页上的 `llms.txt` 逐字节相同（80 376 字节）；`mcp --tools` 九个工具。然后发布为预发布：`releases/download/alpha-2026.12.23-engine/` 上三个文件都是 200，等于构建。jsDelivr 上三个文件都是 200、带 `Access-Control-Allow-Origin: *`，两个 wasm 的类型是 `application/wasm`，摘要等于绑定；一个只放在本机静态服务器上的页面把引擎全部从这个地址取来，在软件渲染的无头 Chromium（WebGL2）上是 1 个实体、状态哈希 `5288a5ed703e8e6c`，页面自己从画布读到的中央像素是 `[200, 77, 14]`；照《使用说明》写的那一页（import map 的写法）经合成器截图读到的中央像素是 `[236, 140, 40]`，与 `alpha-0.1` 时记下的相同。那个浏览器里 WebGPU 的画布呈现不出来，所以是在 WebGL2 上读的。`a3dfm engine install --way cdn` 先核实绑定的地址在服务这个发布，才给出页面要加的几行；在一个空的 npm 工程里 `a3dfm engine install` 跑的是 `npm install <引擎标签的 archive 地址>`，装进来 `node_modules/a3dfm/dist/` 的三个文件摘要等于绑定，`doctor` 在那个工程里认它是绑定的发布。CI 的构建工作流在 `dev` 上于 `fd4138f` 转绿，12-21 以来第一次。

`llms.txt` 放在引擎的发布页上（标签树里的那一份）；插件的包里没有这个文件，它的 `schema` 命令打印的是同一份。发布提交里的《使用说明》把它写成了“在插件的包里”，记读数的这次提交改正。

**`main` 合入（2026-12-23）。** 用户：“本次已经达到一次里程碑阶段，所以可以合并main了，且推动部署”。`main` 从 `a0cf1ea` 快进到 `dev`（`8d238f9`）并推送。Pages 的工作流（Build, Test & Deploy Demo to GitHub Pages，运行 51230296916）在 `main` 上通过：`moon fmt --check`、`npm run check`、`npm test`、十五章烘成包，然后部署；从推送到部署完成十三分钟。线上读回：页面 200，`<meta name="a3dfm-engine">` 指向 `alpha-2026.12.23-engine`，十五张章节卡，`demo.js` 7 115 327 字节，`bundles/index.txt` 取得到。在这台机器的真机浏览器里（HeadlessChrome 158，Intel UHD 730）打开四处：默认页是参考场景，WebGPU，tick 0，17 个实体，状态哈希 `978b6e9a84d793d4`（与一直记录的相同）；`?scene=rain`，WebGPU，499 个实体、477 条轨道，引擎取自 `cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha-2026.12.23-engine/dist/engine-gc.wasm`，章节取自 `bundles/rain.bundle.gz`；`?scene=solar`，WebGPU，52 个实体、39 条轨道；`?scene=city`，WebGL2 回落，232 个实体、151 条轨道。四处都没有控制台报错、异常、失败的请求或 HTTP 错误。第十五章在 tick 1500 于两个后端上各截了一帧，与本地构建画的是同一幅（城市与高架、断后的父亲与八足马、围上来的刺客与车）。

**`tmp/` 清空（2026-12-23）。** 用户：“tmp下面所有的和被项目有关的东西通通删掉”。仓库下被忽略的 `tmp/` 里是历次会话的东西：工具脚本、镜像 `tmp/shadow`、各轮的截图与对比图、发布的草稿与读数、测试留下的临时目录，共约 5.3 GB；选用的图早已在 `docs/assets/` 里，读数在文档与发布页上，工具的输出（`tmp/reference`、`tmp/forms`、`tmp/sculpt`、`tmp/pack`）都由脚本重新生成。全部删除；`tmp/` 目录留着空的，脚本与测试用到时自己建。`AGENTS.md` 里较早的快照行提到的 `tmp/…` 路径从此只是当时的记录。

## 3. `alpha-2026.12.23.2`（2026-12-23）：同一天再发，只重发插件

**用户定**：“1.main 重新提交，现在三个分支保持一致哦”“2.插件重新重发，如果是同一日期的，则按照.version这种方式发”“3.agents md 太大了，凝练一下”。

**命名。** 同一天再发，发布名在日期后面加点号加序号：`alpha-2026.12.23.2`；标签是 `alpha-2026.12.23.2-plugin`；归档分支是 `archive/alpha-2026-12-23.2`。第 2 节里早先写的 `-2` 作废，《分支与发布》按这个改了。

**只重发插件。** 引擎没有变，三条证据：两个插件标签之间 `packages/`、`demo/`、`package.json`、锁文件、`dist/` 与 CI 工作流一行没动（`git diff` 为空，引擎一侧只有打包脚本的一段注释）；`dist/` 的三个文件在两个标签的树里逐字节相同，SHA-256 与引擎发布页的 `SHA256SUMS` 相同（`engine.wasm` `32dfd3de…`、`engine-gc.wasm` `2b4931c6…`、`runtime.js` `1da20e24…`）；`plugin/engine.json` 与上一次逐字节相同。所以不打引擎标签，`dist/` 不重写，页面里的地址不改，绑定不动，只打插件标签。包是 `plugin/` 下已跟踪的 37 个文件加 `SHA256SUMS`，里面没有 `NOTICE`、许可文本，也没有任何编出来的东西——下面说的工具链变动不改变包的一个字节。做法写成《分支与发布》的“只重发插件”七步，这次是第一次照着它发。

**变了什么。** 两个插件标签之间变的是 `plugin/` 下的九个文件与 `llms.txt`，都是对着标准原文的审查（MCP 2026-07-28 与 Agent Plugins 1.1.0）：服务器要求每个请求带 `clientCapabilities`、握手前答 `-32600`、id 不得为 `null`，九个工具的输入 schema 闭合，`observe` 与 `inspect` 标只读，读得到取消；命令行的头注释可执行（`help <命令>`、`--version`、`--help`，不认识的参数被拒并给出最接近的那个）；搭场景的技能改正三处；`llms.txt` 换了标题并改正开头一句。逐项的读数在 `AGENTS.md` 当天下午那条快照行里。插件的版本仍是 `0.1.0`。

**`AGENTS.md` 凝练**（用户的第三条）：674 KB → 229 KB，38 节的标题与次序不变，只留规则、上限、名字与陷阱，顶部加一段导读；被压掉的原文原样存为 `docs/agents-long-form.md`（663 KB，只进不改）。两遍凝练之后，拿长版里的代码名、数字与路径做了一次机械核对，补回 29 个现行文件名与四条规则。

**工具链在途中动了。** 推上去 `49660ab`（凝练与命名那一提交）之后 CI 红了：Pages 的工作流在 `dev` 与 `main` 上（运行 51270423374、51270993295）各败在 Node 517 项里的两项——`tests/license.test.mjs` 报仓库的 `NOTICE` 没带核心库的声明。同一个提交在本机的干净检出里是全过的。原因不在提交：最后一次通过的运行（05:05 UTC）装的是 `moon 0.1.20261207` / `moonc v1.0.0-rc2`，失败的两次（06:54、06:57 UTC）装的是 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`（2026-12-22 构建）——MoonBit 在两者之间发了新版，CI 每次装最新的，`49660ab` 是新版发布后第一个推上去的提交。rc3 的核心库有 1726 个源文件（rc2 是 1561），`NOTICE` 从 182 行到 235 行：多了改自 Go 的一批文件（`random/pcg.mbt`、`hash/crc64`、`hash/fnv`、`hash/maphash`、`encoding/csv` 的测试向量、`encoding/html`、`mime`、`encoding/pem`、`math/complex`、`net/url` 的测试向量）与 `builtin/double_fma_soft.mbt`（fdlibm），并把 rc2 的三行改写了（`random/random.mbt` 那一行成了四行，musl 的两行重新折行）。上午发布的引擎是用 rc2 构建的，rc2 的核心库里没有这些文件，所以已发布引擎带的声明对它自己的内容是完整的，引擎不用重发。

处理按 2026-12-11 定的做法（`docs/agents-long-form.md` 里工具链那一条）：

1. **从最新核心库重写参考副本**：`core-latest.tar.gz` 下到独立的空目录，`node scripts/dev/licenses.mjs --write --core <that>/core`。只动了 `NOTICE`（+58 / −5 行），`licenses/Apache-2.0.txt` 字节不变（提交 `91dea52`）。rc3 改写了 rc2 的三行，所以只做这一步时，本机（那时还是 rc2）下那两项测试反而红。
2. **本机升到 CI 的版本**：官方安装脚本先把新版装进 `tmp/` 下的私有目录（`MOON_TOOLCHAIN_ROOT`），在标签的干净检出里用它过一遍门禁，全过之后 `~/.moon` 换成它（`moon 0.1.20261218`、`moonc v1.0.0-rc3`、核心库 `1.0.0-rc3+59b6157b9`）；旧的那一份（686 MB）备份在 `tmp/` 里，随 `tmp/` 清掉，不为旧版保留。换过之后 `node scripts/dev/licenses.mjs` 在本机通过；本机构建、拷贝步骤写出的四个文件与 CI 日志记的 md5 逐个相同（`engine-gc.wasm` 349 142 字节 `711fa5c2`、`engine.wasm` 445 469 字节 `e3ea2bbc`、`runtime.js` 4 190 159 字节 `fdf66ee7`、`demo.js` 7 114 770 字节 `d6d24fc7`）——第 2 节记的“本机写的与 CI 日志记的逐字节相同”在 rc3 上重新成立。
3. **重新生成的接口文件**：`npm run check` 在 rc3 下重写五个 `pkg.generated.mbti`（头注释的措辞；`CLUSTER_NO_BLOCKS` 写成 `-1.0e+30`），随读数提交入库。`moon fmt` 不再重写它们。

**标签在 `91dea52`。** 它先打在 `49660ab` 上（只在本机，没推过）：那个提交在本机 rc2 下的干净检出里门禁全过（Node 517/517，两个引擎构建各一遍）。CI 红的原因查清之后标签挪到 `91dea52`——发布指向的那个提交，应当在 CI 现在的工具链下也是绿的。两个提交的 `plugin/` 树相同，包的字节一样。

**读回。** 标签的干净检出（git 自己的检出），用的是 rc3，也就是 CI 装的那一版：`npm run check` 0 警告，`npm test` 全过——MoonBit 282/282（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33/33，`packages/runtime` 8/8），Node 517/517（53 个文件，两个引擎构建各一遍）。`node scripts/dev/pack.mjs` 打两遍，zip 逐字节相同。

| 文件 | 大小 | SHA-256 |
| --- | --- | --- |
| `a3dfm-plugin-alpha-2026.12.23.2.zip` | 139 KiB | `9556f55596702e998cd8574be5228548fba53001faf66861f040eca389c8602f` |
| `a3dfm-plugin-alpha-2026.12.23.2.zip.sha256` | 102 字节 | `9bdb70c8dff84e3e0d939c0b085c75599a35afcfb1c8bf389e06ab690c0205c1` |
| `llms.txt` | 79 KiB | `a4416eb1fed86953ac3d3edf84fbe7e9719e8a60acd4812eb71d9dbdbd695639` |

发布页先存草稿，附件经 API 下载回空的目录；下载回来的包在仓库之外核了 41 项，全部成立。字节：zip 的摘要等于 `.sha256` 附件、等于本地构建；`llms.txt`（80 524 字节）与标签里的逐字节相同。包内：它自己的校验和 37 个文件全对，每个文件都与标签里的相同，`bin/a3dfm.mjs` 的可执行位还在。命令行（只给它 `PLUGIN_ROOT` 与 `PLUGIN_DATA`）：`version` 报 `a3dfm 0.1.0 (the release alpha-2026.12.23)`；`doctor` 认出绑定的 `alpha-2026.12.23`（Protocol 74 / Plan 75）并把引擎加载起来；`help lint` 与 `lint --help` 印出同一份说明，没有的命令退出 2；`lint --tickk` 被拒并提示 `did you mean --tick?`；`lint` 示例场景 `orbital.mjs` 无错误（248 332 个三角形）；`schema` 打印的与 `llms.txt` 逐字节相同；`mcp --tools` 九个工具（4 760 字节）。钩子七项：不是引擎的工程无意见，像引擎的工程没有规范卡就改 `packages/` 被拒，`--format claude` 下理由在 stderr、退出 2，解析不了的事件、读不出的调用、没有卡的提交都无意见。MCP 九项：握手前 `-32600`，`server/discover` 说 2026-07-28，缺 `clientCapabilities` 答 `-32602`，`tools/list` 九个工具、schema 全部闭合、`observe` 与 `inspect` 只读，`gym` 收到不认识的参数 `tick` 被按名字拒绝，id 为 `null` 答 `-32600`，旧客户端握手后同样九个工具，每条回答都是 JSON-RPC 2.0、stderr 为空。联网六项：`engine install --way cdn` 先核实绑定的 CDN 地址在服务这个发布才给出页面要加的几行；页面写着这个地址的空工程里 `doctor` 从它加载，取来的三个文件摘要等于绑定；空的 npm 工程里 `engine install` 跑的是 `npm install <引擎标签的 archive 地址>`，装进 `node_modules/a3dfm/dist/` 的三个文件摘要等于绑定，`doctor` 在那个工程里把它加载起来。

然后发布为预发布（2026-12-23 18:26 CST）。`releases/download/alpha-2026.12.23.2-plugin/` 上三个文件都是 200，与构建逐字节相同。归档分支 `archive/alpha-2026-12-23.2` 打在 `91dea52` 上。

**新工具链上的门禁。** CI 的构建工作流在 `91dea52` 上转绿（`dev`：运行 51275954172）。GPU 门禁按路径过滤，不会被这次的推送触发，而站点即将第一次由新编译器构建部署，所以手动触发了一次带十五章 `compare` 的（运行 51275963567，SwiftShader）：`wgsl` 14 个着色器模块有效；`physics` 254 条判定 × 两个后端全过，GL error 0、WebGPU 报错 0；`compare` 十五章两个后端逐章一致，重复与次序 60/60。254 条判定的读数与上一次通过的运行（51230296995，`8d238f9`，rc2 构建的页面层）逐行相同。本机真机（Intel UHD 730，HeadlessChrome 158；私有的浏览器与开发服，没碰另一个会话的端口）上同一构建：`wgsl` 14，`physics` 254 × 2 全过，`compare` 十五章一致 60/60；雨夜一章的摘要是 `383a63e49c9cc9da / fa1ccafa5df7ff90`，blackhole 是 `0839fda6c51ed91a / 3bc9a012e5cda2c4`，与文档里记下的相同，其余十三章没有成对的记录可对。GPU 门禁此前只有推送触发的运行，不带 `compare`；这次两个环境的摘要记在这里，供下次比对：

```text
            SwiftShader (CI 51275963567)       hardware (Intel UHD 730)
studio      c7a06771272d0afb / 36f545870b5c5b15   20af40d6ace6bb5c / ca4369e218031cc4
lens        690d18c7a86aabb3 / cf0e65f3b47eb46f   1da15cc13b84e77d / 37280bc52c0d2b73
forge       560dad40b22c1f72 / 1cc24860ef26dc46   29643eff55bea709 / 1c15284bb0e15b65
gallery     a890df5071b91e20 / 38e32bc78084ee09   b03b81ed45e58c0f / 7daecdb225cdd8a4
orrery      0bce2380bd1049dc / 724f59f69a8b0e9a   9d2a43ad20f505a5 / 02eb8d8ba7c8a3a1
physics     56dd18c9b9a4c46f / f9ee13c59b9e4aa5   a434f9d819ce0a6c / 28701e4018496b74
atmosphere  da20a5793003a331 / 1c01b233c1fafa6f   7eea29950c860b87 / 0f6ef0b522e7f173
atrium      0a1f723627fa6cc2 / 743001e747accad7   d0e4f6d1f588ac9b / 58fa022ae189d21a
solar       0ba8ee684e86db28 / fb75145e49066f00   e18b339a35608f98 / d87d9fde410036da
assembly    485f4385d263e0e5 / 0bc2effa708463e2   60b13dbe80c1e5f4 / 1ece082f78ee6fb9
pelican     91d01e6d0517043d / b3985461ca707b2d   aaafd5f9621f135b / 87acc2b3a784acc5
blackhole   9644098a1c1769e6 / 690ece503201f3b8   0839fda6c51ed91a / 3bc9a012e5cda2c4
city        f92f520c3f4351ae / da476d5658465db0   aa570a94f57592bc / 42e4b504ff94673e
yggdrasil   9081ed4c82ce5162 / c28ec7e798c066b5   f0a1be049e22fd02 / dc9807ce84ba8c4c
rain        3f274bd8d035d52e / b583692cb7f52766   383a63e49c9cc9da / fa1ccafa5df7ff90
```

（每对是 WebGL2 / WebGPU；两个后端的绘制数与三角形数逐章相同。）

**`main` 与三个分支。** 用户：“main 重新提交，现在三个分支保持一致哦”。`main` 从 `49660ab` 快进到 `91dea52` 并推送（GPU 门禁绿了之后才推）。Pages 的工作流（运行 51309164713）通过——`moon fmt --check`、`npm run check`、`npm test`、十五章烘成包——构建 12 分 17 秒、部署 16 秒；这是站点第一次由 `moonc` rc3 构建。线上读回：页面 200（15 451 字节），`<meta name="a3dfm-engine">` 仍指向 `alpha-2026.12.23-engine` 的 CDN `dist/`，引擎还是上午发布的字节（jsDelivr 上三个文件都是 200、带 `Access-Control-Allow-Origin: *`、两个 wasm 的类型是 `application/wasm`、摘要等于绑定），十五张章节卡，`demo.js` 7 114 770 字节（md5 `d6d24fc7`，与 CI 日志、与本机构建相同），`NOTICE` 17 388 字节（写的是 `1.0.0-rc3+59b6157b9; 1726 source files`），`bundles/index.txt` 十五行。在这台机器的真机浏览器里（HeadlessChrome 158，Intel UHD 730）打开四处，都没有控制台报错、异常、失败的请求或 HTTP 错误：默认页是参考场景，WebGPU，tick 0，17 个实体，状态哈希 `978b6e9a84d793d4`，与一直记录的相同；`?scene=rain` 499 个实体，`0b717e54b082cdce`；`?scene=solar` 52 个，`1861a6c70d7500a6`；`?scene=city` 232 个，`c471d4f965089fae`——这次在 WebGPU 上，第 2 节记的那一次是 WebGL2 回落（回落只在 WebGPU 设备丢失或建不出来时发生）。四处与本机同一构建上读到的相同。读数提交之后 `main`、`dev`、`alpha-2` 停在同一个提交上。

**没做的，留着的。**

- 包里的 `version` 与 `doctor` 报的是插件的版本 `0.1.0` 和它**绑定**的引擎发布 `alpha-2026.12.23`，所以 `.2` 的包与第一次的包自报相同；区分它们看 zip 的名字与校验和。要不要让版本号跟着发布动，由用户定。
- `help` 印出的命令行是头注释里的原样，写作仓库里的路径 `plugin/bin/a3dfm.mjs`。
- `bin/a3dfm.mjs` 在包里的权限位取自检出（这台机器 umask 002 下是 775，CI 上是 755），所以同一个提交在不同机器上打出的 zip 字节会不同；`pack.mjs` 应当把它固定成提交里的那一个，留到下次动打包脚本时一起做。
- 外层工作区的 `agentfield-min` 与这台机器共用 `~/.moon`，没有在 rc3 下重新验证。

**同一天夜里，用户定了版本号的规则，第 3 节“没做的”里前三条就此了结。** 用户：“插件的版本号不是和引擎同步的，插件随时可能会更新，但是引擎发布的时候，插件必然会追随版本更新，在下一个引擎版本发布之前，插件的发布版本始终绑定当前最新版本”；对打包脚本的权限位与 `help` 的写法：“按照最佳方案来”，对浏览器的路径：“你自己看着处理”。

- **版本**：插件的版本以 `plugin/plugin.json` 为源，和引擎的（`package.json`）不是同一个数；仓库里升到 `0.1.1`，还没发布。`.2` 带着插件的 `0.1.0` 是规则定下之前的事，从 `0.1.1` 起每个版本只发一次：打包脚本在带着插件标签的提交上，遇到以前某个插件标签发过的版本号就拒绝。`a3dfm version`、`a3dfm doctor` 和 MCP 服务器的 `serverInfo.version` 报的都是插件的版本，绑定另说。规则写在《分支与发布》第 3 节。
- **打包脚本的权限位**：每个文件的权限取自提交记录的 `100755` / `100644`，所以同一个提交在这台机器（umask 002，此前打出 775）和 CI（755）上打出的是同一个 zip。
- **`help` 的写法**：印的是敲命令时的样子，`a3dfm lint scene.mjs …`。
- **验证浏览器的路径**：这台机器上 `/tmp/zc-cft/…` 那份已经不在、PATH 上也没有浏览器，启动脚本现在会到 `~/.cache` 下找 puppeteer、Playwright 装的浏览器，按各自报告的版本取最新的——这台机器上是 Chrome 158 的无头版，今晚真机上的三项检查就是用它过的。
- 外层工作区的 `agentfield-min`：在一份拷贝里用 rc3 过了完整的 `npm test`（MoonBit 101/101、Node 104/104）；它自己的工作树、快照行和 GPU 判定没有动。

## 4. `alpha.26.12.23` 与 `alpha.26.12.23.ver1`（2026-12-23）：版本号换一套写法，从头再发

**用户定（2026-12-23，夜）。** “发布方式按照以下的方法来，现在已经有的产物和tag 全部删除，重新来：1.引擎是固定版本，引擎按照年月日的方式来发布 2.plugin 是追随当前最新的引擎版本的，按照引擎的版本号.ver1/2 之类的方式发布，在新的引擎版本发布之前，插件的绑定版本只追随当前最新引擎版本 3.插件对过去的非破坏性改动兼容，破坏行升级后，使用插件进行引擎开发的时候，需要进行提醒agent 版本不兼容，升级；插件兼容5个版本的引擎迭代 4.引擎的版本号以：阿尔法/贝塔/RC(英文的比较麻烦，你自己改成英文的对应写法即可）.26.12.23 这种方式的版本号行为，我给你的只是一个例子”。

**用户定（2026-12-24）。** “目前是发布的前置准备，你只需要按照全部最新标准线即可，所有分支，tag当前都保持一致，只保留最新的 归档分支和tag，main和dev也是最新的，一旦确定下来后面都按照这个流程走”。

**用户更正（2026-12-24）。** “1.一次发布一个提交 这个不需要哦，只有我允许你发布的时候才能发布；提交不伴随发布；……注意 我说的全部都在同一基线是指当前阶段，一旦当前阶段确定完整地发布流程 这个基线就无效了，后面就按照实际的情况走了”。所以夜里那次把所有分支与标签对到同一个提交，是**当前阶段的基线**。重切时我把夜里那句话写成了长期的规矩，还顺着写了“新的发布之后删上一个版本的归档分支、标签与发布页”——后者与兼容窗口冲突（窗口里更旧的版本，`engine.json` 的三条地址指着它们的标签与发布页）。两条都撤回（一页纸决定表第 43 行；《分支与发布》第 3 节与第 3.5 节）：发布只在用户允许的时候做，读数照常在发布之后的提交里写回这里，窗口里的旧版本留着。

**用户再更正（2026-12-24）。** “你这还是不对啊，仔细故意一下我怎么说的前面：1.分支当前基线都是一条 2.alpha-2 不需要，只保留发布的归档分支 3.什么时候达到一致的基线，什么时候，才算当前阶段的正式结束，重新发布新的构建产物和tag”。上午的更正把“同一条基线”读成了一晚上的状态，文档提交只推到了 `dev`，三个分支因此不在一条线上；`alpha-2` 也还留着。这一次：`alpha-2` 删除；`main`、`dev` 与 `archive/alpha.26.12.23` 一起快进到这次文档提交，基线重新是一条；发布是阶段的正式结束——什么时候三个分支达到一致的基线，什么时候重新发布新的构建产物和标签（一页纸决定表第 44 行，《分支与发布》第 1 节与第 3 节）。

**用户定（2026-12-24，覆盖）。** “1.覆盖，还是按照23发布，tag和分支也是23，不做24发布 2.文档里面需要明确一个点：昨天晚上我说的引擎和插件发布之间的关系，怎么发布引擎，插件该如何和引擎绑定，插件怎么发布”。所以这个阶段的正式结束不另发 `alpha.26.12.24`：三个分支回到同一条基线之后，`alpha.26.12.23` 与 `alpha.26.12.23.ver1` 就在这条基线的提交上重新发布——两个标签挪过来，归档分支还是 `archive/alpha.26.12.23`，两个发布页换上从这个提交打出来的包。引擎与插件的关系（《分支与发布》第 3 节开头的一段）在同一个提交里写明。

**写法。** 用户给的是例子，几处细节是我定的，都写在《分支与发布》第 3 节，唯一的来源是 `plugin/lib/versions.mjs`（`tests/versions.test.mjs`）：阶段写成 `alpha` / `beta` / `rc`；**月和日不补零**，一个日期只有一种写法（`alpha.26.02.05` 不是版本号），同一天第二次发布引擎是 `.2`、`.3`，第一次不带序号（`.1` 不是写法）；**标签就是版本号**，发布页的名字也是；npm 只认 semver，所以 `package.json` 写 `0.0.0-alpha.26.12.23`，排序与日期一致；插件是 `<引擎版本>.ver<序号>`，序号从 1 起、不补零，新的引擎版本发布时从 1 重新开始。`plugin/engine.json` 的顶层是跟随的引擎版本，`compatible` 是窗口里更旧的版本（至多共 5 个），`abi` 是这份插件的文字与工具所依据的 Protocol / Plan——各版本记录里的 `protocol` / `plan` 是发布的事实，发布之后不再改，所以检出里引擎做了破坏性改动之后先改的只是 `abi`。

**重切为什么这样做。** 夜里按那句“所有分支，tag 当前都保持一致”，要让标签和分支头重合，发布页上的包就得是“从最终那个提交打出来的包”，而包的字节不能取决于提交的时间——所以发布包里的文件带的是**版本自己的日期**（`plugin/lib/versions.mjs` 的 `midnight`，UTC 的零点），归档程序按世界的时钟启动：zip 的字节只取决于插件的内容，在哪台机器、哪个时区打出来都是这一份。这两样本身是对的，留着。“发布之前能知道的一切都要在发布提交里”不留着：发布之后的读数照常在后面的提交里写回这里——本节就是这么补上的。

**落地。** 发布提交之前的几个提交，都在 `dev` 上、各自在干净检出里过了门禁（`npm run check` 0 警告；MoonBit 282/282 两个 wasm 目标、33/33、8/8；工具链 `moon 0.1.20261218` / `moonc v1.0.0-rc3`，Node v22.23.3）：

| 提交 | 内容 | Node |
| --- | --- | --- |
| `b7cdf2e` | 规则本身：`versions.mjs`、`engine.json` 的新形状、`engine.mjs` 的窗口与 ABI 核对、命令行与服务器、三个发布工具、测试（`versions` 新增，`plugin` 重写）、文档、`dist/`（按标签构建） | 530/530 |
| `ebf975c` | 打包的时间戳（见下面的毛病） | 530/530 |
| `41e2108` | 第一次切的发布提交：MCP 服务器在没有引擎的工程里不再退出 | 531/531 |
| `d795b85` | 第一次切的读数，与一条测试的修正（见下面 CI） | 531/531 |
| `5bcd5c4` | 重切的第一个提交：包的文件时间改成版本的日期，归档按世界的时钟；快速开始的打包入库；流程文档改成一次发布一个提交（这一条随后被用户更正，见上）；本节 | 532/532 |
| `94bc005` | 本节的一处勘误——引擎页上的 `NOTICE` 应当是构建写出的那份（见下面“两处勘误”）。做成 `5bcd5c4` 之上的一个新提交而不是改写它：那时 `5bcd5c4` 已经推到 `dev` 上，`dev` 只快进、不强推 | 532/532 |
| 发布提交 | 一条测试在 UTC 的机器上读错了发布包的日期（见下面 CI），修掉；本节补上这一条，`AGENTS.md` 记下这条教训 | 532/532 |
| 其后的文档提交（一）`d7117f9` | 用户更正之后：《分支与发布》与本节、`AGENTS.md`、README、一页纸；重切的核对与读回补进本节（只推到了 `dev`，见下面的用户再更正） | 532/532 |
| 其后的文档提交（二）`f47175d` | 用户再更正之后：`alpha-2` 删除，`main`、`dev` 与归档分支回到同一条基线，《分支与发布》改成“一个阶段从一条一致的基线开始，在三个分支回到同一条基线时正式结束” | 532/532 |
| 阶段结束的提交 `bfa9832` | 引擎与插件的发布关系写成一段；按用户的话覆盖发布 `alpha.26.12.23`——两个标签与 `archive/alpha.26.12.23` 都在它上面 | 532/532 |
| 其后的读数提交 | 发布之后读回的读数补进本节——发布一做完就写回，不留到以后；推到 `dev`，`main`、归档分支与两个标签留在发布提交 `bfa9832` 上 | 532/532 |

发布提交上的门禁在它的干净检出里跑，读数在 `AGENTS.md` 的快照行。

**门禁途中抓到的毛病。** 写进发布物之前就修掉的：

- 同一天的序号 `.02` 带前导零也被当成版本号（测试写的第一版就抓到了）。
- `engine.mjs` 组装时漏了 `fromNpm` 的 import，npm 工程里的版本号读成“什么都不是”。
- 一个不带版本号的地址（`latest/`）永远加载不了：`fromAddress` 拿一份它没有的记录去称文件的重量。
- **zip 里的文件时间是 2062 年**：`utimes` 对数字按秒算，打包脚本给它的是提交时间的毫秒。同一个提交仍然得到同一份字节，所以钉“打两遍相同”的测试从没发现；是重做快速开始时照着它写才看出来的。
- **同一个提交在三个时区是三个 zip**（重切时才量到）：zip 条目里的时间是打包机器的本地时钟，而发布记录要把 zip 的摘要写在提交里，别处打出来的必须也是这一份。归档程序现在按世界的时钟启动（`pack.mjs` 的 `ZIPPED_IN`），发布包的文件时间是版本日期的 UTC 零点；测试在三个时区各打一遍，逐字节相同。快速开始的打包也照此做成了仓库里的工具——`scripts/dev/quickstart.mjs` 与它的测试——此前它只是发布当晚 `tmp/` 下的一个一次性脚本，流程里写着“再做 `quickstart.zip`”却没有做它的东西。
- **MCP 服务器在没有引擎的工程里启动就死**：加载引擎的那个承诺由会话留着，它失败时没人在等它，Node 把没人处理的拒绝当成未捕获异常，进程退出——`server/discover` 答完就没了下文。所以“加载不了引擎时工具用 `isError` 回答”只在调用来得够快时成立，真实的客户端都是启动之后过一会儿才调用。会话现在把那次拒绝记下、留给来问它的工具回答；测试在空工程里起服务器，等得比一次加载还久，再要 `tools/list` 与那条提醒。

**真机上的读数**（Intel UHD 730 的 GL；HeadlessChrome 158 起在私有端口上，另起一个私有的开发服，不碰别的会话的端口；页面层与引擎三个文件和发布提交里的逐字节相同）。`wgsl` 14 个着色器模块有效；`physics` 127 条解析判据在两个后端上全过（254 条判定，0 条失败，GL error 0，WebGPU 报错 0）；`compare` 十五章两个后端逐章一致，重复与次序 60/60，像素摘要与第 3 节表里真机那一列的 15 个逐个相同（雨夜 `383a63e49c9cc9da / fa1ccafa5df7ff90`）。快速开始的场景在两个后端 × 两个引擎构建上都是 1 个实体、`stateHashHex` 是 `5288a5ed703e8e6c`、画面中央 `[200, 77, 14]`。SwiftShader 那个环境是 CI 的 GPU 门禁跑的（`ebf975c` 上，绿）。

**CI**（`dev`）。`ebf975c` 上两个工作流都是绿的（构建 51360108544，GPU 门禁 51360108534）。`41e2108` 上构建工作流红了（51368691811）：Node 531 条里 530 条过，红的是 `tests/plugin.test.mjs` 里“指向一个不存在的目录”那一步——那个路径是把临时目录名的最后一个字母换成 `x` 得来的，而随机目录名的最后一位恰好就是 `x` 的概率约 1/62，这时路径没变，引擎照样加载。测试自身的毛病，不进发布物；`d795b85` 里改成加后缀（必定不存在），那一次构建是绿的（51377232691）。GPU 门禁按路径过滤，没有为这两次推送醒来。**重切的 `5bcd5c4` 与 `94bc005` 上构建工作流又红了**（51385951533、51391922700）：Node 532 条里 531 条过，红的是发布包那条测试里今晚新写的一步。它让 unzip 按 `Asia/Shanghai` 的时钟解压，再用 Node **自己的**本地时间字段去读日期——这台机器的时区本来就是它，所以本地的门禁三次都是绿的；CI 的机器在 UTC，读到的是前一天 16 点。改成问一个时钟在那个时区的进程要那个时刻，比的是时刻而不是本地字段；测试进程在 UTC、New_York、Shanghai 三个时钟下各跑一遍都是绿的。这是同一天里第二次“本地绿、CI 红”出自测试对环境的假设（上一次是随机目录名），所以教训写进了 `AGENTS.md`：测试不读自己这台机器的时钟。发布提交推上去之后 CI 的结果写在两个发布页上。

**发布物。** 两个 GitHub 预发布：引擎的（[`alpha.26.12.23`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.23)）——

| 文件 | 大小（字节） | SHA-256 |
| --- | --- | --- |
| `engine-gc.wasm` | 349 116 | `8a0c2e972dc4d8c04ae320df26621cdc1c12d5ef9daf5c9e7dac5e6514ac45d3` |
| `engine.wasm` | 445 443 | `f97fd9410b411519ebc6b4397c3b9ee5fa3c647066f1be2c67b42b6b0d7584b2` |
| `runtime.js` | 4 190 133 | `1f73c814c87e204547bab41d501b03361b553acaa79b44033b4ab8f4bb102584` |
| `llms.txt` | 80 524 | `a4416eb1fed86953ac3d3edf84fbe7e9719e8a60acd4812eb71d9dbdbd695639` |
| `LICENSE` | 34 524 | `8d56b405468aad11f87ab5763f901e276e08d9646ff5c8481b1762b6b789e9ed` |
| `NOTICE` | 17 362 | `e51a6c15ae4925fb6989ac08cdf47c97b5ef71152ba6e631149724e87daf8232` |
| `Apache-2.0.txt` | 11 367 | `86460c45017ffacb9aa9e18850fa9fdb036339dc8851125465f4a3f3442fc894` |
| `quickstart.zip` | 857 630 | `12dbe53b6b172c6121bad2eddb88773b1e62f90c9ad61f08f2a1d82256c3d77a` |
| `SHA256SUMS` | 236 | `7bc87ff6b3c475db17a5d99011fd2eb95bd7fe269fbb94c16af5ec78f7a1497d` |

插件的（[`alpha.26.12.23.ver1`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.23.ver1)）——

| 文件 | 大小（字节） | SHA-256 |
| --- | --- | --- |
| `a3dfm-plugin-alpha.26.12.23.ver1.zip` | 154 604 | `2ba24ddb9fa9b6ca5611cc7e9fa2a7199a405713f10680203ec48e048e31f44a` |
| `a3dfm-plugin-alpha.26.12.23.ver1.zip.sha256` | 103 | `9ea831a6281dc8369a9ca570ad67170cc2dde5a2c69d537f2a1dddb179e1f28b` |
| `llms.txt` | 80 524 | `a4416eb1fed86953ac3d3edf84fbe7e9719e8a60acd4812eb71d9dbdbd695639` |

引擎的三个包自 `alpha-0.1` 的提交以来没有改动（Protocol 74 / Plan 75），**但这三个文件是新工具链构建的**：上一次发布用的是 `moon 0.1.20261207`，这次是 `moon 0.1.20261218`（`moonc v1.0.0-rc3`），所以字节与大小都与上一次的不同——`engine.wasm` 575 881 → 445 443 字节，`engine-gc.wasm` 351 067 → 349 116，`runtime.js` 4 188 847 → 4 190 133；去掉许可声明之后也不相同（下载回旧文件比过）。像素没有跟着变：真机上十五章的像素摘要与第 3 节记录的 15 个逐个相同。`quickstart.zip` 是《使用说明》第 2.1 节的最小示例（`index.html`，1 767 字节，与上一次的相同）加上面三个文件，平铺，由 `scripts/dev/quickstart.mjs` 打出；它和插件包里的文件带的是版本的日期（2026-12-23 的零点，UTC）。

**第一次切（`41e2108`，2026-12-23 23:37 CST 发布）。** 两个标签先打在 `41e2108` 上并推了上去（更早先落在 `b7cdf2e`、`ebf975c` 上，那时两个发布页还是草稿）；两个草稿的附件下载回空的目录，92 项核对全部成立：`SHA256SUMS` 成立，三个引擎文件、`llms.txt`、`LICENSE`、`Apache-2.0.txt`、`NOTICE` 与标签树里的逐字节相同，三个文件里的声明写着这个标签、与 `NOTICE` 指的是同一个核心库；快速开始解出来四个文件，三个与 `dist/` 相同、页面就是《使用说明》里那段；插件的 zip 与本地打的两遍都相同，解压后它自己的 `SHA256SUMS`（38 个文件）成立，39 个文件逐一与标签树里的相同，`bin/a3dfm.mjs` 是 755，两份清单说 `alpha.26.12.23.ver1`、`engine.json` 跟随 `alpha.26.12.23`、三个摘要与地址都对；只给它 `PLUGIN_ROOT`、`PLUGIN_DATA` 与发布页上的三个文件，在仓库之外 `version`、`doctor`、`help`、`lint`、`schema`、`mcp --tools`、钩子各跑一遍都对，MCP 服务器经 stdio 起来：`server/discover` 报插件的版本，九个工具、每个的输入 schema 都闭合，`applyScene` 搭出快速开始的场景、`observe` 报的状态哈希就是 `5288a5ed703e8e6c`，不收的参数按名字拒绝，缺 `clientCapabilities` 的请求是 `-32602`。第一次下载回来的 `runtime.js` 只有 2 823 040 字节（网络把它截断了，`gh` 报了一条 `PROTOCOL_ERROR`），校验和当然不成立——重下之后才是上面的读数；所以下载回来先核大小。

发布之后联网读回（用下载回来的包，23 项全部成立）：jsDelivr 上 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.23/dist/` 的三个文件都是 200、带 `Access-Control-Allow-Origin: *`，两个 wasm 的类型是 `application/wasm`，摘要等于 `engine.json` 说的；一个页面写着这个地址的空工程里，`doctor` 从它把引擎加载起来，留在 `PLUGIN_DATA` 下的三个文件摘要相同；`engine install --way cdn` 先核实这个地址在服务这个版本，再给出页面要加的几行，工程里什么也没写。一个空的 npm 工程里 `engine install` 真的跑了 `npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.23.tar.gz`：装进 `node_modules/a3dfm/dist/` 的三个文件摘要等于 `engine.json`，包的 `package.json` 说 `0.0.0-alpha.26.12.23`，工程的 `package.json` 记下了这个 archive 地址，`doctor` 在那个工程里把引擎加载起来（第一次跑时网络抖了一下，`npm` 自己报了 connectivity；随后单独取 archive 是 200，487 项，带着 `dist/`）。发布页上 12 个附件从 `releases/download/` 的公开地址下载回来，与核对过的那份逐字节相同。

**两处勘误。** 其一，两个发布页的第一版正文里有一句沿自第 2 节、没有亲手核过的话——“这次的三个文件与上一次只差‘对应源代码’那一行”。发布之后下载回旧文件比过，并不相同（见上面“发布物”），两页的正文在 2026-12-23 深夜改正。

其二，引擎发布页上挂的 `NOTICE` 是仓库根目录的那一份——它是**参考副本**，开头写着“reference copy”，结尾写着“Reference copy read from …”——而流程（《分支与发布》第 3.3 节，发布页那一步）和页面正文说的都是**构建写出的那份**。两份的第三方声明正文逐字相同（同一套核心库 `1.0.0-rc3+59b6157b9`，1726 个源文件），不同的只是开头与结尾：构建写出的那份写明对应源代码的标签、构建它的工具链（`moon 0.1.20261218`、`moonc v1.0.0-rc3+59b6157b9`）。重切时在发布提交的干净检出里 `npm run build` 写出的那一份换上去（17 362 字节，摘要见上表）；第一次切挂的那一份是 17 389 字节、`b672113249fe9b10c1c8a4684d6e317231202e0f3f31e13b870a52773988d29c`。当时的核对脚本拿它和标签树里的根目录那份比，所以“逐字节相同”成立而没有人看出挂错了——核对也要问一句比的是不是该挂的那一个。

**重切（发布提交 `0ee7cd4`）。** 第一次切的状态——标签在 `41e2108` 上，分支头在读数提交上——与夜里那句话不一致，所以重切：包的文件时间改成版本的日期（上面表里的 `quickstart.zip` 与插件包的摘要是这一次的，`NOTICE` 换成构建写出的那一份，引擎的三个文件、`SHA256SUMS`、`llms.txt`、`LICENSE` 与 `Apache-2.0.txt` 不变；第一次切的插件包是 154 256 字节、`5627db7e…a3ce`，快速开始是 857 630 字节、`992139a5…a6a7`），两个标签挪到发布提交上，发布页换上从这个提交打出来的包。重切分三步落下来（见上面的表），标签跟着挪了几次，分支都是快进上去的。`alpha.26.12.23.ver1` 的包里那份 `CHANGELOG.md` 在第一次切的包里带着勘误之前的那一句；这一次的包是改正之后的。

**重切的核对与读回（补记，2026-12-24）。**

- 发布提交 `0ee7cd4` 的干净检出里 `npm run check` 0 警告，`npm test` 全过——MoonBit 282/282（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33/33，`packages/runtime` 8/8），Node 532/532（55 个文件，两个引擎构建各一遍）；同一个检出里 `npm run build` 写出的三个文件与 `dist/` 逐字节相同；两个包各打两遍字节相同。
- 真机（Intel UHD 730，从发布提交的构建）：`wgsl` 14 个着色器模块有效；`physics` 127 条判据在两个后端上全过（254 条判定，GL error 0，WebGPU 报错 0）；`compare` 十五章两个后端逐章一致，重复与次序 60/60，15 个像素摘要与第一次切、与第 3 节记录的逐个相同；快速开始的场景在两个后端 × 两个引擎构建上都是 1 个实体、`stateHashHex` 是 `5288a5ed703e8e6c`、画面中央一个橙色的球。
- 两个发布页先转回草稿；12 个附件下载回空的目录（先核大小），95 项核对全部成立：`SHA256SUMS` 成立，三个引擎文件、`llms.txt`、`LICENSE`、`Apache-2.0.txt` 与标签树里的逐字节相同，`NOTICE` 是构建在标签的检出里写出的那一份、第三方声明的正文与参考副本相同；快速开始解出来四个文件、每个都带着版本的日期；插件的 zip 与本地打的两遍相同，解压后它自己的 `SHA256SUMS`（38 个文件）成立，39 个文件逐一与标签树里的相同；只给它 `PLUGIN_ROOT`、`PLUGIN_DATA` 与发布页上的三个文件，在仓库之外 `version`、`doctor`、`help`、`lint`、`schema`、`mcp --tools`、钩子各跑一遍都对，MCP 服务器经 stdio 起来并搭出快速开始的场景。发布之后 12 个附件从 `releases/download/` 的公开地址下载回来，与核对过的那份逐字节相同。
- 公开地址读回（用发布页上下载回来的包，23 项全部成立）：jsDelivr 上三个文件都是 200、带 `Access-Control-Allow-Origin: *`，两个 wasm 的类型是 `application/wasm`，摘要等于 `engine.json` 说的；`engine install --way cdn` 先核实地址在服务这个版本，再给出页面要加的几行；一个空的 npm 工程里 `engine install` 真的跑了 `npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.23.tar.gz`，装进 `node_modules/a3dfm/dist/` 的三个文件摘要等于 `engine.json`，包的 `package.json` 说 `0.0.0-alpha.26.12.23`，`doctor` 在那个工程里把引擎加载起来。
- CI：`dev` 上构建 51396948041 是绿的（CI 当天装的工具链是 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`，与发布物相同）。
- `main` 与 `archive/alpha.26.12.23` 到发布提交之后，Pages 的工作流（运行 51401971995）通过——构建 10 分 29 秒、部署 16 秒；GPU 门禁（51401972028）也是绿的。线上读回：页面 200（15 484 字节），`<meta name="a3dfm-engine">` 指向新标签的 `dist/`；`demo.js` 7 114 770 字节，与本机在标签的检出里构建的只差“对应源代码”一行（CI 构建的是推送的提交，写的是提交号；标签的检出里写的是标签）；`NOTICE` 17 388 字节，写的是同一套工具链与核心库；`bundles/index.txt` 十五章。真机浏览器里打开四处，都是 WebGPU、`final` 档，都没有控制台报错、异常、失败的请求或 HTTP 错误：默认页 17 个实体、`978b6e9a84d793d4`；`?scene=rain` 499 个、`0b717e54b082cdce`；`?scene=solar` 52 个、`1861a6c70d7500a6`；`?scene=city` 232 个、`c471d4f965089fae`，与第 3 节记录的逐个相同；wasm 是从新标签的 `dist/` 取的（`engine-gc.wasm`，200）。
- 线上读回无误之后删掉 `alpha-2026.12.23-engine` 的发布页与标签，以及 `archive/alpha-2026-12-23`、`archive/alpha-2026-12-23.2`（那个发布页的 9 个附件删之前下载回来核过大小备查）。

**阶段结束时的读数（覆盖发布，2026-12-24）。** 自 `0ee7cd4` 以来只动过文档：`plugin/`、`dist/`、引擎与页面层的源码都没有变，所以这次发布物与上面“发布物”两张表逐字节相同——在这个提交的干净检出里 `npm run build` 写出的三个文件与 `dist/` 相同，`scripts/dev/pack.mjs` 打两遍是同一个 zip，`scripts/dev/quickstart.mjs` 打出同一个 `quickstart.zip`。真机（Intel UHD 730，从这个提交的构建）：`wgsl` 14 个着色器模块有效；`physics` 127 条判据在两个后端上全过（254 条判定，GL error 0，WebGPU 报错 0）；`compare` 十五章两个后端逐章一致，重复与次序 60/60，15 个像素摘要与记录逐个相同；快速开始的场景在两个后端 × 两个引擎构建上都是 1 个实体、`stateHashHex` 是 `5288a5ed703e8e6c`、画面中央 `[200, 77, 14]`。工具链没有动（`moon 0.1.20261218`、`moonc v1.0.0-rc3+59b6157b9`）。

**发布之后读回的（2026-12-24，补记于发布之后的第一个提交）。** 两个发布页先转回草稿，12 个附件全部换成从这个提交的干净检出里重新构建、重新打包出来的（字节与之前的相同——自 `0ee7cd4` 以来只动过文档；重传是为了让页面挂的就是这个提交打出来的那一份），下载回空的目录先核大小，91 项核对全部成立：`SHA256SUMS` 成立，三个引擎文件、`llms.txt`、`LICENSE`、`Apache-2.0.txt` 与标签树里的逐字节相同，`NOTICE` 是构建在标签的检出里写出的那一份；快速开始解出来四个文件、每个都带着版本的日期；插件的 zip 与本地打的两遍相同，解压后它自己的 `SHA256SUMS`（38 个文件）成立，39 个文件逐一与标签树里的相同；只给它 `PLUGIN_ROOT`、`PLUGIN_DATA` 与发布页上的三个文件，在仓库之外 `version`、`doctor`、`help`、`lint`、`schema`、钩子各跑一遍都对，MCP 服务器经 stdio 起来：九个工具、每个的输入都是闭合的，`applyScene` 搭出快速开始的场景、状态哈希是 `5288a5ed703e8e6c`，不收的参数按名字拒绝，缺 `clientCapabilities` 的请求是 `-32602`。随后两个页面发布为预发布（GitHub 显示的发布时间是 2026-12-24 11:20，CST）。12 个附件从 `releases/download/` 的公开地址下载回来，与核对过的那份逐字节相同。

- 公开地址读回（用发布页上下载回来的包，23 项全部成立）：jsDelivr 上三个文件都是 200、带 `Access-Control-Allow-Origin: *`，两个 wasm 的类型是 `application/wasm`，摘要等于 `engine.json` 说的；一个页面写着这个地址的空工程里 `doctor` 把引擎加载起来；`engine install --way cdn` 先核实地址在服务这个版本，再给出页面要加的几行；一个空的 npm 工程里 `engine install` 真的跑了 `npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.23.tar.gz`，装进 `node_modules/a3dfm/dist/` 的三个文件摘要正确，包的 `package.json` 说 `0.0.0-alpha.26.12.23`。
- CI：`dev` 上构建 51499149834 是绿的；`main` 上构建与 Pages 部署 51499149897 通过——构建 13 分 46 秒、部署 16 秒。
- 线上读回 34 项成立：页面 200（15 484 字节），`<meta name="a3dfm-engine">` 指向 `@alpha.26.12.23/dist/`；`demo.js` 7 114 770 字节，与本机在标签的检出里构建的只差“对应源代码”一行（CI 构建的是推送的提交，写的是提交号）；`NOTICE` 17 388 字节，同一套工具链与核心库；`bundles/index.txt` 十五章。真机浏览器（Intel UHD 730）里打开四处，都是 WebGPU、`final` 档，都没有控制台报错、异常、失败的请求或 HTTP 错误：默认页 17 个实体、`978b6e9a84d793d4`；`?scene=rain` 499 个、`0b717e54b082cdce`；`?scene=solar` 52 个、`1861a6c70d7500a6`；`?scene=city` 232 个、`c471d4f965089fae`；wasm 是从新标签的 `dist/` 取的（`engine-gc.wasm`，200）。

这些读回同样写在两个发布页上。写回本身就是发布的最后一步（《分支与发布》第 3.3 节第 13 步），发布一做完就做，不留到以后的文档提交；这个读数提交推到了 `dev`，`main`、归档分支与两个标签留在发布提交 `bfa9832` 上。

**删掉的。** 按用户的话：发布页 `alpha-0.1`（连同它补的 `alpha-0.1-dist` 标签）、`alpha-2026.12.23-plugin`、`alpha-2026.12.23.2-plugin` 与它们的标签（远端与本地，删之前附件都下载回来核过大小，15 个）；`main` 推到发布提交、线上展厅从新标签取到引擎并读回之后，`alpha-2026.12.23-engine` 的发布页与标签，以及两条旧的归档分支 `archive/alpha-2026-12-23`、`archive/alpha-2026-12-23.2`。重切做完时远端只剩 `main`、`dev`、`alpha-2`、`archive/alpha.26.12.23` 与两个标签，都在发布提交上；`alpha-2` 随后按用户的话删除（见上面的用户再更正）。窗口里的旧版本留着，窗口之外的什么时候删由用户定。

**发布留下的尾巴（2026-12-24 傍晚，当场收掉）。** 列出上一次读回时留了六条尾巴：三个核对脚本没入库、工具链没钉版本、只在 Chromium 和一块显卡上验证过、jsDelivr 上旧标签地址的缓存没清、两处过时的句子、`tmp/old-releases/`。用户问：“这些尾巴你为什么要落下？这不应该是你在2.1闭环的时候解决的么”。逐条的结局：

- **三个一次性核对脚本入库**：`scripts/check/release.mjs`（《分支与发布》3.3 的第 7、10、11、12 步），`tests/release-check.test.mjs` 守着它（造一个该有的发布，一次弄坏一处，报出来的必须正是那一处）。拿它把这次发布从头再核了一遍，在 `bfa9832` 的干净检出里：`build` 6 项成立（工具链、构建、三个文件逐字节等于 `dist/`、`dist/` 符合 `engine.json`）；`pack` 3 项成立，`quickstart.zip` `12dbe53b…`、插件 zip `2ba24ddb…`、校验和 `9ea831a6…`，与两个发布页上挂的相同；`assets` 53 项成立——两个发布页的附件重新下载回来，引擎页九个文件、插件页三个，逐个是标签的那一份，解压后的插件对着下载回来的引擎把命令行、钩子与 MCP 服务器各跑一遍，状态哈希与提交自己的服务器所得相同；`public` 14 项成立（CDN 上三个文件的状态、跨域头与摘要；`engine install --way cdn`；空的 npm 工程里真的跑了标签 archive 的 `npm install`）；`live` 先在发布提交自己的检出上取读数（`npm run build`、`npm run bake` 之后起开发服），30 项成立，再对着它读线上，36 项成立，四处的读数与上面记的相同。读回时线上展厅的页面层已经是 `dev` 的 `94ad327`（第 16 章随 15:09 的部署上线；展厅自这个提交起只从 `dev` 发布），不是发布提交——`live` 对着比的是引擎的状态哈希，四处与发布提交的检出相同；页面层跟的是 `dev` 的头，引擎取自标签的 `dist/`。
- **工具链钉版本**：`.toolchain-version` 写 `1.0.0-rc3+59b6157b9`（官方安装脚本认的写法，`moonc` 的标签、不带 `v`），CI 的两个工作流按它装（`curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- "$(cat .toolchain-version)"`），`scripts/check/toolchain.mjs` 与 `tests/toolchain.test.mjs` 核对本机，GPU 门禁为这个文件的改动醒来。装指定版本这条路实测过：装进私有目录，得 `moon 0.1.20261218`、`moonc v1.0.0-rc3+59b6157b9`，与本机和 CI 的相同——CI 最近两次运行（51499149897、51516410436）装的就是它，所以钉住不改变任何字节。长文里“安装脚本只给 `latest`”的记载，是当时试的版本写法不对（别的写法的下载地址是 403）。这不改用户 2026-12-11 的决定（本机、CI 与线上都走新版）：走的还是新版，只是换编译器从“哪天跑了 CI”变成一次提交。
- **Firefox 上读回**（第一次在非 Chromium 的浏览器上跑）：Firefox 162.0.2（官方 Linux 包，无头，软件 WebGL），用 WebDriver BiDi 驱动——Firefox 129 起没有 DevTools 协议，`release.mjs live` 两种协议都会说。线上展厅 36 项里 30 项成立：默认页与 `?scene=studio`、`rain`、`solar`、`city` 都能开、能播，引擎只从标签的 `dist/` 加载，没有控制台报错、异常或失败的请求。6 项不成立：5 项是同一个 `/favicon.ico` 404（页面没有声明图标；Chromium 无头不请求它）——当场修了，`demo/web/index.html` 加一行 `<link rel="icon" href="data:,">`，随下一次推送 `dev` 的部署生效；另 1 项是 `solar` 的状态哈希与发布提交的读数不同（见下面“查出的两件”）。
- **两处过时的句子改掉**：一页纸决定表第 28 行（“准备材料在本地，对外步骤等确认”）、《文档索引》里一页纸的状态日期。
- **`tmp/old-releases/` 删掉**（已删发布页的附件备份，15 MB）：不为旧版本留副本（用户 2026-12-11 的决定，第 3 节）。上面“删之前下载回来核过大小备查”的那些副本随之不在了，读数留在这份记录里。
- **jsDelivr 上旧标签的地址**：能做的都做了，结果是“两个地址要等 CDN 自己忘掉”。`purge.jsdelivr.net` 对八个路径与两个版本根各清了两遍（都报完成）。CDN 的版本索引起初仍把已删的标签列为版本，清掉的文件一被问到就又被缓存；到傍晚索引已同步（只列 `alpha.26.12.23` 与 `alpha.26.12.23.ver1`），再清一遍之后 `alpha-2026.12.23-engine/dist/` 与 `alpha-0.1-dist/dist/` 下的 `engine-gc.wasm`、`engine.wasm`、`runtime.js`（后者还有 `SHA256SUMS`）仍答 200，`x-jsd-version-type: branch`——它的解析器还认得这两个名字，按它自己的存活期过期，从外面没法强清。GitHub 上这些引用都没有了；仓库、插件的 `engine.json`、线上展厅都不再指它们（两个发布页的正文与插件的更新记录提到它们，只是记述）。`node scripts/check/release.mjs public <插件附件目录> --gone alpha-2026.12.23-engine,alpha-0.1-dist` 把这件事变成可读的一项：傍晚读是 200，等它读出 404。
- **没有环境的，写成边界**：Safari、手机 WebView、Metal、D3D 要这台机器上没有的硬件与系统，没有实测，也没有可装的替代；`gpu.mjs` 的 `wgsl` / `physics` / `compare` 只会说 DevTools 协议，Firefox 上跑不了（`live` 会）。

**Firefox 上查出的两件（发布当晚开着；当夜查清，见下面“两件查清”）。** ① `solar` 这一章在 Firefox 上搭出来的状态不同：tick 0 与 tick 120 都是 `a5909506e8f3eb8d`，Chromium 上是 `1861a6c70d7500a6`；`studio`、`rain`、`city` 三章两边相同。Chromium 走 WebGL2 时 `solar` 仍是 `1861…`，所以与后端无关——这一章的搭建（或导入）依赖了浏览器的 JavaScript 引擎，要查到是哪一个值。② 页面打开一章之后 `agentfield.lastBundle()` 报的 `id` 是空串（线上与本地的 Chromium、Firefox 上都一样），也就是页面没有把这一章报成“从 bundle 打开”；bundle 在访客的加载里到底有没有被导入，这次没有查清——手工把 bundle 交给 `importBundle` 得到 −1，但那次交接未必符合它要的形式。

**两件查清（2026-12-24 夜里；用户：“你在哪里查这两个问题呢？”）。** 上面写的“在查”当时并不属实——没有任何人在查。这一段是实际查到的。

- **① bundle 只能导入帧大小为 768×480 的引擎**——引擎的缺陷，与浏览器无关。`bundle_commit` 读完全部字节后重算三份摘要并与 bundle 自带的核对，其中计划摘要依赖帧大小（计划头第 5、6 个字是帧的宽高），所以只有恰好站在烤制尺寸上的引擎能导入。手工实例化引擎的 wasm、把 physics 的字节写进窗口再提交，Chromium 158 与 Firefox 162.0.1 读数相同：提交前帧是 768×480 答 0，是 792×488 答 −1。Chromium 上“页面从 bundle 打开”读起来一切正常，只是无头窗口的画布恰好是 768×480；Firefox 162.0.2 的窗口是 792×488，16 章全部被拒、页面退回建模（世界树先下载 13 MB 的 brotli，再在页面里搭 12.5 秒）。
- **上面的“`id` 是空串”**，在 Chromium 上是读在大章节的 bundle 还在下载的时候：线上的 rain（gzip 6 083 030 字节）在当时的链路上下了 572 秒才导入，页面在这段时间里什么都不显示，报告也说不清。线上 solar、lens、rain 的网络路径与留存路径在 Chromium 上都导入成功；线上与本机烤出的 16 份 bundle 逐个摘要相同。
- **`solar` 的 `a5909506e8f3eb8d`**：不是 Firefox 与 Chromium 的差别，也不是这一章的搭建依赖了 JavaScript 引擎。命令计数（`sequence`）在三份摘要里（《哈希规范》5.7），`engine.frameSize` 是一条命令，而页面的自动质量档每降一级就发一条——Firefox 走软件 WebGL，帧慢，档位降了一级（792×488 → 692×428），solar 就从 241 条命令变成 242 条。Chromium 上手工调一次 `agentfield.frameBase(692, 428)` 就得到同一个 `a5909506e8f3eb8d`；Firefox 162 冷启动 8 次访问里 7 次是 `1861…`、1 次是 `a590…`，那一次的调用记录里多出的正是第二次 `frameSize`。tick 0 与 tick 120 的 3245 个叶子值里，52 个实体的每一个值都与 Chromium 相同。

## 5. `alpha.26.12.24` 与 `alpha.26.12.24.ver1`（2026-12-24）：新的一天，新的引擎版本

**用户定（2026-12-24，晚）。** “本次发布新的版本哦 24版本”。上一次发布留下的尾巴当天傍晚收掉之后（第 4 节末尾），这是按那套做法走的第一次发布：发布的每一步核对都是 `scripts/check/release.mjs` 的一个阶段。

**引擎的代码一行没动。** 自 `alpha.26.12.23` 的提交（`bfa9832`）以来，三个包没有任何改动，Protocol 74 / Plan 75 不变；三个文件与上一次发布的只差“对应源代码”那一行（标签换成 `alpha.26.12.24`），把那一行去掉之后逐字节相同（发布之前量过）。所以这次变的是名字与地址，以及引擎之外的东西：

- **展厅**：第 16 章「工业级法兰圈」（`74e6caf`、`c2a5d7b`、`d24147b`，全部几何与贴图运行时程序化生成）；页面声明了自己没有图标（Firefox 与 Safari 不再每次访问都请求 `/favicon.ico`）；展厅自 `94ad327` 起只从 `dev` 发布——线上的页面层跟的是 `dev` 的头，引擎取自 `plugin/engine.json` 指的标签。
- **插件**：绑定挪到 `alpha.26.12.24`，`alpha.26.12.23` 的记录进 `compatible` 的第一位（同一对 Protocol / Plan，不是破坏性改动；窗口里两个版本）；成本预算记上第 16 章。
- **发布这一侧**：核对入库（`build` / `pack` / `assets` / `public` / `live`，这次又加了 `quickstart`——此前它是一次性的探针页面），工具链钉在 `.toolchain-version`，文档对齐“只从 `dev` 发布”与“当场收尾”。

**发布物（发布之前就知道的读数）。**

| 文件 | 大小（字节） | SHA-256 |
| --- | --- | --- |
| `engine-gc.wasm` | 349 116 | `742a833c703ca042d4fae9922306e32d5b5f965ca762329a06a118e89f3fc499` |
| `engine.wasm` | 445 443 | `3c3bda98333edc4c61b1b679f715bfb1fd6ca5c5aab221c05a3de55d95e8347c` |
| `runtime.js` | 4 190 133 | `3e3b108b79a87e89e8214c8fd86f95fd69191cd956a3ce8ca32295814f62ff4c` |
| `SHA256SUMS` | 236 | `bdddaca137b49d8ade96f5ab598773df129ecad959ed8271e461df180909c581` |
| `llms.txt` | 80 524 | `a4416eb1fed86953ac3d3edf84fbe7e9719e8a60acd4812eb71d9dbdbd695639`（与上一次发布相同） |
| `NOTICE`（构建写出的那一份） | 17 362 | `77dd25e79c04de17b65bca76906d6f0620365f304546fb2a2b8bdd6c6c7906ad` |
| `quickstart.zip` | 857 628 | `53e69b12c72fb786b4adeb357b00aa7b775e870b7047b557a50de53bb3d854a2` |
| `a3dfm-plugin-alpha.26.12.24.ver1.zip` | 155 286 | `57b50bf61255ffa44d0cf00ad885d62b666bceb69dcd6092e7c5edde99f9d06d` |
| `a3dfm-plugin-alpha.26.12.24.ver1.zip.sha256` | 103 | `d105b76dccc0988da1b6d685ee35535aee49270f1c2e231d195e1ba9bbae9e9f` |

**门禁与打包。** 这个提交的干净检出里：`npm run check` 0 警告，`npm test` 全过——MoonBit 282/282（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33/33，`packages/runtime` 8/8），Node 547/547（57 个文件，两个引擎构建各一遍）；工具链是 `.toolchain-version` 说的那一个（`moon 0.1.20261218`、`moonc v1.0.0-rc3+59b6157b9`）。`release.mjs build` 6 项成立（在这个提交上普通的 `npm run build` 认出标签，三个文件与 `dist/` 逐字节相同）；`release.mjs pack` 3 项成立（zip 打两遍是同一份）。这两组读数与 `quickstart` 阶段是最后写进提交的，所以在最终的提交上又过了一遍门禁，读数在发布之后的补记里。

**真机（Intel UHD 730，从这个提交的构建）。** `wgsl` 14 个着色器模块有效；`physics` 190 条判定在两个后端上全过（0 条失败，GL error 0，WebGPU 报错 0）；`compare` 十六章两个后端逐章一致，重复与次序 64/64，前十五章的像素摘要与第 3 节记录的真机读数逐个相同，第 16 章「法兰圈」两后端是 `81afc3028365b6b0 / 9300d258cbdb24fc`（WebGL2 / WebGPU）；`release.mjs quickstart` 18 项成立——《使用说明》2.1 自己的那一页（只在末尾多一行，把它做出的东西交给窗口），在两个后端 × 两个引擎构建上都是 1 个实体、状态哈希 `5288a5ed703e8e6c`（与同一批文件在 Node 上跑页面自己的命令行所得相同），没有控制台错误。画面没有单独读像素：三个文件去掉那一行之后与上一次发布的逐字节相同，而上一次发布的快速开始读过画面中央是橙色的球。

**本地的展厅读数（推送之前，同一个检出的开发服）。** `release.mjs live` 35 项成立：默认页与 `?scene=studio`、`rain`、`solar`、`city`、`flange` 六处，都是 WebGPU，停在 tick 120 读状态哈希——默认页与 `studio` 17 个实体、`978b6e9a84d793d4`；`rain` 499 个、`0b717e54b082cdce`；`solar` 52 个、`1861a6c70d7500a6`；`city` 232 个、`c471d4f965089fae`；`flange` 26 个、`94c9f7e2027f937a`——前四处与第 4 节记录的相同；没有控制台报错、异常或失败的请求。

**发布之后读回的（2026-12-24，补记于发布之后的第一个提交）。** 两个发布页先存草稿，12 个附件从发布提交 `1ae9b32` 的干净检出里构建、打包、上传（先核大小），再下载回空的目录，`node scripts/check/release.mjs assets` 53 项核对全部成立：引擎页的九个文件、插件页的三个，每个都是标签的那一份（`NOTICE` 是构建写出的那一份，快速开始解出来四个文件、各带版本的日期，插件 zip 与本地打的两遍相同、包里 39 个文件逐一与标签树里的相同、入口的可执行位在）；解压后的插件只拿到 `PLUGIN_ROOT`、`PLUGIN_DATA` 与下载回来的引擎文件，在仓库之外 `version`、`doctor`、`help`、`lint`、`schema`、钩子各跑一遍都对，MCP 服务器经 stdio 起来、九个工具、搭出快速开始的场景，状态哈希与提交自己的服务器所得相同。随后发布为预发布（GitHub 显示的发布时间是 2026-12-24 19:14，CST）。12 个附件从 `releases/download/` 的公开地址再下载一遍，与核对过的那份逐字节相同。

- 公开地址读回（`release.mjs public`，用下载回来的插件）14 项成立：jsDelivr 上 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.24/dist/` 的三个文件都是 200、带 `Access-Control-Allow-Origin: *`，两个 wasm 的类型是 `application/wasm`，摘要等于 `engine.json` 说的；一个页面写着这个地址的空工程里 `doctor` 从它把引擎加载起来，留下的副本重量相同；`engine install --way cdn` 先核实地址在服务这个版本，再给出页面要加的几行，工程里什么也没写；一个空的 npm 工程里 `engine install` 真的跑了 `npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.24.tar.gz`，装进 `node_modules/a3dfm/dist/` 的三个文件摘要正确，`doctor` 从 node_modules 把引擎加载起来。另读两条已删的旧版本（`--gone alpha-2026.12.23-engine,alpha-0.1-dist`）：两个都仍答 200——第 4 节记的那条边界，没有变。
- 三个分支与两个标签：`dev`、`main`、`archive/alpha.26.12.24` 一次原子推到 `1ae9b32`，两个标签随后推上去；`archive/alpha.26.12.23` 删掉。`alpha.26.12.23` 与 `alpha.26.12.23.ver1` 的发布页与标签留着——插件的兼容窗口里有它。
- CI（发布提交上四个运行全绿）：`dev` 上构建、测试与 Pages 部署 51572894734（构建 14 分 20 秒、部署 14 秒）、GPU 门禁 51572894644；`main` 上构建与测试 51572895446、GPU 门禁 51572895400。CI 装的是 `.toolchain-version` 说的那一个（`moon 0.1.20261218`、`moonc v1.0.0-rc3+59b6157b9`，“Verify toolchain”一步自己核过），Node 547/547（两个引擎构建各一遍）。
- 最终提交的干净检出里又过了一遍：`npm run check` 0 警告，`npm test` 全过——MoonBit 282/282、33/33、8/8，Node 547/547（57 个文件，两个引擎构建各一遍）；`release.mjs build` 6 项、`pack` 3 项成立，摘要与上面那张表逐个相同。
- 线上读回 42 项成立（`release.mjs live`，真机浏览器，对着推送之前取的本地读数）：页面 200（16 109 字节），`<meta name="a3dfm-engine">` 指向 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.24/dist/`；`demo.js` 7 234 525 字节（CI 构建的是推送的提交，与标签的检出只差“对应源代码”一行）；`NOTICE` 17 388 字节，写的是同一套工具链；十六章都已烘成包；页面带着空图标的声明。默认页与 `?scene=studio`、`rain`、`solar`、`city`、`flange` 六处都是 WebGPU，没有控制台报错、异常、失败的请求或 HTTP 错误，引擎只从新标签的 `dist/` 取：默认页与 `studio` 17 个实体、`978b6e9a84d793d4`；`rain` 499 个、`0b717e54b082cdce`；`solar` 52 个、`1861a6c70d7500a6`；`city` 232 个、`c471d4f965089fae`；`flange` 26 个、`94c9f7e2027f937a`——与本地读数逐项相同，计划哈希也相同。

写回本身就是发布的最后一步（《分支与发布》第 3.3 节第 13 步），发布一做完就做；这个读数提交只推 `dev`（用户 2026-12-24），`main`、归档分支与两个标签留在发布提交 `1ae9b32` 上。

**发布之后查清并改掉的（2026-12-24 夜里；第 4 节“两件查清”）。** 改动都在 `dev` 上：

- **引擎**（规范卡 `specs/bundle-frame`，一轮）：`bundle_commit` 由世界摘要与安装摘要判定 bundle，计划摘要随 bundle 留作烤制方的记录。`tests/bundle.test.mjs` 增两条（另一帧大小下导入；世界或安装摘要重现不了的仍然被拒，计划摘要是记录），对着改动前的引擎是红的（`expected 0, actual -1`），改后 5/5；16 章烤出的 bundle `--check` 仍是当前的，字节不变。Firefox 161 与 162.0.1 的页面在 792×488 下报 `lastBundle() = {id: "solar", code: 0}`（改前 `{id: "", code: -1}`）。**线上要等下一次引擎发布才生效**：`alpha.26.12.24` 的两个 wasm 已经发出去，不改；在那之前，线上只有画布恰好是 768×480 的访客用得上 bundle，其余的照旧下载之后被拒、退回建模。
- **页面层**（页面的 `demo.js` 自带整个运行时，随 `dev` 推送即上线）：`agentfield.lastBundle()` 多一个 `pending`（哪一章的 bundle 在路上），引擎拒收时报告留下它的 `code`，控制台有一行 `bundle refused (-1): <章> is modelled instead`；下载期间状态行写着“正在载入「…」的 bundle…”；`loadScene` 之后 `id` 清空。`tests/transport.test.mjs` 增一条。
- **读回工具**：`release.mjs live` 的读数带上命令计数与帧大小；只有状态哈希不一致时，说出两边各数到多少条命令。
- **边界**：展厅的 `demo.js`（含运行时）与 bundle 由 CI 用 `dev` 的头构建和烤制，核对它们的却是标签引擎的两个 wasm——`dev` 上任何让摘要或 bundle 格式变动的引擎改动，在下一次发布之前都会让线上的 bundle 被标签引擎拒收。这次的改动不动格式，也不动烤出的字节。
- **待用户定的两件**：`engine.frameSize` 要不要继续花掉一个 `sequence`（它让访客看到的状态哈希随质量档变）；计划摘要要不要跟着 bundle 带上烤制时的帧大小（格式的下一版）。

## 6. `alpha.26.12.25` 与 `alpha.26.12.25.ver1`（2026-12-24 夜里发布；版本号按用户的话是 25）：bundle 在任何帧大小下都能导入

**用户定（2026-12-24，夜）。** “适配好firefox之后，适配moon 1.0之后可以直接发25版本哦，同时也归档25版本，目前也是阿尔法阶段和预发布版本，归档分支不要删除哦，这是存档的；前面的搞完之后，顺便将新的引擎推送到moonbit的包管理哦，这个也是，关于moonbit的原生使用，同样只支持wasm版本哦”。三件事落定：Firefox 这一件（第 4 节“两件查清”）已在 `dev` 上收口（`47ab3d1`）；moon 1.0 不需要再适配——官方下载服务的 `version.json` 写着 `latest` 就是仓库钉着的 `moonc v1.0.0-rc3+59b6157b9`；归档分支从此每次发布一条、都留着（`archive/alpha.26.12.25`、`archive/alpha.26.12.24`，按旧规矩删掉的 `archive/alpha.26.12.23` 从它的标签恢复），《分支与发布》3.3 第 12 步与 3.5 跟着改。

**引擎改了一处。** 自 `alpha.26.12.24` 的提交（`1ae9b32`）以来，三个包里变了行为的只有 `packages/wasm/bundle.mbt` 的 `bundle_commit`：由世界摘要与安装摘要判定 bundle，计划摘要随 bundle 留作烤制方的记录（规范卡 `specs/bundle-frame`，`47ab3d1`）。Protocol 74 / Plan 75 不变，bundle 的格式不变，16 章烤出的字节不变，默认帧下的每一个读数不变。两个 wasm 各比上一次多 15 个字节：name 节里写着模块的版本（`moon.mod` 的 `version` 从 `0.1.0` 改成 `0.0.0-alpha.26.12.25`），许可节里的源代码地址跟着标签走。构建它的工具链与 24 相同。

- **展厅**（页面层，随 `dev` 部署）：`agentfield.lastBundle()` 多了 `pending`（哪一章的 bundle 在路上，下载期间状态行写出来），引擎拒收时报告留下它的 `code`；`loadScene` 之后 `id` 清空。Firefox 161 与 162 的窗口是 792×488，此前 16 章都被拒、退回建模，现在从 bundle 打开。
- **插件**：绑定挪到 `alpha.26.12.25`，`alpha.26.12.24` 与 `alpha.26.12.23` 的记录在 `compatible`（同一对 Protocol / Plan，窗口里三个版本）；插件自己的说明、技能与 `wiring-a-page.md` 里的地址跟着换；成本预算不变。
- **发布这一侧**：`release.mjs live` 的读数带上命令计数与帧大小，只有状态哈希不一致时说出两边各数到多少条命令；《分支与发布》3.3 第 3 步多了一句——`moon.mod` 的版本要在构建之前写好，编译器把它写进 wasm 的 name 节（第一次构建核对就是在这里红的：给 `dist/` 构建那次模块版本还是 `0.1.0`）。
- **给 MoonBit 的包管理备好**（《分支与发布》3.6）：`.moonignore` 把 `moon package` 打出来的包收窄到 `moon.mod`、`README.md`、`LICENSE`、`NOTICE` 与 `packages/core`、`packages/wasm`（107 个文件），`moon.mod` 加上 `readme` 与 `keywords`；`scripts/check/native.mjs` 把这个包解到一个 MoonBit 工程旁边、从那里把引擎构建出来，两个 wasm 目标上都与仓库自己的构建逐字节相同，门禁每次都跑（`tests/mooncakes.test.mjs`）。模块清单里不能写 `supported_targets` 是 wasm-only：写了，仓库自己的 JavaScript 后端构建就被取交集取没了。真正的推送要用户先登录（`moon login` 是交互式的），读回记在本节末尾。

**发布物（发布之前就知道的读数）。**

| 文件 | 大小（字节） | SHA-256 |
| --- | --- | --- |
| `engine-gc.wasm` | 349 131 | `a6bfeeb7790a4b532aeefdbb433a1dd735c40baf886668b9d40529e3bffe7139` |
| `engine.wasm` | 445 458 | `8fb6d1e8c0f4701d84b88fdb02f14d688c24151831c1fea6fb03b348e8cceda5` |
| `runtime.js` | 4 190 133 | `e3063cdb46d9113f68fcd87e986a754503c9307ad6d5c5b810fcd6e871e48df9` |
| `llms.txt` | 80 524 | `a4416eb1fed86953ac3d3edf84fbe7e9719e8a60acd4812eb71d9dbdbd695639` |
| `LICENSE` | 34 524 | `8d56b405468aad11f87ab5763f901e276e08d9646ff5c8481b1762b6b789e9ed` |
| `NOTICE`（构建写出的那一份） | 17 362 | `5e9daf53bbf883277454a74220ebbaadfa87bd9ab618e6b68b6a87fb911e8a77` |
| `Apache-2.0.txt` | 11 367 | `86460c45017ffacb9aa9e18850fa9fdb036339dc8851125465f4a3f3442fc894` |
| `quickstart.zip` | 857 629 | `5ae855ed1f015f48826a54864707b5bc3e10d23595a8342fd5a418497c79dbe5` |
| `SHA256SUMS` | 236 | `1c31203577ab1b154546d924e21fa683bd2f445e41e78c559dbb09a4375272cb` |
| `a3dfm-plugin-alpha.26.12.25.ver1.zip` | 156 185 | `d95c3efbec2d9bcf99e320f5c97bfc7086d918dd1f70068d1217bb6a2703d4e6` |
| `a3dfm-plugin-alpha.26.12.25.ver1.zip.sha256` | 103 | `b743eb84325c73961a6d6ef4744709078bd987a05edd9b548b48b420d720a10c` |

`llms.txt`、`LICENSE` 与 `Apache-2.0.txt` 与 24 的相同；`NOTICE` 换了源代码那一行。

**门禁与打包。** 这个提交的干净检出里：`npm run check` 0 警告，`npm test` 全过——MoonBit 282/282（两个 wasm 目标；`packages/core/fixed` 在 JS 目标上 33/33，`packages/runtime` 8/8），Node 552/552（58 个文件，两个引擎构建各一遍；比 24 多的五条是 bundle 的两条、页面报告的一条、登记表的包的两条）。`release.mjs build` 6 项成立——本机的工具链是钉着的那一个，在检出里重新构建，三个文件与 `dist/` 逐字节相同，`dist/` 符合 `engine.json`。`release.mjs pack` 3 项成立——HEAD 带着 `alpha.26.12.25.ver1`，插件的 zip 打两遍是同一份，`quickstart.zip` 做两遍是同一份。

**真机（Intel UHD 730，从这个提交的构建）。** `wgsl` 14 个着色器模块有效；`physics` 190 条判定在两个后端上全过（0 条失败，GL error 0，WebGPU 报错 0）；`compare` 十六章两个后端逐章一致，重复与次序 64/64，十六章的像素摘要（两个后端各一个，共 32 个）与第 5 节记录的真机读数逐个相同——`bundle_commit` 的改动没有动到任何像素；第 16 章「法兰圈」仍是 `81afc3028365b6b0 / 9300d258cbdb24fc`（WebGL2 / WebGPU）。`release.mjs quickstart` 18 项成立——`quickstart.zip` 解压后原样打开（《使用说明》2.1 自己的那一页），WebGPU 与 WebGL2、`engine-gc.wasm` 与 `engine.wasm` 四种组合都是 1 个实体，状态哈希与同一批文件在 Node 上所得相同。

**本地的展厅读数（推送之前，同一个检出的开发服）。** `release.mjs live` 35 项成立：默认页与 `?scene=studio`、`rain`、`solar`、`city`、`flange` 六处，都是 WebGPU，停在 tick 120 读状态——studio 17 个实体 `978b6e9a84d793d4`、rain 499 个 `0b717e54b082cdce`、solar 52 个 `1861a6c70d7500a6`、city 232 个 `c471d4f965089fae`、flange 26 个 `94c9f7e2027f937a`，与 24 的线上读数逐个相同；读数里现在带着命令计数（studio 47、rain 2243、solar 241、city 934、flange 125）。

**Firefox 161.0.1 读同一个开发服**（无头、软件 WebGL、WebGL2 后端，画布 792×488）：六处的状态哈希与命令计数都与 Chromium 的读数逐项相同（`live --against` 42 项里 41 项成立；不成立的那一项是“页面把访客送去标签的引擎”——开发服把地址换成了检出自己的构建，本该如此）。`agentfield.lastBundle()` 报 solar、rain、city、yggdrasil 都是从 bundle 打开的（`code 0`；世界树这一章从网络取 13 670 069 字节、1.96 秒导入，不再在页面里搭 12.5 秒）——这就是这次发布要修的那一件事：此前 Firefox 的画布不是 768×480，16 章都被拒。city 那一次访问里自动质量档降了一级（帧 792×488 → 692×428，命令多一条，状态哈希随之换了）：这是《哈希规范》5.7 写明的现行语义。

**发布之后读回的（2026-12-24 夜里，补记于发布之后的第一个提交）。** 两个发布页先存草稿，12 个附件从发布提交 `12809f8` 的干净检出里构建、打包、上传，再下载回空的目录（先核大小——到 GitHub 的链路当时很慢，引擎那一页下到第二遍才齐），逐项核对 53 项全部成立：每个文件都是标签的那一份，`NOTICE` 是构建写出的那一份，快速开始解出来四个文件、各带版本的日期；解压后的插件只拿到 `PLUGIN_ROOT`、`PLUGIN_DATA` 与下载回来的引擎文件，在仓库之外命令行与钩子各跑一遍都对，MCP 服务器经它起得来。全绿才把两个草稿发布为预发布。

- **公开地址**（用下载回来的插件）14 项成立：jsDelivr 上三个文件都是 200、带跨域头、wasm 的类型正确、字节就是这一版的；一个页面写着这个地址的空工程里工具把引擎加载起来；`engine install --way cdn` 先核实地址在服务这个版本，再给出页面要加的几行，工程里什么也没写；一个空的 npm 工程里 `engine install` 真的跑了 `npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.25.tar.gz`，装进来的三个文件是这一版的、版本号是 npm 的写法，工具从 `node_modules` 取得到。
- **CI**（发布提交 `12809f8`，四个运行全绿）：`dev` 上构建、测试与 Pages 部署 51605734282、GPU 门禁 51605734273；`main` 上构建与测试 51606198102、GPU 门禁 51606198128。CI 装的是仓库的 `.toolchain-version` 说的那一套工具链，Node 552/552（两个引擎构建各一遍）。
- **线上读回**：`release.mjs live https://asdshuaishuai.github.io/a3dfm/ --against` 42 项里 40 项成立（真机浏览器，对着推送前在发布提交自己的检出上取的读数）：页面 200，`<meta name="a3dfm-engine">` 指向 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.25/dist/`；`demo.js` 7 238 228 字节；`NOTICE` 写的是同一套工具链；十六章都已烘成包。默认页与 `?scene=studio`、`solar`、`city`、`flange` 五处都是 WebGPU，读到的场景、实体数、tick、状态哈希与命令计数和推送前逐项相同。不成立的两项都在 `?scene=rain`：工具等了 120 秒时这一页还没起来（后端一栏空着、实体 0）——同一时刻用 `curl` 量同一个文件，`rain.bundle.gz`（6 083 030 字节）120 秒只下到 5.9 MB，约 49 KB/s；`demo.js` 60 秒只下到 4.9 MB。这一页要下将近 18 MB。换一个最长等 20 分钟的探针重读：页面 171 秒起来（bundle 走了 145 秒，`lastBundle()` 报 `wire` 6 083 030、`code 0`），读到 499 个实体、`0b717e54b082cdce`、计划 `1e1301f6cabde342`、命令计数 2243、帧 960×600，与推送前逐项相同。所以线上六处都与推送前相同；慢链路上大章节要等几分钟才有画面，是第 4 节记下的那件事（页面在下载期间说“正在载入”，已随页面层上线）。
- **推送时的一处失误**：第一次推三个分支时 `main` 没动——命令里写的是本地的 `main` 分支，它停在上一次发布的提交上，推上去等于“已是最新”；`dev` 与新的归档分支那时已经到了。补推之后 `git ls-remote` 核过：`dev`、`main`、`archive/alpha.26.12.25` 在 `12809f8`，`archive/alpha.26.12.24` 在 `1ae9b32`，`archive/alpha.26.12.23` 从它的标签恢复（`bfa9832`），六个标签各在其位。《分支与发布》3.3 第 9 步与 `AGENTS.md` 从此写明用 `HEAD:main`，推完用 `git ls-remote` 核，不看推送命令的回显。
- **推到 MoonBit 的包管理**（用户登录之后）：在标签的干净检出里 `node scripts/check/native.mjs` 7 项成立，`moon publish --dry-run` 通过（解包再 `moon check`，服务端答 202），`moon publish` 答 200——2026-12-24 23:16（北京时间）。`moon update` 之后登记表的记录：`asdshuaishuai/a3dfm`，版本 `0.0.0-alpha.26.12.25`，`created_at` 2026-12-24T15:16:47Z，checksum `71beda5eba352e0e74119e825afa3e38586b64358618cc4516d40adf63575b3e`，许可 AGPL-3.0-only，`preferred-target` wasm，未撤回。再用一个和仓库毫无关系的工程从登记表取包（《使用说明》1.4 的三步）：构建出来的引擎在 wasm-gc 与 wasm 两个目标上都与仓库自己的逐字节相同；经仓库的运行时跑同一批命令（一个球体、一个机位），两个引擎给出的都是 1 个实体、状态 `00e044e63a1d3ea7`、计划 `8f23b94399595b7e`。
- **一处更正**：标签里的《使用说明》1.4 与引擎发布页把原生用法写错了——写成“`moon build` 一次，引擎就在 `_build/…/asdshuaishuai/a3dfm/packages/wasm/wasm.wasm`”。实际上登记表来的依赖要在一个 `moon.work` 里写成工作区成员（`members = [ ".", ".mooncakes/asdshuaishuai/a3dfm" ]`）才会构建成产物；不写 `moon.work` 什么也不出，把引擎链接进自己的模块也不行（wasm-gc 上导出被裁掉，wasm 上依赖包的链接选项到不了最终的模块，内存从 1 页起）。写错的原因是我之前的核对把包解在工作区的另一个成员里，没有照登记表用户的做法走。发布之后用一个干净的工程从登记表取包才查出来。这个提交里更正了《使用说明》1.4、README、《分支与发布》3.6、`AGENTS.md`、引擎发布页的正文，`scripts/check/native.mjs` 改成照消费方的做法核（包放在 `.mooncakes` 下、`moon.work` 写在工程的根上）。
- **版本号与日期**：版本号是用户定的 25（“可以直接发25版本哦”），发布本身在 2026 年 12 月 24 日夜里——分支与标签 22:34 推送，两个发布页 23:0x 发布，包 23:16 推送（都是北京时间）。按“版本号就是发布的日子”读，这个号比日期早了一天；标签与发布页已经出去，不改，记在这里。
- **发布页的正文精简（2026-12-25）**：两个发布页去掉“发布之后读回的”、草稿与核对的过程、CI 的运行号与内部的原话，只留是什么、变了什么、发布物与接入、已知问题、许可。这些读数的全文在本节；《分支与发布》3.3 第 10、11 步照此改。
