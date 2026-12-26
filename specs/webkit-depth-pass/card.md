# 纯深度通道不写颜色槽，WebKit 上的 WebGPU 后端才交得出一帧

- 规范卡：webkit-depth-pass，版本 1
- 状态：关闭
- 日期：2026-12-25
- 目标：WebKit（Safari 27.4）上 WebGPU 后端交得出帧——16 章在 WebGPU 与 WebGL2 两个后端上都没有校验错误，画面非空。
- 方向：服从 `AGENTS.md` 的“WebGPU 优先，WebGL2 是真正的回退”与“一个后端的改动就是两个后端的改动”；服从《引擎参考》的“守住每台设备的保证”（`docs/engine/rendering.md`）；服从《引擎设计》2026-12-16 留下的未覆盖项——“一台 Safari 设备上的回执才算数”。改的是通道描述的写法本身：纯深度通道没有颜色附件，就写一个都没有，不写一个空槽。不做的事：不改 WGSL 与 GLSL，不改管线状态，不改通道的顺序与每个通道画的内容，不动渲染计划与三份摘要，不按适配器名分支，不把 WebKit 探测成回退的条件。
- 层级：引擎机制（`packages/runtime/renderer/webgpu.mbt` 的 `render_webgpu_lamp_shadow`、`render_webgpu_shadow`，`webgpu_post.mbt` 的 `render_webgpu_back_depth`、`render_webgpu_depth`）；一条守卫（`tests/portability.test.mjs`）
- 不变量：渲染计划与三份摘要不变；Chromium 上两个后端的每一帧逐字节不变（`compare` 的读数、像素摘要与 GL 错误读数不变）；WebGL2 后端一行不动；两个 wasm 构建的选择不变；`npm test` 原有的每一条读数不变，另加一条守卫（`tests/portability.test.mjs`：WebGPU 后端的每一份 `colorAttachments` 不列空槽；Node 560 → 561）。
- 判据表：登记表里四条基准线的 60 条判据（TM / PH / MO / CC）没有一条是关于渲染通道的描述的，所以这张表里是本卡自己的三条。WK-1 与 WK-2 的测量命令是本机为 WebKit 搭的诊断台（`tmp/safari/`，Safari 里常驻的驱动页向本机服务器取任务、回传读数；`gpu.mjs` 只会 DevTools 协议，Safari 上没有）。
  | 编号 | 陈述 | 测量命令 | 容差 | 基线值 | 目标值 | 状态 |
  | --- | --- | --- | --- | --- | --- | --- |
  | WK-1 | WebKit 上 WebGPU 后端交出一帧：没有校验错误，画面非空 | Safari 诊断台，studio 一帧：逐调用校验作用域 + `uncapturederror` + 离屏读回 | 0 个错误；亮像素 > 0 | 先红：`setPipeline: color and depth targets from pass do not match pipeline - No fragment shader but render pass has color attachments`，`submit` 报 `Validation failure.`；704880 个像素全是 0 | 过 | 过 |
  | WK-2 | 16 章在 WebKit 的 WebGPU 与 WebGL2 两个后端上都没有校验错误、画面非空 | Safari 诊断台，逐章、逐后端 | 每章每后端 0 个错误；亮像素 > 0 | studio 在 WebGL2 上过（GL 错误 0，亮像素 536557）；在 WebGPU 上先红（同 WK-1）；其余 15 章未测 | 过 | 过 |
  | WK-3 | Chromium 上 `compare` 与 `physics` 的读数不变，`npm test` 全绿 | `node scripts/check/gpu.mjs compare`、`node scripts/check/gpu.mjs physics`（软件浏览器）；`npm test` | 与改动前相同 | 过（原有） | 软件浏览器（Chromium 154）：改动前后两份 `compare` 整份输出逐行相同（16 章在容差内，两个后端的摘要逐章相同，重复画与倒序画 64/64），`physics` 190 条全过。`npm test`：fmt 过，MoonBit 282/282、33/33、8/8，0 警告，Node 561 项里 558 过（两个引擎构建各一遍）；不过的三项不出自这一卡——#152、#153 出自这台 Mac 上的两套工具链——许可检查读的是默认那套（0.10.20 线）的核心库，构建用的是 rc3（没改动的基线检出上同样红；默认工具链升到 rc3、检查改读构建用的那套之后过，`NOTICE` 一字未动），#289 是工作区里还没被跟踪的 `plugin/lib/exit.mjs`。2026-12-26 复测全绿：fmt 过，MoonBit 282/282、33/33、8/8，0 警告，Node 566 项全过（59 个文件，两个引擎构建各一遍） | 过 |
- 穿模：不涉及——只改通道描述里颜色附件列表的写法；通道画的内容、深度测试与深度写入都不变，不带来任何表面，也不动任何位置。
- 基线记录：2026-12-25，本机（Apple M4，macOS 27.4，Safari 27.4 / WebKit 22626.2.3.11.1）。引擎能在 Safari 上启动：WasmGC 构建通过 `WebAssembly.validate`，页面没有回落警告；14 个 WGSL 模块在 Safari 的设备上全部编译有效；页面报 `WebGPU · GPU 优先`、适配器 `apple`，没有异常。WebGPU 一帧里两个阴影通道带着 `colorAttachments: [null]` 与只有顶点阶段的 `shadowMain` 管线，在 `finish` 处报上面那条校验错误，`submit` 随之作废，画布 1068×660 的 704880 个像素全是 0。同一章在 Safari 的 WebGL2 后端上 GL 错误为 0，704880 个像素里 536557 个有内容。页面启动时 `navigator.gpu` 存在就选 WebGPU，所以 Safari 上的展厅是黑的。
- 预算：轮数上限 12
- 待定事项：WebGPU 的提交若在校验上作废，页面没有任何提示——要不要给页面加一道自检，用户 2026-12-26 定了试，做在 `first-frame-fallback` 卡里；这张卡不做。iOS 27.2 的模拟器（iPhone 17，Safari 27.2，2026-12-26）上 `navigator.gpu` 在而 `requestAdapter()` 是空，这一条在模拟器上读不到：页面走 WebGL2 回退，16 章都有画面、页面错误 0；iOS 真机没有读。

## 轮次表

| 轮次 | 层级 | 判据 | 之前 | 之后 | 改了什么 | 门禁 | 结论 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | R1 |  | Safari 27.4（WebKit）上 WebGPU 后端一帧也交不出：主光阴影与补光阴影两个通道带着 colorAttachments: [null]，WebKit 拒绝只有顶点阶段的管线，submit 作废，studio 一帧 704880 个像素全是 0；16 章全黑，控制台没有一行报错 | 四个纯深度通道写成 colorAttachments: []。Safari 27.4 上 933 个调用 0 个无效，studio 离屏一帧 704880 个像素里 536585 个有内容；16 章在 WebGPU 与 WebGL2 两个后端上页面错误 0、未捕获的 WebGPU 错误 0，两个后端的亮像素数逐章相差不到 0.04%。Chromium 软件环境改动前后两份 compare 整份输出逐行相同（重复与倒序 64/64），physics 190 条全过；npm test：MoonBit 282/282、33/33、8/8，Node 561 里 558 过，不过的三项不出自这一卡（WK-3） | packages/runtime/renderer/webgpu.mbt 新增 depth_only_descriptor，render_webgpu_lamp_shadow、render_webgpu_shadow 与 webgpu_post.mbt 的 render_webgpu_back_depth、render_webgpu_depth 改用它；tests/portability.test.mjs 加一条守卫；docs/engine/rendering.md 加一条规则；《引擎设计》20.1 与 20.2、《使用说明》§9、《V2.2 开发计划》记读数；AGENTS.md 与《使用说明》的 Node 读数 560 → 561 | 回执 tmp/receipt.json；1 条需浏览器，未判 · 2026-12-25T13:40:13.205Z | 过 |
> 第 1 轮 · 方向闸：一般概念：纯深度通道没有颜色附件，就不写颜色槽——这是通道描述的写法本身，不是为某一章、某一个浏览器的适配。过准绳：守住每台设备的保证，WebGPU 优先而 WebGL2 是真正的回退；冻住的是 WGSL 与 GLSL、管线状态、通道的顺序与每个通道画的内容、三份摘要。默认逐字节相同：Chromium 上颜色附件从一个空槽变成没有槽，通道画的内容不变，两个后端的每一帧字节不变。
> 关闭（2026-12-25）：四个纯深度通道不写颜色槽，Safari 27.4 的 WebGPU 后端交得出帧：16 章在两个后端上页面错误 0、未捕获的 WebGPU 错误 0，每章有画面；Chromium 软件环境改动前后 compare 逐行相同、physics 190 条全过；npm test 2026-12-26 复测全绿（Node 566 项）。更早的 Safari、iOS 真机与手机 WebView 没有读（iOS 27.2 的模拟器给不出 WebGPU 适配器，读到的是 WebGL2 回退），Safari 上每条管线的编译代价没有量。
> 补记（2026-12-26）：Safari 27.4 上每章首帧的代价量过——切章之间让出事件循环时，切章到 GPU 画完最长 146 ms（世界树），雨夜 123 ms；着色器模块与管线的创建调用合计不到 1 ms。同一块卡上另读到：设备头一回用一套管线画的头一两帧每次不同，之后的帧逐位可复现，与 Chrome 上是同一类现象。读数在《引擎设计》§20.1 的“页面自检”一条的补记。
