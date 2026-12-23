# vork 源码级设计分析

> **状态（2026-12-23 归档整理时标）：参考资料。** 它不是计划，也不是进度记录：只在要对照 vork 的做法时读。vork 只是哲学参考，不复刻它的协议、Slang 或原生运行时（准绳见权威设计）。它引用的 `reference/vork/` 不更新、不编辑。

- 分析对象：`voyager-so/vork`
- 版本：`0.6.3`
- 源码基线：`e4981c2d23bb4ed36992747f7a5ea807b3820ec3`
- 本地仓库：`/home/superShuai/code/3dEngie/reference/vork`
- 文档状态：已完成；源码引用、章节结构、目标覆盖与阻塞语义审计通过
- 目的：在讨论 MoonBit/Wasm 新引擎之前，先说明 vork 的实现方式、设计哲学、Agent 操作闭环和架构代价

## 阅读指南

- **先看结论**：第 2、3.2、10、19 章。
- **看渲染实现**：第 9、14、17 章。
- **看 Agent 操作闭环**：第 11、13、15、16 章。
- **看安全与平台边界**：第 17、18 章。
- **看 MoonBit/Wasm 选项**：第 19 章；这是讨论稿，不是实现计划。

最重要的三条结论：

1. vork 的 Canvas 是 GPU 场景图，不是浏览器 Canvas2D。
2. vork 的核心不是“画几个三角形”，而是 install-time planning、retained GPU state、typed program ABI 和可验证交付。
3. WebView/MoonBit/Wasm 应迁移这些哲学，但不能照搬原生 Slang、wgpu patch、文件系统和 subprocess 信任模型。

## 1. 范围与证据规则

本文分析三个层次：

1. **公开契约**：README、`docs/help` 和示例声明产品承诺什么。
2. **源码实现**：Rust/Slang 源码中实际如何解析、规划、安装、执行、查询和交付。
3. **架构推断**：从具体机制推导设计哲学、约束和可迁移性；推断会明确标注。

本文不把宣传材料当成实现证据，也不把某个示例的效果当成所有场景的能力保证。所有源码结论都应能追溯到具体文件和行号。

当前不讨论新引擎代码实现。现有 `agentfield` 原型不作为本文的论据。

## 2. 先给结论

vork 不是“一个能画 3D 的 Agent 工具”，而是一个**面向 GPU 程序创作的原生渲染运行时**。它把 Agent 当作场景作者和程序员，而不是把 Agent 当作预定义控件库的操作者。vork 本身不是自治 Agent：CLI 没有内置 agent loop、`inspect` 或 `revise` 命令；视觉检查由外部 Agent/用户完成，结构化检查通过 `ask`/metadata，修订是重新提交整个文档（`crates/vork-cli/src/main.rs:39-172`、`crates/vork-cli/src/session.rs:15-30`）。

它的核心闭环是：

```text
初始化项目
  -> 读取分层帮助
  -> 编写 scene.json / scene.ts / scene.py / Slang
  -> 严格解码与安装
  -> 选择质量 profile
  -> 在 GPU 上规划并执行
  -> 输出像素、通道、元数据与诊断
  -> Agent 查看结果和 ask 查询
  -> 修改场景或程序
  -> 重新安装并渲染
```

公开文档明确说明：Agent 编写完整场景，包括自定义 shader、material、camera 和 physics；默认渲染结合光栅可见性与硬件光线追踪，同时提供 path tracer（`README.md:13-17`、`README.md:233-243`）。

因此，vork 的设计哲学不是“把 Blender 的按钮换成自然语言”，而是：

> 把场景当作可编译、可安装、可保留的程序与数据；Agent 通过编写和观察来迭代，UI 编辑不是必需环节。

这条哲学决定了它对类型系统、帮助系统、资源生命周期、质量分层、输出事务和失败语义的投入。

## 3. 公开契约：产品明确承诺了什么

| 维度 | vork 的承诺 | 证据 |
|---|---|---|
| Agent 作者模型 | Agent 写完整场景，也可写自己的 GPU 程序 | `README.md:13-17`、`README.md:40-48` |
| 无编辑器闭环 | 写场景、渲染、看图、改代码 | `README.md:36-42` |
| 场景格式 | 稳定 editor schema，运行时另有严格解码 | `README.md:188-193`、`crates/vork-scene/src/v2/mod.rs:70-100`、`crates/vork-scene/src/v2/mod.rs:170-240` |
| GPU 路径 | Rust + Slang，Vulkan / Metal | `README.md:29`、`README.md:40` |
| 默认光照 | 光栅可见性 + 硬件 ray-traced lighting | `README.md:233-236` |
| 完整传输 | 另有 path tracer | `README.md:235-236` |
| 质量分层 | previs / draft / final / path 与场景内容分离 | `README.md:220-228`、`docs/help/profiles.md:1-8` |
| 程序扩展点 | camera ray、material response、light propagation、film response | `README.md:240-243`、`docs/help/programs.md:9-28` |
| GPU 计算 | 通过 Slang compute 和显式 buffer ABI 实现模拟 | `docs/help/programs.md:73-89` |
| Agent 查询 | `ask` 可查询 transform、bounds、screen、buffer、image、audio 等 | `docs/help/ask.md:1-18` |
| 输出 | PNG、EXR、MP4、MOV、AOV、sidecar、timings | `docs/help/outputs.md:1-40` |
| 保留会话 | SDK Session 保留 GPU、pipeline 和 scene，支持 revision/reuse | `docs/help/render.md:28-40`、`docs/help/sdk.md:31-45` |
| 失败语义 | usage / invalid scene / device / filesystem 分错误码 | `docs/help/errors.md:1-9` |
| 确定性边界 | 相同输入、帧、设置和后端可重复；跨 GPU/驱动不保证逐位一致 | `docs/help/profiles.md:36-40` |
| CPU 模式 | 不是默认路径；Linux CPU Vulkan 需 ray query 和 storage buffer arrays | `docs/help/limits.md:73-85` |

官方 Agent skill 进一步把工作流固化为操作纪律：先读参考，再编辑；先 check/廉价 still，修最明显的问题；动画先看 contact sheet；根据实测时间做预算；要求 exit zero、新鲜 metadata，读取并报告所有 warning；没有实际检查就不能宣称质量（`skills/vork/SKILL.md:8-22`）。因此 vork 的“Agent 专属”不只体现在 API 形状上，也体现在反馈与验收协议上。

### 3.1 Scene schema 的契约设计

`packages/ts/scene.schema.json` 是 draft 2020-12 schema，根节点设置 `additionalProperties: false`，并固定 `version` 为 `2`、要求 `version` 与 `nodes`（`packages/ts/scene.schema.json:5660-5663`、`packages/ts/scene.schema.json:5818-5833`）。这表示未知根字段不是“忽略并继续”，而是编辑期契约错误。

schema 还明确声明 `$schema` 只是编辑器元数据，renderer 永远不会 fetch 它（`packages/ts/scene.schema.json:5664-5671`）。这是一条重要的能力边界：场景文档不能通过 `$schema` 触发渲染器网络访问。

场景顶部不是单一节点树，而是多个命名资源表与有序执行结构的组合：`animation`、`buffers`、`composition`、`geometry`、`geometry_stages`、`images`、`materials`、`nodes`、`programs`、`propagation`、`render`、`simulation`、`version`（`packages/ts/scene.schema.json:5673-5826`）。其中 `geometry_stages` 默认顺序为 `deform -> compute -> displace`（`packages/ts/scene.schema.json:5717-5730`），`simulation` 被定义为独立于输出 FPS 的 fixed-clock retained compute state（`packages/ts/scene.schema.json:5804-5816`）。

schema 的 `x-standards` 还显式绑定 glTF、OpenPBR、Blender 语义、OpenCV camera JSON 和 AgX（`packages/ts/scene.schema.json:5834-5846`）。这说明 vork 的“稳定场景格式”不是自定义字段堆叠，而是把行业标准作为语义锚点，再在固定版本内扩展程序与渲染能力。

### 3.2 重要澄清：vork 的 Canvas 不是浏览器 Canvas2D

源码明确显示，vork 的 2D canvas 是 **GPU 场景图与渲染路径**：group、text、path 按树顺序绘制，每帧由 Moda 2D engine 规划并绘制到 4× MSAA target；文本由 Moda text engine 布局，向量路径覆盖大部分文本，只有复杂脚本等 declined 情况才使用 cosmic-text 栅格降级（`crates/vork-render/src/canvas.rs:1-12`）。

2D canvas 与 3D world 可以互相嵌套，图片以 GPU texture  crossing，源码明确说明两侧像素都不经过 CPU（`crates/vork-render/src/canvas_world.rs:1-17`）。world 放入 canvas 时，3D renderer 的输出作为 `Rgba16Float` texture 注册给 Moda pixel pool；反向放入 world 时，canvas 图片写入 scene-linear texture 供材质采样（`crates/vork-render/src/canvas_world.rs:132-179`）。

这条交叉路径还揭示了两个细节：

- vork 的主程序语言是 Slang，但内部基础设施 pass 也直接使用 WGSL，例如 canvas/world picture crossing shader（`crates/vork-render/src/canvas_world.rs:37-64`、`crates/vork-render/src/canvas_world.rs:81-108`）。
- 2D 不是“低优先级备用渲染器”，而是与 3D world 同级、可组合、可动画、可输出到同一交付链的 scene composition 空间。

因此，把新引擎直接做成 Canvas2D 三角形填充，并没有实现 vork 的核心思想；它只实现了最表层的像素输出。这个判断现在有源码证据，而不是抽象偏好。

## 4. 从公开机制读出的设计哲学

以下是从文档机制推导的架构判断；第 9–18 章已用源码实现交叉验证这些判断。

### 4.1 Agent 是作者，不是控件调用者

vork 把场景数据、GPU 程序和渲染设置都交给 Agent 编写。帮助系统不是简单命令列表，而是场景概念的入口；复杂能力按主题展开（`README.md:190-193`）。

这与“提供固定高层 API，Agent 只能组合几个对象”的方向相反。它换取表达上限，代价是 Agent 必须理解场景结构、程序 ABI、资源限制和质量语义。

### 4.2 数据与程序都是场景的一部分

普通场景可以只写数据；特殊效果通过 Slang 程序接入。程序hook 覆盖相机光线、材质响应、光传播和 film response（`docs/help/programs.md:11-28`）。

这意味着 vork 不是封闭特效引擎，而是“固定渲染基础设施 + 可编程场景扩展点”。固定部分负责资源、调度和正确性；可编程部分负责创作自由。

### 4.3 质量不是同一个渲染器的几个开关

profile 改变的是传输模型、采样预算、降噪和边界处理。例如 final 的近似 GI 可能遗漏 `camera -> diffuse -> glossy -> light`，更多采样不能恢复未实现的路径（`docs/help/profiles.md:28-31`）。

因此 profile 是**带能力差异的渲染契约**，而不只是速度档位。Agent 必须知道当前预览遗漏了什么，否则会把预览误差误认为场景错误。

### 4.4 安装、渲染和修订是有状态过程

Session 会保留 GPU、pipeline 和 scene；重新打开场景时可能报告 reused、updated、reinstalled 或 recompiled（`docs/help/render.md:28-40`）。

这表明 vork 的内部模型不是“每次从零 draw”，而是：

```text
scene document
  -> validate
  -> install resources/programs
  -> retained revision
  -> render frames
```

无状态 CLI 只是会话模型的一层封装。

### 4.5 像素不是唯一反馈

输出同时包含 meta、camera、timings、warnings、AOV、exposure 和 `ask` 结果。例如 `ask` 可查询 projected bounds 和 inside fraction，而不必让 Agent 只靠截图猜测（`docs/help/ask.md:3-12`）。

这说明 vork 把视觉反馈和结构化反馈设计成同一个 Agent 闭环的两部分。

### 4.6 输出是一次事务，而不是零散写文件

文档明确要求新的 `meta.json` 才能表示完成；旧 completion/camera/timing sidecar 会先失效，写入失败也可能留下部分帧（`docs/help/outputs.md:31-40`）。

这是一种“完成标记最后发布”的交付哲学：调用者不能把文件存在误认为任务成功。

### 4.7 确定性是有边界的

固定 seed 只在相同 evaluated inputs、frame identity、render settings 和 backend 下可重复；重新 authoring pose 或更换 GPU/驱动可能改变数值（`docs/help/profiles.md:36-40`）。

所以 vork 追求的是**受控随机和可解释的重复性**，不是跨平台逐位一致。

### 4.8 限制必须可诊断

设备限制错误应指出失败资源、上限和补救方法；近似效果要产生结构化 warning（`docs/help/limits.md:8`、`docs/help/limits.md:62-71`）。

这把“为什么没达到预期”也纳入 Agent 可见接口，而不是只返回一个失败码。

## 5. 工作区模块地图

`Cargo.toml:1-10` 定义了 Rust 2024 workspace，版本 `0.6.3`，license 为 `LicenseRef-vork-Preview`，成员为 `crates/*`。模块边界已由 manifests 和 provenance 核对；下表是职责概括，而不是仅凭目录名猜测。

| 模块 | 从命名和公开契约推断的职责 |
|---|---|
| `vork-cli` | CLI 命令、参数、退出码、会话封装 |
| `vork-json` | 场景 JSON 解码、错误定位和 schema 相关逻辑 |
| `vork-scene` | 场景中间表示与求值 |
| `vork-inputs` | 输入、动画、资源绑定 |
| `vork-render` | GPU 渲染、pipeline、pass、着色器与资源 |
| `vork-slang` | Slang 编译、程序 ABI、反射和校验 |
| `vork-mesh` | 网格导入、变形和几何处理 |
| `vork-splat` | Gaussian/splat 相关渲染路径 |
| `vork-media` | 图像、视频、音频等媒体输入输出 |
| `vork-encode` | 硬件/软件视频编码 |
| `vork-time` | 时间、帧和求值语义 |
| `vork-audio` | 音频读取、分析或播放支持 |
| `vork-std` | 内置程序、材质和几何库 |
| `moda-engine` | 更底层的 GPU 引擎抽象 |
| `moda-scene` | 场景图或场景求值基础设施 |
| `moda-shaders` | 共享 shader 基础设施 |
| `moda-assets` | 资产与纹理处理 |
| `moda-color` | 色彩空间、显示和变换 |
| `moda-text` / `moda-text-draw` | 文本布局与绘制 |

这张表是导航摘要；真实依赖和调用方向以第 9–18 章的文件与行号证据为准。

## 6. 原生运行时与平台约束

公开文档已经显示 vork 对运行环境有强假设：

- 主路径要求 Apple Silicon Metal 或支持 ray queries 的 NVIDIA/AMD Vulkan；Intel GPU 不在支持列表（`docs/help/limits.md:1-5`）。
- CPU Vulkan 是显式 opt-in，而且仍需 ray query 和 storage buffer arrays（`docs/help/limits.md:73-85`）。
- setup 会预热共享 path engine 和 starter；不同场景 kernel 可能首次使用时编译，耗时可达分钟级（`docs/help/limits.md:49-60`）。
- timings 会记录 Slang front end、code generation、driver pipeline、GPU pass、denoise、encode 等阶段（`docs/help/diagnostics.md:1-10`）。
- workspace 对 wgpu、wgpu-core、wgpu-hal、wgpu-types 使用本地 vendor patch（`Cargo.toml:22-29`）。

这些事实说明 vork 不是“编译一次就能任意部署”的纯数据解释器。它与原生编译器、驱动、pipeline cache 和平台能力深度耦合。

对 WebView/MoonBit/Wasm 方案而言，这不是可以照搬的部分；它反而标出了必须重新设计的边界。

## 7. 当前确认的关键差异

| 维度 | vork | WebView/MoonBit/Wasm 需要回答的问题 |
|---|---|---|
| 作者接口 | 完整场景文档 + Slang 程序 | 是否保留程序编写？若收窄，如何不损失效果上限？ |
| 权威状态 | 场景、render plan 和 retained revision | 权威状态应是文档、意图日志还是保留世界？ |
| GPU 执行 | 原生 Vulkan/Metal + Slang | WebGPU/WGSL 能覆盖哪些效果？哪些必须降级或拒绝？ |
| 着色器扩展 | 作者可写 GPU 程序 | 是否允许作者写 WGSL？如何校验、版本化和限制资源？ |
| 时间与模拟 | 固定 tick、GPU buffers、checkpoint | Wasm 与 GPU 之间如何划分确定性和高性能模拟？ |
| 质量模型 | 不同 profile 可改变传输模型 | WebGPU 实时路径与离线质量路径如何区分？ |
| 输出 | 原生文件、EXR、视频、AOV、sidecar | WebView 内如何交付像素、帧序列和元数据？ |
| 确定性 | 同后端、同输入、同设置 | 是否要求跨浏览器/驱动一致？可承诺到什么层级？ |
| 资源生命周期 | Session 保留 GPU/pipeline/scene | Wasm 实例、WebGPU device 和 retained world 如何共同复位？ |
| 能力边界 | 原生进程拥有较强主机能力 | WebView 宿主如何显式 broker 文件、网络、下载和 GPU？ |

## 8. 源码核对路线图

第 9–18 章依次覆盖以下主链路，并给出 `file:line` 证据：

1. 场景从 JSON/SDK 到 typed Rust representation 的真实解码路径。
2. render command 如何从 scene 生成 render plan，以及哪些工作在 CPU、哪些在 GPU。
3. raster visibility、ray-traced lighting、path transport 的真实 pass 与 shader 关系。
4. Slang 程序如何编译、绑定、反射和限制。
5. retained session 的 install/reuse/reinstall/recompile 判定。
6. `ask` 查询如何从场景或渲染状态求值。
7. 输出事务、completion marker、warning 和 error 的真实实现。
8. setup/cache、设备选择、vendor patch 和平台门控的实现。
9. 能力边界，以及从源码机制归纳出的设计哲学和架构代价。

这些核对已完成；第 19 章只讨论 MoonBit/Wasm 设计选项，不构成实现授权。

## 9. 源码核对：渲染器的真实骨架

### 9.1 Renderer 是设备、编译器和资源生命周期的所有者

`Renderer` 不是每帧创建的对象。它持有 `wgpu::Device`、`Queue`、`AdapterInfo`、pipeline cache、disk cache、pipeline compiler/registry、program pipeline cache、BRDF/LTC 资源、denoiser、residency ledger 和 canvas pipelines（`crates/vork-render/src/lib.rs:354-416`）。

设备能力按场景需求打开：`DeviceNeeds` 区分 hardware ray queries 和 layered captures；保留进程中的设备如果缺少后续场景需要的能力，会被能提供该能力的设备替换，并重新安装场景（`crates/vork-render/src/lib.rs:417-439`、`crates/vork-render/src/shot.rs:380-386`）。

这说明 vork 把“设备选择”和“场景安装”视为耦合但有明确顺序的阶段：先 admission，再启动满足需要的设备，再 install。`Shot::render` 的注释明确要求设备启动完成后才返回错误，避免错误路径提前拆掉 GPU runtime（`crates/vork-render/src/shot.rs:373-386`）。

### 9.2 install 是严格的多阶段 lowering，不是 JSON 反序列化

`Renderer::install_with_options` 会记录场景来源，并在失败时把编译器文件错误映射回 scene program 名称和 authored source location（`crates/vork-render/src/lib.rs:1288-1321`）。

内部安装顺序已由源码确认（`crates/vork-render/src/lib.rs:1322-1436`）：

1. 检查初始时间、设备错误和 render override。
2. `scene.validate()`。
3. 拆出 canvas/world composition parts，安装图片对应的子场景。
4. 准备 splats，并在 delivery 模式执行 mesh stage admission、launch binding normalization、delivery effect admission。
5. 解析 ray provider、indirect、reflection、refraction。
6. 再次执行 renderer validate 和 light visibility validate。
7. fold material inputs。
8. authored curved propagation 或 spectral camera 可把场景提升为 path transport。
9. interactive raster-only session 显式拒绝 path-only 场景。
10. denoiser 不可用时产生结构化 dropped warning 并关闭 denoiser。
11. 在 ray-query shader 编译前检查设备能力。
12. 生成 `EffectPlan`，按需后台预建 pipeline。
13. 构造 `InstalledScene`，保留 shadows，建立 view table 和 render-root subset。

这条链路体现的核心哲学是：**先证明场景能被解释、编译和 admission，再把它变成 retained GPU 资源；失败不能留下半更新的 install。**

### 9.3 InstalledScene 是 retained 执行状态，而不是原始文档

`InstalledScene` 同时持有原始 `Scene` 和大量 lowering 结果：animation plan、scene plan、frame graph、transients、path pipeline、reflection compute、decoupled shading、GI、probes、fibre、geometry pipelines、material table、ray structures、light plan、draw list、display program、readback 选择等（`crates/vork-render/src/install.rs:401-488`）。

这意味着 vork 的权威运行态是：

```text
Scene document
  + validation/admission
  + compiled programs
  + GPU resources and pipelines
  + animation/scene/frame plans
  = InstalledScene
```

文档是作者输入，`InstalledScene` 才是帧执行所依赖的保留状态。这个区分对“Agent 操作模型”非常重要：Agent 修改的是文档，renderer 负责把文档编译成新的可执行状态。

### 9.4 Frame graph 在 install 时编译，帧时只执行 flat steps

`graph.rs` 的模块注释直接给出设计不变量（`crates/vork-render/src/graph.rs:1-22`）：

- pass 在 install 时声明命名资源的读写和执行顺序。
- `Graph::new` 删除不运行的 pass 和写入无法到达 sink 的 pass。
- 在资源生产者之前读取会拒绝。
- 编译结果是有 run bit 的 flat step list。
- 每帧只设置 run bit 并遍历 step，不做名称解析、hashing 或 allocation。
- transients 在 installed scene 生命周期内分配，多个 frame slot 共享。

`Pass` 枚举覆盖 Deform、Rays、Probes、Fibre、Images、Depth、Visibility、Clusters、Forward、Shade、Refraction、Subsurface、Controls、PathEnvironment、Path、Reflections、AO、PostSource、Denoise、Compositor、Resolve、AOV 和 Readback（`crates/vork-render/src/graph.rs:27-63`）。

因此 vork 的默认路径不是单一 forward shader，而是一张**按效果和输出依赖裁剪的安装期帧图**。profile 和 scene 改变的是哪些 pass 存在、如何采样、运行条件是什么，而不是每帧临时拼 render pass。

### 9.5 ScenePlan 决定效果、采样与 pass 拓扑

`ScenePlan` 在 install 时根据 integrator、draw/material flags、light plan、animation、ray 和 compute 状态生成（`crates/vork-render/src/plan.rs:117-237`）。它记录：

- path、trace、implicit、subsurface、reflection、indirect、denoise、compositor、probes、fibre、image feedback 等效果；
- exposure strata 和 spatial visibility samples；
- draw flags、caster reservation、transparent、deform、ray、cluster；
- 是否 decoupled visibility/shading；
- 是否 screen refraction。

采样也不是固定一次 visibility pass。`sampling_counts` 在 path 或 sampled shutter 时把预算放在 exposure strata，在普通 raster closed shutter 时把预算放在 spatial visibility passes（`crates/vork-render/src/plan.rs:148-152`）。这是“相同 samples 数不等于相同质量模型”的源码级原因。

### 9.6 FrameSlot 保留跨帧状态并控制 readback

`FrameSlot` 持有 retained transients、shadows、compute/simulation checkpoint、view state、frame-private rays、animation samples、material records、query/readback buffers、GPU timing 和 completed frame 等状态（`crates/vork-render/src/frame.rs:194-301`）。

readback 是显式输出选择，而不是渲染副作用：`ReadbackOutputs` 分别控制 color、color16、depth/id、normal、motion、float planes 和 AOV（`crates/vork-render/src/frame.rs:370-440`）。`FrameOutput` 才包含 CPU 可见的 RGBA、深度、ID、法线、motion、AOV 和 scene-linear float 数据（`crates/vork-render/src/frame.rs:441-459`）。

所以 CPU/GPU 边界应更准确地表述为：

```text
CPU：解析、admission、lowering、安装帧图、动画/灯光规划、command 记录、资源管理
GPU：visibility、shade、ray/path transport、lighting、post、composite、resolve
混合：deformation/subdivision 可同时包含 CPU 与 GPU 阶段
输出：硬件 GPU encode 或 portable CPU encode；pixel readback 由输出需求决定
控制 readback：timestamp/completion evidence 属于常驻验证，不随像素输出关闭
```

证据见 `README.md:235-243`、`crates/vork-render/src/subdivision.rs:1-3`、`crates/vork-render/src/shot.rs:1271-1278`、`crates/vork-render/src/frame.rs:2140-2185`。

这与“Canvas2D 软件三角形填充”是完全不同的实现方向。

## 10. 源码核对：设计哲学的初步归纳

基于以上调用链，可以把 vork 的设计哲学收敛为六条：

1. **作者输入与执行状态分离**：Scene 是文档，InstalledScene 是编译后的保留执行态。
2. **安装期规划，帧期执行**：重活在 install 完成；帧循环尽量只提交预编译 steps。
3. **能力先 admission，再分配 GPU 资源**：required capability 失败时拒绝；optional approximation/substitution 必须产生显式 warning，不能静默丢效果。denoiser 不可用会关闭并记录 dropped warning，部分 geometry/light effect 也会 warn-and-ignore（`crates/vork-render/src/lib.rs:1377-1381`、`docs/help/limits.md:62-71`）。
4. **像素与结构化反馈共享场景语义，但查询状态不总相同**：graph/readback/AOV/meta/warnings 来自 installed/render state；`ask` 使用独立 CPU `CpuScene`，不查询 retained GPU material/compute/displacement state，image answer 也只是 metadata，不是像素（`crates/vork-render/src/ask/mod.rs:1-8`、`crates/vork-render/src/ask/evaluation.rs:13-26`、`crates/vork-render/src/ask/info.rs:7-20`）。
5. **质量是传输与采样契约**：profile 决定光路模型和预算，不是简单清晰度开关。
6. **失败必须可归因**：设备错误、场景错误、 authored source location、program 名称和 output completion 都有显式语义。

这些原则比“用了 Slang/Vulkan”更可迁移。具体技术栈未必可迁移，尤其是原生文件系统、设备 capability 和 shader compiler 依赖。

### 10.1 设计哲学对应的 tradeoff

- **install 更重，frame 更轻**：换来确定性的资源规划和低 host overhead，代价是首次安装/编译时延高、session 生命周期复杂。
- **native passthrough 更快**：绕过 Naga translation/validation，代价是依赖 pinned Slang、reflection/layout tests 和 vendor wgpu patch。
- **data-oriented indirection 更强**：material words、hit buffers、resource pages 可共享，代价是固定 ABI、capacity limits 和更难的调试。
- **conservative specialization 更安全**：superset/covering kernel 避免静默丢能力，代价是可能执行更宽 shader logic。
- **transactional publication 更可信**：redo/refusal/completion marker 防止半成品成为权威输出，代价是 discarded GPU work 和 replay。
- **CPU/GPU 协作更精细**：light tree、animation、culling、residency 和 output 由 CPU 规划，代价是 host 编排与同步复杂。
- **平台矩阵更窄**：Vulkan/Metal + ray/bindless/passthrough 换来高级效果，代价是 WebView/WebGPU/旧硬件不能直接复用。

## 11. 源码核对：Agent 写入、会话与修订语义

### 11.1 运行时 typed decode 比 JSON Schema 更严格

`Scene` 在 Rust 中使用 `#[serde(deny_unknown_fields)]`，`$schema` 被注释明确为 editor metadata，renderer 不会 fetch（`crates/vork-scene/src/v2/mod.rs:70-100`）。

解码路径不是直接 `serde_json::from_str`：

- 去 BOM；
- 在解析前检查 JSON 最大嵌套深度；
- 读取 JSON value；
- 排序对象 key，避免 inline resource name 和诊断依赖 map 存储顺序；
- 拒绝把 `render.settings`、`render.integrator`、`render.samples` 写入 scene，要求通过 profile 选择；
- 执行 typed decode 和 content validation；
- 把错误映射回 authored source location。

证据见 `crates/vork-scene/src/v2/mod.rs:170-240`。场景版本只在 content validation 中接受 `2`（`crates/vork-scene/src/v2/mod.rs:322-336`）。

此外，vork 显式限制节点深度和 JSON 深度，并为场景读取/遍历线程保留 256 MiB stack，注释解释这是为了支持承诺的嵌套上限而不是无限递归（`crates/vork-scene/src/v2/mod.rs:148-168`）。这说明“Agent 可写完整文档”并不等于无限输入。

### 11.2  retained worker 的核心是 resend-and-compare

`shot/worker.rs` 的模块注释给出了最精确的会话模型：一个 device、一个 open document、一个 surviving installation；编辑是 resend whole document 后比较；只有被证明不改变 installed facts 的编辑才复用；when in doubt 时 reinstall，从不 patch shader specialization fact（`crates/vork-render/src/shot/worker.rs:1-15`）。

`Reuse` 有四种公开语义（`crates/vork-render/src/shot/worker.rs:28-53`）：

- `Reused`：文档和依赖相同，保留 installation。
- `Updated`：保留 installation，只写入被证明安全的 value 变化。
- `Reinstalled`：丢弃 installation，下次在 retained device 上重装。
- `Recompiled`：program body 改变，重装并编译。

分类逻辑会 diff 整个文档、比较 external file/font/compiler inputs、判断是否触及 program，再决定复用（`crates/vork-render/src/shot/worker.rs:218-251`）。

### 11.3 候选 revision 先安装，成功后才发布

`open` 的失败不会替换旧 revision。候选场景会先 decode、hash dependencies、validate sources、prepare installation；只有全部成功才 publish，旧 installation 在候选成功后才 drop（`crates/vork-render/src/shot/worker.rs:172-183`、`crates/vork-render/src/shot/worker.rs:253-292`）。

这是一条明确的原子性设计：

```text
candidate document
  -> decode
  -> capture dependencies
  -> classify reuse
  -> prepare/install candidate
  -> publish new revision
  -> drop previous installation
```

普通 candidate admission 失败会保留 previous revision + previous installation；但 device failure 可能丢弃 device/installation 而保留 document/revision，failed render 也会 drops device/installation。canvas 的兼容 revision 可能先修改 published rows，再在后续 plan/publication 失败时把旧 table 标为 stale，而不是无条件回滚（`crates/vork-render/src/shot/worker.rs:437-474`、`crates/vork-render/src/shot/worker.rs:545-573`、`crates/vork-render/src/canvas.rs:3456-3540`）。因此准确原则是“candidate 先证明再 publish”，不是“所有失败都完整回滚”。

### 11.4 ask 不渲染，也不改变 revision

`Worker::ask` 要求先 open scene，然后从 last successful open 创建 `ask::Reader`；它读取 CPU publication，不触发 render，也不改 revision（`crates/vork-render/src/shot/worker.rs:153-170`）。

CLI session 是逐行 JSON 请求/响应协议，支持 `open`、`render`、`ask`、`close`。`open` 返回 `revision/reuse/changed`；`render` 返回 warnings、exposure、sidecars、frames、timing、device/install reuse；`ask` 返回 revision 和 answers（`crates/vork-cli/src/session.rs:285-293`、`crates/vork-cli/src/session.rs:359-388`）。framing 被明确标注为 same-build private，不是跨版本公共协议（`crates/vork-cli/src/session.rs:1-7`）。

`provisional: true` 会强制 `samples=1`、`denoise=false`，返回首张可用图并在 reply/meta 中标记 provisional，最终输出必须再次 render（`crates/vork-cli/src/session.rs:60-63`、`crates/vork-cli/src/session.rs:85-88`）。

所以 Agent 的工作流不是“每次改完整文件再启动新进程”，而是：

```text
open whole document
  -> receive revision + changed paths + reuse classification
  -> ask CPU-observable questions
  -> render with explicit profile/output
  -> inspect pixels + structured receipt
  -> resend whole edited document
```

### 11.5 check、session open 与 provisional 是三条不同路径

`vork check` 使用 CPU-only no-op backend，不打开 driver、不提交 frame，但走真实 scene loading、profile resolve、source admission、install 和 timeline check（`crates/vork-render/src/lib.rs:789-809`）。

retained worker 在没有 render template 时的 `open` 不是廉价 check：它会创建真实 GPU renderer，按默认 profile 做完整 install，然后丢弃 installation，以避免保留一个可能不匹配未来 render 的 profile（`crates/vork-render/src/shot/worker.rs:322-352`）。

真正面向 Agent 迭代的廉价图像反馈是 `provisional`：强制 1 sample、关闭 denoise、返回首张可用图并标记 provisional（`crates/vork-cli/src/session.rs:60-88`）。

因此工作流应理解为：

```text
vork check      -> CPU-only admission/timeline 验证
session open    -> 真实 GPU candidate install + revision/reuse receipt
provisional     -> 廉价首图反馈
final render    -> 精确 profile/output/readback + completion receipt
```

### 11.6 ask 的实际求值路径

`ask` 模块明确是 CPU read-back，loading/sampling 不创建 rendering device（`crates/vork-render/src/ask/mod.rs:1-8`）。

question parser 要求每个 address object 恰好包含一个 kind，并严格限制该 kind 允许的 key；`at` 可以是单时间或时间列表，未提供时默认 0。源码识别 pixel/ray/geometry/grid 等地址名，但当前明确拒绝这些 answer kind，实际支持 node/field/buffer/image/audio/text/path（`crates/vork-render/src/ask/mod.rs:12-23`、`crates/vork-render/src/ask/mod.rs:24-83`、`crates/vork-render/src/ask/mod.rs:123-150`）。

3D 查询由 `CpuScene` 采样 pose，再按 kind 求值：transform 返回矩阵，bounds 返回世界 AABB，screen 使用 camera view/projection，buffer/field/image 直接读取 CPU 场景数据（`crates/vork-render/src/ask/mod.rs:338-412`）。

screen 查询会：

- 将 bounds 8 个角变换到 camera space；
- 处理跨越 camera/near plane 的透视裁剪；
- 应用 aperture/defocus 的屏幕范围；
- 返回整数 pixel box、inside fraction 和 depth range。

证据见 `crates/vork-render/src/ask/mod.rs:415-525`。这与公开文档一致：screen 是 projected bounds，不是 occlusion-aware pick。

canvas 查询按需创建 `Document` 和安装 images；若后续 question 失败，Drop guard 会恢复 session 原有 installed resources（`crates/vork-render/src/ask/mod.rs:261-335`）。

所以 vork 的结构化观察不是简单读 JSON 字段，而是**用与渲染相同的 scene/animation/camera 语义做 CPU 求值**。这比截图更适合 Agent 精确判断构图、位置和时间变化。

但 `ask` 不是 `InstalledScene` 或 GPU state 查询：compute-written buffers、GPU displacement 等状态不可用；image answer 返回文件/尺寸/时间 metadata，不返回 pixels。它共享的是场景语义和 authored inputs，不是全部 retained runtime state（`crates/vork-render/src/ask/mod.rs:203-206`、`crates/vork-render/src/ask/evaluation.rs:13-26`、`crates/vork-render/src/ask/info.rs:7-20`、`crates/vork-render/src/ask/info.rs:70-82`）。

audio `file` 输出确实已实现，但它不是纯读操作：batch 中某个 audio question 可能先写文件，后续 question 才失败；返回 answers 是 all-or-nothing，filesystem side effects 却不是。audio 输出路径按 process CWD 解析，直接写入而不经过 `OutputRun`（`crates/vork-render/src/ask/mod.rs:29-32`、`crates/vork-render/src/ask/mod.rs:527-570`）。

### 11.7 init 与 check 的 Agent 工作流语义

`init` 明确是 bundled scene + optional authoring source，不需要 network 或 GPU。它总是创建可立即渲染的 `scene.json`；TypeScript/Python 模式额外创建可编辑 source。所有目标文件先检查存在性，再以 `create_new` 写入，因此不会覆盖已有文件（`crates/vork-cli/src/init.rs:1-3`、`crates/vork-cli/src/init.rs:19-53`）。

`check` 不是启动 GPU 再假装验证：它使用 CPU-only no-op backend，不打开 driver、不提交 frame，但走真实 scene loading、profile resolve、source admission、install 和 timeline check；`--shaders` 才额外生成 native portable shaders（`crates/vork-cli/src/main.rs:87-97`、`crates/vork-cli/src/main.rs:314-319`、`crates/vork-render/src/lib.rs:789-809`）。

no-op check 使用 synthetic finite limits（例如 1 GiB buffer、16384 texture dimension），因此它证明 semantic/installability，不证明真实设备的 memory/feature/driver/runtime suitability（`crates/vork-render/src/lib.rs:977-986`、`crates/vork-render/src/lib.rs:1201-1208`）。

这给 Agent 一个便宜且有意义的反馈门：

```text
init -> 得到可运行 starter
check -> 不占 GPU 验证 scene/install/timeline
render previs/draft -> 看像素和结构化 receipt
revise -> 再 check/render
```

### 11.8 Updated 的安全边界比“保留会话”更严格

`Installed::plan` 只在没有 install warning、没有 footage、没有 compute 时考虑 value-only update；camera update 还要求没有 displacement/probes/fibre/solid transmission，且 geometry 全是 triangles（`crates/vork-render/src/shot/worker.rs:982-1011`）。

实际允许的 in-place 更新只有：

- 非 environment、非 animated 的 local light `energy/color`；
- 满足静态条件的 leaf camera `translation/rotation/scale`；
- 非 animated、非 media/probe/displacement 场景中的 editable numeric material input words。

证据见 `crates/vork-render/src/shot/worker.rs:1014-1049`、`crates/vork-render/src/shot/worker.rs:1053-1129`。

`changes_with_bindings` 先把允许更新的字段从两份文档中 mask 掉，再比较剩余内容；只要剩余任何字节不同就返回 `None`，触发 reinstall。注释明确说：新 scene field 默认 fail closed，不自动扩展 classifier（`crates/vork-render/src/shot/worker.rs:1072-1129`）。

所以 `Updated` 不是“随便改几个值”，而是 installation 已证明不会影响 topology、acceleration、shader proof、projection specialization 和 dependency identity 的窄集合。

### 11.9 retained revision 还依赖不可变依赖快照

`PublishedFiles` 为 admitted assets 保存 immutable copies；unchanged files 在相邻 generation 间共享，installation 从这些副本读取，以便 failed edit 后 rollback render 不依赖已被改写的外部文件（`crates/vork-render/src/shot/worker/published_files.rs:1-32`）。

 relocate 会重写普通资源路径，并为 glTF/GLB container 重写 buffer/image sidecar URI；program source 保留 compiler 原始 virtual path，authored path 仍用于 diagnostics（`crates/vork-render/src/shot/worker/published_files.rs:44-115`）。

因此 retained session 的正确性不只靠“比较 JSON”，还靠 dependency-current checks、immutable published copies、media pins 和 rejected-edit rollback 语义（`crates/vork-render/src/shot/worker.rs:837-929`）。

### 11.10 diff、delivery identity 与 live source refresh

changed-path report 是 structural diff，不是 textual JSON diff：object 按 key 比较，scalar array 作为一个 value，named list item 按 name，unnamed item 按 position，list reorder 视为整体变化，`1` 与 `1.0` 相等（`crates/vork-render/src/shot/worker.rs:659-733`）。

delivery identity 不包含 output pathname；它覆盖 render policy、initial camera-cut time、readback shape、single-frame/GPU-color、outputs、display target 和 render/compositor state。因此相同 delivery shape 下，换一个 destination path 可以复用 installation（`crates/vork-render/src/shot.rs:1396-1435`）。

render 会重新检查 live sources：外部文件在 `open` 后变化时，可能在不推进 authored revision 的情况下 decode/install 新状态；rejected edit 的 rollback stamp 只在 live inputs 仍匹配时有效，宿主再次变化后 rollback reuse 被撤销（`crates/vork-render/src/shot/worker.rs:477-630`、`crates/vork-render/src/shot/worker.rs:811-965`）。

## 12. 源码核对：Slang 程序边界与编译模型

### 12.1 编译器的职责边界

`vork-slang` 的模块注释明确说明：它是 pure 的 `source -> WGSL + layout` 编译器，不持有持久 artifact cache；cache 属于 renderer 的 content-addressed store。每个 program 独立编译为带 per-program tag 的 WGSL fragment，使任意 program 集合可以拼接进同一个 scene shader（`crates/vork-slang/src/lib.rs:1-10`）。

这把“用户程序”与“渲染器 kernel”统一到同一编译后端，同时保留 program 级 cache identity。ABI 有两个版本：内部 bridge metadata `ABI_VERSION = 43`，program-visible `PROGRAM_ABI = 1`；Slang 版本固定为 `2026.21`（`crates/vork-slang/src/lib.rs:127-136`、`crates/vork-slang/src/lib.rs:187`）。

### 12.2 作者可编程，但不能触碰 compiler plumbing

`reject_reserved` 会扫描 authored source 和外部依赖，拒绝：

- `##` token pasting；
- `vork_` 和 `__` 前缀名称；
- 除 `VORK_ABI`、`VORK_FLUID_STATUS_BOUND` 外的 `VORK_` 名称；
- 已移除的 `DisplayContext` 签名。

证据见 `crates/vork-slang/src/lib.rs:137-185`。这不是完整沙箱，而是 compiler/kernel namespace 隔离和 ABI 稳定性边界。

### 12.3 WGSL 生成后还要经过 naga 验证

Slang 输出不会直接相信。`validated_module` 用 ABI struct 和 kernel stubs 组装隔离模块，经过 WGSL parser 和 naga validator；private global 必须初始化且只读，mutable state 必须走 Inputs 或 compute buffers（`crates/vork-slang/src/lib.rs:2438-2479`）。

因此 vork 的程序模型是：

```text
Slang author source
  -> stage/AST probe
  -> reflect Inputs
  -> generate wrapper
  -> Slang to tagged WGSL
  -> naga validation
  -> renderer concatenation/cache
```

### 12.4 Inputs 是反射式 ABI，不是任意 JSON

`InputLayout` 用 supplied-input mask + packed words 表示输入；未提供的字段保留 Slang initializer。支持 float/int/uint/bool、float2-4，以及 Geometry/Image/FloatGrid/VectorGrid/AOV/Attribute handle（`crates/vork-slang/src/lib.rs:2511-2535`、`crates/vork-slang/src/lib.rs:2537-2585`）。

反射只接受明确类型集合，vector 宽度限定 2..4，Attribute 限定 float..float4；`InputRange` 从 Slang attribute 读取，并在后续 material input validation 中强制执行，不是自动 clamp（`crates/vork-slang/src/lib.rs:2615-2697`、`crates/vork-slang/src/lib.rs:2703-2771`）。

这意味着 Agent 看到 program inputs 不是靠猜源码，而是 compiler reflection 生成的稳定契约。

### 12.5 文件系统依赖被捕获并重放

Slang 的文件系统 adapter 记录 compiler 实际发起的 read/canonicalize/metadata query；revision scope 内重放这些观察，避免 mutable external inputs 改变已捕获编译（`crates/vork-slang/src/filesystem.rs:1-12`、`crates/vork-slang/src/filesystem.rs:54-105`）。

program identity 包含 compiler version、初始化选项、entry/stage、dependency bytes 或 preprocessed token stream、resolved import bindings；生成后会检查 depfile 没有逃出 captured dependency closure（`crates/vork-slang/src/identity.rs:527-641`、`crates/vork-slang/src/identity.rs:743-779`）。

这体现了一个重要哲学：**可缓存程序不仅是源码字符串，还是编译器观察到的完整输入闭包。**

### 12.6 编译子进程也属于生命周期管理

Unix 下 compiler subprocess 被放入受 guard process 管理的 process group；父进程退出时 guard 杀死整个组，避免 unused variant 编译在 one-shot render 结束后继续存活（`crates/vork-slang/src/lib.rs:38-85`）。

这对原生 CLI 很合理，但也清楚展示了 vork 与 OS process model 的耦合。WebView/Wasm 不能复制这一层，只能重新定义 program admission、编译和取消边界。

## 13. 源码核对：help 是 Agent 接口，而不是附属文档

`vork-cli/src/help.rs` 的模块注释直接说明目标：concept help 结合 Rust-generated field facts 和实际 program ABI（`crates/vork-cli/src/help.rs:1-8`）。

帮助内容有三个来源：

1. `docs/help/*.md` 的 embedded prose；
2. `vork-scene/src/v2/reference.txt` 的生成字段事实；
3. build 时生成的 `program-inputs.txt`，来自真实程序反射。

`serve` 默认只输出 `<!-- all -->` 之前的摘要，`--all` 才展开细节、topic fields 和 program inputs；`programs --all` 还会输出 renderer 的实际 `program_help()`（`crates/vork-cli/src/help.rs:151-199`）。

`help field PATH` 不是静态关键词匹配：它会在 REFERENCE 和 PROGRAM_INPUTS 中定位字段，支持 node kind alias、table element 推断和对象路径展开（`crates/vork-cli/src/help.rs:47-87`、`crates/vork-cli/src/help.rs:161-167`）。

未知字段不是简单报错。`unknown_field` 会计算编辑距离、leaf/area 权重，给出 nearest valid names，并提示 profile setting 应使用 `--set`（`crates/vork-cli/src/help.rs:88-128`）。

这体现了一个关键设计哲学：

> Agent-facing API 文档与 runtime schema/reflection 同源；help 是接口发现和错误恢复机制，不是独立维护的说明书。

对 MoonBit/Wasm 方案而言，这意味着命令、类型、限制和示例应由同一份核心定义生成，而不是手写多份文档后逐渐漂移。

## 14. 源码核对：raster、ray 与 path 的实际协作

### 14.1 默认 raster 不是每像素直接 shade 一次

`decoupled.rs` 描述了默认 raster 的核心：每个 scene-time stratum 先收集 spatial visibility samples 到 per-pixel slots，再对每个 slot shade 一次并写入 resolved HDR；transparent fragments 先进入 list，merge 后按 visibility sample 从前到后混合（`crates/vork-render/src/passes/decoupled.rs:1-7`）。

这条路径把 visibility 和 material evaluation 解耦。单 sample、无透明、无 diffusion 时可走 direct visibility；否则要维护 dense slots + overflow pool、camera evaluation metadata、subsurface/reflection records（`crates/vork-render/src/passes/decoupled.rs:13-16`、`crates/vork-render/src/passes/decoupled.rs:61-107`）。

安装期还会按 device binding limits 和内存预算决定 shading bands/packet rows，而不是无条件分配整帧 records（`crates/vork-render/src/passes/decoupled.rs:126-165`、`crates/vork-render/src/passes/decoupled.rs:199-238`）。这说明性能与可运行性来自数据布局和 admission，而不只是 shader 优化。

### 14.2 硬件 ray 复用 raster 几何与材质

`rt.rs` 的模块注释给出 ray 资源模型：install 为每个 unique static geometry set 建一个 BLAS；每个 FrameSlot 拥有 TLAS 和 deformed stream 的 BLAS；change tracker 决定 rebuild；固定拓扑 evaluated BLAS 优先 native refit（`crates/vork-render/src/rt.rs:1-7`）。

ray hit record 直接引用 raster 的 vertex/index/attribute buffer 或 deformation pool，不建立第二份 geometry/material install（`crates/vork-render/src/rt.rs:152-221`、`crates/vork-render/src/rt.rs:223-258`）。

FrameSlot 的 `Rays::new` 为 deformed geometry 建 BLAS，并为所有 draw instance 建 TLAS；后续只对 transform/ray mask/deformation 变化做 update 或 rebuild（`crates/vork-render/src/rt.rs:1290-1382`、`crates/vork-render/src/rt.rs:1385-1473`）。

因此 vork 的 hybrid 不是“先画一张图，再用 CPU 做光线追踪”，而是 raster 与 ray 共享 installed scene 数据，在 GPU 上协作。

### 14.3 path tracer 复用同一 scene install

`passes/path.rs` 明确说明 path kernel 使用 raster material table、surface evaluation/programs、同一 per-frame TLAS 和 light buffer，不安装第二套 geometry/material/lighting（`crates/vork-render/src/passes/path.rs:1-4`）。

path dispatch 以 8×8 tile 为单位，大分辨率会按行分块；`PathUniform` 固定 160 bytes，包含 bounce、limit、clamp、sampling、adaptive、boundary、environment、implicit、matte、propagation 等参数（`crates/vork-render/src/passes/path.rs:8-28`、`crates/vork-render/src/passes/path.rs:608-646`）。

adaptive sampling 是 entry-point specialization，不是运行时 flag；previs 可保留必要 ray camera visibility，但把 diffuse/glossy continuation budget 设为 0（`crates/vork-render/src/passes/path.rs:571-598`）。

### 14.4 三种传输路径的统一模型

```text
InstalledScene
  ├─ raster geometry/material/light resources
  ├─ static BLAS + per-frame TLAS
  ├─ decoupled visibility slots
  ├─ shade kernels using scene programs
  ├─ path kernel using the same resources
  └─ compositor/denoise/resolve/readback
```

这条统一模型比“raster 和 path 是两套引擎”更准确。profile 改变 pass 组合、continuation budget、sampling 和 denoise，但共享 scene authority。

### 14.5 Material table 是 raster/ray/path 的共同数据底座

`MaterialRecord` 是固定布局 GPU record：`tag` 保存 program id、tap word、flags 和 program input word；`extra` 保存 dielectric priority、coverage、occlusion 等；`inputs` 用 packed u32 寻址 texture tap/channel；`values` 保存 OpenPBR 常量（`crates/vork-render/src/materials.rs:9-25`）。

`MaterialTable` 将 records、program/input words、texture views 和 samplers 组合在一起；glTF material 在 import 时映射到同一 OpenPBR record，而不是维护第二套 shading model（`crates/vork-render/src/materials.rs:1-25`、`crates/vork-render/src/materials.rs:197-220`）。

所以 vork 的 bindless material table 不是优化细节，而是 hybrid renderer 的统一接口：raster shade、ray hit shade 和 path transport 都读取同一份 material/surface 数据。

### 14.6 相机裁剪是 CPU/GPU 混合，forward pass 只写 controls

`camera_cull.rs` 维护 stable per-view instance compaction：CPU 可对静态范围做 frustum test，compute-owned 范围使用 GPU classify/prefix/compact；两者输出同一 object-ID map 和 indirect draw counts。未知 bounds 或非有限 transform 保守保留（`crates/vork-render/src/passes/camera_cull.rs:1-8`、`crates/vork-render/src/passes/camera_cull.rs:32-73`）。

forward pass 不是最终 beauty shader。它写 object ID、normal、ambient controls、motion 和 denoising albedo；最终颜色由 decoupled shade 或 path transport 产生（`crates/vork-render/src/passes/forward.rs:1-33`）。

这条设计把“选可见对象”“记录几何/控制信息”“求值材质颜色”拆成不同阶段，便于多采样、ray/path 和 AOV 共用。

### 14.7 decoupled shader 的具体数据结构

`decoupled_merge.slang` 显示每个 pixel 的 slot layout 是：dense slots、一个 overflow list head、overflow pool。dense slot 保存 `(object + 1, primitive)` key 和 sample coverage mask；超出 dense slot 的 key 进入 overflow linked list（`crates/vork-render/shaders/decoupled_merge.slang:1-7`）。

merge 会先在 register 中收集最多 4 个 distinct key，再统一更新 slot；透明 fragment 使用 per-pass list，并在 merge 时按 layer 插入（`crates/vork-render/shaders/decoupled_merge.slang:63-103`）。

shade 根据 slot key 从 raster buffer 重建 triangle，并调用与 ray hit 相同的 `surface_at`/`triangle_surface` 路径；透明 composition 按 camera sample 做 front-to-back 排序和稳定 identity tie-break（`crates/vork-render/shaders/decoupled.slang:1448-1589`、`crates/vork-render/shaders/decoupled.slang:1708-1768`、`crates/vork-render/shaders/surface.slang:237-333`）。

这比“每像素一个 forward color”更接近 vork 的实际实现：visibility 是可合并的数据，shading 是可重用的求值。

### 14.8 灯光树与环境预滤波主要在 CPU 规划

analytic light 由 CPU 求值为固定 `Light` record；light-link membership 被 intern 为长度前缀 bitset，与 object group/light selection 共用表示（`crates/vork-render/src/lights.rs:13-51`、`crates/vork-render/src/lights/links.rs:1-96`）。

CPU 根据当前 light bounds/power 构建 deterministic median-split light tree；tree 是 proposal guide，不是 radiance/visibility certificate（`crates/vork-render/src/lights/tree.rs:1-172`）。

environment 在 install 时预卷积为 GGX mip chain 和 diffuse irradiance；动画 environment 只在 sample key 改变时更新（`crates/vork-render/src/environment.rs:76-148`、`crates/vork-render/src/environment.rs:171-441`）。

因此 CPU 不只是 command recorder：它承担灯光结构、环境积分和采样规划，GPU 负责 trace/shade/filter。

### 14.9 path kernel 有 exact / covering / prebuilt 三档

path pipeline 可选择 exact scene kernel、conservative covering kernel 或 prebuilt path engine，并在 timing/report 中记录实际使用哪一档（`crates/vork-render/src/passes/path.rs:462-535`）。

prebuilt engine 只覆盖有限能力组合；implicit fields、points、AOV、Gaussian、random-walk SSS、catcher、participating media 和特殊 camera/material 会走 scene/covering kernel（`crates/vork-render/src/surface_native.rs:1-53`、`crates/vork-render/src/pipelines.rs:989-1138`）。

adaptive sampling 是 entry-point specialization，不是运行时 flag；previs 可保留必要 ray camera visibility，但关闭 diffuse/glossy continuation（`crates/vork-render/src/passes/path.rs:571-598`）。

这是 vork “首帧延迟 vs 通用性”的核心取舍：prebuilt 更快但覆盖窄，scene kernel 更通用但首次编译更贵。

### 14.10 确定性来自采样序列与提交顺序，而不是跨驱动魔法

`sampling.rs` 明确保证 per-frame sample positions 不依赖 frame/slot state；使用 coprime rank-one lattice、seeded permutation、film sample rotation 和稳定 stream 变换（`crates/vork-render/src/sampling.rs:1-3`、`crates/vork-render/src/sampling.rs:20-45`、`crates/vork-render/src/sampling.rs:90-118`）。

publication 与 shared-state advancement 按 submission order 进行；测试覆盖 repeated frames、多 worker、packetization、GI tiling 和 batched/streamed execution（`crates/vork-render/src/compute.rs:1-8`、`crates/vork-render/src/values.rs:78-115`）。

源码没有证明所有 Vulkan/Metal driver/GPU 跨平台逐位一致。可验证的是：同输入、同采样序列、同提交顺序下结果稳定；浮点差异仍受 backend/driver 影响。

时间与 identity 也参与确定性：输出 FPS 保存为 exact reduced rational，`Germ` 保留 boundary 的 approached side，typed identity 对 map key 排序并按 float bits 序列化（`crates/vork-time/src/exact.rs:11-98`、`crates/vork-render/src/identity.rs:1-41`）。这减少浮点舍入导致 frame/discrete media consumer 落错边界的问题。

### 14.11 资源生命周期与失败语义是不变量

`ChangeTracker` 保存 byte-validity history、抑制未变化 upload、合并连续写入，并独立跟踪 logical publication（`crates/vork-render/src/values.rs:5-233`）。

所有 GPU allocation 经过 error scope 和 residency ledger；OOM 时淘汰 unpinned LRU entry 后重试，pinned/leased 资源不可驱逐，sticky device error 保留第一个根因（`crates/vork-render/src/gpu_memory.rs:1-620`、`crates/vork-render/src/residency.rs:1-454`）。

frame publication 是事务：`FrameRedo` 要求用更大 reservation 重放且不能发布；`FrameRefused` 拒绝当前 exposure，但独立后续帧可能继续。collect 先验证 producer receipt、timestamp、exposure completion 和 device health，再 unpack/output（`crates/vork-render/src/frame.rs:68-157`、`crates/vork-render/src/frame.rs:1926-2031`）。

核心不变量可以归纳为：

1. 未验证不发布。
2. 未显式 retained 的资源不能先读后写。
3. installed GPU structure 基本不可变，writable state 放 FrameSlot。
4. raster/ray/path 共享 surface/material 求值。
5. specialization 必须保守，不能静默丢效果。
6. shared mutable state 按 submission order 前进。
7. completion metadata 最后发布。
8. dependency identity 不完整时拒绝复用。

### 14.12 hybrid lighting transport 的真实组成

vork 的默认光照不是“一个 forward shader 加阴影”。graph 和 pass 源码显示它组合了：

- analytic light records、light-link bitset、CPU light-tree proposal guide；
- mesh/emitter membership 与 frame-private emission weights；
- ray shadow/reflection/GI compute kernels；
- decoupled shade 中的 direct lighting、subsurface capture/filter/compose；
- screen-space refraction 与 ray/dielectric boundary refraction 两条路径；
- path transport 的 NEE/MIS、environment sampling、participating media、dielectric occupancy、adaptive sampling。

证据见 `crates/vork-render/src/graph.rs:206-429`、`crates/vork-render/src/lights/tree.rs:1-44`、`crates/vork-render/src/emitters.rs:18-43`、`crates/vork-render/src/passes/ao.rs:1-8`、`crates/vork-render/src/passes/reflections.rs:1-24`、`crates/vork-render/shaders/path.slang:630-1168`。

prebuilt path engine 只覆盖有限能力；implicit/points/AOV/Gaussian/SSS/catcher/media/特殊 camera 会触发 scene/covering kernel。profile 的“raster”仍可能启用 ray shadows/reflections/refraction/GI，只有 path 才提供完整 continuation（`crates/vork-render/src/surface_native.rs:1-53`、`crates/vork-scene/src/v2/render.rs:335-449`）。

### 14.13 帧期增长、恢复与背压不是 install 后就结束

install-time planning 之外，vork 仍有显著的帧期资源管理：

- residency ledger 在压力下淘汰 unpinned LRU cache，每次重试释放一个 entry；
- transient backing 和 visibility/evaluation reservation 会按 measured demand 增长；
- `FrameRedo` 丢弃当前 exposure 并 replay 更大 reservation，不发布半成品；
- frame ring/credit/lease 防止 mapped pixels 或 encoder surface 被过早复用；
- encoder backpressure、asynchronous completion 和 ordered writer 控制吞吐与可见顺序。

证据见 `crates/vork-render/src/residency.rs:134-203`、`crates/vork-render/src/graph.rs:999-1047`、`crates/vork-render/src/install.rs:3200-3273`、`crates/vork-render/src/ring.rs:1-262`、`crates/vork-render/src/shot.rs:1043-1134`。

因此 WebGPU 方案不能只设计 static draw plan，还必须定义 frame memory budget、growth/redo、in-flight slots、readback lease 和 output backpressure。

### 14.14 shader specialization 是启动时延与通用性的核心机制

`FeatureMask` 是 install-time capability key，包含 texture presence、coat/fuzz/film/anisotropy/transmission、light kinds、shadow/reflection/indirect、scene unions 和 camera-exterior proofs（`crates/vork-render/src/forward_variant.rs:5-13`、`crates/vork-render/src/forward_variant.rs:72-109`）。

pipeline variant 有 `Background`、`Fallback`、`Page`、`Setup`、`SetupPlain`、`Inline` 等模式：冷启动可先用 shared superset pipeline，背景编译 exact variant；one-frame 可只画 generic；`Inline` 则安装前编译所有 variant（`crates/vork-render/src/pipelines.rs:882-940`）。

这说明 vork 不是“每个场景随便编译一个 shader”，而是用 capability proofs、content-addressed variant 和 conservative superset fallback 来平衡首帧延迟与运行时效率。WebGPU/WGSL 若要做程序化 material，也需要等价但更简单的 admission/variant 边界。

## 15. 源码核对：SDK 文件写入与快照语义

### 15.1 写入不是简单 JSON.stringify

TypeScript `writeScene` 会：

1. 用 `lstat` 拒绝 symbolic-link destination；
2. 解析 scene 所在物理目录；
3. 按 resource-slot graph 把所有 file 路径 rebase 到 scene 相对路径；
4. 将大 inline buffer 打包为 little-endian immutable UUID sidecar；
5. 先完整写入 sidecar，再写临时 JSON；
6. 用 `rename` 原子发布 JSON；
7. 保留已有 JSON mode；
8. 最后只删除旧 JSON 明确引用过、且已不再 retained 的 exact generated sidecar。

证据见 `packages/ts/src/index.ts:68-115`。`previousSidecars` 只匹配精确的 `PATH.buffers.UUID.bin` 命名，明确不 sweep 整个目录，避免误删其他场景资产（`packages/ts/src/index.ts:51-64`）。

Python writer 镜像同样语义：拒绝 symlink、deep-copy 输入、先 sidecar 后 `os.replace`、异常清理新文件、只退休旧 generated sidecar（`packages/python/vork/__init__.py:120-215`）。

### 15.2 大 buffer 是内容去重的显式资源

`externalBuffers` 按 buffer type 检查 element width、finite number、integer range、dims product；小于阈值的保留 inline，大 buffer 写入 sidecar，并按 packed bytes 的 SHA-256 去重共享 offset（`packages/ts/src/lib/buffers.ts:8-58`）。

这意味着 SDK 不是通用 JSON serializer，而是场景资源 writer：它理解哪些字段是 file path、哪些数组是 typed binary data、哪些 sibling 文件归自己所有。

### 15.3 resource-slot graph 与 Rust schema 同源

Python writer 从 `_resource_slots.json` 读取 graph，注释明确说明该文件由 Rust scene schema 生成并与 TS writer 共享（`packages/python/vork/__init__.py:146-171`）。

这再次体现 vork 的接口哲学：schema、SDK writer、帮助和 runtime validation 都从同一份场景定义派生，避免手写 AST 遍历逐渐漂移。

### 15.4 快照需要显式复制资源

writer 的文档明确说：lasting snapshot 必须复制 JSON 及其资源；同一 destination 的 save 和 buffer read 要串行化（`packages/ts/src/index.ts:65-68`、`packages/python/vork/__init__.py:121-128`）。

因此 scene JSON 不是自包含快照。Agent 若要复现实验，必须同时保留 sidecar、外部资产和编译器依赖，而不能只保存 `scene.json`。

## 16. 源码核对：输出事务与完成标记

### 16.1 begin 先锁目录、失效旧 completion，再删数据

`OutputRun::begin` 在 encoder 或 frame writer 打开 final path 前调用。它为每个 canonical output directory 创建并 `try_lock` `.vork-output.lock`，并检查多个 destination 的 generated namespace 不重叠（`crates/vork-render/src/output_run.rs:178-210`）。

随后 eager invalidate：

1. 删除所有 destination 的 `meta.json`；
2. 删除 `camera.json`、`timings.json`、`meta.json.pending`；
3. 只删除本次拥有的 numbered frame/channel 文件。

证据见 `crates/vork-render/src/output_run.rs:212-234`。invalidation 不依赖进程正常退出或 destructor，因此 crash 也不会让旧 completion marker 误导调用者。

### 16.2 complete 先写 pending，再 rename，并处理多输出部分成功

`OutputRun::complete` 要求所有 data/camera/diagnostic writes 已成功。它先把每个 metadata 写成 `.json.pending`，再逐个 rename 为最终 sidecar；如果某个 rename 失败，会尝试删除已经发布的其他 manifests，避免留下“部分完成”集合（`crates/vork-render/src/output_run.rs:241-265`）。

picture render 在写完 frames、timings、warnings、exposure 和 metadata 后，最后调用 `run.complete(&pending_metadata)` 才返回成功（`crates/vork-render/src/shot.rs:1322-1384`）。

### 16.3 metadata 记录实际执行，而不只是请求

metadata version 3 包含 fps、逐帧数据、object IDs、warnings、profile、实际 resolved settings、denoiser、output display/bit depth/luminance、provisional 和 exposure（`crates/vork-render/src/shot.rs:1322-1375`）。

源码注释特别说明：profile 表达 intent，`settings` 记录 device 实际运行的 techniques（`crates/vork-render/src/shot.rs:1322-1324`）。因此 Agent 不只知道“我要 final”，还能知道“这台设备实际跑了什么”。

### 16.4 设计结论

vork 的输出协议是：

```text
lock output namespace
  -> withdraw old completion
  -> remove owned stale outputs
  -> write data + diagnostics
  -> write pending metadata
  -> atomically publish metadata
  -> report success
```

这是 per-destination 的 fresh-`meta.json` completion 协议，而不是跨 destination 的原子/持久事务：invalidation 与 publication 顺序执行，rename 失败后的 cleanup 是 best effort，进程崩溃也可能留下已失效或部分写入的数据（`crates/vork-render/src/output_run.rs:212-265`）。它保证的是“没有新鲜 completion marker 就不能把 output 当作本次成功”，不保证多输出集合在同一瞬间原子可见。

3D render 的 `OutputRun::begin` 可能在 install worker 仍在运行时调用，因此 install/encoder-attach 失败也可能发生在旧 output 已失效之后；只有 `begin` 之前的失败才普遍保留旧输出（`crates/vork-render/src/shot.rs:835-893`）。单个 PNG/EXR frame 还是直接 `fs::write`，不是 atomic replace；video/audio 才更多使用 staged temp + rename（`crates/vork-render/src/png_output.rs:604-645`、`crates/vork-encode/src/lib.rs:344-354`）。

## 17. 源码核对：原生运行时、工具链与平台耦合

### 17.1 模块边界是 layered monorepo，而不是独立产品库

根 workspace 使用 Rust 2024、`publish = false`，所有 `crates/*` 都是内部模块；wgpu、EXR、Basis、harfrust、flo_curves 通过本地 `[patch.crates-io]` 注入（`Cargo.toml:1-10`、`Cargo.toml:22-42`）。

`vork-render` 是集成枢纽，inputs/media/audio/std/mesh/splat/scene/Slang/encoder/wgpu/Moda 在此汇合；`vork-cli` 是 composition root。Moda 的 2D/text 引擎不是外部依赖，而是本地 `crates/moda-*`，并明确未移植 Moda 的 live-code sandbox 和 JPEG encoder feature（`crates/moda-scene/PROVENANCE.md:11-18`、`crates/moda-engine/PROVENANCE.md:32-41`）。

这意味着 vork 通过牺牲模块独立发布性，换取 ABI、shader、cache 和平台语义的紧密控制。

### 17.2 Slang 是应用 ABI 的一部分

`vork-slang/build.rs` 要求 pinned `slangc`、匹配 headers 和 C++17 工具链，并构建随二进制分发的 `vork-slang-filesystem` companion（`crates/vork-slang/build.rs:1-24`、`crates/vork-slang/build.rs:38-106`）。

内置 renderer entry 在 build 时编译为 SPIR-V/MSL；生产平台嵌入对应 native code，通过 wgpu passthrough shader module 使用，Naga 不翻译或验证这些 native module，而由 Slang reflection/layout tests 保证契约（`crates/vork-render/src/native.rs:1-7`、`crates/vork-render/src/native.rs:94-129`）。

所以 vork 的性能与可移植性来自“预编译 portable shader artifact + 最终 driver compilation”，而不是浏览器里现场编译 WGSL。Authored program 仍可能需要 bundled Slang runtime。

### 17.3 wgpu vendor patch 是 backend contract

四个 wgpu crate 都是本地 patch 的 `29.0.4`。patch 不是零散 bug fix，而是分组契约：

- device loss 从 panic 改为可归因错误；
- Metal passthrough MSL invariance、buffer binding arrays、binary archive cache、compile admission；
- Vulkan recording boundary 与单一 native submit、descriptor array、read-only depth、allocator metadata；
- GPU-free no-op release preparation；
- TLAS/BLAS descriptor 生命周期贯穿 wgpu API/core/HAL。

证据见 `vendor/wgpu/PROVENANCE.md:8-54`、`vendor/wgpu-core/PROVENANCE.md:8-71`、`vendor/wgpu-hal/PROVENANCE.md:8-46`、`vendor/wgpu-hal/PROVENANCE.md:51-93`。

特别是 Vulkan submission merging 的 patch note 记录了 NVIDIA L4 在 gVisor proxy 下，深 semaphore submit backlog 与同期 pipeline creation 触发 Xid 31/Xid 109 的复现和 workaround（`vendor/wgpu-hal/PROVENANCE.md:51-79`）。这是 vork 与真实驱动/容器环境长期磨合的证据。

### 17.4 生产后端被刻意收窄

runtime 只允许 Vulkan/Metal；D3D12、GL、WebGPU 和 no-op 在生产路径被拒绝（`crates/vork-render/src/lib.rs:539-552`）。adapter 必须满足 ray query、buffer arrays、passthrough、timestamp、material table、4× integer MSAA 等能力（`crates/vork-render/src/lib.rs:890-976`）。

默认 GPU 选择是 high-performance；显式硬件索引按 PCI bus ID 稳定排序；CPU 模式是 software Vulkan，不是另一套 CPU renderer（`crates/vork-render/src/lib.rs:452-492`、`crates/vork-render/src/lib.rs:858-893`）。

这说明 vork 用窄平台矩阵换取高级 ray tracing、bindless resource 和 native zero-copy 路径。WebGPU 不是它的原生后端，不能把 vork 代码路径直接搬进 WebView。

### 17.5 缓存与 setup 是两层模型

vork 有两层缓存：

1. portable、content-addressed 的 Slang/shader artifact；
2. device/driver pipeline cache 与 known-pipeline ledger。

device cache 只在非 CPU adapter 上启用；lavapipe 因 compiler fault 显式禁用（`crates/vork-render/src/lib.rs:1060-1117`）。

setup 在子进程中运行，每个 required stage 有 600 秒预算；GPU shader warming 超时或失败可以不算 setup 失败，已完成 cache entry 保留，后续按需编译（`crates/vork-cli/src/setup.rs:16-70`）。这把“安装必须成功”和“预热必须完成”拆开，避免驱动 compiler 不稳定阻塞安装。

### 17.6 外部能力仍依赖原生环境

OIDN 是动态加载的 native denoiser；FFmpeg/ffprobe 是外部媒体工具；硬件 decode/encode/denoise 依平台能力启用。缺失时通过 warning、undenoised budget 或 portable fallback 降级，而不是所有渲染都失败（`README.md:496-505`、`dist/README.md:96-101`、`crates/vork-render/src/denoise.rs:44-149`、`crates/vork-media/src/lib.rs:114-135`）。

因此 vork 的“Agent 引擎”依然拥有原生进程能力：文件、subprocess、动态库、GPU driver、编码器。它没有为 WebView 沙箱设计。

### 17.7 文档与实现存在漂移

源码核对发现两处公开说明不完全一致：

- `dist/README.md` 仍描述 GPU-based shader preparation，但实现是 GPU-free no-op preparation，且 `package-release` 要求 bundle 存在（`dist/README.md:26-46`、`scripts/prepare-shaders:1-3`、`scripts/prepare-shaders:83-86`、`scripts/package-release:168-171`）。
- `crates/moda-text/PROVENANCE.md` 称 harfrust 未 patch，但根 manifest 实际 patch vendored harfrust，patch note 记录 Bengali below-base 修复（`Cargo.toml:40-42`、`vendor/harfrust/MODA-PATCH.md:8-18`）。

因此分析必须以代码和 patch note 为准，不能把单一文档段落当成完整事实。

### 17.8 profile 只暴露用户意图，技术选择留在 renderer

`Profile` 只允许用户调整 `seed`、`samples`、`denoise`；precedence 是 built-in defaults < profile < explicit call values，technique controls 不属于 scene authoring（`crates/vork-scene/src/v2/profile.rs:1-27`、`crates/vork-scene/src/v2/profile.rs:89-98`）。

源码中的 level/sample 映射为：draft level 0 / 4 samples，final level 1 / 8，path level 2 / 64，previs level 3 / 4；没有 fast denoiser 时 draft/final 默认提升到 16/32 undenoised samples（`crates/vork-scene/src/v2/constants.rs:5-16`、`crates/vork-scene/src/v2/render.rs:161-205`）。

“raster”不等于“没有 GPU ray”：raster settings 仍可选择 ray shadows、ray/environment reflection、ray refraction 和 ray GI（`crates/vork-scene/src/v2/render.rs:335-449`）。

### 17.9 display、denoise 与 readback 是独立交付层

display program 每个 output pixel 执行一次，接受 XYZ D65 或显式 display-tagged code values，支持 sRGB、Display P3、Rec.2100 PQ/HLG、8/16-bit quantization 和 deterministic dither；raw EXR 绕过 display encoding（`crates/vork-render/src/display_program.rs:94-126`、`crates/vork-render/src/display_program.rs:534-681`、`crates/vork-render/src/output_device.rs:50-133`）。

OIDN 2.5.1 是动态加载边界，支持 GPU/CPU、Vulkan external-memory/Metal buffer sharing、CPU staging fallback、HDR guides 和 rejection feedback（`crates/vork-render/src/denoise.rs:1-303`、`crates/vork-render/src/denoise/gpu.rs:1-180`）。

`FrameReadback::unpack` 解码 color、RGBA16、depth/ID、normal、motion、float planes、AOV、camera、exposure 和 timing；CPU writer 再负责 PNG/EXR/video 和 metadata（`crates/vork-render/src/frame.rs:498-650`、`crates/vork-render/src/png_output.rs:193-409`）。

因此 render、transport、display、denoise、readback、encode 是不同边界。WebView 设计也必须保留这种分层，不能把一个 canvas draw 当作全部交付。

## 18. 源码核对：能力边界与沙箱

### 18.1 vork 保护的是正确性，不是 hostile scene 的主机沙箱

源码 admission 会检查 file-backed source 是可读 regular file，并收集 audio、buffer、asset、image、program、library 等依赖；但它使用 `base.join(file)` 解析路径，没有看到统一的 root confinement/allowlist 检查（`crates/vork-render/src/lib.rs:1625-1644`、`crates/vork-render/src/lib.rs:1646-1655`、`crates/vork-render/src/lib.rs:1687-1719`、`crates/vork-render/src/lib.rs:1816-1823`）。

source admission 是 reachability-based：unreachable unused program/image 不会打开；`metadata()` 会跟随 symlink，因此 readable regular-file target 的 symlink 可被接受（`crates/vork-cli/tests/source_admission.rs:17-44`、`crates/vork-render/src/lib.rs:1646-1654`）。

Slang authored program 可以读取 include dependencies，compiler 本身是 native subprocess；reserved-name 和 WGSL validation 限制 compiler/kernel namespace，但不等于 OS sandbox（`crates/vork-slang/src/lib.rs:137-185`、`crates/vork-slang/src/identity.rs:743-779`）。

output path 由 CLI/SDK 提供，renderer 会 lock、invalidate 和写入 destination namespace；这是输出所有权与事务保护，不是限制用户只能写某个目录（`crates/vork-render/src/output_run.rs:178-265`）。

SDK writer 拒绝 destination symlink，是为了避免原子替换写错目标；它不限制 source asset 路径，也不构成 runtime sandbox（`packages/ts/src/index.ts:68-80`）。

### 18.2 确实存在一条明确网络边界

scene 的 `$schema` 字段被明确标记为 editor metadata，renderer 不会 fetch（`crates/vork-scene/src/v2/mod.rs:83-86`）。在已检查的 scene admission 路径中，没有看到由 `$schema` 或普通 scene 字段触发的通用网络 API。

但这不代表整个原生进程没有网络能力：媒体工具、远程资产和外部依赖属于宿主环境。准确说法是：**scene 本身不是通用网络程序接口，但 vork 没有把宿主进程放进能力沙箱。**

### 18.3 Moda 的 live-code sandbox 被明确移除

本地 Moda port 的 provenance 说明 `moda-code` live generators through Moda's code sandbox 没有移植（`crates/moda-scene/PROVENANCE.md:11-16`）。因此不能把 Moda 上游的 sandbox 属性误认为 vork 当前具备。

### 18.4 对新引擎的直接含义

vork 假设 Agent 运行在可信本地环境。它可以读取宿主文件、启动 compiler、访问 GPU driver 和写输出。WebView/Wasm 不能复制这个信任模型。

新引擎必须把能力显式交给 WebView host broker：

```text
Wasm core: no ambient fs / network / subprocess / native GPU authority
    |
    v
WebView host: user-approved files, URLs, downloads, WebGPU device, canvas
    |
    v
Self-developed renderer: fixed WGSL modules / optional bounded program ABI
```

这不仅是安全改进，也是 WebView 可用性的必要条件。

### 18.5 没有全局资源 quarantine

vork 有很多局部限制：JSON depth/stack、sample/device limits、compiler analysis budget、spectrum window 等，但没有覆盖整个操作的 byte/CPU-time/wall-time/memory/subprocess/tenant quota。session 使用无界 `read_line()`，scene file/stdin 也会整体读入（`crates/vork-cli/src/session.rs:328-350`、`crates/vork-render/src/lib.rs:1493-1500`）。

render destination 是 operator-supplied path，3D 路径没有通用 source/output alias refusal，因此 `--out` 可能指向已 admitted input，取决于 OS permissions。footage environment preprocessing 有 inode alias 保护，但 still-image preprocessing 只做 lexical inequality 检查（`crates/vork-render/src/shot.rs:682-772`、`crates/vork-std/src/environment.rs:206-215`、`crates/vork-std/src/environment.rs:338-379`）。

进程也不是 network-isolated：除 host tools 外，update notifier 可能每天访问固定 npm registry；它不发送 scene data，redirect/retry 被禁用，响应有界，并可通过 `CI`/`VORK_NO_UPDATE_NOTIFIER` 关闭（`crates/vork-cli/src/update_notice.rs:13-16`、`crates/vork-cli/src/update_notice.rs:156-262`）。没有发现 scene-driven 通用网络 API，但这不等于主机进程隔离。

## 19. 设计讨论稿：从 vork 哲学到 MoonBit/Wasm

本节是讨论选项，不是实现计划，也不代表现有 `agentfield` 原型已被接受。

### 19.1 不可妥协的约束

1. 最终产品仍必须输出可比较的 3D/VFX 图像与动画，不能只有结构化状态。
2. 运行位置是 WebView，不是原生窗口或 CLI。
3. 核心使用 MoonBit/Wasm。
4. WebGPU 是首选 GPU 后端；WebGPU 不可用时降级到自研 WebGL2 后端。禁止使用 Canvas2D 作为渲染方案，CPU 仅可用于无渲染的协议/状态测试。
5. 核心与渲染器自研，不引入 Three.js、Babylon.js、PlayCanvas 等引擎；现有技术只用于底层桥接。
6. Agent 操作必须形成“写入 → 校验 → 渲染 → 观察 → 修订 → 交付”的闭环。

### 19.2 应该保留的 vork 原则

| vork 原则 | 新引擎对应机制 |
|---|---|
| typed authority | MoonBit 内部 typed world + closed command schema |
| install-time admission | command apply 前做容量、数值、资源、能力检查 |
| retained execution state | Wasm 保留 world/tick/sequence/query/replay |
| render plan | MoonBit 输出确定性 Draw/Compute Plan |
| pixels + structured feedback | WebGPU 输出 + observe/query/events/receipts |
| staged revisions | candidate state/hash 验证后再 publish |
| deterministic receipts | state hash、plan hash、command sequence、output metadata |
| generated help | 从 MoonBit command/schema 生成 Agent 可发现接口 |
| explicit quality contract | realtime / still / high-quality 档位明确 omissions 和预算 |
| output transaction | 宿主显式 completion receipt，不能把 framebuffer 有像素当作成功 |

### 19.3 不应照搬的实现

- 原生 Rust/Slang/Vulkan/Metal 技术栈；
- vendor wgpu 与驱动 workaround；
- 任意宿主文件路径和 subprocess 权限；
- 依赖 exact native toolchain 的运行时 program compile；
- 把 CPU Vulkan 当作默认兼容层；
- 假设所有 WebView 都有硬件 ray query 或 native encoder。

### 19.4 “相反方向”的三种可讨论解释

#### 方案 A：封闭 Intent ISA

Agent 只能调用有限 typed intents，如 spawn、set camera、emit、simulate、query；渲染器和 shader 完全固定。

- 优点：最安全、最易确定性、最适合 WebView。
- 缺点：表达上限低，难以覆盖 vork 的自定义材质、光传播和 film response。
- 适用：如果目标是稳定的 Agent 场景工具，而不是开放 VFX 平台。

#### 方案 B：Typed Scene IR + 固定 WGSL 程序库

Agent 编写 typed intent/scene IR；MoonBit 将其 lower 为 Draw/Compute Plan；自研 WebGPU renderer 使用固定 WGSL 模块，程序库覆盖 material、camera、light、post 等扩展点。

- 优点：兼顾表达力、安全性和可缓存性；无需在浏览器引入 Slang。
- 缺点：需要设计稳定的 IR/ABI 和程序库边界。
- 适用：作为“思想相似、实现相反”的平衡候选。

#### 方案 C：受限 WGSL Program ABI

允许 Agent 提交受限 WGSL，通过固定 bind group、uniform、resource mask 和 validation 接入。

- 优点：最接近 vork 的可编程哲学，表达上限高。
- 缺点：浏览器 WGSL 编译、跨驱动确定性、资源限制和恶意/失控 program 的 admission 都更难。
- 适用：作为后续高级扩展，不宜作为第一版核心。

### 19.5 WebGPU 优先、WebGL2 降级的渲染路线

不能假定 WebView 的 WebGPU adapter 提供 vork 所依赖的 hardware ray-query/path transport 等价能力；新引擎必须按实际 WebGPU feature set 设计，而不是把原生路径直接搬入浏览器。

后端选择固定为：

```text
WebGPU available -> self-developed WebGPU/WGSL renderer
WebGPU unavailable -> self-developed WebGL2 renderer
CPU -> protocol/state tests only, no Canvas2D renderer
```

WebGPU 主路线的可选实现：

1. **GPU raster + analytic lighting + post**：稳定、实时、覆盖大多数产品级场景，但物理效果有限。
2. **Visibility buffer + compute shading**：把几何可见性与材质解耦，接近 vork 的 decoupled 思想。
3. **WGSL compute software BVH path tracer**：可做高质量离线 still/animation，但成本高、需严格工作预算。
4. **混合路线**：实时 raster 预览，导出时启用 compute path/高质量 shader。

WebGL2 降级不是 Canvas2D 软件光栅化，而是 raw WebGL2 GPU backend：复用同一 MoonBit Draw/Compute Plan、mesh/material 数据和相机语义，使用自研 GLSL/WebGL2 资源管理；不支持 compute/ray 的效果必须明确降级或拒绝，不能静默改变结果。两个后端共享 receipt、query、replay 和 completion 语义。

### 19.6 建议的讨论顺序

1. 先确定 Agent authoring 边界：A、B 还是 C。
2. 再确定输出质量目标：实时预览、高质量 still、动画交付分别需要什么。
3. 再定义 MoonBit core 与 WebGPU renderer 之间的稳定 plan ABI。
4. 再定义 WebView host capability broker 和 completion receipt。
5. 最后才讨论项目结构、代码实现和测试。

在这些决策达成一致前，不继续扩展现有原型。

## 20. 当前分析状态

本文已完成 vork 的源码级主链路分析：渲染骨架、GPU 资源与 pass、Slang/程序边界、Agent 会话与修订、help、SDK/输出事务、原生运行时与能力边界，并给出了 MoonBit/Wasm 的设计讨论选项。

渲染、原生运行时、Agent 工作流和文档审计均已返回并合并；审计指出的 5 类阻塞语义问题已修正，遗漏的 hybrid transport、frame recovery、specialization、依赖快照、structural diff、delivery identity、exact time 和资源边界已补入。当前 287 处引用通过存在性与行号检查，21 个主章节编号连续，无占位符或过期待核对状态。

## 21. 目标对齐与完成审计

| 用户要求 | 当前交付物与证据 | 状态 |
|---|---|---|
| 深入分析 vork 实现方式 | 第 9、12、14、15、16、17 章覆盖 install、frame graph、material/surface、raster/ray/path、Slang、SDK、output、runtime | 已完成主体 |
| 分析设计哲学 | 第 2、4、10、10.1、14.11、19 章区分公开契约、源码事实、架构推断和 tradeoff | 已完成主体 |
| 分析 Agent 操作思路 | 第 11、13、15、16 章覆盖 init/check/open/render/ask/revision/reuse/help/output receipt | 已完成 |
| 先出文档再讨论 | 本文即分析文档；第 19 章才是 MoonBit/Wasm 设计选项 | 已满足顺序 |
| 再看如何设计/实现 MoonBit/Wasm | 第 19 章给出 A/B/C authoring 边界、WebGPU 渲染路线和讨论顺序 | 已完成讨论稿，未做最终决策 |
| 不能把 Canvas2D 当主方案 | 第 3.2、19.5 章明确 vork Canvas 是 GPU 场景图；新引擎 WebGPU 优先、WebGL2 降级，不使用 Canvas2D | 已满足 |
| WebView-only | 第 18.4、19.1 章定义 Wasm 无 ambient 能力、host broker | 已满足设计约束 |
| MoonBit/Wasm core | 第 19.2、19.6 章定义 core ownership 与 plan ABI 边界 | 已满足设计约束 |
| WebGPU/GPU 优先 | 第 19.1、19.5 章规定 WebGPU 优先、WebGL2 GPU 降级；CPU 仅协议/状态测试 | 已满足设计约束 |
| 核心与渲染器自研，不引入其他引擎 | 第 19.1、19.3 章明确不引入 Three/Babylon/PlayCanvas，只使用底层桥接 | 已满足设计约束 |
| 不直接开始开发 | 任务 #4/#5 保持 pending；本文不含实现代码 | 已满足当前阶段 |
| 源码引用可核查 | 287 处 `file:line` 引用通过存在性和行号审计 | 已通过 |
| 独立交叉验证 | 渲染、运行时、Agent 工作流、文档审计均已返回并合并 | 已通过 |

完成定义：所有“未完成”项归零，文档审计无阻塞性事实错误，且最终回复只提交分析文档和设计讨论，不把原型当成已认可方案。
