# 发布记录

> **只追加。** 每一次发布一节：定下的事、做法上改了什么、标签落在哪个提交、门禁与读数、每个文件的 SHA-256、发布之后联网核对到的结果。怎么发是规范，在《分支与发布》（[`branches-and-releases.md`](branches-and-releases.md)）；这里只记发了什么、量到了什么。
>
> 这里的记录原先夹在 V2.1 开发计划的 §11.5 与 §11.6 里。发布是只追加的记录，不该跟着一份已经闭合的计划走，2026-12-23 文档归档时挪到这里；那两节只留一行指向这里。`main` 的合入、`tmp/` 的清空这类随发布发生的事，记在当次发布那一节的末尾。

| 发布 | 日期 | 标签 | 提交 | 归档分支 | 一句话 |
| --- | --- | --- | --- | --- | --- |
| `alpha-0.1` | 2026-12-21 | `alpha-0.1`，补的 `alpha-0.1-dist` | `ce5a342`（`alpha-0.1`）、`4c92dd6`（`alpha-0.1-dist`） | 没有（早于这套做法，标签就是记录） | 第一个预发布；agent 套件当时是自带引擎的包 |
| `alpha-2026.12.23` | 2026-12-23 | `alpha-2026.12.23-engine`、`alpha-2026.12.23-plugin` | `fd4138f` | `archive/alpha-2026-12-23` | 从这次起按日期命名、一次两个标签；里程碑，`main` 随之合入并部署展厅 |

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
