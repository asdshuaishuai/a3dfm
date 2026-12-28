# 组数少的管线画之前，通道里多出的组号设回空绑定组：旧的 Dawn 也交得出这一帧

- 规范卡：sky-bg-bind-groups，版本 1
- 状态：关闭
- 日期：2026-12-29
- 目标：Chrome 131 一类旧的 Dawn 上（它把管线布局之外的组号也拿来校验），开着天光背景的章的 WebGPU 帧交得出来——`compare` 里这五章 WebGPU 报错 0、两个后端一致。
- 方向：服从 `AGENTS.md` 的“WebGPU 优先，WebGL2 是真正的回退”“一个后端的改动就是两个后端的改动”；服从《引擎参考》的“守住每台设备的保证”（`docs/engine/rendering.md`）；服从《引擎设计》§20.2 留下的未覆盖项——“Chrome 131 上开着天光背景的五章，WebGPU 的帧被判无效”。改的是通道的写法本身：一次绘制没有用到的组号，不带着别的布局留在通道里——画天光背景之前，把它没有声明的组号设回空布局的绑定组；时空结构的那一次绘制把它声明了的空组也设上。不做的事：不改 WGSL 与 GLSL，不改管线状态与管线布局，不改通道的顺序与每个通道画的内容，不动渲染计划与三份摘要，不按适配器名或浏览器名分支，不把旧 Dawn 探测成回退的条件。
- 层级：引擎机制（`packages/runtime/renderer/webgpu_post.mbt`：后处理的记录多一个空布局的绑定组，`render_webgpu_sky_bg` 与时空结构的那一次绘制各在画之前设组）；一条守卫（`tests/portability.test.mjs`）
- 不变量：渲染计划与三份摘要不变；Chromium 158、SwiftShader 与 Safari 上两个后端的每一帧逐字节不变（`compare` 的读数、像素摘要与 GL 错误读数不变）；WebGL2 后端一行不动；两个 wasm 构建的选择不变；`npm test` 原有的每一条读数不变，另加一条守卫（Node 567 → 568）。
- 判据表：登记表里四条基准线的 60 条判据（TM / PH / MO / CC）没有一条是关于渲染通道的写法的，所以这张表里是本卡自己的三条。
  | 编号 | 陈述 | 测量命令 | 容差 | 基线值 | 目标值 | 状态 |
  | --- | --- | --- | --- | --- | --- | --- | --- |
  | SB-1 | 旧的 Dawn（Chrome 131）上开着天光背景的章，WebGPU 后端交出一帧：没有校验错误，两个后端一致 | `CDP_URL=<Chrome 131 的 DevTools 端口> node scripts/check/gpu.mjs compare`（Intel UHD 730，真机） | 每章 WebGPU 报错 0；十六章一致；退出码 0 | 先红（2026-12-28，Chrome 131.0.6778.33，Intel UHD 730）：`blackhole`、`city`、`yggdrasil`、`rain`、`flange` 五章各 4 个 WebGPU 校验错误——“Bind group layout of pipeline layout does not match layout of bind group set at group index 1 — While encoding [RenderPassEncoder].Draw(3, 1, 0, 0)”、 “[Invalid CommandBuffer]”——五章 MISMATCH，退出码 1；页面加载 `alpha.26.12.25` 发布的 `runtime.js` 时同样 | 过 |
  | SB-2 | 新一些的 Chromium 上读数不变：`compare` 与 `physics` 的读数与改前相同 | `node scripts/check/gpu.mjs compare`、`physics`（HeadlessShell 158，Intel UHD 730）；`npm test` | 与改动前相同 | 过（原有，2026-12-28：HeadlessShell 158 上 `compare` 十六章一致、重复与次序 64/64、WebGPU 报错 0，带不带 `--judge-repeat` 都是退出码 0） | 与改动前相同 |
  | SB-3 | 守卫：天光背景与时空结构的两次绘制之前，通道里的组号与各自的管线布局对得上（源码里读） | `node --test tests/portability.test.mjs` | 那一条过 | 先红（没有这条守卫） | 过 |
- 穿模：不涉及——只改一次绘制之前通道里留着哪些绑定组；通道画的内容、深度测试与深度写入都不变，不带来任何表面，也不动任何位置。
- 基线记录：2026-12-28，本机（Intel UHD 730；Playwright 的 Chromium 131.0.6778.33，Dawn 13.1；HeadlessShell 158.0.8127.88；私有端口上的开发服与浏览器）。Chrome 131：`compare` 的五章如 SB-1 所记，其余十一章一致；HeadlessShell 158：`compare` 十六章一致、重复与次序 64/64、WebGPU 报错 0。成因的读法记在《引擎设计》§20.2 的“Chrome 131 上开着天光背景的五章”一条：校验在命令缓冲 `finish()` 时报；被拒的命令缓冲装的是不透明通道，通道里天光背景的绘制（`skyBgMain`，管线布局只有第 0 组）之前的几何绘制把第 1 组（光域坡表）设在了通道里。2026-12-29 从引擎外面试过修法（同一个替身，在画天光背景之前把第 1 组设回空布局的绑定组）：`blackhole` 一帧从 2 个校验错误到 0 个。
- 预算：轮数上限 12
- 待定事项：Dawn 从哪一版起不校验管线布局之外的组号没有读；SwiftShader 上同一版 Chrome 报不报没有读（软件浏览器上 `compare` 十六章过、报错 0）。别的通道里有没有同一种写法（组数少的管线画在组数多的管线之后、又不把自己声明的组都设上）只查了不透明通道里的这两处。

## 轮次表

| 轮次 | 层级 | 判据 | 之前 | 之后 | 改了什么 | 门禁 | 结论 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | R1 |  | Chrome 131（Intel UHD 730）上 compare：blackhole、city、yggdrasil、rain、flange 五章各 4 个 WebGPU 校验错误，五章 MISMATCH，退出码 1 | Chrome 131 上 compare 十六章一致、WebGPU 报错 0、退出码 0；HeadlessShell 158 上 compare 十六章一致、重复与次序 64/64，十六章的像素摘要与改前逐个相同，physics 254 条全过；回执 15 过 0 不过；守卫在旧的两次绘制上先红 | 后处理的记录多一个空布局的绑定组；天光背景画之前 clear_groups_past 把它没有声明的第 1、2 组设回这个空绑定组；时空结构的那次绘制把自己布局里的空组（第 1 组）设上；tests/portability.test.mjs 多一条守卫 | 回执 tmp/receipt/sky-bg-bind-groups.json；3 条需浏览器，未判 · 2026-12-28T16:21:07.169Z | 过 |
> 第 1 轮 · 方向闸：一般概念：一次绘制不带着它没有声明的组号——画之前把通道里多出的组设回空布局的绑定组、把它声明的空组设上，不是为某一章、某一个浏览器做的适配；过准绳：守住每台设备的保证，WebGPU 优先而 WebGL2 是真正的回退，一个后端的改动就是两个后端的改动（WebGL2 没有组号留在通道里这回事，一行不动）；冻住的是 WGSL 与 GLSL、管线状态与管线布局、通道的顺序与每个通道画的内容、三份摘要；默认逐字节相同：新一些的 Dawn 不看管线布局之外的组号，设回空绑定组不改变任何一次绘制
> 关闭（2026-12-29）：组数比颜色管线少的管线画之前，通道里多出的组号设回空布局的绑定组：天光背景清第 1、2 组，时空结构设上自己布局里的空组。旧的 Dawn（Chrome 131，Intel UHD 730）上开着天光背景的五章 WebGPU 帧交得出来了——compare 十六章一致、WebGPU 报错 0；HeadlessShell 158 上 compare 的读数与像素摘要和改前逐个相同，physics 254 条全过；回执 15 过 0 不过；守卫一条。Dawn 从哪一版起不校验管线布局之外的组号、SwiftShader 上同一版 Chrome 报不报，没有读。
