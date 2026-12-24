# bundle 由世界与安装两份摘要判定，不再绑定烤制时的帧大小

- 规范卡：bundle-frame，版本 1
- 状态：关闭
- 日期：2026-12-24
- 目标：帧大小不是 768×480 的引擎，也能把 `npm run bake` 写出的 bundle 导入成场景——导入后 `stateHashHex` 与 `installHashHex` 是建模时的那两个，计划按导入方自己的帧大小排出。
- 方向：服从权威文档的“只有一个权威状态，在 `engine.wasm` 里”与 `AGENTS.md` 对 bundle 的证明（“从存储里读回的场景就是建模时的那个”）；服从《哈希规范》第 111 行已经写明的事实——计划摘要经由画幅。读回时判定一个 bundle 的是世界与安装两份摘要（它们才是场景的内容）；计划摘要随 bundle 留作烤制方的记录，不再要求它重现，因为计划是帧的，而导入方的帧是导入方自己的。不做的事：不改 bundle 的格式（`BUNDLE_VERSION` 仍是 1，16 章烤出的字节与摘要不变），不改三份摘要的定义，不动 `canonical_digest`，不动页面层与渲染路径。
- 层级：引擎机制（`packages/wasm/bundle.mbt` 的 `bundle_commit`）
- 不变量：三份摘要的定义不变；默认帧（768×480）下导入的读数逐项不变（`tests/bundle.test.mjs` 原有三条：状态哈希、安装哈希、三份摘要、各 tick 的计划哈希、再写出的字节）；16 章烤出的 bundle 字节不变（`demo/web/bundles/index.txt` 的摘要与大小）；没有渲染路径的改动，像素不变；世界摘要或安装摘要重现不了的 bundle 仍然被拒、场景原样不动。
- 判据表：登记表里四条基准线的 60 条判据（TM / PH / MO / CC，回执跑了能跑的 15 条，全部成立）没有一条是关于传输的，所以这张表里是本卡自己的三条，测量命令都是 Node 测试，不需要浏览器。
  | 编号 | 陈述 | 测量命令 | 容差 | 基线值 | 目标值 | 状态 |
  | --- | --- | --- | --- | --- | --- | --- |
  | BF-1 | 帧大小不是烤制时那一个的引擎，把 bundle 导入成同一个场景（状态哈希、安装哈希相同，计划按自己的帧排出） | `node --test tests/bundle.test.mjs` | 0 处不同 | 先红：`bundle_commit` 答 −1，页面退回建模 | 过 | 过 |
  | BF-2 | 世界摘要或安装摘要重现不了的 bundle，在任何一个帧大小下都被拒，场景原样不动 | `node --test tests/bundle.test.mjs` | 0 处不同 | 过（原有） | 过 | 过 |
  | BF-3 | 默认帧下导入后的每一个读数、16 章 bundle 的字节都与改动前相同 | `npm test`；`node scripts/dev/bake.mjs --check` | 逐字节 | 过（原有） | 过 | 过 |
- 穿模：不涉及——只改 `bundle_commit` 核对哪几份摘要，不带来任何表面，也不动任何位置。
- 基线记录：2026-12-24，本机。手工实例化引擎的 wasm（两个浏览器结果相同）：提交前帧是 768×480 时 `bundle_commit` 答 0，帧是 792×488 时答 −1。线上展厅在 Firefox 162.0.2 上 16 章的 bundle 全部被引擎拒收（页面退回建模）；Chromium 158 无头窗口的画布恰好是 768×480，所以读起来一切正常。原因：计划头第 5、6 个字是帧的宽高，计划摘要因而不是场景的内容，而是“场景在某一帧里的计划”。
- 预算：轮数上限 12
- 待定事项：计划摘要要不要跟着 bundle 带上烤制时的帧大小（格式的下一版），由用户定；在那之前，计划摘要是烤制方的记录。

## 轮次表

| 轮次 | 层级 | 判据 | 之前 | 之后 | 改了什么 | 门禁 | 结论 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | R1 |  | 帧 792×488 的引擎导入 physics 的 bundle：bundle_commit 答 −1；新测试对着旧引擎是红的（expected 0, actual -1） | 帧 792×488：答 0；tests/bundle.test.mjs 5/5；bake --check 16 章仍是当前的；Firefox 161 与 162.0.1 的页面报 lastBundle() = {id: solar, code: 0}（改前 {id: '', code: -1}） | packages/wasm/bundle.mbt: bundle_commit 核对世界与安装两份摘要（16 个字），计划摘要随 bundle 留作烤制方的记录；tests/bundle.test.mjs 增两条 | 回执 tmp/receipt.json；3 条需浏览器，未判 · 2026-12-24T13:17:43.946Z | 过 |
> 第 1 轮 · 方向闸：一般概念：bundle 是场景，帧是导入方的，不是为某一章的适配。过准绳：权威状态在 wasm 里，bundle 证明的是场景本身；冻住的是三份摘要的定义、bundle 的格式、默认帧下的一切读数。默认逐字节相同：默认帧下核对的结果与 bundle 的字节都不变。
> 关闭（2026-12-24）：bundle 不再绑定烤制时的帧大小：世界与安装两份摘要判定它，计划摘要是烤制方的记录。待用户定：计划摘要要不要跟着 bundle 带上烤制时的帧大小（格式的下一版）。
> 补记（2026-12-24）：`packages/runtime/bundle.mbt` 的注释随新规则改写。`packages/runtime/authoring/schema.mbt` 里 `importBundle` 的说明与 `llms.txt` **没有**跟着改，留到下一次发布的准备提交里随 `dist/` 一起改：`tests/release-check.test.mjs` 把打包的插件对着已发布的引擎跑 `schema`，要求它与树里的 `llms.txt` 逐字节相同，而 `tests/authoring.test.mjs` 与 `tests/plugin.test.mjs` 又要求 `llms.txt` 是检出里构建出来的引擎印的——两次发布之间，schema 表里的文字只能是已发布引擎的说法（第一次门禁就栽在这一条上）。
