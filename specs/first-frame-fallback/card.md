# 页面自检：WebGPU 交不出头几帧时退到 WebGL2，状态栏写明原因

- 规范卡：first-frame-fallback，版本 1
- 状态：关闭
- 日期：2026-12-26
- 目标：WebGPU 渲染器交不出它的头几帧时（提交被设备拒绝），展厅页面自己退到 WebGL2，画布上有画面，状态栏写明原因；拿不到 WebGPU 适配器而走 WebGL2 时，状态栏同样写明原因。
- 方向：服从 `AGENTS.md` 的“WebGPU 优先，WebGL2 是真正的回退”“引擎代码只用 MoonBit，浏览器接口只经 FFI”；服从《引擎设计》2026-12-25 留下的未覆盖项——“WebGPU 的提交在校验上作废时页面没有提示”（用户 2026-12-26 定了试）。改的是页面层对自己后端的判断：一个渲染器交不交得出帧，看设备的回答——作用域里的校验错误、设备自己报的错、设备丢失、没有适配器——不看适配器名，不看浏览器名，不做特性探测。不做的事：`packages/` 一行不动（内核、桥、两个渲染器），不改 WGSL 与 GLSL，不改渲染计划与三份摘要，不改默认走的后端（WebGPU 交得出帧时页面照旧在 WebGPU 上，画面逐字节不变），不给引擎加命令或接口。
- 层级：页面层（`demo/src/app_guard.mbt` 新增；`demo/src/app.mbt` 的 `render_frame`、`finish_setup`、`scene_load`、`start_agent_field_app` 各一处，状态多四个字段；`demo/src/using.mbt` 多一个 FFI 名）；一条检查（`scripts/check/gpu.mjs` 的 `fallback`）
- 不变量：两个后端的每一帧逐字节不变（`compare` 的读数不变）；三个哈希不变；`npm test` 原有的每一条读数不变；WebGPU 交得出帧时页面状态栏的文字与原来相同；设备丢失后的恢复路径不变。
- 判据表：登记表里四条基准线的 60 条判据（TM / PH / MO / CC）没有一条是关于页面选哪个后端的，所以这张表里是本卡自己的两条。FF-1 的测量命令给页面注入故障：页面自己的脚本运行之前，先让页面结束时交出的每个命令缓冲都带着一个设备必定拒绝的通道，于是那一帧的每次提交都被拒绝、画布上什么也没有——与 Safari 27.4 上改之前的情形同一种。
  | 编号 | 陈述 | 测量命令 | 容差 | 基线值 | 目标值 | 状态 |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | FF-1 | WebGPU 的提交被设备拒绝时，页面退到 WebGL2：渲染器是 WebGL2，拒绝还在时画布就有画面，状态栏写明原因 | `node scripts/check/gpu.mjs fallback`（两个读数：换到另一章之后、页面起步的第一帧起） | 两个读数都成立 | 先红（Apple M4，macOS 27.4，Chrome 154，Metal）：两个读数都停在 WebGPU——渲染器仍是 `webgpu`，拒绝期间画布 0 / 368640 个像素有内容，状态栏“WebGPU · GPU 优先”与“webgpu · 768×480 · apple · metal-3”没有任何说明 | 过 | 过（2026-12-26，同一台：两个读数都成立——渲染器 `webgl2`，拒绝还在时画布 276746 / 368640 个像素有内容，状态栏“ · WebGPU fallback: 第一帧没有交出来，设备拒绝了它：…”；SwiftShader 上未测，退出码 2，那上面交不出 WebGPU 的帧） |
  | FF-2 | WebGPU 交得出帧时一切照旧：`compare` 与 `physics` 的读数不变，`npm test` 全绿 | `node scripts/check/gpu.mjs compare`、`physics`（软件浏览器与真机）；`npm test` | 与改动前相同 | 过（原有） | 过 | 过（2026-12-26）：软件环境（Chromium 154）的 `compare` 整份输出与改前逐行相同（十六章在容差内，重复画与倒序画 64/64），`physics` 190 条全过；真机（Apple M4，Metal）`physics` 190 条全过，`compare` 十六章里十四章的像素摘要与改前逐字相同，世界树与雨夜两章的第二帧摘要也与改前相同（`35c92e54dad49aae`、`f39f56368851b0a6`），差别只在它们切章后的第一帧（webgpu 360 个与 37 个像素，webgl2 0 个）——`webkit-depth-pass` 之后记下的 Metal 现象，重复画 62/64；正常路径起步与四次切章都停在 WebGPU。`npm test`：fmt 过，MoonBit 282/282、33/33、8/8，0 警告，Node 566 项全过（59 个文件，两个引擎构建各一遍） |
- 穿模：不涉及——改的是页面把算好的帧交给哪一个渲染器，不带来任何表面，也不动任何位置。
- 基线记录：2026-12-26，本机（Apple M4，macOS 27.4，Chrome 154.0.8037.58，Metal），改动前的构建。`gpu.mjs fallback`：换章之后与页面起步两个读数都不过——页面停在“WebGPU · GPU 优先”，渲染器仍是 `webgpu`，WebGPU 被拒绝期间画布 0 / 368640 个像素有内容，状态栏没有任何说明；撤掉拒绝之后画面恢复（276 693 / 280 536 个像素）。Safari 27.4 上同一种情形记在 `webkit-depth-pass` 卡的基线里：16 章全黑，控制台没有一行报错。拿不到适配器的情形（iOS 27.2 的模拟器，Safari 27.2）：页面在 WebGL2 上，状态栏只有“WebGL2 · GPU 降级”，没有说为什么。
- 预算：轮数上限 12
- 待定事项：Safari 上只读过一台，更早的 Safari 与 iOS 真机没有读；这张卡的检查在 Safari 诊断台上的两个读数 2026-12-26 屏幕解锁后取到，都过（《引擎设计》§20.1 的“页面自检”一条的补记）；iOS 27.2 的模拟器上 `navigator.gpu` 在而 `requestAdapter()` 是空，WebGPU 在那里读不到。

## 轮次表

| 轮次 | 层级 | 判据 | 之前 | 之后 | 改了什么 | 门禁 | 结论 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | R1 |  | fallback 两个读数都红：页面停在“WebGPU · GPU 优先”，渲染器仍是 webgpu，拒绝期间画布 0 / 368640 个像素有内容，状态栏没有任何说明；拿不到适配器时状态栏也不说为什么 | fallback 2/2：渲染器 webgl2，拒绝期间画布 276746 / 368640 个像素有内容，状态栏写明“第一帧没有交出来，设备拒绝了它：…”；正常路径起步与四次切章都停在 WebGPU；软件环境 compare 与改前逐行相同（64/64）、physics 190 条全过；真机 physics 190 条全过，compare 十四章摘要相同、世界树与雨夜的第二帧相同（Metal 现象，62/64）；iOS 27.2 模拟器（Safari 27.2）上 requestAdapter() 是空，页面走 WebGL2 并写明“没有可用的 WebGPU 适配器”，16 章都有画面、页面错误 0；npm test 全绿（Node 566 项） | demo/src/app_guard.mbt 新增（头三帧包在校验作用域里，uncapturederror 计数，退到 WebGL2 并重画）；demo/src/app.mbt 的 render_frame、finish_setup、scene_load、start_agent_field_app 各一处与状态四个字段；demo/src/using.mbt 多一个 FFI 名；scripts/check/gpu.mjs 加 fallback；《使用说明》第 6、8、9 节；《引擎参考》渲染一篇；《引擎设计》20.1 与 20.2；packages/ 未动 | 回执 tmp/receipt.json；3 条需浏览器，未判 · 2026-12-25T17:10:38.486Z | 过 |
> 第 1 轮 · 方向闸：一般概念：一个渲染器交不交得出帧，由设备的回答判定——作用域里的校验错误、设备自己报的错、设备丢失——不是为某一章、某一个浏览器做的适配，页面层判断自己的后端。过准绳：WebGPU 优先而 WebGL2 是真正的回退，引擎代码只用 MoonBit、浏览器接口只经 FFI；冻住的是 packages/ 的每一行、WGSL 与 GLSL、渲染计划与三份摘要、默认走的后端。默认逐字节相同：WebGPU 交得出帧时画面与状态栏不变，作用域只改变校验错误的去处，不改变任何一次绘制。
> 关闭（2026-12-26）：展厅页在 WebGPU 交不出头几帧时自己退到 WebGL2，状态栏写明原因；拿不到适配器而走 WebGL2 时同样写明。真机（Apple M4，Metal）上 fallback 2/2，正常路径不变；软件环境 compare 与改前逐行相同、physics 190 条全过；真机 physics 190 条全过；npm test 全绿（Node 566 项）；iOS 27.2 模拟器（Safari 27.2）上读到 WebGL2 回退 16 章有画面、页面错误 0。Safari 上这一项的读数、更早的 Safari 与 iOS 真机没有读——前者等屏幕解锁，后者要真机。
> 补记（2026-12-26）：屏幕解锁后 Safari 27.4 上这一项的两个读数都过——换章之后与页面起步都退到 WebGL2、画布有内容、状态栏写明原因；16 章在两个后端上再读一遍与改前相同。读数在《引擎设计》§20.1 的“页面自检”一条的补记；更早的 Safari 与 iOS 真机仍没有读。
