# AgentField 引擎设计：Space–Time–Render 与受控 RSI

- 状态：设计讨论稿，未获实现授权
- 前置分析：`docs/vork-source-analysis.md`
- 目标平台：WebView
- 核心：MoonBit / Wasm
- 渲染：自研 WebGPU/WGSL 优先，自研 WebGL2 兜底；像素只经图形 API 生产，引擎不选择底层是硬件还是软件实现
- 明确禁止：Canvas2D 渲染、第三方引擎/渲染框架、自带软件光栅器（Wasm 只做结构与场的求值，不生产像素）
- 与 vork 的关系：借鉴核心哲学与 Agent 闭环，不复刻或迁移其协议、Slang ABI、原生运行时

## 1. 设计目标

AgentField 要解决的不是“如何让 Agent 调几个 3D API”，而是：

> 让 Agent 用可验证的数学结构描述空间与时间，由 Wasm 编译成确定性执行计划，再由 GPU 完成像素生产，并通过结构化观察持续修订。

最终产品必须输出：

- 可比较的 3D/VFX 图像；
- 可比较的动画与时间演化；
- 可查询、可重放、可审计的状态与执行回执。

非目标：

- 复刻 vork 的 API-v2 JSON、Slang 程序接口或原生 Vulkan/Metal 运行时；
- 在 WebView 中运行任意 native shader compiler；
- 自带软件光栅器，或用 Canvas2D 冒充图形 API 渲染；
- 第一版就允许无边界自治 Agent 自改引擎或无限递归。

### 1.1 硬约束

- WebGPU 是首选后端；
- WebGPU 不可用时使用自研 WebGL2 兜底后端，两者都不可用时明确报错；
- 禁止使用 Canvas2D 作为渲染方案；
- Wasm 只做世界、时间与场的求值以及协议/状态测试与评分，不生产像素；后端由硬件还是软件实现由平台决定，引擎不替平台选择，适配器信息只是环境事实，不作策略输入；
- 核心与 renderer 自研，不引入第三方引擎或渲染框架；
- 引擎实现代码全部使用 MoonBit，不手写运行时 JS/TS；
- JS 仅允许作为 MoonBit 编译产物、浏览器 API 绑定或构建/测试工具；
- vork 只作为哲学参考，不复刻或迁移其协议。

## 2. 核心哲学：先结构，后像素

用户提出的初步思想可以完善为五条原则：

1. **空间是一等结构**：对象不是临时 draw call，而是具有拓扑、变换、边界、材质和空间关系的数学实体。
2. **时间是一等结构**：动态不是“每帧改位置”，而是绑定到稳定空间实体的轨迹、轨道、参数曲线或状态演化。
3. **先求值，再渲染**：Wasm 先把空间结构和时间结构编译成某一时刻的 Frame Plan，GPU 只消费计划。“完整结构”只对声明的有界 scene/time domain 完整，不 eager 计算所有未来帧、LOD 或像素；tessellation、visibility、sampling、shading 是显式记录的渲染近似。
4. **像素与结构同源**：图像、query、bounds、hash、replay 都来自同一个 world/temporal evaluation。
5. **修订是受控搜索**：Agent 的每次修改都是 candidate revision，经过校验、观察和评分后才发布。

2026-12-04，用户把这条哲学收成一句话，作为此后一切工作的准绳：**时空结构——对我们而言，静态就是空间结构，动态就是时空结构。** 建模是把空间结构做细（网格、材质场、骨骼的绑定姿态），动画与模拟是把姿态写进时空结构（轨道、状态时间、穿过结构的光线），渲染与物理规则是对这两类结构的求值与保障。同日用户定下引擎的定位：不是游戏引擎，而是更底层的建模、渲染和物理规则保障引擎（见 [`agentfield-next-version-design.md`](agentfield-next-version-design.md) §18.1）。

对应流程：

```text
Intent
  -> Spatial IR
  -> Temporal IR（仅动态内容需要）
  -> Validate / Admit
  -> Evaluate Space-Time Snapshot
  -> Frame Plan
  -> WebGPU or WebGL2 Pixel Production
  -> Observe
  -> Revise / RSI
  -> Deliver Receipt
```

## 3. 三层核心模型

### 3.1 Space：空间结构

Space 描述“世界在某一时刻是什么”。

建议包含：

- **实体**：analytic primitive、mesh、curve、implicit field、group、instance、camera、light、material；
- **拓扑**：点、线、三角形、参数曲面、隐式曲面、实例关系；
- **变换**：TRS、层级、局部/世界矩阵、法线变换；
- **空间属性**：AABB、包围球、BVH、visibility mask、ray mask、spatial query index；
- **材质属性**：颜色、粗糙度、金属度、发射、透明度、程序化材质参数；
- **稳定身份**：实体 ID 不随渲染顺序变化。

Space 的核心不变量：

- 每个实体有稳定 ID；
- 每个实体有可计算的 bounds 或明确的 unbounded 标记；
- 拓扑变化产生新的 spatial revision；
- 纯数值/变换变化可以在同一 spatial topology 上更新。

### 3.2 Time：时间结构

Time 描述“空间如何变化”。

建议区分三类时间机制：

1. **轨迹时间**：位置、旋转、缩放、相机、灯光、材质参数的轨迹/轨道；
2. **程序时间**：解析函数、周期运动、噪声、流场、约束求解；
3. **状态时间**：固定步长 simulation、粒子、刚体/软体、GPU compute state。

Time IR 至少包含：

- clock 与 domain；
- track / trajectory / procedural function；
- fixed timestep 与采样规则；
- seed 与初始状态；
- checkpoint 与 replay 规则；
- temporal hash。

关键约束：

- 时间只能绑定稳定 spatial ID；
- 同一 seed + command sequence + sample request 必须得到同一 snapshot；
- topology 变更不能被普通 track 隐式完成；
- GPU simulation 与 Wasm timeline 之间要有明确 canonical tick。

### 3.3 Render：像素生产

Render 描述“如何把 snapshot 变成像素”。

Logical Frame Plan 是 Space 与 Time 的唯一渲染接口，包含：

- evaluated entities；
- camera、light、environment；
- draw commands；
- compute commands；
- material/resource descriptors；
- diffusion operator ID 与参数（仅 Scatter-Diffusion 模式）；
- culling/query targets；
- quality profile；
- backend capability subset；
- output channels；
- plan hash。

GPU renderer 不解析 Agent 文档，不理解 vork scene，也不直接修改 world。它只执行由 Logical Frame Plan lowering 出的 Backend Commands。

### 3.4 Scatter-Diffusion Surface/Volume

Scatter-Diffusion 是 Render 的补充模式，用于粒子、烟雾、流体、毛发、软组织等难以用硬表面 mesh 表达的结构。

首版采用**确定性、非 ML**的散点场扩散：

```text
Snapshot
  -> emit scatter samples (position/normal/density/material/velocity)
  -> scatter into 2D/3D grid
  -> deterministic diffusion operator
  -> density/normal/color reconstruction
  -> surface or volume shading
  -> pixels
```

架构保留可替换的 `DiffusionOperator` 接口，但当前只实现固定数学算子，例如有限差分 stencil、anisotropic diffusion、edge-aware filter、normal reconstruction。

当前已实现自研卷积残差扩散算子（3×3 conv 1→6 tanh → 3×3 conv 6→6 tanh → 空洞 3×3 conv 6→6 tanh（dilation 2）→ 1×1 conv 6→1 线性 + 残差），并作为可选、有界 operator 接入运行时：

- 不接入现成扩散模型、预训练权重或外部模型 API；
- 使用归一化 24-bit LCG 噪声、权重共享卷积（含 dilation-2 空洞层，有效感受野 9×9）、手写全卷积反向传播与 Adam 优化器，输出为对输入场的修正量（clamp 到 [−1,1]）；
- 参数 hash 提供确定性模型身份，支持同输入重放与训练前后比较；
- 输入/输出、工作预算、数值范围和 cache identity 均进入 ABI；
- WebView demo 已展示 initial/best/final/average loss、noisy/denoised MSE、质量门禁与模型 hash；
- 727 参数 checkpoint（version 3）支持有界导出/校验恢复，参数 hash 与去噪结果可确定性往返，并进入 PNG receipt；
- 训练课程每 epoch 8 个样本（clean、0.12/0.24/0.35 独立噪声、0.18/0.35 空间相关噪声，以及 4-pixel checker / 3-pixel stripe 两个程序化纹理目标），学习率 0.002、默认 512 epochs；16×16 golden field 上真实 WebView 以 4×64 epochs 分段训练：initialLoss `0.0140033` → finalLoss `0.0058239`，去噪 MSE ratio `0.2049`；程序化 checker 场 ratio `0.3979`；24×24 大场 32 epochs / 9.2 s，去噪 ratio `0.2415`。
- 网络可直接以引擎上传纹理作为训练目标：`diffusionTextureField(textureId)` 将 TextureStore 中的 RGBA 按 `(0.2126·R + 0.7152·G + 0.0722·B)/255` 转为 [0,1] Float 场，`diffusionLearnTexture(textureId, epochs, seed)` 以该纹理尺寸/亮度场调用同一卷积训练器；未知 texture id 返回 −4，场样本超过 4096 返回 −5。真实 WebView（16×16 彩色纹理，128 epochs 按 2×64 分段）：亮度场与 JS 期望值 maxDiff `7.1e-8`，loss `0.0142330` → `0.0065402`，noisyMse `0.0129773` → denoisedMse `0.0028700`（ratio `0.2212`），727 参数 checkpoint 往返 hash 一致且恢复后去噪 maxDiff 0，plan version 23、GL error 0。多纹理课程训练已接入：`diffusionLearnTextures(textureIds, epochs, seed)` 接受 1–8 个上传纹理，每个 pass 内按 `seed + epoch·count + index` 的确定性种子逐纹理各训练 1 epoch，返回聚合 initial/best/final/average loss；未知 id 返回 −4，空集合、超过 8 个或任一纹理超过 4096 样本返回 −5。Node 门禁（两条 12×12 纹理、64 passes）：未训练去噪 ratio A `0.9847`/B `0.9958` → 训练后 `0.2469`/`0.1625`（均 < 0.8 且优于未训练 25% 以上），`finalLoss < initialLoss`，失败调用不改变参数 hash，相同上传与种子重放 hash/输出一致。真实 WebView 以 2×32 passes 分段训练同一集合：finalLoss `0.0065748` 与 Node 单次 64-pass 逐位一致，训练后 ratio 与 Node 数值逐位相同，727 参数 checkpoint 往返 maxDiff 0，textureCount 2、plan 23、GL error 0。最大边界场基准（64×64 = 4096 样本，程序化径向波/渐变/余弦纹理，8 epochs）：Node `finalLoss` `0.0148006` → `0.0123002`（< 0.85·initial，门禁），去噪 ratio `0.759`；真实 WebView 按 2×4 epochs 分段，首个 epoch loss 与 Node 逐位一致（`0.0148006`），最终 `0.0117683`，去噪 ratio `0.7643`，checkpoint 727 参数往返 maxDiff 0，textureCount 3、plan 23、GL error 0。材质通道目标已接入：`diffusionTextureField(textureId, channel?)` / `diffusionLearnTexture(textureId, epochs, seed, channel?)` 支持 channel 0=luminance（默认）、1=R、2=G、3=B、4=A（原始通道 /255），非法通道返回 −5。Node 门禁（8×8 纹理）：G/B 通道场逐样本与 `pixel/255` 一致（maxDiff < 1e-6）、A 通道恒为 1、默认参数等于 luminance、channel 5/−1 返回 −5 且不训练；96 epochs G 通道训练 loss `0.012794` → `0.007742`、去噪 ratio `0.320`，48 epochs B（棋盘）通道 loss `0.012164` → `0.008133`，同种子重放 hash 一致。真实 WebView（12×12 纹理）：G 通道场 maxDiff `3.0e-8`、R 通道逐样本精确、非法通道 −5，2×32 epochs G 通道训练 loss `0.0149066` → `0.0073811`、去噪 ratio `0.2648`，checkpoint 往返 maxDiff 0、plan 23、GL error 0。

## 4. IR 分层与权威状态

Receipt 是执行证据，不是 IR 层；Observation 与 Receipt 也不拥有世界权威。

| 层 | 权威内容 | 主要所有者 | 是否跨帧保留 |
|---|---|---|---|
| Intent | Agent 的 typed commands / candidate revision | MoonBit core | 是 |
| Spatial IR | topology、entities、spatial relations、materials | MoonBit core | 是 |
| Temporal IR | tracks、trajectories、simulation schedule、seed | MoonBit core | 是 |
| Snapshot | 某时刻 evaluated space-time state | MoonBit core 或显式声明的 canonical simulator | 帧级 |
| Logical Frame Plan | backend-neutral passes、resource manifest、camera、quality/output requirements | MoonBit core | 帧级 |
| Backend Lowering | WebGPU/WebGL2 executable commands、bind groups、pipeline variants | Backend adapter | 帧级/缓存 |
| Render State | GPU buffers、textures、pipelines | WebGPU/WebGL2 host | 是 |
| Observation | pixels、query、metrics、warnings、timings | Host + core | 是 |
| Receipt | state/plan hash、backend、quality、completion | Host + core | 是 |

原则：

- Agent 修改 Intent，不直接修改 Render State；
- Spatial/Temporal IR 是 world authority；
- Logical Frame Plan 是 core 与 backend 的稳定边界；
- Backend Lowering 是 executable derivative，不假装两种后端执行相同工作；
- GPU Render State 是缓存，不是世界真相。

### 4.1 Logical Frame Plan 与 ABI

Logical Frame Plan 必须是版本化、线性、可校验的后端中立计划：

- 只传输标量、固定记录和连续 buffer；
- 不把 MoonBit GC 对象引用暴露给 JavaScript；
- header 包含 protocol version、frame ID、tick、width/height、quality；
- entity/material/camera/light 使用稳定整数 ID；
- pass/resource/query/output 使用明确 record type 和 exact-length；
- resource 使用 opaque ID + generation，host 映射到 WebGPU/WebGL2 资源；
- plan hash 在传输前计算，host 把输入视为不可信并重新校验；
- 避免数千次 Wasm→JavaScript callback，传输有界 buffer 或 memory range。

Backend Lowering 再把逻辑计划转成：

- WebGPU command、bind group、pipeline variant；
- WebGL2 draw、VAO、UBO、texture、program variant。

两者共享 core 和逻辑语义，但不共享 executable command format。

## 5. Agent 写入协议

第一版建议使用 **AgentField Intent Protocol**，不复刻 vork 协议。

Intent 应覆盖：

- 创建/删除 spatial entity；
- 设置 transform、material、camera、light；
- 创建 mesh/analytic/implicit geometry；
- 创建 track、trajectory、procedural motion；
- 创建 fixed-step simulation；
- 设置 quality/output/query；
- 提交 candidate revision；
- 请求 observe/replay/deliver。

设计原则：

- typed command，未知字段/opcode 拒绝；
- 单条 command 原子；
- 所有外部资源通过 host capability broker；
- 不直接接受任意 GPU program；
- 后续如需程序化材质，再单独设计受限 WGSL/GLSL ABI。

## 6. 生命周期：Write → Validate → Render → Observe → Revise → Deliver

### 6.1 Write

Agent 提交 intent command 或 candidate revision。

core 生成：

- command sequence；
- candidate spatial/temporal hash；
- changed entity/track 列表。

### 6.2 Validate / Admit

校验分四层：

1. **协议层**：opcode、长度、类型、数值范围；
2. **结构层**：拓扑、bounds、依赖、环、稳定 ID、temporal domain；
3. **资源层**：entity/vertex/instance/texture/compute 预算；
4. **后端层**：WebGPU/WebGL2 feature、quality profile、output channel 是否支持。

失败语义：

- required capability 不支持：拒绝并给出 remediation；
- optional approximation：允许但产生 structured warning；
- 不静默丢效果。

### 6.3 Evaluate

Wasm 执行：

- spatial graph evaluation；
- temporal sampling；
- transform/bounds/BVH 更新；
- camera/light evaluation；
- culling 与 query；
- Frame Plan 生成。

动态规模较大时，WebGPU compute 可以承担 deformation/simulation，但 canonical state、tick 和 receipt 仍由 core 协调。

发布采用两阶段：

1. **Prepare**：生成 candidate core state、Logical Frame Plan、Backend Lowering 与必要 GPU resources；失败不触碰 incumbent；
2. **Publish**：校验 candidate hashes 后原子切换 revision；旧资源在不再被 in-flight frame 引用后释放。

device loss 保留 authored revision，但把 installation 标为 stale；恢复时从 revision 重装，不把部分 GPU state 当作世界真相。

### 6.4 Render

后端选择与锁定：

```text
session start:
  WebGPU adapter/device + required features -> WebGPU
  WebGPU unavailable/init failure -> WebGL2
  neither GPU backend works -> unavailable

session runtime:
  backend pinned; no silent switching
```

如果 WebGPU 已初始化但缺少当前 quality 的 required feature，必须拒绝或显式选择兼容 WebGL2 profile，不能静默切换。device/context loss 保留 authored revision，但把 installation 标记为 stale，恢复时重装。

GPU 执行 Backend Commands，返回：

- pixels/output channels；
- GPU timing；
- warnings/errors；
- optional query readback。

### 6.5 Observe

观察包括：

- 像素/缩略图/动画 contact sheet；
- spatial query、ray query、bounds、inside fraction；
- state hash、plan hash、tick、sequence；
- temporal continuity metrics；
- performance/memory budget；
- backend 与 quality receipt。

### 6.6 Revise

Agent 根据 observation 提交新 candidate。

core 比较 candidate 与当前 revision，只有通过 validation/evaluation 的 candidate 才 publish。

### 6.7 Deliver

交付不是“canvas 有像素”，而是：

- output 完成；
- 新鲜 receipt；
- state/plan hash；
- backend/quality/settings；
- warnings、timings、query results；
- replay 所需 command sequence/seed。

## 7. 空间结构设计细化

### 7.1 几何表示

建议第一版采用混合几何：

- **Analytic**：box、orb、plane、cylinder、capsule；
- **Mesh**：静态/动态 triangle mesh；
- **Curve**：用于轨迹、管线、文字轮廓；
- **Implicit**：SDF/field，用于 VFX 和高级形状，但明确高成本。

不要求第一版同时实现所有表示，但 IR 必须预留统一 bounds/query/render 接口。

### 7.2 空间索引

- 小场景：Wasm 线性遍历 + AABB；
- 中场景：Wasm BVH；
- 大场景：GPU compute 或 transform feedback 更新可见集；
- WebGL2 无 compute 时，由 Wasm 更新动态几何并上传，效果/规模按能力降级。

### 7.3 Query

Query 与渲染共享同一 snapshot：

- ray-AABB / ray-triangle / ray-sphere；
- point containment；
- projected bounds；
- nearest/visible entity；
- temporal sample query。

Query 不是读取 GPU 像素，而是查询 evaluated world；GPU-dependent state 若不可确定，必须明确 unavailable。每个 query 必须绑定 snapshot ID 与 camera；geometric query 由 Wasm 返回，occlusion-dependent query 必须等待对应 frame 完成并做 GPU ID readback，否则返回 unavailable。

## 8. 时间结构设计细化

### 8.1 静态与动态分阶段

```text
Static:
  Intent -> Space -> Validate -> Snapshot -> Frame Plan

Dynamic:
  Intent -> Space -> Time -> Validate -> Sample(t) -> Snapshot -> Frame Plan
```

这保证动态内容不是“没有空间结构的动画”，而是空间结构与时间结构的组合。

### 8.2 轨迹模型

- keyframe track；
- parametric curve；
- orbit/path；
- procedural function；
- constraint/spring/simulation。

每条轨迹绑定稳定 entity/property，支持 domain、loop、clamp、reverse、time offset。

### 8.3 确定性

- fixed timestep；
- seed 独立于 frame/slot；
- exact time request；
- command sequence 可重放；
- checkpoint 可选；
- GPU/WebGL2 后端差异进入 receipt，不假装跨驱动逐位一致。

### 8.4 GPU simulation 的权威边界

默认采用 **Wasm 参考 simulator** 作为 canonical truth；GPU compute 只能作为加速器，且在 initial state、kernels、tick order、checkpoint 和 backend identity 进入 replay envelope 并通过等价测试后，才可声明 GPU-canonical。

GPU compute 可以执行 particle/field/deformation，但必须遵守：

- core 决定 canonical tick 与 initial seed；
- render 不能偷偷推进 simulation tick；
- seek/replay 从 initial state 重放或从已验证 checkpoint 恢复；
- checkpoint 只在 tick boundary，带 state digest；
- WebGL2 无 compute 时，simulation 由 Wasm 执行或明确不支持；
- GPU 与 Wasm 的数值差异进入 receipt，不伪装成跨后端一致。

### 8.5 时间派生属性

动态结构除位置轨迹外，应能查询：

- velocity；
- acceleration；
- arc length；
- tangent/normal frame；
- loop phase；
- temporal continuity 与突变风险。

这些属性来自同一 Temporal IR，而不是 renderer 猜测。

## 9. Wasm 与 GPU 的职责边界

| 工作 | Wasm core | WebGPU | WebGL2 |
|---|---|---|---|
| Intent decode/validate | 主 | 不参与 | 不参与 |
| Spatial math/BVH/query | 主 | 可选大规模并行 | Wasm 主 |
| Temporal sampling | 主 | canonical simulation 可选 | Wasm 主 |
| Geometry deformation | 小/中规模主 | compute 主 | Wasm/vertex shader |
| Culling | 小场景主 | compute/indirect | Wasm/CPU plan |
| Raster/shading/post | 不参与（不自带软件光栅器） | 主 | 主 |
| Path/high-quality transport | 规划 | WGSL compute/软件 BVH | 第一版不支持或明确近似 |
| Pixel readback | 不参与 | 输出/诊断 | 输出/诊断 |
| Receipt/hash/replay | 主 | 提供 timing/error | 提供 timing/error |

原则：

- Wasm 最擅长的是确定性计算、结构规划、query、hash 和 RSI 评分；
- 图形 API（WebGPU / WebGL2）最擅长的是像素、并行 deformation/simulation、shading 和 post；
- 不把所有几何计算塞进图形 API，也不把像素工作放进 Wasm。

### 9.1 MoonBit 实现边界

“全链路 MoonBit”约束的是**引擎实现语言**，不是要求浏览器中只存在一个 `.wasm` 文件。推荐采用双产物、同语言架构：

```text
MoonBit core / wasm package
  -> engine.wasm
  -> 权威 world、protocol、query、hash、Install Manifest、Frame Request

MoonBit JS-backend runtime / browser package
  -> runtime.js（编译器生成）
  -> Wasm bridge、WebGPU/WebGL2 renderer、资源生命周期、交互、RSI、UI、delivery

Browser APIs
  -> GPUDevice/GPUAdapter/WebGL2RenderingContext/DOM/Promise/Blob
```

具体边界：

- `core` 保持后端无关，并继续产出 Wasm；
- `wasm` 只导出稳定 scalar/binary ABI 和线性 memory；
- `runtime` 使用 MoonBit JS backend，通过 `#external` 持有浏览器对象，所有 renderer 控制逻辑仍然是 MoonBit；
- `runtime` 加载 `engine.wasm`，通过二进制 memory view 与核心通信，不建立第二份权威 world；
- WGSL/GLSL 仍然是两种 GPU shader language，但 shader 选择、pipeline、bind group、uniform、pass、cache 与 retirement 均由 MoonBit 控制；
- TypeScript 不是开发语言，也不是构建步骤；MoonBit 生成的 `.d.ts` 不进入运行时，也不作为本项目 API 维护；
- `scripts/*.mjs`、Node 测试和静态服务器属于工具链，不属于引擎运行时。

#### 9.1.1 备选方案判断

| 方案 | 能否做到不手写 JS/TS | WebView/WebGPU 适配 | 判断 |
|---|---|---|---|
| MoonBit Wasm core + MoonBit JS-backend runtime | 能 | 直接使用浏览器对象与 Promise，工程路径最短 | **推荐** |
| MoonBit Wasm + 手写 JS WebGPU/WebGL2 binding | 不能 | 当前方案，binding 会膨胀成第二套 renderer | 淘汰 |
| MoonBit Wasm + 全部 GPU API 作为 imports | 能，但需大量 host imports | `externref` 能保存对象，不能直接访问属性/调用方法；异步与资源表更复杂 | 保留为后续纯 Wasm 控制面选项 |
| Wasm Component Model + 自定义 WIT GPU interface | 能 | Component Model 仍为 phase 1，主流浏览器无支持项；且没有可直接复用的标准 WebGPU WIT host | 不作为当前依赖 |
| MoonBit native/C + WebView bridge | 能 | native static archive 不能直接在 WebView 页面运行；需平台 IPC/native host，违背简洁 Web 部署 | 不采用 |

因此，JS 的存在只说明浏览器宿主 API 存在，不代表引擎逻辑必须用 JS 编写。禁止的是**手写 renderer、协议、RSI、交互与交付逻辑**，不是禁止 MoonBit 生成 JS。

#### 9.1.2 编译器实证

在 MoonBit `0.1.20261126` 上完成了一个独立 FFI spike：

- `#external` 声明 `GPUAdapter`、`GPUDevice` 与 opaque Promise；
- MoonBit 调用 `adapter.requestDevice()`；
- `moon build --target js --release` 成功生成 ES Module；
- 生成代码仅保留 FFI 调用与导出；
- Node mock 验证 GPU device opaque handle 原样返回，没有被复制或转换。

这证明 WebGPU 对象可以直接由 MoonBit JS backend 持有，当前手写 `webgpu-renderer.js` 不是技术必需。

官方依据：

- MoonBit FFI：`#external` 在 JS backend 映射为 JS value，在 Wasm backend 映射为 `externref`；C backend 的 external type 才是 `void*`。
- MoonBit JS backend 支持 ES Module 输出与 `#export_name`。
- `moonbitlang/core/async/js_async` 可桥接 JS Promise；GPU 生命周期也可先用显式 callback state machine 实现，避免依赖实验性 Wasm1 async。
- MoonBit native foreign library 输出静态 archive，不是浏览器可加载模块。
- WebAssembly 官方 feature 数据将 Component Model 标为 phase 1，Chrome/Firefox/Safari 的 browser feature 列表没有该项。

参考：

- <https://docs.moonbitlang.com/en/latest/language/ffi.html>
- <https://docs.moonbitlang.com/en/latest/toolchain/moon/package.html#js-backend-link-options>
- <https://docs.moonbitlang.com/en/latest/language/async-experimental.html#javascript-support>
- <https://www.moonbitlang.com/pearls/moonbit-jsffi>
- <https://webassembly.org/features.json>

## 10. WebGPU 与 WebGL2 后端契约

两个后端必须共享：

- Logical Frame Plan ABI；
- mesh/material/camera 语义；
- temporal snapshot；
- query 与 receipt；
- quality/omission 声明；
- completion 语义。

差异必须显式：

| 能力 | WebGPU | WebGL2 |
|---|---|---|
| Compute shader | 支持 | 不支持 |
| Storage buffer | 支持 | 不支持，使用 UBO/attribute/texture |
| Indirect draw | 支持 | 有限，主要由 Wasm 提交 draw |
| MRT/AOV | 支持 | 支持但格式/数量受限 |
| Float render target | 依赖扩展 | 依赖扩展 |
| Ray query/path | 依赖实际 feature，compute 可实现软件 BVH | 第一版不做完整 path |
| Dynamic topology | compute 可生成 | Wasm 生成并上传 |
| Scatter-Diffusion | compute scatter/diffuse/reconstruct | point sprite + blending + fullscreen pass，能力受限 |
| ML diffusion operator | 首版不启用 | 首版不启用 |
| MSAA | 支持 | 支持 |
| Timing query | 支持 | EXT_disjoint_timer_query 可选 |

WebGL2 是兜底后端，不是 Canvas2D。两个后端都经图形 API 工作，底层由硬件还是软件实现由平台决定，引擎不选择。无法支持的效果必须：

- 明确拒绝；或
- 进入已声明的近似 profile；
- 在 receipt 中记录 omitted/substituted effect。

## 11. 受控 RSI：Recursive Self-Improvement

这里将 RSI 解释为 **Recursive Self-Improvement**，不是让 Wasm 修改自身二进制，也不是无限递归。实现上是外层 iterative candidate loop，不是递归调用栈。

### 11.1 RSI 的目标

让 Agent 在预算内通过多轮 candidate 搜索改进：

- 构图；
- 几何/材质参数；
- 相机与灯光；
- 运动轨迹；
- 性能与质量平衡。

### 11.2 RSI 闭环

```text
Objective Spec
  -> Propose Candidate
  -> Validate
  -> Evaluate Snapshot
  -> Render Preview
  -> Observe Metrics
  -> Score
  -> Accept / Reject / Mutate
  -> Repeat within budget
  -> Final Deliver
```

### 11.3 Objective Spec

目标可以是：

- 结构化约束：对象在画面内、间距、速度、亮度；
- 参考图像：silhouette/color/layout similarity；
- 动画约束：平滑、循环、碰撞、节奏；
- 预算约束：帧时间、实体数、三角形数、迭代数。

Objective Spec 必须固定 hard constraints、metric normalization、acceptance thresholds、allowed mutations 与 budgets；一次 RSI run 内不允许中途改目标或接受规则。像素评分必须固定 backend/profile，或使用后端不变量指标。

### 11.4 Candidate 来源

第一版只允许受控来源：

- Agent 显式提议；
- 参数搜索；
- 确定性 optimizer；
- 预定义 mutation operators。

落地（2026-12-05，`engine.rsi`，记录见 §20.1）的变异集是 `cameraFocus`、`move`、`scale`、`rotate`、`material`、`light`、`environment`（各按 `rate` 走一步），`sweep`（确定性参数搜索）、`jitter`（带种子的偏移）与 `set`（Agent 显式提议的候选）；评分覆盖空间、材质、灯光、拾取、lint、物理与间隙的结构量，像素指标留作第二步。

不允许：

- 任意 native code；
- 任意 WGSL/GLSL；
- 自改 core/renderer；
- 无预算递归。

### 11.5 Observe Metrics

- pixel/silhouette/color difference；
- projected bounds/inside fraction；
- spatial overlap/clearance；
- temporal velocity/acceleration/jerk；
- state/plan hash；
- GPU time/memory；
- warning/omission count。

### 11.6 接受策略

- 单目标：严格更优或达到阈值；
- 多目标：Pareto front；
- 必须保留 best revision；
- reject 不污染当前 world；
- 每次 accept 生成新 revision/hash；
- 达到 iteration/time/GPU budget 即停止。

### 11.7 RSI 的边界

- max candidates；
- max wall time；
- max GPU work；
- max entity/triangle/texture；
- allowed mutation set；
- required validation；
- rollback；
- audit log。

## 12. Revision、Replay 与确定性

### 12.1 Revision

candidate revision 包含：

- command delta 或完整 intent；
- spatial hash；
- temporal hash；
- validation result；
- backend capability result。

只有成功 publish 的 revision 才成为 current world。

### 12.2 Replay Envelope

replay 不是单个 seed，而是完整 envelope：

- core、IR、Logical Plan 版本；
- canonical command sequence 与 base revision；
- content-addressed asset snapshots；
- numeric representation、exact time/tick domain、seed；
- frame/sample request 与 quality profile；
- backend、resolved capabilities、kernel variants。

replay 输出：

- snapshot hash；
- Logical Plan hash；
- query results；
- backend receipt。

checkpoint 只发生在 tick boundary，并携带 state digest。

### 12.2.1 状态时间与回放范围的落地语义（2026-12-01 起生效）

权威文档此前只规定“checkpoint 可选、在 tick 边界、带状态摘要”。自状态时间第一刀（§20.1，Protocol 41 / Plan 42）起，以下语义是引擎的契约：

**状态表示**。带 `collide: true` 的发射器，其粒子不再是 tick 的闭式函数，而是从 tick 0 出发的确定性迭代 `S(t+1) = Step(S(t), W_eval(t+1), t)`，全部为 Q16.16 定点整数、固定步长 1/60 s，由 wasm 求值（规范真值，不用 GPU compute）。S 是**派生状态**：没有命令可以直接改写某个粒子，它永远由（作者状态 W, tick）唯一决定，也不进 revision 的候选副本。

**`renderAt(t)` 与 seek**：

1. 先做范围校验 `0 <= t <= MAX_TICK`；越界返回 `ERR_INVALID_VALUE`，且不改当前 tick。
2. 场景里没有碰撞发射器时完全走闭式路径，没有任何额外开销，哈希与此前逐位相同。
3. 有碰撞发射器时，按物理作者哈希 `sim_author_hash(W)`（只覆盖碰撞体、碰撞发射器以及驱动这两者的轨道；相机、灯光、材质不在内）判定缓存是否有效；失效则从 `S(0) = Init(W)` 重建。
4. `t` 等于缓存当前 tick：直接返回，零步进。`t` 在前：从当前状态连续步进。`t` 在后：取最近的、摘要校验通过的 checkpoint（指数间距：距当前 tick 60 以内每 10 tick、300 以内每 30、1800 以内每 150、更远每 600；总量封顶 32 份，超出时确定性淘汰间距最富余的一份）为起点向前补步；没有 checkpoint 就从 tick 0 重放。
5. **预算保护**：单次同步调用最多步进 `MAX_SIM_STEPS_PER_CALL = 3600` 步（60 秒模拟量）。超出时不卡死、不降级、不改 tick，返回 `ERR_SIM_BUDGET`（−8）并带 `AF206` 诊断；调用方改用 `engine.warmSimulation(targetTick, budgetSteps)` 分段推进，它每次最多走 `budgetSteps`（1–3600）步并返回 `{ reachedTick, done, steps, checkpoints, digestHex }`。
6. 渲染器永不推进 tick：它只消费 `RenderPlan`，不知道 S 的存在。`engine.still` 的 N 个样本共享同一份 `S(tick)`，不在子样本里步进；`sampleScatter` 与 `renderAt` 共用同一个缓存。
7. 快照哈希在场景含碰撞发射器时混入 `sim_digest(S(t))`，所以任何模拟改变的东西都会到达实例缓冲。

**与 revision / transact**。`beginRevision` 不复制已发布世界的缓存；暂存候选在独立缓存上求值；`rollbackRevision` 丢弃它，已发布世界的缓存、checkpoint 与哈希逐位不变；`commitRevision` 时物理作者哈希未变则保留，变了则作废（或接管候选已算好的那份）。`reset` 清空全部缓存。

**Replay Envelope 的新字段**。观察与 `RenderPlan` 报告 `timeMode`（`analytic` 纯闭式 / `stateful` 含核心状态步进 / `external-driven` 含页面侧逐 tick 推送 / `mixed`）、`simVersion`（状态步进算子版本，算法变动必升）、`simDigestHex`、`externalFeedDigest`（每次 `updateMesh` 的 `(tick, meshId, meshHash)` 序列的累计哈希；没有外部推送时为 `null`）。页面侧内容仍由页面代码产生，引擎不执行脚本、不理解“水面方程”：它只对跨过边界的网格内容做内容寻址，把“这一帧是否完全自给可重放”从口头约定变成机器可检验的字段。`gym` 会话可在任一步写 `expectedFeedDigest`；回放时不匹配即报 `AF205`（错误级），匹配则静默。

### 12.3 确定性层级

- **核心确定**：同一 replay envelope 产生同一 snapshot、plan、query、hash；
- **后端受控**：GPU 浮点、光栅化、驱动差异进入 receipt；
- **不承诺**：跨 GPU/驱动逐位像素一致。

### 12.4 输出对等契约

“对等”分三条独立契约：

1. 相同 scene、camera、units、timing、channel semantics；
2. golden suite 上可测量的视觉容差；
3. 等价 delivery metadata、color management、frame identity、warnings 与 completion evidence。

对等只适用于两个后端明确支持的 capability intersection，不适用于后端能力并集。

## 13. 安全与能力边界

Wasm core 不拥有：

- ambient filesystem；
- network；
- subprocess；
- native GPU authority；
- 任意下载/上传。

WebView host broker 负责：

- 用户授权文件/URL；
- WebGPU/WebGL2 context；
- output/download；
- capability detection；
- completion receipt。

broker 必须执行 content digest、byte limit、MIME/decompression limit、origin policy 与 revocable session grant。每个跨进 JavaScript 的 Logical Frame Plan 都按不可信输入重新校验。

第一版只暴露固定 kernel；WGSL/GLSL validation 本身不是 authored program 的安全沙箱。未来若开放程序，必须另有固定 ABI、受限资源、工作预算、版本与 cache identity。

## 14. 与 vork 的借鉴边界

| 可以借鉴 | 不复刻 |
|---|---|
| write→validate→render→observe→revise→deliver | API-v2 scene JSON |
| typed authority 与严格 admission | Slang compiler/runtime |
| retained world 与 candidate revision | Vulkan/Metal/HAL/vendor wgpu patch |
| Frame Plan 与像素/结构化反馈 | 原生文件系统/subprocess 信任模型 |
| state/plan hash、replay、receipt | vork session 私有协议 |
| 明确 quality/omission/budget | 原生 OIDN/FFmpeg/native encoder |

AgentField 的“相反方向”是：

> vork 让 Agent 编写完整场景与 GPU 程序；AgentField 让 Agent 编写空间/时间意图，由 MoonBit/Wasm 编译成自有 Frame Plan，再由自有 WebGPU/WebGL2 renderer 执行。

## 15. 建议的分阶段设计路线

以下是未来实现顺序，不是当前授权。

### 阶段 0：设计对齐

- 确定 Intent 边界；
- 确定 Space/Time IR；
- 确定 Frame Plan ABI；
- 确定 RSI 首版自治程度；
- 确定 WebGL2 最低效果集。

### 阶段 1：空间核心

- typed intent；
- spatial graph；
- bounds/BVH/query；
- state hash/replay；
- 无像素输出。

### 阶段 2：WebGPU 静态渲染

- Frame Plan；
- mesh/analytic primitives；
- camera/light/material；
- WebGPU/WGSL renderer；
- receipt。

### 阶段 3：时间与动画

- tracks/trajectories；
- fixed timestep；
- temporal hash；
- contact sheet/playback；
- replay。

### 阶段 4：WebGL2 兜底后端

- 同 Logical Frame Plan；
- 自研 GLSL/WebGL2 renderer；
- 能力差异与 omission receipt；
- 动态几何上传路径。

### 阶段 5：受控 RSI

- objective spec；
- candidate mutation；
- preview metrics；
- scoring/accept/reject；
- budget/audit。

### 阶段 6：Scatter-Diffusion

- 确定性 scatter samples；
- 2D/3D field diffusion；
- density/normal/color reconstruction；
- WebGPU compute 与 WebGL2 point-sprite 两条实现；
- 不接入扩散模型；ML operator 仅保留后续研究接口。

### 阶段 7：高级 VFX

- compute simulation；
- visibility buffer；
- software BVH path/high-quality still；
- 更丰富 material/post。

### 15.1 推荐默认架构

在用户确认前，建议采用以下默认值：

- **Authoring**：Typed Scene IR + 固定 shader 程序库，不开放任意 WGSL/GLSL；
- **Space**：mesh + analytic primitive 优先，curve 用于轨迹，SDF/implicit 后置；
- **Scatter-Diffusion**：确定性散点场优先，服务粒子/体积/柔软结构；
- **ML**：不接入扩散模型；只保留自研学习算子的未来扩展位；
- **Time**：轨迹/程序时间优先，fixed-step simulation 作为独立 capability；
- **Wasm**：空间数学、BVH/query、时间采样、Frame Plan、hash/replay、RSI 评分；
- **WebGPU**：raster + compute deformation/simulation + post，高质量 path 后置；
- **WebGL2**：raster/基础 PBR/相机/灯光/动画，动态几何由 Wasm 上传；compute/path 明确不支持；
- **RSI**：Agent 显式提议 + 确定性 mutation/optimizer，严格预算与 best-revision 保留；
- **质量档**：interactive / preview / final，每档声明 omissions 与预算。

这是默认建议，不是最终决策。

## 16. 关键未决策项

1. Intent 第一版是封闭 ISA、Typed Scene IR，还是允许受限 WGSL？
2. Space 第一版以 mesh 为主，还是 mesh + analytic + SDF 混合？
3. Time 第一版以轨迹为主，还是同时引入 fixed-step simulation？（2026-11-29：v1 按 §15.1 的默认建议只落地了轨迹/程序时间，见 §20.1；状态时间仍未引入）
4. RSI 第一版由 Agent 显式驱动，还是允许确定性 optimizer 自动 mutation？
5. WebGL2 最低效果集是什么，哪些高级效果必须拒绝？
6. “输出对等”以哪些 vork 示例类别为验收基准？
7. 高质量 path 是 WebGPU compute 软件 BVH，还是只做光栅近似？
8. 数值语义采用 fixed-point、IEEE float，还是混合模型？
9. 动画交付使用 WebCodecs、image sequence，还是两者？
10. 未来 GPU simulation 是 authoritative，还是严格作为 Wasm reference 的加速器？

## 17. 当前实现与目标的差距

旧 `agentfield` 原型已删除；当前唯一实现是 `agentfield-min`。它已经具备候选 revision、线性 Install Manifest/Frame Request、64-bit hash、WebGPU/WebGL2 双后端、GGX PBR、解析 IBL、ACES、PCF shadow、ML diffusion、PNG receipt 和静态 RSI。

当前主要差距是：

- 解析原语已扩展为 cube/orb/torus/cylinder，三角形统计与保守查询边界一致；
- 运行时实现已全部迁移到 MoonBit：Wasm bridge、共享网格/颜色/矩阵、WebGPU/WebGL2 renderer、场景 recipe、交互、RSI、ML demo 与交付均为 `.mbt`；`web/` 只保留生成的 `runtime.js`、`engine.wasm` 和静态 HTML/CSS；
- Q16.16 适合确定性协议，不适合通用 PBR/纹理/大坐标渲染；
- Install Manifest 与 Frame Request 已拆分；有界 retained installation cache、prepare/publish/retire/stats 已完成；
- backend-neutral Render Graph v1 已定义稳定 hash 与 shadow/color pass IR，WebGPU/WebGL2 均按同一 graph 顺序 lowering；
- WGSL/GLSL 各自包含完整相机与材质语义，缺少共享 shader IR；
- 帧完成已异步化，PNG 显式等待 GPU 完成；WebGL2 不再使用 `preserveDrawingBuffer`，每帧不再调用同步 `gl.finish()`；
- WebGL2 context restore 与 WebGPU device-lost 重建已实现；
- Material IR 已扩展 solid/checker/grid 程序化纹理、triplanar shading 与 clearcoat GGX 高光，WebGPU/WebGL2 共用相同参数语义；
- exposure、ambient color/intensity 已进入 World/Plan/RSI/PNG receipt，并保持默认像素身份；
- 尚无通用 mesh hierarchy/instancing、外部纹理、完整光照与 post stack。

因此语言边界、异步帧完成/恢复、installation 生命周期与最小 backend-neutral render graph 已完成，下一步继续材质、网格与 ML 能力扩展。

2026-11-30：本节的清单早于 §20.1 的大部分条目，现状以 §20 为准。下一版本的目标形态见 [`agentfield-next-version-design.md`](agentfield-next-version-design.md)。它的主线是本文 §2 与 §3.4 的核心——**以时空结构为基础构建维度，扩散填充材质**：散点场的 wasm 参考实现已落地（§20.1），接下来是把它经两个图形 API 后端画出来、可替换的扩散算子、结构派生的材质场；通用光影、帧纹理、逐通道计时与质量档作为渲染引擎的基本能力并行推进；agent 闭环是支撑。three.js 与 vork 是目标，不对标。引擎不选择底层是 GPU 还是 CPU（见 §20.1 的决策）。除已落地的散点场外它是设计提案；执行计划在该文 §12。

## 18. 可行性评估

### 18.1 当前 WebView 实证

本次在当前内置 WebView 中探测：

- `navigator.gpu` 存在；
- `requestAdapter({ powerPreference: "high-performance" })` 返回 `null`；
- WebGL2 上下文可用，版本为 WebGL 2.0 / OpenGL ES 3.0 Chromium；
- 最大 texture size 16384，最大 vertex attributes 16；
- WebGL2 clear + readPixels 成功，GL error 为 0。

结论：**WebGPU API 存在不等于 adapter 可用；WebGL2 是当前环境必须真实可用的兜底后端。**

### 18.2 分项可行性

| 能力 | 可行性 | 说明 |
|---|---|---|
| MoonBit/Wasm Space-Time core | 高 | 已有 core-Wasm 编译与 scalar ABI 基础；几何、轨迹、BVH、hash、query 适合 Wasm |
| 确定性 Logical Frame Plan | 高 | 线性二进制 ABI 可避免 JS/MoonBit 对象边界问题 |
| WebGPU raster/animation | 中高 | 标准 API 足够，但不同 WebView/driver 能力差异大 |
| WebGL2 raster/animation | 中高 | 当前环境已验证可用；动态几何需 Wasm 上传，大规模场景受限 |
| WebGL2 compute/path | 低 | 无 compute/storage buffer，不能等价复刻 vork hybrid/path |
| WebGPU 高级 VFX/path | 中 | 需要软件 BVH、compute budget、变体与缓存设计，工程量显著 |
| 受控 RSI | 中 | 闭环可行，但像素 readback、评分和候选渲染必须异步且有预算 |
| 一次性达到 vork 全效果 | 低 | 不应作为首版目标；应分期定义效果集与 omission |

### 18.3 方案的主要优势

- Space/Time/Render 分层清晰，避免把场景文档、动画和 draw call 混在一起；
- Wasm 与 GPU 职责边界明确，核心确定性与 GPU 性能可兼顾；
- 同一 Logical Frame Plan 支持 WebGPU/WebGL2，后端 lowering 与差异显式；
- RSI 被约束为可验证 candidate loop，不会变成无边界递归；
- 不依赖 vork 协议、Slang 或 native runtime，WebView 部署路径短。

### 18.4 主要风险

1. **Frame Plan 拷贝成本**：每帧序列化和跨 Wasm/JS 拷贝可能成为瓶颈，必须尽早做吞吐基准。
2. **WebGL2 动态性能**：无 compute，大动态 mesh/粒子需要 Wasm 生成并上传，可能限制规模。
3. **效果 parity**：vork 的 hybrid ray/path、denoise、media、native encode 不能首版复刻，需要明确质量档。
4. **双 shader 后端维护**：WGSL 与 GLSL 程序库需要共享材质/数学语义，避免两份实现漂移。
5. **RSI GPU 预算**：候选预览、pixel readback、评分会阻塞队列，需要异步 readback 与严格 stop condition。
6. **时间确定性**：GPU simulation 的 canonical tick、checkpoint 和跨后端 replay 需要单独验证。
7. **WebView 差异**：WebGPU adapter、float texture、timer query、MRT 等能力差异必须进入 capability receipt。

### 18.5 建议的可行性门槛

进入实现前建议先做四个小型 spike，而不是直接开发完整引擎：

1. **Wasm planning benchmark**：测量 10k/100k entity 的 transform、BVH、query、Frame Plan 吞吐；
2. **WebGL2 dynamic upload benchmark**：测量动态 mesh 更新与 draw 的帧时间；
3. **WebGPU/WebGL2 parity fixture**：同一 Logical Frame Plan 在两种后端输出基本一致的结构化 query 与 receipt；
4. **RSI loop benchmark**：限制候选数，测 preview render + readback + score 的总预算。

四项通过后，方案的工程可行性从中高提升为高；任何一项失败，都应先调整 IR 或后端边界，而不是堆代码。

### 18.6 结论

**方案可行，但应按分期架构推进，不能以“首版复刻 vork”为验收标准。**

推荐顺序：

1. 先完成 Space-Time core、Logical Frame Plan、query/hash/replay；
2. 再完成 WebGPU raster；
3. 同步完成 WebGL2 基础 raster/animation；
4. 再引入受控 RSI；
5. 最后增加 compute simulation、visibility buffer 和高质量 VFX。

### 18.7 MoonBit-only 迁移顺序

在继续 render graph 前，按以下顺序消除手写运行时 JS：

1. 建立 `browser` MoonBit JS-backend 包：只放 opaque browser types 与最小 FFI 声明；
2. 迁移 `agentfield.js`：Wasm 实例加载、线性 memory 读写、observation/manifest/request 解码全部使用 MoonBit；
3. 迁移 `meshes.js`、`color.js`、`shadow.js`：几何与颜色/矩阵语义由 MoonBit 持有；
4. 先迁移 WebGL2 renderer，保持当前 golden scene 与 query/receipt 不变；
5. 再迁移 WebGPU renderer，共用 MoonBit 内的 backend-neutral pass/material/resource 模型；
6. 迁移 `main.js`：scene recipe、鼠标交互、静态 RSI、ML demo、UI 与 delivery；
7. 删除手写运行时 JS/TS，构建输出只包含 MoonBit 生成的 `runtime.js`、`engine.wasm`、HTML/CSS 与 shader assets。

迁移验收不以“文件变成 `.mbt`”为准，而以以下不变量为准：

- 同一 command sequence 产生相同 state/install/request hash；
- 同一 golden scene 的 query、entity count、triangle count 与 receipt 不变；
- WebGL2 在当前 WebView 继续真实渲染，GL error 为 0；
- WebGPU 在 adapter 可用环境中执行同一 backend-neutral plan；
- 渲染循环不再依赖 `gl.finish()` 或 `preserveDrawingBuffer`；
- 运行时目录不存在手写 `.js`/`.ts` 引擎逻辑，仅允许编译器产物；
- 不引入 TypeScript 工具链或第三方引擎。

## 19. 设计验收标准

在开始实现前，应满足：

- Agent 能用 typed intent 描述静态与动态空间；
- 每个 world/snapshot/frame plan 都有稳定 hash；
- WebGPU 与 WebGL2 共享同一 Logical Frame Plan 与 receipt；
- 不使用 Canvas2D，不依赖第三方引擎；
- 引擎实现全部为 MoonBit，不手写运行时 JS/TS；
- RSI 有明确目标、预算、验证、接受/拒绝和审计；
- 所有后端能力差异都显式声明；
- vork 只作为哲学参考，不复刻协议；
- 用户确认本设计方向后再进入实现。

## 20. 当前收尾审计与恢复点（2026-11-30）

### 20.1 已落地并验证

- MoonBit-only 运行时：`agentfield-min/web/` 仅包含生成的 `runtime.js`、`engine.wasm`、`index.html` 与 `style.css`；无手写运行时 JS/TS。
- Wasm core、Install Manifest/Frame Request、candidate revision、query/hash/replay、PNG receipt 均已实现。
- WebGPU/WebGL2 双 renderer、backend-neutral Render Graph、retained installation cache、异步帧完成与 device/context 恢复均已实现。
- 当前 WebView 真实验证 WebGL2：18 实体、1192 三角形、GL error 0；WebGPU 因 `requestAdapter()` 返回 `null`，仅完成 mock device 的 pipeline/uniform/draw/recovery parity。
- PBR 已包含 GGX、clearcoat、solid/checker/grid triplanar pattern、曝光、ambient color/intensity；解析原语包含 cube/orb/torus/cylinder。
- 通用 MeshStore 与上传 ABI 已落地：最多 64 mesh、每 mesh 4096 vertices/12288 indices，顶点布局为 position3+normal3+UV2；稳定 mesh ID、参数 hash、拓扑/index 校验、`spawnMesh`、Entity/Observation/Install/Frame 的 `meshId` 贯通均已实现。
- 自定义 mesh 的安装哈希绑定 mesh 参数哈希，三角形统计来自 index count；query 使用双面 ray-triangle 而不是保守球边界。
- WebGL2 与 WebGPU 均按 `meshId` 保留有界 GPU mesh cache；两类网格统一转换为 32-byte GPU vertex stride。真实 WebGL2 自定义三角形 readback 为 11551 个非背景像素、中心像素 `[251,96,131,255]`、GL error 0；WebGPU mock 验证 32-byte stride、24-float/3-index 上传与 shadow/color 各一次 indexed draw。
- 通用 TextureStore 与上传 ABI 已落地：最多 32 texture、单边最大 1024、RGBA 总预算 2MiB；稳定 texture ID、像素/尺寸/wrap/filter 参数 hash、repeat/clamp 与 nearest/linear 控制均已实现。Protocol 16、Plan 17、Entity 56 words，`textureId`、`normalTextureId`、`roughnessTextureId`、`emissiveTextureId`、`metallicTextureId`、`parentId`、UV scale/offset、`opacity` 与 `transmission` 贯通 Observation/Install/Frame 与候选 revision。
- 自定义 mesh 保留原始 UV，解析原语使用通用 dominant-axis UV fallback；两个 GPU 后端均执行 UV base-color sampling、sRGB→linear 转换、白色 1×1 fallback 与有界 texture cache。
- 真实 WebGL2 2×2 UV 四象限像素为左下红 `[235,0,0,255]`、右下绿 `[0,235,0,255]`、左上蓝 `[0,0,235,255]`、右上白 `[235,235,235,255]`，GL error 0；WebGPU mock 验证 rgba8unorm 2×2 上传、clamp/nearest sampler、5-entry color bind group 与 indexed draw。
- 独立法线贴图通道已实现 derivative TBN、flat-normal fallback 与双后端采样；真实 WebGL2 平面法线中心像素 `[247,248,248,255]`、flat normal `[248,248,248,255]`、tilted normal `[234,234,234,255]`，GL error 0。WebGPU mock 验证 normal texture 上传、7-entry color bind group 与 shadow/color indexed draw；renderer 安装/绘制错误现在明确抛出，不再被静默吞掉。
- 层级变换已实现稳定 `parentId`、循环检测、父实体删除保护、完整 Float32 仿射世界矩阵与 inverse-transpose 法线矩阵；Install/Frame 携带 16-float model 与 9-float normal matrix，两个 GPU 后端均改用矩阵顶点/法线变换。
- 真实 WebGL2 父子非均匀缩放验证：子四边形像素 bounds 从 `[308,459]` 变为 `[287,588]`，像素数从 23100 增至 45904，离中心 query 均命中子实体，GL error 0；WebGPU mock 验证 model/normal matrix payload 与 shadow/color indexed draw（当前 color uniform 为 448 bytes / 112 floats，uvTransform@byte272、metallicFlag@byte288、opacity@byte292、transmission@byte296、model@byte304、normalMatrix@byte368、grading@byte416、gradingLgg@byte432，其中 gradingLgg.w 为 tone 开关）。
- query 的 viewport NDC/aspect 固定点计算已修正，并新增 `div` 饱和保护与离中心 cube/自定义 mesh 回归，避免仅中心像素可拾取。
- GPU instancing 已按 mesh、五类 texture slot、selection/color 与完整材质签名确定性分组；每个实例携带 25 floats（model16+normal9），两个后端均使用有界 32-entry retained instance cache 与 retired buffer/VAO 清理，Entity/query/hash 身份保持不变。
- 真实 WebGL2 标准场景 18 实体在 shadow/color 各 7 次 instanced draw（总计 14 次）完成，readback 非背景像素 117781、GL error 0；WebGPU mock 验证 100-byte instance stride、三实例 75-float 上传、slot1 instance buffer 与 `drawIndexed(36,3)` parity。
- roughness/emissive 独立贴图槽已实现：roughness 使用 G channel 乘材质 roughness，emissive 使用 RGB 贴图乘发光强度；未绑定时保持原标量行为。真实 WebGL2 emissive 四象限为红 `[235,0,0,255]`、绿 `[0,235,0,255]`、蓝 `[0,0,235,255]`、白 `[235,235,235,255]`；roughness 中心像素从 `[227,227,227,255]` 变为 `[86,87,89,255]`，GL error 0。WebGPU mock 验证 11-entry color bind group 与四类 texture upload。
- UV scale/offset 已进入静态空间契约：`uvTransform(id, { scale, offset })` 要求 scale ∈ (0,16]、offset ∈ [-16,16]，写入 Entity 49..52 words、Observation/Install/Frame hash 与 instancing 分组签名；不同 UV 参数确定性拆分为不同 draw group。两个 GPU 后端在所有 texel 采样前应用 `uv * scale + offset`：WebGL2 顶点 shader 使用 `uUvTransform` vec4，WebGPU WGSL 使用 `uvTransform: vec4f`（uniform 扩容至 416 bytes）。真实 WebGL2 同一 quad mesh + 同一 2×2 四色贴图：scale 0.5/offset 0 整面为红（9 点采样 G≤12），scale 0.5/offset (0.5,0.5) 整面为黄（9 点采样 R≥227、G≥222），恢复 identity 后同一面同时出现红/绿/蓝/黄四象限，GL error 0，且 `build_instance_groups` 按 UV 签名拆为 2 组。
- metallic 独立贴图槽已实现：贴图 B channel 乘材质 metallic 标量（`metallic = clamp(scalar * mix(1, tex.b, flag), 0, 1)`），未绑定时保持原标量行为，绑定/解绑进入 state hash 与 instancing 分组签名。真实 WebGL2 白色 cube、metallic 标量 1、roughness 0.5：未绑定与白贴图（B=255）中心 3×3 均为金属响应 `[121,112,93,255]` 左右，黑贴图（B=0）变为电介质响应 `[228,223,210,255]`，标量置 0 后黑/白贴图输出一致，GL error 0；WebGPU 侧新增 metallic texture/sampler binding 11/12、uniform 416 bytes 与静态审计布局（无 adapter，未做真机 WGSL 验证）。
- 自研 ML 扩散算子已升级为卷积残差去噪网络 + 空间相关噪声课程：网络为 3×3 conv 1→6（tanh）→ 3×3 conv 6→6（tanh）→ 空洞 3×3 conv 6→6（tanh，dilation 2）→ 1×1 conv 6→1（线性），卷积核在所有像素间权重共享，有效感受野 9×9，残差输出 clamp 到 [−1,1]，共 727 个 Float 参数；反向传播为手写全卷积链式求导（tanh 导数 + clamp 掩码 + 邻域梯度按 clamped 坐标聚合），优化器为 Adam（β1=0.9、β2=0.999、ε=1e-8、bias correction），`restore_parameters` 在恢复权重后清零优化器状态，因此 checkpoint 仍只含 727 个权重并可确定性重放（版本显式导出为 3，`diffusion_parameter_count()` 报告 727）。`diffusion_learn` 每个 epoch 用 8 个样本的课程：clean、0.12/0.24/0.35 独立噪声、0.18/0.35 空间相关噪声（4-pixel-stride 随机晶格 + smoothstep 双线性插值），以及两个程序化纹理目标（4-pixel checker、3-pixel stripe 叠加，分别配 0.25 相关噪声与 0.20 独立噪声），种子由 `seed + (epoch·8 + sample)·2654435761` 派生，学习率 0.002、默认 512 epochs。真实 WebView（16×16 golden field、256 epochs，按 4×64 epochs 分段调用以适配自动化单次调用预算、2 passes、strength 0.7、WebGL2）：initialLoss `0.0140033` → finalLoss `0.0058239`（ratio `0.4159`）、bestLoss `0.0047000`（每段约 8.3 s）；noisyMse `0.0072420` → denoisedMse `0.0014841`（ratio `0.2049`，qualityPassed true）；727 参数 checkpoint 往返后 hash `a86d974660b39613` 一致、checkpointVersion 3、恢复前后去噪输出 maxDiff 0。程序化 checker 纹理场（16×16、128 epochs、2×64 分段）：initialLoss `0.0143651` → finalLoss `0.0071762`，noisyMse `0.0135462` → denoisedMse `0.0053895`（ratio `0.3979`），hash `3e06624b7f9846ef`；24×24 大场基准（32 epochs、单次调用 9.2 s）：initialLoss `0.0143998` → finalLoss `0.0073033`，去噪 ratio `0.2415`。独立 8×8 多噪声验证（2 passes、strength 0.7）：0.15/0.25/0.35 的 MSE ratio 为 `0.405/0.312/0.216`（未训练网络约 `1.0`）；相关噪声场总变差低于独立噪声 0.6 倍。MoonBit 侧新增卷积反向传播有限差分对照测试（9 个探测点、容差 `0.02 + 0.05·|analytic|`）与 dilation-2 感受野测试（距离 4 像素的输入脉冲影响中心输出，距离 5 像素无影响）。Node 门禁相应更新：denoise ratio < 0.4、三档噪声 ratio < 0.5 且训练后 ratio < 未训练 ratio 的 1/2、`finalLoss < 0.5·initialLoss`、相关噪声 TV 门禁、恢复后 6 步训练 hash 与预测一致、程序化纹理场 256 epochs 去噪 ratio < 0.7、24×24 32 epochs `finalLoss < 0.6·initialLoss` 且耗时 < 120 s。上传纹理训练已接入：`diffusionTextureField(textureId)`（RGBA→luminance Float 场）与 `diffusionLearnTexture(textureId, epochs, seed)`；Node 门禁验证亮度场逐样本 maxDiff < 1e-5、未知 id 返回 −4、>4096 样本返回 −5、192 epochs 后 `finalLoss < initialLoss`、去噪 ratio < 0.75（实测 0.137）、相同上传与种子重放 hash/输出一致；真实 WebView 16×16 纹理 128 epochs：loss `0.0142330` → `0.0065402`、去噪 ratio `0.2212`、checkpoint 往返 maxDiff 0、GL error 0。
- 材质透明度与透明 pass 已实现：`opacity(id, value)` 要求 value ∈ [0,1]，写入 Entity word 54、state hash、Install/Frame 与 instancing 分组签名；两个后端均先绘制所有 opaque group，再按相机距离 far-to-near 排序绘制 transparent group。WebGL2 transparent 使用 SRC_ALPHA/ONE_MINUS_SRC_ALPHA 混合并关闭 depth write，WebGPU 使用独立 `alpha_pipeline`（blend + depthWriteEnabled false），shader 输出 alpha 为 `opacity`。真实 WebGL2 前后重叠 cube（后蓝前红，同尺度 2×2）：前 cube 不透明时中心 3×3 为 `[191,7,2]`，opacity 0.5 时为 `[96,7,57]`，与 `0.5×[191,7,2] + 0.5×[1,6,112]` 逐通道一致；opacity 0 露出后 cube `[1,6,112]`；恢复 1.0 与初始逐像素一致，GL error 0；`renderPlan().draws` 的 opacity 为 `[1, 0.5]` 并按签名拆组。
- 解析环境高光已替代平坦 ambient：反射向量按 y 平滑混合由 `ambientColor` 派生的 sky/ground 颜色（无固定色相），环境镜面使用 Karis 解析 env BRDF（`f0 * AB.x + AB.y`，粗糙度与 NdotV 双输入），clearcoat 具有独立 env BRDF 贡献，fog 颜色同样由 ambient 派生。真实 WebGL2 白色金属 orb、黑色点光（隔离直接光照）：roughness 0.15 顶部/中心/底部为 `[183,183,183]` / `[119,119,119]` / `[65,65,65]` 的天空-地平线-地面渐变；roughness 1.0 中心仍为 `[67,67,67]`（旧实现 `f0*(1-roughness)` 此时为纯黑）；ambientIntensity 置 0 时输出 `[0,0,0]`，恢复后顶部/底部逐像素一致，GL error 0；默认 18 实体场景 stateHash `5483434a4176f74b`、plan 长度 4068 与改动前一致。
- 材质透射与屏幕空间折射已实现：`transmission(id, value)` 要求 value ∈ [0,1]，写入 Entity word 55、state hash、Install/Frame 与 instancing 分组签名；透明分类规则为 `opacity < 0.9999 || transmission > 0.0001`，transparent group 仍按相机距离 far-to-near 排序。WebGL2 在存在透射 group 时先将 opaque group 绘制到 4× MSAA 离线 FBO（RGBA8 + DEPTH24），解析 blit 到场景纹理（unit 6），再在同一 MSAA FBO 内绘制 transparent group（保留深度测试与排序），最后再次解析并以全屏三角形 pass 呈现——该路径规避了本 WebView 对默认 framebuffer 多采样 resolve blit 的 `INVALID_OPERATION`（同格式离线 FBO resolve 验证为合法）。折射在 sRGB 输出域按屏幕空间法线偏移 `n.xy * transmission * 24px` 采样场景纹理，按 base color 着色并 `mix(surface, tinted, transmission * 0.85)`。WebGPU 侧结构已就位：WGSL `transmission`@float74、scene texture/sampler binding 13/14、场景 resolve texture（RENDER_ATTACHMENT|TEXTURE_BINDING|COPY_SRC）、`copyTextureToTexture` 到 swapchain 后由单采样 alpha pipeline 绘制透明组（configure usage 增加 COPY_DST；无 adapter，未做真机验证）。真实 WebGL2 验证：红色背景 panel + 前方 transmissive cube，中心像素 transmission 0/0.4/0.7/1.0 依次为 `[185,224,229]` / `[185,157,160]` / `[185,107,107]` / `[185,56,55]`，单调向背景红收敛；将背景 panel 改绿后同一像素变为 `[49,204,109]`，证明采样的是真实场景内容而非固定 tint；opacity 0.5 + transmission 1 组合输出 `[190,40,39]`；恢复 transmission 0 后与初始逐像素一致（max diff 0）；`renderPlan().draws` transmission 为 `[1]`，planVersion 17；全程 GL error 0。
- 屏幕空间环境光遮蔽（SSAO）已实现，ABI 升级为 Protocol 17 / Plan 18 / Install header 17 words / Request header 29 words（Entity 仍为 56 words）：`environment({ aoStrength, aoRadius })` 要求 strength ∈ [0,1]、radius ∈ [0,4]（世界单位），默认 strength 0（关闭，既有像素证据不变）、radius 0.5；两字段进入 state hash、Observation metrics 28/29、Install/Frame environment 与 environment command（20 字节）。WebGL2 在 `has_transmission || has_ao` 时走统一 4× MSAA 离线路径：opaque → resolve color → resolve depth（DEPTH_COMPONENT24）→ 半分辨率 24-sample depth-normal SSAO → 半分辨率 9-tap gaussian blur → 透明 group（采样场景纹理）→ resolve → 全屏混合 present（`scene × mix(1, blurredAO, strength)`）。AO 通过 `texelFetch` 对齐全分辨率深度像素（半分辨率 fragment 恰落在纹素边界，NEAREST 取整会导致法线抖动与水平条纹）、视空间法线用对角 4-tap 重建（水平等深行上轴向叉积退化）、背景 tap 回退共面，bias 为 `0.03 + 0.003·z`、遮挡权重 `1 − d/r`、归一化 `/8`。真实 WebGL2（地面 slab 12×12、白色 cube 0.9³、相机 [6,4,8]、768×480、cube 屏幕行 199..252）：接触行（bottom+3）亮度 233 → strength 0.9/radius 0.8 为 185、strength 0.45 为 209、radius 0.25 为 217，强度与半径单调；接触带之外行 270..462 与无 AO 基线逐样本一致（±1），天空 `[6,9,15]` 不变，恢复 AO 关闭后 maxRestore 0、GL error `[0,0]`、planVersion 18、`ssao: "depth-half-res"`。与 transmission 组合（0.85 透射 orb + roughness 0.08）：改变 7804 像素、maxDelta 75、天空不变、GL error 0、maxRestore 0；该路径要求 AO 结束后在透明 group 前恢复主 program（否则 uniform 打到 AO program 触发 1282）。WebGPU 侧显式声明 `ssao: false`（能力差异已声明，未实现）。
- 泛光（bloom）post-processing 已升级为三级 mip 链，ABI 保持 Protocol 20 / Plan 21（无新增参数，复用 bloomStrength/bloomThreshold）：`environment({ bloomStrength, bloomThreshold })` 要求 strength ∈ [0,1]、threshold ∈ [0,4]（LDR 亮度域），默认 strength 0（关闭，既有场景逐像素不变）、threshold 0.75。WebGL2 在 `has_transmission || has_ao || has_bloom` 时走统一离线路径，bloom 在最终 resolve 之后、present 之前执行：四分之一分辨率亮度超阈值提取（`excess = max(luma − threshold, 0)`，按 `excess / luma` 缩放原色）→ 四分之一分辨率两次 9-tap 可分离 gaussian（ping-pong RGBA8）；随后以 4-tap box 下采样到八分之一分辨率并对该级做 9-tap H/V blur，再下采样到十六分之一分辨率同样 blur（每级独立 ping-pong RGBA8 目标，LINEAR/CLAMP）；present 合成 `scene × mix(1, blurredAO, aoStrength) + (0.5·bloom¼ + 0.3·bloom⅛ + 0.2·bloom1/16) × bloomStrength`，权重和恰为 1，strength 0 时整链短路且不改变像素。真实 WebGL2 验证（深色地面 + 发光 orb + 两彩色立方体，天空背景，exposure 1.0、ambientIntensity 0.8、threshold 0.55）：亮心位于 [372,258]；strength 1.0 时距亮心 8/16/24/40/60/90/120 px 的天空采样 `[255,255,255]/[255,255,255]/[255,255,255]/[255,255,255]/[22,25,30]/[8,11,17]/[9,11,16]`，对应无 bloom 基线 `[252,251,247]/[251,250,246]/[251,250,245]/[248,246,239]/[6,9,15]/[6,9,15]/[6,9,15]`——近核饱和，60 px 处仍为 sky 蓝通道 2 倍，90–120 px 余晖可见，而旧单级 ¼-res 9-tap 在 52 px 处已与基线一致，证明 ⅛/1/16 级确实贡献了长尾；天空角落 [70,71,73] 不变，diffCount 29774、maxDiff 53；threshold 4.0（上限）时全帧仅 1 个像素（[0,199]，Δ=6，MSAA 离线路径与直绘路径的几何边缘差异）与无 bloom 基线不同，halo 行逐样本一致（rowMax 0），证明阈值门控非恒等增益；strength 0 恢复后 maxRestore 0、GL error 0；追加非 bloom post 回归：AO 0.9 + saturation 0（bloomStrength 0）改变 325686 像素、压暗 35406 像素、GL error 0；`features.bloom` 为 `"bright-mip-chain"`。WebGPU 侧仍显式声明 `bloom: false`（未实现，能力差异已声明）。
- 材质吸收（Beer–Lambert）已实现，ABI 升级为 Protocol 19 / Plan 20（Install header 19 words / Request header 31 words 不变，Entity 56→57 words，absorption word 56）：`absorption(id, value)` 要求 value ∈ [0,1]，默认 0，进入 Entity、state hash、Observation/Install/Frame、instancing 分组签名与候选 revision。WebGL2 透射分支在 depth resolve（`has_transmission || has_ao` 时执行）后用场景深度纹理（unit 7）估算介质厚度 `clamp(behindDepth − fragmentDepth, 0, 16)`，逐通道 `transmittance = exp(−absorption · thickness · (1 − base))`，`tinted = sceneColor · mix(1, base, 0.35) · transmittance`，按 `transmission · 0.85` 混合。真实 WebGL2（emissive 背景板 + 前方 transmissive cube 0x8FD8FF、transmission 0.85、相机 [0,1.6,10]、768×480）：absorption 0/0.5 改变 96564 像素，均值 RGB 由 `[78.15,151.80,177.34]` 变为 `[4.79,43.93,177.34]`——蓝通道 ratio 恰为 1 且红 ratio 0.0614、绿 0.2894，与 base=(0.56,0.85,1.0) 的逐通道吸收系数一致；背景板由 z=−4 移远至 z=−14 后同一吸收强度下红 62.11→0.50（ratio 0.0081）、绿 ratio 0.0933，均低于近距，证明衰减由真实景深差而非固定参数驱动；absorption 恢复 0 后整帧逐字节一致（restoreIdentical true）；天空角落 `[6,9,15]` 不变；GL error 0；`features.absorption` 为 `"depth-beer-lambert"`。WebGPU 侧显式声明 `absorption: false`（未实现，能力差异已声明）。
- 色彩分级（color grading）post-processing 已实现，ABI 升级为 Protocol 20 / Plan 21 / Install header 22 words / Request header 34 words（Entity 保持 57 words）：`environment({ gradeSaturation, gradeContrast, gradeVignette })`，saturation ∈ [0,2] 默认 1、contrast ∈ [0,2] 默认 1、vignette ∈ [0,1] 默认 0；三字段进入 state hash、Observation metrics 32–34、Install/Frame environment 与 environment command（28→40 字节，gradeSaturation@28、gradeContrast@32、gradeVignette@36）。WebGL2 在 `has_grading` 时同样走离线 present 路径（即使没有 AO/bloom），present shader 在 AO/bloom 合成后按顺序执行：以 `dot(rgb, vec3(0.2126,0.7152,0.0722))` 为 luma 的饱和度 mix、绕 0.5 的对比度缩放并 clamp、`d = distance(uv, 0.5) × 1.4142` 的 `1 − vignette × smoothstep(0.4, 1.0, d)` 乘性暗角；三项均带精确恒等短路，保证中立参数与旧路径逐字节一致。真实 WebGL2（红/蓝/绿物体 + 灰地面，768×480）：saturation 0 改变 368399 像素且 maxChroma 219→0、meanChroma 21.246→0.000（严格灰度）；contrast 2 使亮度方差 5916.741→10029.975、contrast 0.5 → 1483.982；vignette 0.8 时中心 80×100 区域亮度 70.26 不变、两侧角落 8.8→2.01（天空同样变暗），193092 像素变化；恢复默认后整帧逐字节一致（restoreIdentical true）；AO 0.8 + bloom 0.5 + grading 组合相对纯 AO+bloom 再改变 85401 像素、GL error 0；`features.grading` 为 `"present-pass"`。WebGPU 侧在场景 fragment shader 内按同一公式执行（`grading: vec4f`@byte416 与 `gradingLgg: vec4f`@byte432，uniform 448 bytes / 112 floats），因无 adapter 未做真机验证，声明 `grading: "scene-fragment"`。
- 色彩分级在 saturation/contrast/vignette 基础上新增 lift/gamma/gain 阶段，ABI 升级为 Protocol 21 / Plan 22 / Install header 25 words / Request header 37 words（Entity 保持 57 words）：`environment({ gradeLift, gradeGamma, gradeGain })`，lift ∈ [−0.5,0.5] 默认 0、gamma ∈ [0.25,4] 默认 1、gain ∈ [0,2] 默认 1；三字段进入 state hash、Observation metrics 35–37、Install/Plan environment 与 environment command（40→52 字节，gradeLift@40、gradeGamma@44、gradeGain@48）。present shader 在 AO/bloom 合成之后、saturation 之前执行 `pow(clamp(rgb · gain + lift, 0, 1), 1/gamma)`，三参数全为默认时整段精确短路。真实 WebGL2（灰色地面 + 红 cube + 蓝球，768×480，天空 `[6,9,15]`）：lift 0.2 使天空/暗部变为 `[57,60,66]`（+51 恰为 0.2×255，暗像素 150921→0）；gamma 2 使天空变为 `[39,48,62]`（与 `sqrt(c/255)×255` 数值一致）、中调均值 `[185.43,97.41,86.08]→[215.26,153.60,137.51]`、暗部仅升至 `[39.03,48.01,62]`；gain 1.5 使天空变为 `[9,13,22]`（逐通道 1.5 倍）、亮部 `[232.4,228.88,220.24]→[255,255,255]` 饱和；组合 lift −0.2 + gamma 0.5 + gain 0.8 使天空归零、全帧均值 121.374→31.436；非法 gamma 5 返回 −5 且状态不变；恢复默认后与基线逐字节一致（max 0）、plan version 22、GL error 0。WebGPU 场景 fragment shader 按同一公式执行（新增 `gradingLgg: vec4f`@byte432，uniform 448 bytes / 112 floats），无 adapter 未真机验证。
- 色彩分级新增 ACES fitted tone curve 阶段（Narkowicz 拟合），ABI 升级为 Protocol 22 / Plan 23 / Install header 26 words / Request header 38 words（Entity 保持 57 words）：`environment({ gradeTone })`，tone ∈ [0,1] 默认 0（关闭），进入 state hash、Observation metric 38、Install/Plan environment 与 environment command（52→56 字节，gradeTone@52）。WebGL2 present shader 在 AO/bloom 合成之后、lift/gamma/gain 之前执行 `clamp((x·(2.51x+0.03))/(x·(2.43x+0.59)+0.14), 0, 1)`，tone=0 时整段精确短路；WebGPU 场景 fragment 使用 `gradingLgg.w` 在同一位置执行同一公式。真实 WebGL2（768×480 全帧回归，1,105,920 个通道样本）：tone=1 与公式预测逐样本 meanDiff 0.0005 LSB、maxDiff 9（82 个样本 >2，均为 MSAA 解析边缘）；锚点 base 6/32/64/128/192/255 → 3/44/96/157/188/205，对应预测 3.44/43.75/95.74/157.48/187.89/204.97（白 255 压缩到 205、中调 128 提亮到 157）；与 LGG 组合（tone 1 + gain 0.5）锚点 32/128/255 → 22/79/102，对应 0.5×ACES 预测 21.88/78.74/102.48，证明 tone 位于 gain 之前；恢复默认后整帧逐字节一致（1,474,560/1,474,560 bytes 相同），planLength 4256 = (38+57)×4、plan version 23、GL error 0；非法 tone 1.5/−0.1 在 Node 侧返回 −5 且状态 hash 不推进。
- 工程基线（已提交到 `fix/basics`）：仓库纳入 git；`npm test` 以 `moon fmt --check` 开头，`npm run check` 等于 `moon check --target all`，三个包的源码均为 fmt-clean。wasm 线性内存把 GC 堆抬到 8 MiB（`heap-start-address: 8388608`，memory 128–512 页），固定输入缓冲区（INPUT 524288、PLAN 1048576、ML 1572864–1671360、INSTALL 1720000、MESH_INPUT 2500000、TEXTURE_INPUT 3000000、MODEL_INPUT 6291456）与堆不再重叠；Node 回归用 64 个满额网格（4096 顶点/12288 索引）加 4 张 512² 贴图填满存储后逐个核对内容哈希，无内存陷阱。贴图预算拆成两个常量：单张 ≤ 2 MiB（`MAX_TEXTURE_BYTES`，同时约束线性内存里的输入缓冲），总计 ≤ 4 MiB（`MAX_TEXTURE_TOTAL_BYTES`）。新增真实 GPU 校验工具 `scripts/check/gpu.mjs`：`wgsl` 用 Tint 编译 `runtime/webgpu.mbt` 中的着色器，`compare` 以 WebGL2 与 WebGPU 渲染同一场景并比较像素，经 DevTools 协议驱动 headless Chrome 158。该环境无法把 WebGPU 呈现到画布，因此 WebGPU 画入离屏纹理；适配器为 SwiftShader/Dawn，属真实实现但非真实硬件。WebGPU 在取得画布后初始化失败时会回退到 WebGL2（克隆新画布并重绑事件）。
- 实体旋转修正：`Mat4::from_entity`、`Vec3::rotate` 与两个后端着色器里的 `rotateVector` 原先使用非正交的旋转公式（Y=45° 时退化），现统一为右手系 `R = Ry·Rx·Rz`（`rotation_matrix` / `trs_matrix` / `Mat4::compose`，着色器改用矩阵）。仅 X、仅 Z 与无旋转的模型矩阵与旧实现逐位一致（含 model[4]、model[9] 的两个 −0.0），Y 旋转方向与旧公式不同。定点 `sin_q` / `cos_q` 改为区间归约到 [−π/4, π/4] 的级数并配合 `mul_round`，π/2 处误差由 7.5% 降到 16 LSB 以内。Node 覆盖组合角度下的正交性与行列式。
- 相机焦距进入静态契约：`cameraFocal(position, target, focal)`，focal 为 Q16.16、范围 [1/4, 12]，默认 88474（即原先写死的 1.35）。ABI 升级为 Protocol 24 / Plan 25：帧请求第 21 字为 focal，host metric 40 为 focal（39 为最近构建的网格，`METRIC_SLOTS` 41），Entity 仍为 57 words、请求头 38 words。两个后端的投影与拾取射线均改用相机焦距（GLSL `uFocal`，WGSL `uniforms.viewport.z`）。默认场景：18 实体、1192 三角形、18 次 draw、planLength 4256 = (38+57)×4，stateHash `afab71934ca195b3`、planHash `0af29143de78f428`。
- 程序化建模内核已落地：`CMD_MESH_BUILD`（0x18，opcode + kind + 16×i32 参数 + i32 data_count = 70 字节，浮点数据经 MODEL_INPUT 传入，上限 4096）。构建器 14 种：plane、box、sphere、cylinder、capsule、torus、lathe（带折痕）、tube（平行传输标架）、extrude（耳切三角化）、grid（高度场）、merge（烘焙 TRS）、sdf（栈机 + surface nets；闭合 genus-0 曲面三角形数 = 2V−4，壁厚小于 2–3 个单元会产生非流形边）、petal、ripple。`mesh_read` 导出把 8 字头与顶点/索引写回 MESH_INPUT；JS 侧为 `buildMesh(spec)` / `meshInfo(id)`。petal 是带四条边带的双面薄壳，参数为 [columns, rows, baseRadius, lean, height, halfAngle, curl, noiseAmplitude, thickness, seed, spread, twist, peakShift, ragged]，法线由 u、v 两个方向的中心差分求得（边界处单侧差分）；ripple 是圆盘高度场，参数为 [segments, rings, radius, ringPower]，另有 11 个场参数（中央水丘、环形凹槽、带衰减的外行波、fbm 噪声），`ringPower` 让径向采样中心密、边缘疏。同规格重建会返回已存网格（先比参数哈希，再逐元素比对），因此满容量时重建仍可成功；原始 `uploadMesh` / `uploadTexture` 的资源身份语义不变。建模演示（“运行程序化建模”）为 14 个网格、7507 顶点、12976 三角形，连续两次运行日志逐字一致；各网格哈希：terrain `1a271ae4ce40d2fb`、sphere `0ea702c8b9b4b842`、capsule `561cfa090a30a47e`、cone `2099ed4c6682d9df`、torus `3f7ebab6757a2c6b`、vase `80359e7f81342eb7`、hexagonal prism `df62d3eb00fdde95`、pipe `0e96eddcad0068cd`、star tile `4a3d75e9185db509`、implicit pebble `62f580019c7b520a`、box `6f5f6492053f1121`、pin `ed5f162a1d7064d9`、merged part `7c5faa8c3435af91`、faceted ring `3af48e2cfd57ed1d`。
- 程序化贴图已落地：`uploadProceduralTexture(spec)` 在运行时侧以 MoonBit 生成像素并直接上传，四种 kind——`wood`（4 块木板一张图，各板色调用可平铺值噪声 `tile_noise` 决定，纹理环 + 纤维 + 色斑，板缝为暗槽）、`woodNormal`（由带限高度场求导，沟槽过渡 ≥ 4 纹素）、`waterNormal`（整数波矢正弦叠加 + 两阶可平铺噪声）、`caustics`（对与水面网格**同一个** `ripple_height` 高度场做折射追踪：256² 个采样点按斯涅尔定律折射后双线性 splat 到盆底平面，两次 3×3 box 模糊，按均值归一后只保留聚焦亮点）。同规格重传返回同一贴图 ID（规格即配置对象的 JSON）。水花场景的四张贴图哈希：wood `3aa7f0ab53898f79`、wood normal `b3310cdf8672b820`、water normal `1f407f4972e517e5`、caustics `4a7900e81eb0b106`。
- 阴影投射规则与 mip 链：`transmission > 0.0001` 的实例组不再写入阴影图（两个后端共用 `shadow_groups`；Node 断言透明但不透射的组仍投射）。默认场景不含透射实体，既有像素证据不变。贴图原先没有 mipmap，远处木纹逐像素振荡（相邻 2×2 像素四边形选到不同 LOD），现由运行时以 2×2 盒式滤波生成 mip 链（奇数尺寸按 floor 减半，末级覆盖剩余的列/行），两个后端上传同一份数据并做三线性过滤；WebGPU 的 `writeTexture` 行距按 256 字节对齐。Node 覆盖偶数、奇数尺寸与单纹素终止。
- WebGPU 透射路径修复：水花场景首次让 WebGPU 走透射分支，Dawn 连续报出三处校验错误、整帧提交作废（与 WebGL2 平均差 113.362，0.01% 像素 ≤16）。(a) 合成通道没有深度附件，而管线带 depth-stencil 状态，且透明片元不做深度测试——现改为透明组画在同一组 4× MSAA 附件上（颜色与深度均 `load`，resolve 到画布），不透明通道相应改为 `store`，折射所采样的场景色仍来自不透明通道的 resolve；(b) 混合管线用自动布局，其绑定组布局与为不透明管线创建的绑定组不兼容——现手写 15 个绑定的 `GPUBindGroupLayout`，两条管线共用由它创建的 `GPUPipelineLayout`；(c) 不透明通道的绑定组采样了正被当作 resolve 目标的场景纹理——不透明组改绑白色占位纹理。单采样 alpha 管线与 `copyTextureToTexture` 随之删除。修复后 WebGPU 校验错误 0。
- 验收场景“水花”（按钮“运行水花验收场景”，对应参考图：木地板上的白色圆盆、蓝灰色涟漪水面、中央水花）：11 实体、7439 顶点、13138 三角形，构建耗时约 1.6 s。相机与比例由参考图反推——对板缝做直线检测得消失点，再与盆沿椭圆、盆底、左右极值联立求解：仰角 24.05°、焦距 3.361、盆高 0.77R、板宽约 2.1–2.4R、板向与画面横轴约 34°。场景构成：平面地板（木纹 + 法线贴图，按 uvTransform 平铺）、车削盆体（壁厚 0.13R）、盆底焦散盘（自发光贴图）、涟漪水面（透射 0.9、法线贴图）、中柱与左右两翼（各由一片窄高尖端和一道低矮水脊组成）加两片泡沫领。光照按参考图像素反推配比：环境光 2.0（上限）加距原点约 13 单位的点光，曝光 0.7。色彩对照（参考 / 渲染）：盆左木地板 (108,78,50) / (108,82,61)，盆右木地板 (115,85,59) / (106,81,60)，盆正壁 (166,172,170) / (181,182,181)，盆右缘 (129,139,145) / (118,122,127)。新引擎上连续三次运行 stateHash `c73d16ff901dd97c`、planHash `b6bcdd40d2e2e5a6` 逐次一致。不引入时间结构：全部为静态几何与静态贴图。
- 双后端一致性（`gpu.mjs compare`，三场景均 GL error 0、WebGPU 错误 0、设备存活）：参考场景平均差 0.045、99.91% 像素 ≤16；建模场景 0.090、99.77%；水花场景 6.557、90.76%。比较策略写明在工具里：只对两个后端都声明支持的特性判一致，故比较前把仅一方支持的 `ssao` / `bloom` / `absorption` / `grading` 关掉；有贴图的场景使用单独的容差（平均差 ≤ 8、≥ 88% 像素 ≤16），原因是贴图缩小时 ANGLE 与 Dawn 两个软件光栅器对 mip 级别的取整不同——放大近景时平均差 2.57、98.9% 像素 ≤16，去掉地板法线贴图后降至 1.85。WGSL 两段着色器 Tint 校验通过（254 行 / 20 行）。
- **时间结构 v1：轨迹时间与程序时间**（按 §3.2 / §8 / §12 落地，ABI 升级为 Protocol 25 / Plan 26）：core 新增 Temporal IR（`core/time.mbt`）。最多 64 条轨道，每条绑定稳定的实体 ID（`target` 为 0 表示世界级的相机或灯），属性为 position / scale / rotation / opacity / emissive / cameraPosition / cameraTarget / lightPosition；两类轨道——`keys`（关键帧，每条最多 64 个，线性或 smoothstep 插值）与 `orbit`（椭圆轨道：中心、两轴半径、周期、相位、朝向）。时间是整数 tick（固定 60 tick/s，上限 5 184 000），每条轨道有起点、长度与偏移组成的域，以及 clamp / loop / pingpong 三种域外规则。采样全部是 Q16.16 整数运算（区间归约的 `cos_q` / `sin_q` 与 `mul_round`），`World::evaluate(tick)` 只在世界副本上求值，不改 authored 状态——同一 seed、命令序列与采样请求必然得到同一快照。`CMD_TRACK`（0x1A，29 字节头 + 每个关键帧 16 字节）与 `CMD_TRACK_CLEAR`（0x1B）是带校验的原子命令；删除被轨道绑定的实体返回 `ERR_BUSY`；轨道随候选 revision 暂存与回滚。时间哈希在存在轨道时进入 authored 状态哈希与安装哈希（无轨道的场景逐位不变：默认场景状态哈希仍为 `afab71934ca195b3`）。帧请求头扩为 42 words：第 38 字 tick、39 字 tick 频率、40–41 字**快照哈希**（对求值后的实体变换、相机、灯与 tick 求哈希），计划哈希同时混入 tick 与快照哈希。新增导出 `render_at(tick)`、`tick`、`tick_rate`、`revision`、`track_samples(tick)`（每条轨道 12 字：id、target、property、kind、值、速度、域内位置、循环序号，写入线性地址 6 815 744）；拾取 `query` 先按当前 tick 求值再投射；`reset` 把 tick 归零并清空轨道。JS 侧为 `track(spec)` / `clearTrack(id)` / `renderAt(tick)` / `sampleTracks(tick)`，观测新增 `tick` 与 `trackCount`（metric 41 / 42，`METRIC_SLOTS` 43）。
- **逐帧渲染路径**：实例缓存原先只按“安装哈希 + 材质签名”键控，运动实体的矩阵永远不会更新。现在两个后端都记录快照哈希，快照变化时只重写实例缓冲（WebGL2 `bufferData`、WebGPU `queue.writeBuffer`），实例数变化才重建 VAO / 缓冲。每帧的实例分组只计算一次（原先阴影 pass 与颜色 pass 各算一次）；安装清单只依赖 authored 状态，按 revision（序号与暂存标志）缓存，未变化时不再重新导出与解析；播放过程中渲染器不调用 `observe`，界面只在暂停或 seek 时刷新。
- **wasm 求值优化（逐位不变）**：CPU 采样显示 wasm 内部的 `render()` 才是逐帧开销的大头（`emit_install`、`trs_matrix` 里的 Double 三角函数、`f32_bits_q` 的除法、层级父矩阵的重复求值）。`f32_bits_q` 的除法改为乘 2⁻¹⁶；`rotation_matrix` 对零角度跳过三角函数；层级世界矩阵每帧只求值一次（`World::world_matrices` 带记忆，父链不再被每个子实体重算）。参考场景、24 个层级实体（含零与非零旋转角）与动画场景在优化前后的计划哈希、快照哈希、安装哈希、模型矩阵与法线矩阵逐位一致。新增 `scripts/check/plan-bench.mjs`（Node，无 GPU）：16 实体静态 171 µs/帧；64 实体静态 628 µs/帧（wasm render 279、桥接 378、分组 250）；64 实体 + 64 条轨道的运动场景 659 µs/帧（318 / 418 / 240），优化前同场景约 1222 µs。
- **时间结构演示与 contact sheet**（按钮“运行时间结构演示”“播放”）：10 实体、11 条轨道、3806 三角形的动态雕塑——立柱、旋转并呼吸发光的方块、6 个不同半径 / 周期 / 相位 / 朝向的轨道球、一颗快周期小卫星，相机与灯各沿一条世界轨道运行。播放是固定步长的：由 `requestAnimationFrame` 的墙钟时间折算整数 tick，逐 tick 调用 `renderAt`，渲染器从不推进 tick；另有 `pause` / `seek(tick)` / `contactSheet(count, step)`。contact sheet 是引擎自己在各 tick 渲染的 PNG，以 `<img>` 网格呈现（不使用 Canvas2D），PNG 回执新增 `tick` 与 `snapshotHash`。真实 WebGL2 证据：400 ms 内 tick 25 → 50，GL error 0；tick 0 与 tick 120 相差 163 641 / 368 640 像素，tick 0 → 120 → 240 → 0 → 120 的往返像素差为 0；contact sheet 6 帧（tick 0 / 80 / 160 / 240 / 320 / 400）的快照哈希为 `726788b083ac2c55` / `765b1f0b6faadf5d` / `1e36d7b84da26ffd` / `67ac75ee14e5a7bd` / `f70761425131886d` / `a21d727c5b74e45d`；状态哈希 `db0fb646a509a92f`，tick 0 的计划哈希 `969c4461ae6a145f`，两次运行一致。`sampleTracks(30)`：旋转轨道值 1.5708、速度 3.1407 /s；发光轨道在峰值处速度为 0。默认场景 planLength 4272 = (42+57)×4。
- **双后端一致性**：`gpu.mjs compare` 现为四场景。动画场景在 tick 120 比较：平均差 0.037、99.92% 像素 ≤16，证明 WebGPU 的实例缓冲刷新路径与 WebGL2 一致；其余三场景与前次一致（0.045 / 0.090 / 6.557）；四场景 GL error 0、WebGPU 错误 0，WGSL 校验通过。
- **确定性粒子（时间结构的第三类机制的第一个实例）**：发射器挂在普通实体上（`engine.emitter({ target, count, speed, spread, tilt, gravity, life, period, seed, floor })` / `clearEmitter`，命令 `CMD_EMITTER` 0x1C、`CMD_EMITTER_CLEAR` 0x1D），每个粒子的初始条件由 `(粒子序号, 流, seed)` 的整数哈希决定，位置是年龄的弹道闭式解（Q16.16：锥内方向、速度与寿命的哈希抖动、重力、随年龄收缩），因此任一 tick 的粒子状态只依赖参数与 tick，没有跨帧状态，也不需要 checkpoint。`floor` 是截止高度：粒子落到该高度以下即消失（动态水花里设为水面）。每个发射器最多 256 个粒子，全场最多 1024 个；删除挂有发射器的实体返回 `ERR_BUSY`。wasm 在 `render` 时把每个粒子的模型矩阵与法线矩阵（25 个 Float32）写入线性地址 7 340 032 的缓冲，桥接按实体 id 把 `Float32Array` 视图挂到对应 draw 上（`particleCount` / `particleMatrices`），两个渲染器把这类 draw 展开为实例矩阵：**一个发射器只占一次实例化绘制，桥接不为单个粒子创建 JS 对象**；发射器实体自身不计入三角形。粒子状态进入快照哈希，发射器参数进入 authored 状态哈希；拾取不检测单个粒子。
- **快照哈希与 uv 轨道**：快照哈希改为只描述求值后的状态、不含 tick 本身（并加入 uv 偏移与粒子状态），这样播放时静止实体所在的实例组不会每帧重写缓冲；tick 仍单独混入计划哈希。轨道新增 `uvOffset` 属性（x、y，范围 ±16），用来让贴图随时间流动。
- **动态水花演示**（按钮“运行动态水花演示”）：在验收场景上叠加 7 条轨道——相机沿水平圆轨道环绕（720 tick 一周，tick 0 与参考图同构图）、5 片水花以 smoothstep 轨道呼吸（缩放 0.9–1.16，错开相位）、水面法线贴图以 uv 偏移轨道流动——以及 7 个发射器共 384 个飞沫：中柱顶端、左右两翼翼尖各一股，水花根部四股向外的冠状水花，全部以水面为截止高度。18 实体、31 570 三角形。真实 WebGL2 证据：构建约 2.6 s；播放 400 ms 内 tick 32 → 68，GL error 0；tick 150 时存活飞沫 254 个，最低点 0.374（水面 0.372）、最高点 0.866；tick 0 / 150 / 450 各自往返像素差为 0；`renderAt` 约 0.37 ms/帧，`seek`（计划 + 绘制 + 界面）约 2.2 ms（软件光栅器）；tick 0 的快照哈希 `cde3e44cc50b53b3`、计划哈希 `9a95197d6f19df07`。`gpu.mjs compare` 现为五场景，动态水花在 tick 200 比较：平均差 5.100、93.23% 像素 ≤16，其余四场景与前次一致。`scripts/check/plan-bench.mjs`：16 实体静态 149 µs/帧；64 实体静态 534 µs/帧（wasm render 268、桥接 342、分组 192）；64 实体运动 578 µs/帧（306 / 388 / 190）。
- **物理规则检测结构**（对照 vork 的 “test against physics”，分两层）。第一层是场景物理规则：实体用带校验的命令声明为物理体（`engine.collider({ target, kind: "box" | "sphere" | "none", isStatic })`，命令 `CMD_COLLIDER` 0x1E），未声明的实体不参与检测——否则盆会把盆里的水判成穿插。`engine.checkPhysics()` 在当前 tick 求值后的状态上输出结构化发现（线性地址 7 864 320，每条 6 字，上限 128 条），五条规则：穿插（盒–盒取最浅轴重叠，球按曲率）、悬空（动态体下方没有支撑面且离地面的间隙大于 0.02）、越界（低于地面或超出世界范围）、发射器埋没（粒子源位于物理体内部）、位移突变（轨道驱动实体在一 tick 内的位移折合速度超过 12 单位/秒）。包围盒由单位形状（立方体 0.5、解析球 1、圆柱 1.5、网格用自身包围盒）经世界矩阵变换八个角点得到；支撑面可以是静态体或动态体；删除挂有碰撞体的实体返回 `ERR_BUSY`；碰撞体参数进入 authored 状态哈希。发现进入 PNG 回执的 `warnings`（原先恒为空数组）与页面的“PHYSICS CHECK”面板，“运行物理检测演示”给出 5 条发现：悬空 #4（1.00）、越界 #5（低于地面 0.30）、悬空 #6（1.25）、发射器埋没 #7 在 #2 内、位移突变 #6 轨道 #1（15.00/s）。第二层是渲染对照物理的解析判据（`node scripts/check/gpu.mjs physics`）：两个后端各渲染极简场景，把像素经 sRGB 与引擎自己的色调曲线反推回线性辐亮度，与闭式解比较——光的距离衰减（灰平面在灯距 8 与 16 下）实测 3.677、期望 3.654（误差 0.6%）；朗伯余弦定律（竖直平面偏航 60°，含 GGX 镜面修正）实测 1.935、期望 1.984（2.5%）；辐亮度绝对值实测 0.365、期望 0.366（0.4%）；透视投影（球在相机距 6 与 12 下的像素直径 48 对 24）实测 2.000、期望 2.000。两后端数值相同。
- **解析判据抓到的既有缺陷：法线矩阵是转置的。** `Mat4::normal_matrix` 取的是逆矩阵的列而不是行，而两套着色器都按列主序使用它，于是所有旋转过的实体的着色法线被按相反方向旋转（未旋转或仅沿轴缩放的实体不受影响，所以此前的场景没有暴露）。已修正并加测试“法线随模型矩阵以同样方式旋转”；修正后 `gpu.mjs compare` 的参考场景（0.045）与建模场景（0.090）逐值不变，水花 6.615 / 91.30%、时间结构 0.038 / 99.92%、动态水花 5.356 / 92.74%。同一轮还修了两个自己引入的问题：安装清单缓存用命令序号做键，而 `reset` 会让序号重数，命令数相同而内容不同的两个场景会撞键（现在任何命令都让缓存失效，并有回归测试）；物理报告头的版本号读错了字（偏移 4 应为 1），空报告越界、非空报告被当成空。
- **光影与材质：程序化天空、太阳与菲涅尔水面**（ABI 升级为 Protocol 26 / Plan 27，安装头 27 words，帧请求头 43 words，`METRIC_SLOTS` 44）：环境新增 `skyStrength`（0–1，默认 0）。开启后环境光不再只是两档半球，而是由 `ambientColor` 派生的天顶（偏冷 0.55/0.72/1.0）、地平（1.25）与地面反弹（偏暖 0.5/0.4/0.32）组成的穹顶，加一个沿反射方向的高光太阳辉光；透射表面按菲涅尔项减少透射权重，于是水面远处反光、近处通透。两套着色器各加一个 uniform（WebGL2 `uSky`，WebGPU uniform 块扩到 464 字节）。`skyStrength` 为 0 时不进入状态、安装与计划哈希，着色器走原路径，默认画面逐值不变（Node 测试固定了这一点）。水花与动态水花场景启用 `skyStrength` 0.6 与 `aoStrength` 0.3，时间结构演示启用 0.5。`gpu.mjs compare` 现在把只在一方声明的 `ssao` / `bloom` / `grading` / `absorption` 都先关掉再比较。
- **时间结构渲染：粒子拖尾。** 发射器新增 `trail`（0–3）：每个粒子在其前若干个 tick 的位置留下逐级缩小 28% 的残影，同一发射器仍是一次实例化绘制；动态水花的 7 个发射器共 288 个粒子、960 个实例、59 218 三角形。
- **WebGPU 后处理对齐（SSAO / bloom / Beer–Lambert 吸收 / present 调色）**：页面优先选择 WebGPU，而 AO、bloom、吸收与调色此前只在 WebGL2 上——默认后端反而出图最少。现 WebGPU 走与 WebGL2 同一套算法（新文件 `runtime/webgpu_post.mbt`，WGSL `POST_SHADER` 211 行）：需要深度时先做一次相机视角的深度前置通道（复用 `SHADOW_SHADER`，显式布局、单采样 `depth32float`，只画不透明组，`camera_view_projection` 与主通道顶点着色器的投影一致）；不透明通道 resolve 到场景纹理后，半分辨率 24-sample SSAO + 9-tap 模糊、四分之一分辨率亮度提取 + 三级 blur，透射合成通道 resolve 到独立的最终纹理，最后由 present 通道完成 `scene × mix(1, AO, strength) + bloom` 与调色（ACES tone、lift/gamma/gain、饱和度、对比度、暗角）；场景 fragment 里的调色分支随之删除（uniform 块仍 464 字节：`sky`@416、`absorption`@420、`shadowSoftness`@424）。坐标约定：WGSL 的全屏顶点沿用 GL 的 uv（y 向上），采样时翻转 v；SSAO 的噪声哈希用 `viewport.y − position.y`，与 GLSL 的 `gl_FragCoord` 逐像素一致。两处既有缺陷一并修正：(a) 渲染图把颜色通道的 `storeOp` 声明为 `discard`，直通路径在软件实现下碰巧能出图，但 present 通道写交换链纹理时内容被丢弃——整帧全黑且没有任何校验错误；现在两个路径都显式 `store`，参考场景指纹逐位不变（瓦片式 GPU 上 `discard` 本就可能丢帧，此前未在真实硬件上暴露）。(b) WebGPU 透射的屏幕空间偏移没有按纹理行序翻转 y，折射方向与 WebGL2 上下相反；现取 `vec2f(n.x, −n.y)`。`features` 两个后端完全一致（`ssao: "depth-half-res"`、`bloom: "bright-mip-chain"`、`absorption: "depth-beer-lambert"`、`grading: "present-pass"`），`gpu.mjs compare` 因此不再关闭任何效果：水花场景平均差由 6.615 / 91.30% 降到 4.052 / 94.35%，动态水花由 5.356 / 92.74% 降到 3.391 / 95.98%，参考 0.045 / 99.91%、建模 0.090 / 99.77%、时间结构 0.038 / 99.92%。
- **软阴影：随距离变化的半影**（ABI 升级为 Protocol 27 / Plan 28，安装头 28 words，帧请求头 44 words，`METRIC_SLOTS` 45，environment 命令 64 字节）：环境新增 `shadowSoftness`（0–1，默认 0）。开启后两个后端走同一套 PCSS 式算法：先在 `softness × 2.5 × 42.67` 纹元的旋转圆盘里做 16 次阻光搜索，按平均阻光深度得到核半径 `clamp(Δz × 0.3 × softness × 42.67, 1, 搜索半径)` 纹元（Δz 为沿光方向的遮挡距离，面光源半角正切为 0.3 × softness），再做 16 次 Vogel 圆盘 PCF；每像素的旋转角由 `gl_FragCoord`（WGSL 用 `viewport.y − position.y`）哈希得到，两后端逐像素相同。宽核带来 3×3 核没有的问题：斜射光下平面背光一侧的采样点深度更小，会被判成自遮挡，阴影边缘外一大圈受光面被压暗（首次实测半影宽达几何预期的 2.5 倍）——阻光搜索与 PCF 的偏置现在都随核半径和表面斜率缩放（每纹元 `slope × 0.0234 × 1.2 / 39.9`）。默认路径（softness 0）逐字节不变：参考场景像素指纹 `2c1815b628c0921a` / `463c66aaa0da43f2` 与改动前一致，Node 测试固定了 0 不进哈希、越界返回 −5、暂存与回滚。建模演示启用 0.5，时间结构、水花与动态水花启用 0.6。解析判据新增两条（`gpu.mjs physics`，两后端数值相同）：薄板悬在地面上方 1.0 与 1.6 单位、光从 (11,11,0) 斜射、相机俯视，用“有板 / 无板”两帧逐列相除得到遮光比例（受光面严格为 1.00），10%–90% 过渡宽度 78 px 对 111 px，比值 1.423、期望 1.585（误差 10.2%，容差 25%）；`shadowSoftness` 0 时两个高度的边缘都是 5 px（硬边缘与距离无关，上限 6 px）。已知形态：单一搜索半径使过渡呈斜坡而非 S 曲线，遮挡距离接近搜索半径时半影偏宽，所以判据的两个高度都取在搜索半径之内。
- **解析判据抓到的既有缺陷：物理包围盒只有可见尺寸的一半。** 内置立方体网格顶点在 ±1（半边长 = scale），`core/query.mbt` 的射线拾取也按 ±1 求交，但物理规则的“单位形状”写成 0.5，于是所有盒子的碰撞体只有可见尺寸的一半；圆柱按 1.5（网格半径 1、半高 1）、圆环竖直方向按 1.0（实际 ±0.25）同样不对。现已改为立方体 / 圆柱 / 解析球 1.0、圆环竖直 0.25；MoonBit 与 Node 的物理测试按真实尺寸重新校准（贴地方块中心 1.25、悬空间隙 0.75、地面穿插深度 0.5），“运行物理检测演示”按真实尺寸重新布置（基座 1×1×1、堆叠方块 1 单位），仍是 5 条发现：悬空 #4（1.00）、越界 #5（低于地面 0.30）、悬空 #6（1.25）、发射器埋没 #7 在 #1 内、位移突变 #6 轨道 #1（15.00/s）。此前的 5 条是按一半尺寸的盒子算出来的，画面上堆叠方块其实陷在基座里。
- **校验工具**：`gpu.mjs compare` 输出每帧像素指纹（FNV-1a 双通道），用于“新效果默认关闭且逐字节恒等”的前后对照；`wgsl` 改为读取 `runtime/webgpu*.mbt` 里全部着色器常量，并让页面先以 WebGL2 启动再交还 WebGPU（此前 `wgsl` 模式下页面自己的 WebGPU 画布会让实例丢失，报 “instance no longer exists”）；`physics` 新增半影与硬边缘两条判据。校验浏览器：宿主机上的 Google Chrome 已不在，改用 Chrome for Testing 158（`--enable-unsafe-webgpu --use-gl=angle --use-angle=swiftshader-webgl`），改动前的基线数值与上一轮逐位一致。
- **纠偏：产品不进内核。** 上一版把“水面”做成了内核组件（喷发、雨滴、湍流、飞沫撞击、盆形都是内核参数），这违反 §2/§3 的分层与 §14 的方向——vork 让 Agent 写场景与 GPU 程序，AgentField 让 Agent 写空间/时间意图；内核只提供通用机制，水是上层用通用能力写出来的产品（three.js 的内核没有水，Blender 的内核不预设海面）。本版按这个原则重构：删除内核里的水面组件及其命令、内存区、哈希与导出；新增一个通用机制——**动态网格**；水花与池塘改写为页面层产品（`runtime/app_water.mbt`），只通过通用 API 驱动引擎。
- **动态网格（通用机制，Protocol 29 / Plan 30）**：对应 §3.1 的不变量“纯数值/变换变化可以在同一 spatial topology 上更新”。`engine.updateMesh(id, vertices)` 在拓扑（索引缓冲）不变的前提下整体替换顶点数据：运行时把浮点写入 MESH_INPUT，`mesh_update(id)` 导出调用 `MeshStore::update`，要求顶点数与原网格相同，否则返回 −5；未知 id 返回 −4。内容哈希随顶点重算，因此安装哈希与计划哈希跟着变化；运行时据此让安装清单缓存失效，两个渲染器按网格的内容哈希判断是否需要 `bufferSubData` / `queue.writeBuffer` 重新上传顶点（索引缓冲不动）。它是“状态时间”在页面侧的出口：页面代码把任一 tick 的顶点算出来交给引擎，引擎的权威状态、计划、哈希、拾取契约都不变。证据（Node）：更新后 `meshHash` 变化、安装哈希与计划哈希变化而实体数不变；同一次更新重复执行得到同一哈希，另一引擎得到同一哈希；长度不符返回 −5 且哈希不变。
- **发射器的通用出生相位**：`burst`（出生窗口长度）原本写死“周期边界后第 8 tick 起”，那是为水花丘峰值调出来的场景参数；现改为通用参数 `phase`（窗口起点，0 ≤ phase < period，`CMD_EMITTER` 53→57 字节），进入发射器哈希。`stretch`（沿速度拉伸）保留，它是通用的粒子朝向能力。
- **页面层产品：水面**（`runtime/app_water.mbt`，不是引擎能力）。页面持有一份 46×46 的高度场（Q16.16，双缓冲蛙跳积分、向零截断的阻尼、静止归零、体积守恒的脉冲），扰动源（周期喷发、哈希湍流、雨滴、飞沫跨过水面的撞击）都是页面代码；每 tick 把高度场写成顶点（位置、差分法线、uv）经 `updateMesh` 交给引擎，水面静止时不上传。飞沫撞击由页面从帧计划里读粒子矩阵得到（只比较相邻 tick）。网格取 46×46 是为了落在通用上限内（4096 顶点 / 12288 索引），没有为此放宽引擎限制。“运行动态水花演示”与“运行雨滴池塘演示”都是这个产品的调用方：前者每 5 秒一次喷发（隆起 → 塌成环波 → 水片升起塌落 → 飞沫集中喷出并落回激起次生涟漪 → 水沿盆壁漫溢），后者只有雨滴与微风。材质用通用的坡度泛白图案（`PATTERN_SLOPE`，原名 `PATTERN_FOAM`，按几何法线坡度泛白并减少透射）。
- 本轮踩过的坑：原地更新高度场（高斯–赛德尔式）会指数爆炸，必须双缓冲；把 Q16.16 定点数当整数用（湍流次数算成 131072）会让测试像死循环；网格内切圆半径是 `size/2`；MoonBit 会把 `fn name(self : T)` 格式化成方法，调用处要写成 `self.name()`；重构时按锚点整段删除代码，夹在中间的无关函数（`physics_report`）会被一起删掉，必须对照导出清单核对。
- **灯：挂在实体上的补光（Protocol 30 / Plan 31，安装头 38 words，帧请求头 63 words，`METRIC_SLOTS` 46）**。对应 §20.3 第一项里的“多灯”。`engine.lamp({ target, color, intensity })` / `engine.clearLamp(id)`（`CMD_LAMP` 0x21，13 字节；`CMD_LAMP_CLEAR` 0x22，5 字节）是实体组件而不是独立对象：灯的位置就是实体求值后的位置，所以轨道能带着灯走；最多 3 盏（再挂返回 `ERR_CAPACITY`），`intensity` 0–8，删除带灯的实体须先清灯（`ERR_BUSY`）。安装头 word 28 是灯数、29..37 是每盏灯的 id / 颜色 / 强度；帧请求头 word 44 是灯数、45..62 是每盏灯的 id / x / y / z / 颜色 / 强度（求值后）。两套着色器在主光之后做同一段叠加：每盏灯按同一套 GGX 镜面、`kd × albedo / π` 漫反射与清漆项累加，辐射 = 颜色 × 30 × 强度 / (1 + 0.12 d²)，与主光同一条衰减律；30 这个系数使“强度 1、距离约 3”与主光在地面上的辐亮度相当（沿用主光的 180 会在 3 个单位外过曝）。主光仍是唯一投影光，两后端的 `features` 如实声明 `maxLights: 4`、`shadowLights: 1`。WebGPU uniform 块扩到 576 字节（144 floats：`fill` 108..119、`fillColor` 120..131、`fillCount` 132）。灯强度是可轨道化属性 `lampIntensity`（目标必须已有灯，否则 −5）。判据：`gpu.mjs physics` 新增三条，两后端逐值相同——灯亮度 0.805 对解析 0.807（0.3%）、灯衰减 1.299 对 1.297（0.2%）、多灯叠加（主光 + 灯 的线性辐亮度 = 各自之和）0.999 对 1.000（0.1%）。默认参数下参考场景指纹不变（`2c1815b628c0921a` / `463c66aaa0da43f2`）。
- **程序时间：弹簧轨道与噪声轨道**（§8.2 轨迹模型的后两类，此前只有 keyframe 与 orbit）。`kind: "spring"`（`from`、`to`、`omega` 1/16–64 rad/s、`damping` ζ 0–4）是二阶阻尼系统的阶跃响应，Q16.16 定点闭式解（`exp_neg_q`：泰勒级数加重复平方；`sqrt_q`；已有的 `cos_q` / `sin_q`）：欠阻尼过冲并振荡，临界与过阻尼单调趋近；`kind: "noise"`（`base`、`amplitude`、`frequency`、`octaves` 1–4、`seed`）是多倍频值噪声，格点值由整数哈希给出、smoothstep 插值，每帧是 tick 的纯函数。噪声的格点不周期，所以循环模式下后半个循环与前一个循环的噪声做 smoothstep 交叉淡化：接缝处 C1 连续，对任意频率成立，不增加校验约束（测试 “noise tracks loop without a seam and repeat exactly”）。弹簧在循环模式下每个周期从 `from` 重新出发，天然的周期冲击。
- **材质参数轨道**。`roughness`、`metallic`、`transmission`、`clearcoat`、`color` 与 `lampIntensity` 都可以作为轨道属性（键、弹簧、噪声皆可）；求值后裁剪进各自范围，并进入 `snapshot_hash`（轨道能改动的字段都必须进快照哈希，否则实例缓冲不刷新）。
- **程序轨道的求值范围校验**。键轨道逐键校验、插值不会越界，但噪声是 base ± 振幅、弹簧会过冲，只校验端点不够：噪声要求 base ± 2 × 振幅（各倍频之和最多 15/8 倍振幅，2 倍给定点乘法的舍入留余量）的三个角点都落在属性的合法域内；欠阻尼弹簧额外校验过冲角点 2·to − from。于是位置、缩放这些不能裁剪的属性在任何 tick 都不会越界（测试 “procedural tracks are validated over the whole range they can reach”）。
- **页面层对上述机制的使用（不是引擎能力）**。时间轴：月球成为一盏冷色灯，随它的轨道绕柱子转动；地面上一个暖色实物灯；旋转立方体多了颜色轨道（橙 ↔ 冷蓝）和每转一圈触发一次的缩放弹簧。动态水花：水花后方一盏冷色轮廓灯，每次喷发时被“推开”再由位置弹簧轨道摆回（光随摆动扫过水花片）；盆边一盏暖色反弹灯；两侧喷嘴挂偏航噪声轨道，喷柱轻微摆动。雨滴池塘：岸上一盏会闪烁的灯笼，自发光与灯强度两条噪声轨道用相同的种子与频率，所以光晕与照明同步闪烁。全部是页面代码（`runtime/app_time.mbt`、`runtime/app_rain.mbt`）调用通用 API。
- 本轮踩过的坑：`engine.environment({...})` 是整体替换语义，漏写的键回到默认值——判据脚本只传 `exposure` 把环境光强度重置成 1，多出来的 12% 辐亮度差点被当成灯的着色错误（两后端数值完全一致这一点提示是系统性差异而不是后端 bug）；MoonBit 里 `loop` 也是保留字（此前已知 `local`、`move`）；`transact` 只检查最后一条命令的错误码，演示场景里中途失败的命令会被后续成功命令盖掉，所以三个演示的摘要都加了 `lamps` / `tracks` 计数供核对。
- **相对轨道**（Protocol 31 / Plan 32，`CMD_TRACK` 29→33 字节，`TRACK_SAMPLE_WORDS` 12→13）。对应 §20.3 里的“相对轨道”。`relative: true` 的轨道不替换属性，而是把它的值加到绝对轨道的结果（没有绝对轨道时是 authored 值）之上。求值分两遍：先绝对轨道（同属性编号大的覆盖编号小的），再相对轨道（按编号顺序累加）；结果裁剪进属性的合法域（位置 ±`MAX_COORD`、缩放不低于 1 LSB、材质与标量各自的范围）。相对轨道的偏移量本身只要求是合法向量，所以缩放可以加 −0.5 的偏移，而绝对值 −0.5 仍被拒绝。标志位进入时间哈希，`sampleTracks()` 每条样本多一个 `relative` 字段，值仍是该轨道自己的偏移量。为此 `World::evaluate` 先记下每个实体的 authored 位姿。
- **发射器的出生记忆**。粒子的发射原点与偏航取喷嘴在它**出生 tick**（`tick − age`）的位姿——authored 位姿加上该 tick 的位置/旋转轨道（含相对轨道），而不是当前 tick 的位姿。于是喷嘴转动或平移时喷柱不再刚性摆动，先喷出的粒子保持原来的方向（测试 “particles launch from the pose their emitter had when they were born”：转向且平移的喷嘴，每个粒子各沿出生方向，误差小于 1/256）。从未求值过的世界仍退回当前位姿，所以直接调用 `particle()` 的旧用法不变；没有位置/旋转轨道的实体走快路径。
- **屏幕空间反射 `ssrStrength`**（环境参数 0–1，默认 0；`CMD_ENVIRONMENT` 64→68 字节，安装头 39 words，帧请求头 64 words，`METRIC_SLOTS` 47）。对应 §20.3 里的“屏幕空间反射”。粗糙度 ≤ 0.7 的表面沿**几何法线**反射视线向量，在屏幕空间步进 36 步（步长 0.08 起、每步 ×1.1），用线性深度判定命中（射线点落在场景表面之后 0.02–0.5 个单位），命中后 5 次二分细化；权重 = 强度 × (1 − roughness)⁴ × Schlick 菲涅尔（F0 按金属度混合 0.04 与基色亮度）× 屏幕边缘淡出，结果与透射一样在显示域混合，金属按基色染色。射线刻意用顶点法线而不是法线贴图扰动后的法线：两个后端的纹理行序约定不同，细法线本来就有差别，反射方向一变命中就完全不同。通道编排：WebGL2 在不透明通道 resolve 之后把光滑的不透明分组重画一遍（深度函数本来就是 LEQUAL），再画半透明与透射分组；WebGPU 新增一个 `less-equal` 深度比较的管线和一个反射通道（加载 MSAA 颜色与深度，重画光滑的不透明分组，resolve 到 final_frame），透射合成通道同样带 SSR。离屏条件新增“`ssrStrength > 0` 且存在光滑分组”。两后端 `features` 声明 `screenSpaceReflection: true`。反射源是**不透明通道**的颜色与深度，半透明几何不在反射里（见 20.2）。默认 0 时六个场景指纹逐位不变。判据：`gpu.mjs physics` 新增 `reflection`（镜面地板上自发光球的反射像落在“相机到球的镜像点”的连线与地板的交点上，幅值等于菲涅尔 × 光泽⁴ 的解析混合：WebGL2 20.48 对 19.87、WebGPU 20.32 对 19.87，误差 3.1% / 2.3%）与 `mirrorCtrl`（离镜像点 2.4 个单位处零变化）。
- **顺带抓到并修掉的既有缺陷**。(a) WebGPU 离屏路径在没有透射时不画半透明分组：合成通道以 `has_transmission` 为条件，只开了 bloom / 调色 / AO 的场景里半透明实体会消失；现以“不透明分组之后还有分组”为条件，并在后续通道需要时 store 深度。(b) WebGPU 反射通道一度沿用渲染图的 `storeOp: "discard"`，把深度丢掉，随后的合成通道深度测试失败（水花片与水面在 WebGPU 上消失、两后端像素差异超容差）——中间通道必须显式 store 后续通道要 load 的附件。(c) `transact` 只检查最后一条命令的错误码，中途失败的命令会被后面的成功命令盖掉：动态水花演示的轨道编号 65、70、72、73、80–84 超出 `MAX_TRACKS`（64），被 −5 拒绝却无人知晓——上一轮写的轮廓灯弹簧与喷嘴噪声轨道其实从未生效；现在事务里**任何一条**命令失败都会回滚并抛出带原因的错误，演示编号重排到 64 以内（动态水花从 10 条轨道恢复到 19 条）。(d) WebGPU uniform 结构体在 `fillCount` 之后有对齐填充，`ssr` 在 float 133 而不是 144：手写偏移必须按 WGSL 的对齐规则逐字段算，不能按“恰好填满”估算。(e) WGSL 里 `textureSample` 只能出现在一致控制流中，依赖 `roughness`（来自贴图采样）的分支里不能采样，场景颜色要先在一致分支里取出来。
- **页面层对上述机制的使用**。水花验收场景、动态水花与雨滴池塘开启 `ssrStrength 0.7`（水面反射盆壁、桌面、岸边的卵石与灯笼）；动态水花的五片水花片各挂一条相对噪声轨道（滚转 / 偏航 / 俯仰 0.03 / 0.02 / 0.05 rad，1.4 Hz，两个倍频），叠加在原来按键帧升降的爆发动画之上；两侧喷嘴的偏航噪声配合出生记忆，喷柱以物理的方式摆动。全部是页面代码调用通用 API。
- **对照 three-live（Google，Apache-2.0，自称 “AI-First Native 3D”）之后的取舍**。three-live 的出发点是“LLM 最擅长写简洁的 Three.js 代码”：agent 写标准 Three.js，在沙箱里即时编译，再到 Filament / RealityKit / WebXR 上原生运行。它的实现哲学里与渲染器无关、值得吸收的是**面向 agent 的闭环**：(1) 每个错误都是带编号的结构化诊断（TL100–TL606），未知键给拼写建议（`grabbable` → `grab`），越界值说明被裁到了哪；(2) 场景级 lint（相机在物体里、物体不在视锥内、场景太小、金属材质没有环境光）与可达性检查；(3) 给 agent 的无头工具：零 GPU 的四视图 contact sheet、对参考图的 IoU 对比、确定性 60 Hz 的 sim 与 reset/step 的 “agent gym”；(4) `llms.txt` / `llms-full.txt` 这类单文件上下文 feed 与可直接粘贴的系统提示片段；(5) 先在沙箱里编译校验、失败自动修复一次、再热替换——“坏的生成永远不弄坏正在运行的场景”。**不采纳**的部分与 §14 一致：AgentField 让 agent 写类型化的空间/时间意图而不是 Three.js 代码，由 MoonBit/Wasm 编译成 Frame Plan；也不做“未知类名静默降级、幻觉属性变成空操作”的宽容回退——命令必须被校验，被拒绝时必须说清原因（§5、§13）。本轮把 (1)–(4) 按 AgentField 的模型落地；(5) 我们已有对应物（`beginRevision` / `transact`），差的是自动修复。
- **API 规格表是单一事实来源**（`runtime/schema.mbt`）。每条授权命令的参数、取值范围（含开区间、整数、向量）、枚举与关系规则写在一张表里；`engine.apiSchema()` 与 `engine.diagnosticCodes()` 把它暴露给任何调用方，`npm run llms` 据此生成 `llms.txt`。Node 测试 “the API schema is the single source of truth for what the core accepts” 对表里每个有界参数做边界探测（下界、下界外一步、上界、上界外一步），所以表与内核不能悄悄漂移——它第一次运行就抓到三处不一致：`spawn` / `spawnMesh` 根本不校验 `rotation`（任意角度都收，而 `rotate` 要求 ±16 内）；颜色规则不统一（灯拒绝超过 24 位的颜色，spawn / color / light / environment 则静默截断）；未知的 `shape` 名被静默当作立方体。现在 spawn / spawnMesh 校验 rotation，颜色在五处统一为 0x000000–0xFFFFFF（越过即 −5），未知 shape 返回 −2。
- **结构化诊断**。每个命令返回的观察都带 `diagnostics`（`{ code, severity, command, param, message }`）：AF1xx 命令层（AF101 未知的命令 / 种类 / 属性、AF102 无法解码）、AF2xx 授权层（AF200 越界、AF201 未知键——警告级，命令照常执行、AF202 某参数越界或不在枚举内并给出期望范围与实际值、AF203 相机位置与目标重合、AF204 引用了不存在的 id 并指出是哪个参数）、AF3xx 资源与场景（AF301 容量满、AF302 实体仍被引用，或网格、贴图仍被实体使用、AF311–AF316 见下）。拼错的键或枚举值按编辑距离给出 “did you mean …?”；缺了必填参数（例如噪声轨道的 `frequency`）直接说 “is missing: it must be above 0 and at most 64”。事务失败时抛出的错误带上第一条失败命令的原话。诊断只在 JS 边界生成：内核仍只返回错误码，桥接层用规格表解释它，内核因此仍是校验的唯一权威。
- **场景 lint**。`engine.lint()` 用帧计划里的模型矩阵把每个实体包围盒的八个角点投到屏幕上，报告 AF311（没有可画的东西）、AF312（相机在某个实体内部）、AF313（哪些实体在视锥外）、AF314（什么也看不到）、AF315（场景覆盖不足画面的 2%）、AF316（相机离物体不到 0.2 个单位却占了半个画面），并给出 `inView`、`coverage`、`nearest`；自定义网格的范围从安装清单的顶点算出。它是观察，不是第二份真相。第一版用包围球估计，把 8×8 的地板判成“相机在物体里”、覆盖率 101%，才改成角点。
- **agent 工具**（`scripts/agent/agent.mjs`，`npm run agent -- …`）。`schema` 生成 `llms.txt` 风格的 API 参考（或 `--json`）；`lint scene.mjs` 在 Node 里跑场景，汇总诊断、lint 与物理发现，有 error 级发现时退出码为 1；`gym reset` / `gym step` 把场景与每一步的动作记进会话文件，每次调用都从 tick 0 重放，所以同样的步骤永远得到同样的观察（`--watch` 挑选要回报的实体）；`sheet` 在浏览器里按 tick 渲染 contact sheet，每帧标注 tick、实体数、在视野内的数量、覆盖率与 lint 代码，两个后端都行。场景文件就是一个 `export default (engine) => { … }`：`scripts/agent/scenes/orbital.mjs` 是范例，`scripts/agent/scenes/broken.mjs` 集中了几种常见错误并配了测试。
- **反射缓冲：半透明几何进入屏幕空间反射**（纯渲染器改动，Protocol 31 / Plan 32 不变）。此前屏幕空间反射的反射源只有不透明通道，水面反射不出水花片和飞沫。现在反射源是一张**覆盖缓冲**（overlay）：不透明通道 resolve 之后，把它的颜色与深度拷进一张独立目标，再按主通道同样的状态把其余分组画进去（反射关闭），得到“没有反射效果的完整场景”；主通道里所有光滑表面的反射都采样这张缓冲。命中判定统一用一条**相机深度前置通道**：两个后端都用阴影程序加 `camera_view_projection`、画全部分组、像素中心采样的单采样深度——此前 WebGL2 用 MSAA resolve 出来的深度、WebGPU 用前置通道，边缘像素的命中不同。反射源里透射表面采样的是不透明场景（两后端一致）。WebGL2 新增覆盖 FBO（颜色纹理 + 深度纹理）与前置深度 FBO；WebGPU 新增覆盖 MSAA 目标（resolve 到可采样的 `overlay_frame`）与覆盖深度，前置通道扩展到全部分组。步进参数改为步长 0.08 起、每步 ×1.1、上限 0.3、56 步、厚度判据 0.02–0.8（原来步长涨到 0.4 以上，跨过远处小球时采样点落到球后面，反射时灵时不灵）。默认 0 时六个场景指纹逐位不变。判据新增 `reflectionAlpha`：单层半透明自发光方片的反射像同样落在镜像几何决定的交点上，幅值等于菲涅尔 × 光泽⁴ 权重的解析混合——两后端均为 11.120 对 11.116（0.0%）；原有 `reflection` 两后端均为 19.843 对 18.837（5.3%）。
- **这一步抓到的坑（每一个都让 GPU 进程空转、页面看起来像挂死）**。(a) 覆盖通道开始时没有重新 `useProgram`：SSAO 之后绑着的是 AO 程序，覆盖通道里的所有绘制都在用 AO 着色器跑——慢约一百倍，结果也是错的；主通道没事只是因为它在绘制前重新绑定了程序。(b) 0 号纹理单元残留着 SSAO 留下的纹理，覆盖通道里的阴影采样读的是它；主通道会重新绑定阴影图，任何新增的绘制通道也必须。(c) 新建的前置深度纹理创建时留在 7 号采样单元上，再作为深度附件绑定就构成反馈回路，WebGL 静默丢弃整个绘制、不报错。(d) 前置通道在资源创建之前运行，所以从第一帧起就不生效。(e) 两个后端的覆盖通道最初对 alpha 分组的状态不同（WebGL2 写深度、WebGPU 不写），反射源因此不一致；现在都与主通道相同。(f) 定位手段：Chrome 里 `gl.finish()` 并不等待，要用一次 `readPixels` 作为同步点；一个卡住的标签页会拖垮整个 GPU 进程，之后的每次测量都不可信，必须重启浏览器再测；二分时每次只改一个变量，并且把结果打印出来再下结论。
- **既有的渲染特性（没改，记录在案）**：渲染器不剔除背面，alpha 混合的绘制又不写深度，所以封闭网格（球、薄片的两层）会被混合两次——直接看到的是“双重混合”的颜色。反射源里如果给 alpha 分组写深度就只剩一层，反射与直接观感不一致，所以覆盖通道沿用主通道的 alpha 状态；判据也因此改用单层方片。
- `compare`：开反射的三个场景因为反射了半透明几何，两个软件光栅器的贴图差异被反射放大，仍在声明的容差内——水花 4.679 / 92.70%、动态水花 5.514 / 93.15%、雨滴池塘 0.923 / 98.42%（只有不透明通道时为 4.118 / 94.20%、4.802 / 94.95%、0.895 / 98.53%）。
- 最终自动化结果：MoonBit **77/77**，Node **74/74**，`npm test` 通过；WGSL 三段着色器 Tint 校验通过（425 行 / 20 行 / 211 行）；`gpu.mjs compare` 六场景全部一致且不关闭任何效果：参考 0.045 / 99.91%（`2c1815b628c0921a` / `463c66aaa0da43f2`）、建模 0.090 / 99.77%（`5859003a812bc6b2` / `689fb295c68262fd`）、时间结构 0.042 / 99.92%（`67546ecc80b11686` / `7687daabb7ba2be5`）——这三个场景的像素指纹逐位不变；水花 4.679 / 92.70%（`686ff3843ec404e6` / `b1963a9d8f5edf59`）、动态水花 5.514 / 93.15%（`c673f56dff4d41e7` / `022cbcdc2254599c`）、雨滴池塘 0.923 / 98.42%（`675b954e9eee1c46` / `a4c471f4c5a6a7a2`）；`gpu.mjs physics` 十二条判据两后端全部通过、逐值相同。
- **目录清理与规范（2026-11-30，不改引擎行为）**。`tests/engine.test.mjs`（一个文件 74 个测试）拆成 `tests/helpers.mjs` 加按领域的十个文件（`state` 16、`mesh` 14、`material` 13、`time` 9、`environment` 7、`ml` 6、`authoring` 4、`physics` 2、`render-graph` 2、`lighting` 1），每个文件只导入自己用到的符号；`scripts/` 按用途分组——`scripts/gpu/check.mjs` → `scripts/check/gpu.mjs`、`scripts/plan-bench.mjs` → `scripts/check/plan-bench.mjs`、`scripts/agent.mjs` → `scripts/agent/agent.mjs`、`scripts/scenes/` → `scripts/agent/scenes/`、`scripts/serve.mjs` 与 `scripts/copy-wasm.mjs` → `scripts/dev/`；`package.json`、脚本头部的相对路径与用法说明、`tests/authoring.test.mjs`、`AGENTS.md` 与本文的路径同步（本文历史条目里的脚本路径已按新路径改写）；新增 `docs/README.md` 索引，`AGENTS.md` 写入目录约定。页面层（`app*.mbt`、`*_demo.mbt`）仍在 `runtime/` 包里，拆包是建议项，未做。证据：MoonBit **77/77**，Node **74/74**，`npm test` 通过；`gpu.mjs wgsl` 三段着色器校验通过（425 / 20 / 211 行）；`gpu.mjs compare` 六场景摘要与清理前逐位相同（参考 `2c1815b628c0921a` / `463c66aaa0da43f2`、建模 `5859003a812bc6b2` / `689fb295c68262fd`、时间结构 `67546ecc80b11686` / `7687daabb7ba2be5`、水花 `686ff3843ec404e6` / `b1963a9d8f5edf59`、动态水花 `c673f56dff4d41e7` / `022cbcdc2254599c`、雨滴池塘 `675b954e9eee1c46` / `a4c471f4c5a6a7a2`）；`gpu.mjs physics` 十二条判据两后端全部通过、逐值相同。
- **核心机制第一层：散点场（Scatter–Diffusion 的 wasm 参考实现，Protocol 32 / Plan 33，`METRIC_SLOTS` 48）**。对应 §3.4 的前四个阶段，此前代码里没有任何 scatter 实现（§20.2 已补记）。`engine.scatter({ target, resolution, iterations, diffusivity, centre, halfExtent })` 把一个**带发射器的实体**变成散点场：发射器在该 tick 的全部存活粒子（`World::particle`）按格心三线性撒进均匀三维网格（每边 2–16 格，最多 2 个场），做零通量边界的热扩散 `out = here + (diffusivity/6)·Σ(邻居 − here)`（密度与预乘的颜色通道共用同一个 stencil），再重建密度、法线（−∇密度，中心差分）与颜色（预乘颜色 / 密度）。`engine.sampleScatter(tick)` 返回每个场的头信息与 wasm 内存上的 `Float32Array` 视图（每格 7 个浮点），tick 必须显式给出。整个场是 tick 的纯函数：场 = D^k(splat(particles(tick)))，不携带跨 tick 状态；暂存修订里的修改会被读到，回滚后恢复。场存续时清发射器、删实体返回 `ERR_BUSY`；满了返回 `ERR_CAPACITY`。新线性区 `SCATTER` 在 7 442 432（粒子区与物理区之间的空隙，没有抬高 GC 堆起点）；新导出 `scatter_address`、`scatter_evaluate`；新命令 `CMD_SCATTER`（41 字节）、`CMD_SCATTER_CLEAR`（5 字节）；`observe()` 带 `scatterCount`；规格表新增 `scatter`。判据：`moon test` 三条——质量守恒（无扩散时 Σ密度 = Σ粒子权重，扩散后不变，误差 < 1e-4）、扩散方差（16 步、`diffusivity` 1 时每轴二阶矩增加 2·(1/6)·16 格²，实测 5.58 格²）、法线朝向、颜色归一、逐位可重放、短脉冲随 tick 上升；`node --test` 四条——场的形状与数值、确定性与暂存回滚、输入校验与引用保护、事务回滚。**没有渲染**：场还不在 Frame Plan 里，两个 GPU 后端读不到它，页面没有任何可见变化；GPU 上的撒点、扩散与体积着色，以及可替换的 `DiffusionOperator`（含学习算子）是下一步。〔实测〕Node 22、256 个粒子：8³ 网格 16 步 1.63 ms，16³ 网格 16 步 10.6 ms、64 步 41 ms。
- **下一版本设计稿（第二版，`agentfield-next-version-design.md`）**。第一版把主线写成了补全一套通用光栅管线（G-buffer、探针、SSR、AO 逐项对照 three.js 的光照文章），偏离了引擎自己的核心，已按核心重写：主线是**时空结构上的扩散填充**（散点场 → 可替换的扩散算子 → 两个 GPU 后端的实现与等价测试 → 结构派生的材质场），光影、agent 闭环降为支撑，只补核心需要的部分；three.js 与 vork 是目标，不对标，也不复刻。参照材料：Ben Houston《Building the AAA Lighting Pipeline in Three.js》（按标题单独检索，ben3d.ca，2026-11-09）、Material Painter（GPL-3.0，只借思路）、3DCodeVerse（论文 arXiv `2610.22341`；代码 Apache-2.0，数据集非商业许可）——都不引入代码或数据。它还记录了一个此前漏掉的冲突：用户提出的“直通方案”里的 CPU 直接绘制，与本文开头“明确禁止 CPU 作为渲染后端”、§1 非目标、§1.1 硬约束正面冲突，是否解除约束待用户决定（该文 §8）。除已落地的散点场外，该文全部是设计，未开发、未获授权。

- **决策：引擎不选择 GPU 还是 CPU（2026-11-30，用户确认）**。WebGPU 与 WebGL2 是图形 API 的抽象，底层由硬件还是软件实现由平台决定；引擎只维持两个后端之上的统一上层，并保证 WebGL2 的兜底。本文开头、§1、§1.1、§9 表、§10 里“CPU 作为渲染后端”“首选 GPU 后端”“WebGL2 GPU 降级”“CPU 不进行像素渲染”等表述已改为平台中性：像素只经图形 API 生产，wasm 只做结构与场的求值，不自带软件光栅器。此前提出的“直通方案”（wasm 软件光栅器）、CPU 分层策略与按适配器名字决定的软件适配器档位均否决。通用光影、帧纹理、逐通道计时、质量档保留为渲染与建模引擎的基本能力，与“时空结构上的扩散填充”并行推进；批准的执行计划见 `agentfield-next-version-design.md` §12。

- **散点场上了屏幕：两个图形 API 后端同时画出体积（Protocol 33 / Plan 34，批准计划的阶段 1）**。先修场的两处小问题：哈希只覆盖 `cells × 7` 个浮点（原先把整个 16³ 暂存区的旧尾巴也哈希进去，两个尺寸不同的场并存时后一个的哈希会被前一个污染）；头信息空闲的三个字用起来——13 = 峰值密度、14 = `extinction`（0–8）、15 = `emission`（0–4），是场的外观参数，`engine.scatter` 接受，默认各 1，`CMD_SCATTER` 41→49 字节。`render()` 在已经求值好的世界上调用 `emit_scatter`（与 `sampleScatter` 共用同一份求值），写 `SCATTER` 区、把每个场的哈希混入计划哈希、导出 `scatter_length`；帧请求头（64 个字已满）不动，桥接层照粒子的先例挂上 `RenderPlan.scatters`。**帧纹理**是新立的一条通用能力：渲染器持有、按尺寸预分配、每帧更新，不进纹理库与安装哈希；计划里的 `frameTextures` 每项是 `{ key, width, height, depth, format, pixels }`，两个后端按 key 复用并更新（WebGL2 `texImage3D` / `texSubImage3D`，WebGPU `queue.writeTexture`）。场是它的第一个使用者：密度按峰值归一化存成 R8 3D 纹理，颜色存成 RGBA8 3D 纹理。**体积通道**是 color 通道内部的一步，两个后端镜像实现：重建射线，与场的盒子求交，用场景深度截断起点，固定 48 步步进，发射–吸收模型，颜色乘环境光与主光，走与场景相同的 `acesFilm` + `toSrgb`，位置在不透明与 SSR 重画之后、半透明之前；体积不投影、不接阴影。WebGL2 为此新增 3D 纹理 FFI，通道结束后重做主通道的绑定；WebGPU 用独立的着色器模块、管线与绑定组布局（后处理模块里 group(1) 的绑定已占满），画进多重采样颜色缓冲。踩到的坑：WebGPU 上没有半透明几何时合成通道不运行，画进多重采样缓冲的体积从不被解析到最终纹理——两个后端的采样像素在补上“有体积时合成通道也运行”之后才完全一致（中心 [51,45,30]、上方 [95,117,132]；亮像素 144 058 对 144 057）；WGSL 里深度纹理的 `textureSampleLevel` 级别必须是整数，且深度纹理不能配过滤采样器（改为按像素坐标 `textureLoad`）。`features.scatterVolumes` 两端同时声明。**判据**两条，两端都过：`volumeAlpha`——中心射线上的累积不透明度，用“暗背景 + 自发光墙”两次渲染把显示空间混合里的 α 解出来，与页面内的 JS 参考步进器（同一射线、同 48 步、同一量化纹理）比较，实测 0.713 对 0.714；`volumeOcclusion`——前方的实心立方体完全遮住场，中心像素 0 级差异（判据场景把喷嘴粒子的不透明度设为 0，否则落在中心视线上的粒子会替体积作答）。`compare` 新增场景 plume（tick 20）：两端平均差 0.038、99.92% 像素 ≤16，摘要 WebGL2 `9c0ce9352fcf69d9` / WebGPU `8da1b220dddf45fa`；原有六个场景的摘要逐位不变。页面新增“运行散点场演示”（`runtime/app_scatter.mbt`，页面层）。**逐通道计时** `agentfield.profile(frames)`：WebGL2 每个通道后从一个专用的单采样目标读 1 像素来同步，返回每通道的平均毫秒；WebGPU 只返回整帧时间。踩到的坑：从仍被绑定的多重采样缓冲读像素是无效操作，同步不会发生，耗时会推到下一个标记上——第一版就这样把体积的耗时错记成 bloom。本机（软件实现，768×480，12 帧平均）：参考 59 ms、建模 105、时间结构 72（走直通路径）；水花 486 = 阴影 3 + 不透明 139 + SSR 重画 160 + 半透明 95 + present 12；动态水花 633；雨滴 247；plume 309，其中**体积通道约 185 ms**（密度为 0 的步进不再取颜色纹理之前是 287 ms）。结论：体积通道在软件实现上是 plume 整帧的大头，真实硬件上未测；后续按质量档做半分辨率体积或自适应步数。最终自动化结果：MoonBit **80/80**，Node **79/79**，`npm test` 通过；WGSL 四段着色器 Tint 校验通过（425 / 20 / 214 / 93 行）；`physics` 十四条判据两后端全部通过；`compare` 七场景全部一致。

- **线性 HDR 场景缓冲（批准计划阶段 2 的第一步，有意的管线升级，走离屏路径的场景摘要全部重录）**。此前 tone map 在几何着色器里完成，场景缓冲是 RGBA8 的显示空间颜色，透射、SSR、AO、bloom 都在显示空间合成。现在离屏路径把场景颜色、SSR 的 overlay、最终帧与 bloom 各级都存成 `rgba16float`：几何着色器输出乘过曝光的线性辐射度（`uLinear` 开关），透射与 SSR 的混合、AO 与 bloom 的合成都在线性空间进行，tone map 移到 present。**直通路径（没有任何离屏效果的帧）走原代码**：参考、建模、时间结构三个场景的摘要逐位不变（`2c1815b628c0921a` / `463c66aaa0da43f2`、`5859003a812bc6b2` / `689fb295c68262fd`、`67546ecc80b11686` / `7687daabb7ba2be5`）。WebGL2 需要 `EXT_color_buffer_float`（本机可用；不可用时 `features.hdrScene` 报 `"rgba8-display"`，走原来的显示空间路径），离屏清屏色换成能 tone map 回同一显示色的线性值；WebGPU 的 `rgba16float` 是核心能力，离屏路径用一套独立的半浮点多重采样目标与对应格式的三条管线，直通路径仍用画布格式的目标与管线。两个后端都声明 `features.hdrScene: "rgba16float"`。**踩到并修掉的不一致**：线性管线落地后，半透明几何在直通路径里仍按显示空间混合、在离屏路径里按线性混合，同一个物体两条路径下样子不同。`reflectionAlpha` 判据就是这样失败的：镜中的像是线性混合的正确结果（实测 41.8 对推算 40.7），而对照图走的是直通路径。修正为只要帧里有半透明几何就走线性路径（两端），混合永远发生在线性空间。判据随之重写到线性辐射度空间：`volumeAlpha` 先把显示字节反 tone map 再解 α（0.697 对 0.714）；镜面反射的两条判据把地面与发光体的显示色转回辐射度、在线性空间混合后再 tone map（反射 20.167 对 20.143，半透明片 14.269 对 14.406），场景改为只留发光体（开灯时球心与球底受光不同，而期望是从发光体显示的颜色反推辐射度；原先自发光为 2 时处处削顶成 255，这个近似被掩盖了），发光体自发光降到 0.5 以免削顶。`compare`：直通三场景摘要不变；离屏四场景重录——水花 4.461 / 93.11%（`0f3d40663463769a` / `5c99a09f1e98ed13`）、动态水花 5.140 / 94.10%（`0712b0144c4769e2` / `0427920b1a08a5e9`）、雨滴 1.267 / 97.07%（`f670baf3d9156f1f` / `00867671ca812519`）、plume 0.043 / 99.94%（`781478c0d019819c` / `ad96539438bb32ac`）。代价〔本机软件实现〕：半浮点多重采样缓冲的解析从约 1 ms 涨到约 17 ms，离屏场景整帧慢 10%–20%（水花 531 ms、动态水花 681、雨滴 299、plume 393），直通场景不受影响；真实硬件未测。MoonBit 80/80，Node 79/79，`physics` 十四条判据两后端通过。
- **解析天空按法线积分（批准计划阶段 2 的第二步，`environment({ ambientModel: "sky" })`，默认仍是 `"hemisphere"`）**。此前漫反射的环境光和镜面环境光用同一个方向查解析天空：`reflect(-v, n)`，一个随视角变化的反射方向。间接漫反射本该只取决于法线，结果是同一面墙俯视比平视暗一半（判据 `ambientHemisphere` 量的就是旧模型：0.479），竖直墙面偏暗。现在由 wasm 对解析天空（与两个着色器同一条公式）按法线做数值积分：余弦加权的分层采样（20 环 × 20 方位），法线方位 16 档（相对主光的水平方向，末尾重复一列给接缝）× 高度 32 档，按（环境色、强度、天空强度，开穹顶时再加主光颜色与位置）缓存，按峰值归一化后作为帧纹理 `sky-irradiance`（17 × 32 rgba8）随帧计划下发，峰值放在 `plan.skyScale`。两个着色器用（法线贴图扰动后的）法线查表得到漫反射环境光；镜面环境光继续用反射方向。ABI：Protocol 34 / Plan 35，帧请求头 65 字（第 64 字是环境光模型），`METRIC_SLOTS` 49（48 是环境光模型），`CMD_ENVIRONMENT` 72 字，SKY_TABLE 区在 7 856 128（6 字头 + 544 × 3 个浮点），标量导出 `ambient_model`、`sky_table_address`、`sky_table_length`。证据：表与页面内独立的 JS 积分（48 环 × 24 方位、精确三角函数）逐格比较，最大相对误差 0.57%（无穹顶）/ 2.9%（有穹顶，太阳光晕很窄），接缝两列逐字节相同；查找表重建 9–11 ms（无穹顶）/ 28 ms（有穹顶），命中缓存约 0.1–0.25 ms〔本机 Node〕；没有新增 GPU 通道。判据（两后端）：`ambientView` 同一面墙俯视与平视的间接漫反射之比 0.955（期望 1，容差 6%），`ambientHemisphere` 旧模型同一条比值 0.479（须低于 0.8，说明判据分得清两种模型），`ambientMonotonic` 天空模型下立方体顶面比侧面亮 1.792 倍（下限 1.2），两个侧面相差 0.0%。默认帧逐位不变：`compare` 七个场景两端的摘要与线性 HDR 那一条的记录完全相同。**踩到并修掉的问题**：① WebGL2 上所有法线都读到峰值（`ambientMonotonic` 只有 1.066）：`frame_texture_gl` 在单元 3 上传并把单元 3 留作活动单元，随后的 `gl_bind_texture` 把表绑到了单元 3，单元 8 上留着上一帧的白纹理；先上传、再选单元 8、再绑定。② 为了接表把 `environment * (漫反射项 + fenv)` 拆成 `diffuseLight * 漫反射项 + environment * fenv`，数学等价但浮点舍入不同，`compare` 有四个摘要变了（WebGL2 水花 `ab815008b2f4cf68`、时间结构 `7db7bd2b9f6e5fbf`、plume `c0ce19ed7d3cf99f`，WebGPU 动态水花 `3e82ff803cf6a676`；连跑三次结果一致，不是抖动）；默认分支必须原样保留旧表达式、天空模型另起一支，改回后 14 个摘要全部回到记录值。③ 采样布局：每环一个方位的螺旋有 25% 的偏差，改成环 × 方位的分层网格；循环里的元组分配让建表要 75 ms，改成标量循环后降到个位数毫秒；`flat` 在 GLSL 里是保留字。MoonBit 80/80，Node 81/81（新增环境光模型门控、查找表对独立积分两条），`physics` 十七条判据两后端通过，`wgsl` 四个模块有效。
- **屏幕空间反射只替换间接镜面（批准计划阶段 2 的第三步，仍是 `environment({ ssrStrength })`，默认 0 逐位不变）**。此前命中色是朝整个表面颜色插值：直接光、漫反射、自发光一并被替换，权重是 `强度 × 光泽⁴ × 菲涅耳`，命中色也不随粗糙度变化。现在着色拆成 `diffuseLight × 漫反射项 + specularLight × fenv`，反射只把 `specularLight` 从解析天空换成 `mix(解析天空, 命中辐亮度, 强度 × 覆盖度)`：直接光、漫反射、自发光不动，菲涅耳与金属染色就是解析项一直在用的 `fenv`，上面不再叠第二个权重。模糊是 GGX 宽度的锥（半角正切 = roughness²）：中心射线走原路（56 步、0.08 起步、二分 5 次），此外最多 7 条扰动射线（Vogel 盘，像素半径 = roughness² × 焦距像素 × 命中距离 / 相机距离，锥在命中处不足 16 像素时只有中心一条；扰动射线 28 步、0.16 起步、二分 3 次），盘按像素用阴影哈希旋转；只在命中的样本之间加权，命中样本带屏幕边缘衰减的份额就是覆盖度，未命中的部分退回解析天空，而不是把表面压暗。两端声明 `features.screenSpaceReflectionModel: "specular-cone"`。判据（两后端）：`reflection` 镜面点等于发光体辐亮度 × fenv（21.944 对 22.006，容差从 10% 收到 6%），`reflectionAlpha` 同式（15.472 对 15.657）；新增 `ssrSpecular`，受主光与天空照亮的地面反射一面黑墙，只减去（解析天空 − 墙）× fenv（70.26 对 70.52；地面的辐亮度取自关闭反射的那一帧，墙的取自同一帧里镜面射线的落点）；新增 `ssrBlur`，同一面镜子把地面粗糙度从 0.05 提到 0.5，越过镜像边缘的份额 0.000 → 0.000 → 0.047 / 0.072 → 0.445 单调上升（同一帧内的比值，fenv 随粗糙度的下降被抵消）。默认帧：reference、建模、时间结构、plume 的摘要逐位不变；开反射的三个场景重录——水花 4.443 / 93.31%（`cc72ea1f6d44709b` / `ef02ec91c01b578f`）、动态水花 5.142 / 94.12%（`a7ed3cbb2d13c067` / `a0f7792e9c57fb76`）、雨滴 1.269 / 97.06%（`0780cbeec75c4a0c` / `2b1e46b564bd72cd`）。`compare` 之外还看了页面：动态水花在 tick 200 关掉反射时水里没有水片的倒影，打开后出现，水面远侧那条深蓝色带在两种情况下都在（解析穹顶的天顶蓝在掠射角下的反射，原有行为）。**踩到并修掉的问题**：① 中心射线未命中时原先直接返回 0，清晰图像之外的像素永远得不到模糊的反射；改为中心射线只是核里的第 0 个样本。② `taps` 取了非整数（2.11 条），覆盖度的分母不严格，向下取整。③ 粗糙度 0.2 时镜像中心比 0.05 暗 14%，一度像缺陷，其实是 `fenv` 本身随粗糙度下降（0.179 → 0.153），比值判据不受影响。④ 给扰动射线换短步进只省了 5%–10%：反射通道的成本主要来自把光泽像素用整个主着色器重算一遍，不在步进长度上。代价〔本机软件实现，WebGL2〕：反射通道单射线基线 178 / 177 / 52 ms（水花 / 动态水花 / 雨滴），锥采样后 194 / 194 / 95 ms，整帧 633 / 779 / 395 ms；阶段 2.1 记录的整帧是 531 / 681 / 299 ms，差值里有多少来自阶段 2.2 之后的着色器变化没有单独量过。真实硬件未测。MoonBit 80/80，Node 81/81，`physics` 十九条判据两后端通过，`wgsl` 四个模块有效。
- **补光阴影（批准计划阶段 2 的第四步，`environment({ lampShadows })`，0–1，默认 0 逐位不变）**。灯是点光，此前不投影。现在每盏灯一张 512² 的深度图：三盏灯放进一张 `TEXTURE_2D_ARRAY` / `texture_depth_2d_array` 的三个层；渲染图在主光阴影通道之后为每盏灯加一个 `lampShadow{i}` 通道（`kind: "lampShadow"`，两个后端按同一份图分派，灯的个数进图哈希），复用主光的阴影程序、投影时的多边形偏移和 3×3 的 PCF；开启后 `features.shadowLights` 报 4，否则 1。灯总是挂在它照亮的物体上方，所以这张图从灯的位置垂直向下、150° 视场，覆盖灯下方约 3.7 倍高度的半径；近平面 0.25，演示里的灯座（半径 0.012–0.16）落在近平面之内，不会遮住自己的灯。透视深度图上固定的 NDC 偏置在不同距离对应的世界距离差两个数量级，所以接收点沿法线推 1.5 个纹元（纹元在世界里的大小 = 下落高度 × 0.0146），再加 0.0004 的常量偏置。`lampShadows` 兼作阴影强度（`mix(1, 可见度, lampShadows)`）。ABI：Protocol 35 / Plan 36，帧请求头 66 字（第 65 字），`METRIC_SLOTS` 50（49），`CMD_ENVIRONMENT` 76 字，标量导出 `lamp_shadows`；WebGPU 的 uniform 块从 592 字节增到 768（第 137 个浮点是强度，140–187 是三盏灯的视图投影），绑定 17 是灯的阴影数组；WebGL2 用纹理单元 9，进阴影通道前先把它从单元 9 上解绑（它的一层正是要画进去的深度附件）。判据（两后端）：`lampShadow`，灯下 0.4 处放一张不透明卡片，开阴影后灯下那点与“没有灯”的辐射度相同（残余 0.000，上限是灯贡献的 5%），`lampLit`，阴影旁那点开关前后相同（0.000，上限 3%）；渲染图开启时为 `shadow + lampShadow0 + color`。默认帧七个场景的摘要与阶段 2.3 的记录相同。页面上看过：雨滴场景的灯贴地（离地 0.085），本来就照不亮地面，也谈不上影子；把灯抬高 1.2 并在旁边立一根柱子后，柱子背光一侧的地面变暗。代价〔本机软件实现，WebGL2〕：每盏灯的阴影通道约 1 ms（雨滴 1 盏、时间结构 2 盏），主着色器里每个受灯照的像素多 9 次深度取样。没做的：灯的阴影不接 `shadowSoftness` 的 PCSS（透视深度图上遮挡体搜索的尺度要另算），没有按实体排除投射体。MoonBit 80/80，Node 83/83（新增门控与渲染图两条），`physics` 二十一条判据两后端通过，`compare` 七场景摘要不变。
- **扩散算子与时间（批准计划阶段 3，Protocol 36 / Plan 37；默认场逐位不变）**。场多了一个算子参数 `engine.scatter({ operator })`，三种算子是同一处接缝（`core/scatter.mbt` 的 `scatter_step`），按仓库惯例用 `Int32` 种类码加 match，不引入 trait：`"isotropic"` 是原有的热扩散；`"anisotropic"` 是边缘保持扩散，面权重 = rate / (1 + (Δ密度 / edge)²)，edge 取当前峰值的 1/8，同一面两侧的权重对称所以守恒，权重之和 ≤ 6 · rate = diffusivity ≤ 1 所以稳定；`"advect"` 沿速度对流，半拉格朗日回溯，每次迭代把一格的内容沿这格的速度移动 diffusivity / 60 秒，单轴不超过 1 格。速度通道：`SCATTER_CHANNELS` 7 → 10，每格末尾三个浮点是落进这格的粒子的密度加权平均速度（闭式弹道解对时间的导数：方向 × 初速 − 重力 × 时间），像颜色一样按密度预乘泼溅；只有对流算子随场搬运它，另外两个算子下每格报告样本带来的原值，所以默认路径不为此多付扩散的代价。ABI：`CMD_SCATTER` 49 → 53 字节（第 12 字是算子），SCATTER 区每个场的头 16 → 17 字、区版本 1 → 2；渲染器只读密度与颜色，体积着色不变。轨道：`scatterIterations`（0–64，整步生效）与 `scatterDiffusivity`（0–1）成为可轨道属性，目标必须带着场（否则 −5），轨道能到达的每个值在设轨道时校验；求值后的步数与扩散系数进快照哈希。判据：MoonBit —— 8³ 的阶跃边缘，各向同性 16 步后 10%–90% 宽度超过 3 格，各向异性不到 1.5 格且不到前者的一半，两者质量都守恒到 1e-4；32 个以单位速度上升的粒子，对流 60 步（diffusivity 0.5，合计半秒）后质心比各向同性高 0.35–0.65，横向质心为 0；轨道驱动下五个 tick 五个不同的场，同 tick 同场。Node —— 速度只有竖直分量且在 0.5–1.5 之间、只出现在样本落进的格子里；算子往返；未知算子名 −5 且状态不变；同两条命令的两个引擎状态哈希与场哈希相同。默认帧：`compare` 七个场景的摘要与阶段 2 的记录逐位相同（plume 用的仍是各向同性，密度不变）。**学习算子实验**（计划里的门槛是“填充结果优于固定算子”）：以各向同性 64 步的场为参考，在 6 种发射器配置 × 5 个 tick 的参考切片上训练（480 片，621 s），再对留出配置的 4 步场做去噪。对参考的均方误差：输入本身 0.2417，未训练的网络一遍 0.2307，学习算子一遍 0.2358、四遍 0.2275，固定算子 8 步 0.1880、16 步 0.1242。学习算子只比输入好 6%，与未训练的网络同一水平，远不如多走四步的固定算子——**不达标，不并入**，只保留三种固定算子。代价〔本机 Node，每次求值〕：16³ × 16 步，各向同性 12.7 ms、各向异性 21.3 ms、对流 60.4 ms；64 步，68 / 129 / 235 ms。**踩到并修掉的问题**：① `scatter_advect` 往目标数组累加，而交换后目标装的是前一步的旧场，没有先清零，总质量从 22 涨到 5 × 10¹³，对流判据第一次跑就抓到了；② `moon fmt` 把 `0..<n - 1` 排成 `(0..<n) - 1`，区间上界要加括号；③ 起初让速度在所有算子下都跟着扩散，默认路径的代价涨了近一倍，改成只在对流时搬运。MoonBit 83/83（新增三条），Node 85/85（新增两条），`physics` 二十一条判据两后端通过。
- **粒子区溢出到散点场区（引擎缺陷，修掉）**。PARTICLE 区原来紧挨在 SCATTER 区之前，只有 1024 个矩阵的容量（7 340 032 起，102 400 字节），而核心的预算 `MAX_PARTICLE_TOTAL` 1024 数的是粒子，不是实例：拖尾最多让每个粒子变成 4 个实例，写进内存的矩阵因此可以到 4096 个。动态水花的粒子连拖尾是 1248 个实例，早就越过了区的末端，写进了当时这个场景并不使用的 SCATTER 区，所以无人察觉。重新生成水花、给同一个场景加上场之后，场的 163 840 字节把末尾那些粒子的矩阵改写成了场的浮点——被当成缩放系数的法线分量让水珠变成满屏的巨球，一帧的 GPU 时间从约 1.8 s 涨到 34 s。修法：PARTICLE 区搬进 PLAN 区后面的空闲空间（1 114 112 = PLAN + 64 KiB；计划最大约 16 KB），容量按上限的最坏情况留足（5 + 2 × 64 个头字 + 4096 × 25 个浮点，末端 1 524 229，在 ML 输入区 1 572 864 之前），写入处按这个容量设护栏，每个系统的实例数改在写完矩阵之后再记（护栏触发时计数仍然准确）。地址由 wasm 导出给运行时，没有镜像常量要改。回归判据（Node）：两个各 256 粒子、拖尾 3 的发射器加一个 16³ 的场，2048 个实例的缩放系数全部落在 0 到实体尺度之间，区的末端在 ML 输入区之前、不碰 SCATTER 区；把地址改回旧值，这条判据在第二个发射器的第 253 个粒子上失败（缩放系数 −1）。
- **水花测试在新引擎上重新生成（页面层）**。旧的水花用七片 `petal` 薄片立在水里当水冠；薄片的基础着色里能看到自己的四边形网格（关掉透射和反射都在），水珠排成规则的珠串。现在水冠是“发射器 + 场 + 体积”：盆心一股 200 个粒子的喷流泼溅进盆上方的一个盒子（16³，各向异性算子 8 步、diffusivity 0.6，消光 4、发射 1.6），由两个后端的体积通道画出来；静态场景是稳态喷流，动态场景每个周期一次爆发（`burst` 60），与周围的水珠发射器同步。七片薄片和它们的十三条轨道删掉，`petal_config` 随之删除；水珠、盆、水面、灯都保留。页面：静态场景 5 个实体、整帧约 738 ms；动态场景 tick 40 约 2.1 s（修掉上面的溢出之前是 34 s 的 GPU 时间）。`compare` 重录：水花 4.554 / 92.98%（`0deecb7aa821713e` / `2431d0cb66e96f79`）、动态水花 5.138 / 94.20%（`d8bd3f4aac00bb98` / `eb34af71f5252bfb`），其余五个场景不变。它离“像水”还远：体积只是一团发亮的白雾，不投影、不接阴影、只按环境光加主光的固定份额着色；水珠的珠串还在。MoonBit 83/83，Node 86/86。
- **AO 的契约：遮挡只压间接漫反射（批准计划阶段 4 的第一步，`aoStrength`、`aoRadius` 不变）**。此前 AO 在 present 里对整帧颜色做乘法 `color × mix(1, ao, 强度)`，直接光、镜面、自发光一并被压暗。现在遮挡只乘在漫反射反照率上（`diffuseAlbedo × mix(1, ao, aoStrength)`），直接光、间接镜面（含 SSR 命中）、清漆与自发光不动；材质自带的 AO 等 AO 贴图槽（阶段 4 的材质通道）落地后取 `min(材质, 屏幕)`。为此 AO 必须在几何通道里取得到：WebGL2 在不透明通道之前先做深度前置通道，再从这份深度算 SSAO（以前用的是不透明通道解析出来的多重采样深度），结果绑在纹理单元 10；WebGPU 把 SSAO 与模糊两个通道从不透明通道之后挪到之前，结果作为绑定 18 进主绑定组，`aoStrength` 进 uniform 块第 138 个浮点；present 里的乘法改为恒等于 1。两端声明 `features.ssao: "depth-half-res-indirect-diffuse"`。判据（两后端）：`aoDirect`，两面墙围出的墙角，只开主光、环境光为 0，开 AO 前后墙角那点的辐射度之比 1.000（容差 2%）；`aoIndirect`，主光为 0、只开环境光，开 AO 后墙角变暗到 0.880 / 0.867（上限 0.9）；`aoOpen`，同一帧里远离墙角的开阔地面点 1.000。`physics` 现在是二十四条判据；`compare` 重录开 AO 的两个场景——水花 4.416 / 93.31%（`0db4fd70fea9240c` / `5fb47ada6433a362`）、动态水花 4.948 / 94.55%（`6634ca088c45a364` / `75d6b6de2e85673a`），其余五个不变。**顺手修掉的一个原有缺陷**：WebGPU 的后处理绑定组按通道名加目标版本缓存（`post_textures`），present 那一组却不区分它的源纹理是没有合成的 `scene_view` 还是合成出来的 `final_frame`。序列里第一种“离屏但没有合成”的帧先建了缓存，之后每一帧的半透明、反射和体积内容都被丢掉（镜面场景里玻璃片消失、命中色变成白色、体积不可见）；反过来，这种帧排在合成帧之后时呈现的是上一帧残留的 `final_frame`（画面中央一个 128 像素的方块）。之前没有暴露，是因为判据序列里没有这样的帧。现在键是 `present-scene` / `present-final`。**踩到并修掉的问题**：① WebGPU 的直通路径在设置每帧 AO 状态之前就返回，一帧 AO 之后 `ao_strength` 与 `ao_view` 一直是陈旧的，后续直通帧乘着上一帧的 AO 缓冲；状态改到任何路径返回之前设置。② 排查时给 `physics` 加了 `DUMP=<前缀>`：把带标签的 WebGPU 帧写成原始 rgba（`DUMP_BACKEND`、`DUMP_LABELS`），并把这些帧的提交套上验证作用域——图像一出来，两个方向的症状（丢内容 / 残留方块）就指向了同一个缓存。**没做的**：半分辨率 AO 仍是线性上采样，没有联合双边上采样；没有 AO 贴图槽。MoonBit 83/83，Node 86/86。
- **材质通道第一步：镜面强度与不透明度模式（批准计划阶段 4 的第二步，Protocol 37 / Plan 38；默认逐位不变）**。`engine.specular(id, level)`，0–1，默认 1：非金属的 F0 从固定的 0.04 变成 `0.04 × level`，0 没有镜面瓣；金属、菲涅耳、SSR 与补光都用同一个 `f0`，所以一起跟着变。`engine.opacityMode(id, "auto" | "opaque" | "cutout")`，默认 `auto` 是原来的行为（opacity 小于 1 就混合）：`opaque` 忽略 opacity；`cutout` 在 `opacity × 贴图 alpha < 0.5` 处丢弃片元，其余照常写深度、不混合，所以带孔的薄片可以进不透明通道、不必排序。混合与否现在按模式决定，而不是只看 opacity：分组键带上这两个字段，WebGL2 的 `draw_color_group` 与离屏判定、WebGPU 的管线选择都先看模式。ABI：实体记录 57 → 59 字（57 是 specular，58 是 opacity mode），观察、安装清单、帧计划三处都带上，JS 侧模式以名字报告；两条命令各 9 字节（`CMD_SPECULAR` 0x25、`CMD_OPACITY_MODE` 0x26）；WebGPU 的 uniform 块第 188、189 个浮点。判据（两后端，读数完全一致）：`specular`，灰色球体、主光在相机正后方，中心像素的高光辐射度随档位 0 / 0.5 / 1 为 1.465 / 4.085 / 6.621，严格上升，1 对 0 超过 1.5 倍；`cutoutBelow`，发光墙前一张 opacity 0.4 的卡片，cutout 下墙面不变（比值 1.000）；`cutoutAbove`，opacity 0.6 时墙的剩余不到 5%（实测 0）；`cutoutBlend`，auto 模式下 0.4 的卡片混合出 0.591 倍（期望 0.6）。`physics` 现在是二十八条判据。Node 新增两条（门控、往返、暂存回滚、分组）。`compare` 七个场景摘要不变。**踩到并修掉的问题**：WebGPU 的 uniform 偏移数错一格（`lampVP` 占 140–187，新字段应在 188 / 189），读到了填充值——症状是三个档位读数相同、cutout 不生效、镜面判据偏暗，三处同时指向同一格。**没做的**：高度 / 视差（`height`、`heightScale`）、AO 贴图槽；cutout 物体投的是完整的影子（阴影着色器不做 alpha 测试）。MoonBit 83/83，Node 88/88。
- **质量档与内部分辨率（批准计划阶段 4 的第三步，Protocol 38 / Plan 39；默认逐位不变）**。帧尺寸此前是 wasm 里的常量 768 × 480；现在是运行时状态，由新命令 `engine.frameSize(width, height)` 设置：4 的倍数、不小于 64、不超过 768 × 480，只能缩小；`reset` 不改它，它不进状态哈希，但计划头第 5、6 字与计划哈希、拾取、观察里的 `frameWidth` / `frameHeight` 都用它。两个后端本来就按计划的宽高给画布定尺寸，画布的显示尺寸由 CSS 决定，所以小帧就是内部分辨率缩放。多通道效果（SSR、AO、bloom）的开关放在渲染器里（`renderer.setQuality({ ssr, ao, bloom })`，把对应强度乘 0 或 1），不改场景状态、不改计划哈希。三档：`interactive` 半分辨率、三个效果都关；`preview` 0.75 倍、SSR 与 bloom 开、AO 关；`final` 全分辨率全开（就是原来的行为）。控制器在页面层（`runtime/app_quality.mbt`）：`agentfield.setQuality("interactive" | "preview" | "final" | "auto")`，`agentfield.quality()` 读当前状态；自动模式在播放中量相邻两帧的时间间隔（指数平均 0.75 / 0.25），每 12 帧判一次——超过 40 ms 就降一档，低于 20 ms 连续四个窗口才升一档；页面上多了一个按钮循环 final → preview → interactive → auto。**默认是手动的 final**：设计稿要求按实测帧时间切换并可手动覆盖，没有规定默认；在这台软件实现的机器上自动模式会立刻把演示降到最低档，所以自动模式由用户显式打开。final 档在分辨率与效果开关上就是原来的行为；它后来带上了 16× 各向异性（见下一条），页面启动即应用。档位、缩放、当前帧尺寸、三个效果的开关、帧时间与切换次数写进 `renderer.features.quality`，回执里带着它。页面实测：手动三档分别得到 384 × 240、576 × 360、768 × 480，效果开关与 `features` 一致，未知档名回落到 final；散点场演示上开自动，5 秒时降到 preview（帧时间 284 ms），10 秒时降到 interactive，帧时间 88 ms。Node 新增一条（帧尺寸的范围、往返、reset 保留且不扰动状态哈希）。`compare` 七个场景摘要不变（默认即原样）。**没做的**：显式的贴图 mip 偏置（硬件导数在低分辨率下自动选更粗的 mip，没有另加偏置）；各向异性过滤还没有挂到档位上；final 档的多样本累积（`engine.still`）当时未做，见下文；暂停时没有帧时间可量，自动模式只在播放中切换。MoonBit 83/83，Node 89/89，`physics` 二十八条判据两后端通过。
- **各向异性过滤（批准计划阶段 4 的第四步，挂在质量档上；引擎默认 1×，逐位不变）**。WebGL2 走 `EXT_texture_filter_anisotropic`（本机最大 16），每张贴图设 `TEXTURE_MAX_ANISOTROPY_EXT`；WebGPU 每张贴图一个采样器，`maxAnisotropy` 进 `createSampler`。两端的开关都是 `renderer.setQuality({ anisotropy })`：WebGL2 改现有贴图的参数，之后新建的贴图沿用当前值；WebGPU 给每张贴图记录 wrap / filter，换档时重建采样器，并把缓存绑定组的键加上采样器版本。上限进 `features.maxAnisotropy`（两端都是 16），当前值进 `features.anisotropy`。页面三档分别用 1× / 4× / 16×。判据（两后端）：`anisotropy`，发光棋盘格地面、相机离地 0.9 掠射，远处几行的水平梯度 1× 时是 0.0099（糊成灰），16× 时是 11.26 / 11.12，近处不变（6.91 对 6.91）。`physics` 现在是二十九条判据。**页面启动即应用 final 档**，所以页面上带贴图的场景从现在起是 16×；引擎本身的默认仍是 1×，`physics` 的判据不受影响。`compare` 抓的是页面自己的 WebGL2 渲染器，为了让两端过滤一致，检查脚本把页面的各向异性值同步给 WebGPU 的替身渲染器；带贴图的三个场景摘要重录——水花 4.608 / 93.23%（`9bc3e315f2baea37` / `337299fe04f31158`）、动态水花 5.273 / 94.31%（`c0541c642bfd006e` / `64818df9bc8a2a33`）、雨滴 1.297 / 96.94%（`57d1d7233309e831` / `778c8ff8bf6be09e`），其余四个不变。**踩到并修掉的问题**：① 起初把应用 final 档放在页面设置的开头，那时引擎还没绑定渲染器就渲染了一帧，设置链被打断，一秒后默认场景把刚启动的演示盖掉；改在绑定渲染器之后应用、且不触发渲染。② WebGPU 上想把渲染器整体转成 JS 对象去取 `features`，那个对象本来就在渲染器记录里。③ 判据最初量错了行：地面远边在画面高度的 0.43 处，量到的是背景，梯度恒为 0；CDP 把无穷大传成 null，报出来是一个无关的 `toFixed` 错误。MoonBit 83/83，Node 89/89。
- **静态累积与景深 `engine.still`（批准计划阶段 4 的第二步；不改协议，默认逐位不变）**。`engine.still({ tick, samples, aperture, focus })` 在绑定的渲染器上把一个 tick 画成静帧：每个样本走完整的线性 HDR 离屏通道，N 个样本按 1/N 的权重累加进一张 rgba16float 目标，bloom 与 present 只对均值跑一次。它是 tick 的纯函数，不改任何状态，返回带 `diagnostics` 的观察；静帧之后的普通帧与之前的逐字节相同。样本 i 的子像素抖动取 Hammersley 序列（x 均匀分层，y 取基 2 的 radical inverse，两者在 16 / 32 / 64 个样本下均值为零），透镜点是单位圆盘上的 Halton(5, 7)（半径 √halton(5)，转角 2π·halton(7)）；薄透镜偏移在裁剪空间里写成 `L · (z − focus) · focal / focus`，是裁剪坐标的线性函数，相机后方的顶点也不会把它扭曲。景深的模糊盘半径 = aperture × focal / focus × |1 − focus / d|（世界单位，d 是物点的视轴深度），对焦距离上的东西保持锐利。规格表里的范围：tick 0–5 184 000（默认当前 tick）、samples 1–64（默认 16）、aperture 0–1（默认 0，即没有景深）、focus 0.25–200（默认 1）；越界走 −5 并带 AF202 诊断（`samples must be an integer from 1 to 64; got 100`），未知键是 AF201 警告并给出拼写建议，没绑渲染器时抛错。两个后端：WebGL2 的累积目标是 RGBA16F 帧缓冲，每个样本末尾 `accumulate_frame`（ONE / ONE）把场景纹理加进去，均值拷回场景纹理后 `present_only` 只跑一次 bloom 与 present，阴影通道（主光与补光）在样本循环之前只画一次，调用末尾读回 1 像素，返回即完成；WebGPU 用后处理模块里的 `accumulateMain` 与一条混合管线（ONE / ONE），累积目标挂在后处理目标里，绑定组的键带上来源视图（`accumulate-scene` / `accumulate-final`），第二个样本起跳过阴影通道，`renderer.finish()`（`onSubmittedWorkDone`）解析即完成。页面层：`agentfield.still(config)` 返回 Promise，状态行显示“静帧 16 样本 · 11670 ms”，按钮“静帧累积”走默认的 16 样本。**判据**（两后端，`physics` 现在三十三条）：`stillAA`——一块板绕竖轴转 50°，顶边轮廓以 0.06 的斜率穿过 102 列，每个像素被板盖住的面积有闭式解（投影像素方块被半平面裁出的面积），每列的覆盖误差：普通帧 0.066（画布自带的 4× 多重采样），16 样本静帧 0.018，比值 0.28 / 0.27，有符号漂移 0.018（守恒）；`stillDoF`——距相机 5.9 的板、对焦 3、32 样本，用边缘的线扩散函数的方差减去锐利帧的方差反推模糊盘半径：实测 1.77 / 1.75 px，闭式 1.86，误差 4.6% / 5.8%；孔径加倍时方差 ×4.19 / 4.20；对焦在板上时 0.000 px²；`stillRepeat`——同一 tick 两次静帧逐字节相同，其后的普通帧与之前逐字节相同；`stillLevel`——累积后的面辐射度 0.220 对普通帧 0.220。代价〔本机软件实现，水花场景 768×480〕：16 样本约 11.7 s，每个样本就是一帧的代价（约 0.73 s）；真实硬件未测。**踩到并修掉的问题**：① 景深偏移第一版写成 `L · (1 − f / max(z, 0.001)) · z`，相机后方的顶点被 max 钳住，偏移不再是 z 的线性函数，穿过相机平面的大地面被撕掉——桌面整个消失而盆还在；改成 `L · (z − f)`。② `accumulate_frame` 关掉深度测试后没有像 `present_scene` 那样重新打开：从第二个样本起不透明通道没有深度测试，后面的几何直接盖在前面，均值成了“双层曝光”（盆壁半透明、盆底透过盆壁可见）；每个样本单独累加都对，两个样本的和不对，读回中间纹理才定位到。③ 残留的一行 `gl_draw_buffers([NONE])` 把累积帧缓冲的绘制缓冲设成 NONE，之后的累加全部丢失。④ 子像素抖动满幅 ±0.5 像素叠在 4× 多重采样上：每个子样本再扫 ±0.5，像素的有效足迹变成 1.5 像素宽，边缘反而被糊开（覆盖误差 0.099，与原图持平）；场景目标是 4× 多重采样的，所以抖动限定在 ±0.125，每个子样本只扫自己那四分之一个像素（标准的 4× 旋转网格模式），16 个样本等于 64 个有效采样。这一条依赖平台用标准的 4× 子样本位置；不是的话退化为普通多重采样的质量，不会更差，判据会如实报出来。⑤ 判据最初量的是被光衰减与阴影渐变污染的覆盖（面的颜色沿边缘变化 1–6%，与覆盖混在一起），改成纯自发光的板。⑥ WebGPU 的混合管线描述符第一版把 operation / srcFactor / dstFactor 直接放在 blend 下，`GPUBlendState` 要求 color 与 alpha 两个分量，渲染器创建即失败。⑦ 页面状态行的计时起初只量到 CPU 提交（13 ms），GPU 的 11 s 要到之后的读回才发生：WebGL2 的 `renderStill` 末尾读回 1 像素，Promise 在渲染器 finish 之后才报时。⑧ 用 CDP 截图看结果时，静帧期间的截图会得到一层合成残影（盆壁“半透明”），和画布真正的内容不同；改在同一任务里用 `toDataURL` 取画布。MoonBit 83/83，Node 90/90（新增一条）。
- **AO 贴图槽与 height / heightScale（批准计划阶段 4 的材质通道收尾，Protocol 39 / Plan 40；默认逐位不变）**。实体 59 → 62 字：59 = AO 贴图 id、60 = 高度图 id、61 = heightScale（Q16.16，像 specular 一样按浮点位写入）。三个新命令各 9 字节：`engine.aoTexture(id, textureId)`、`engine.heightTexture(id, textureId)`、`engine.heightScale(id, 0..1)`（世界单位，默认 0）。三者在 core 状态哈希、安装哈希与计划哈希里只在非默认时参与，所以不用它们的场景所有哈希不变。**AO 贴图**：红通道与屏幕空间遮挡取 min——`aoStrength` 为 0 时贴图单独压暗间接漫反射；两者都开时取较暗者，不是相乘；直接光、镜面环境、SSR 命中、清漆、自发光都不读它。**高度图**：heightScale > 0 时把该实体的每一次贴图查找（基色、法线、粗糙度、自发光、金属度、AO 贴图）沿视线移动 h × scale 的切向分量（单步视差偏移映射，常数高度下是精确交点）；切向量由屏幕空间导数解 2×2 方程得到；**不扰动法线**（没有由高度导出的凹凸）。两个后端：WebGL2 用纹理单元 11 / 12，WebGPU 用绑定 19–22，均匀量 `aoMapFlag`（191）与 `heightScale`（190）占 WGSL 结构体里 jitter 前的两个填充位；实例组的键、贴图同步（WebGL2 的 `sync_custom_textures` 与 WebGPU 的安装检查都按槽位下标枚举，各加两支）、安装清单的贴图引用都跟上。规格表加了三条命令，`llms.txt` 重生成。判据（两后端）：`aoMap`——地面挂一张常数 128 的贴图：只有环境光时开阔点的辐射度 0.546 对闭式 0.552（贴图把漫反射反照率减半，镜面环境那一份不动），只有主光时 1.000，屏幕空间遮挡下的墙角 0.627 对两者取小的 0.628；`heightParallax`——渐变贴图的自发光平面挂常数高度图、scale 0.2：中心像素的查找移动 v −0.0740 对闭式 −0.0750，不开时 u = v = 0.5。`physics` 现在三十五条。**踩到并修掉的问题**：① 视差第一版用常见的余切框架叉积取切向量且没有归一化——那组向量带着屏幕雅可比行列式的因子并随它变号，查找只动了 0.002 而不是 0.075；改为解 2×2 方程。② AO 贴图判据起初把“间接辐射度减半”当作期望，量到 0.546——被照亮的面的间接光 = 漫反射 + 镜面环境，贴图只压前者，期望里要带上 `fenv`。③ 判据场景绑定 AO 贴图时渲染器报“未安装”。当时归因于 reset 清空了桥接层的贴图列表，这是错的：reset 之后贴图仍在、能绑定、进清单（2026-12-01 用 Node 复核）；真正的原因是 WebGL2 的 `sync_custom_textures` 按槽位下标枚举，漏了两支（见④），补上即好。④ WebGL2 的 `sync_custom_textures` 按槽位下标枚举，漏加两支时同样报“未安装”。Node 新增一条（绑定、往返、范围、未知 id、计划与安装清单携带、同序列同哈希——状态哈希含命令计数，解绑后回不到原值是设计如此）。MoonBit 83/83，Node 91/91；`compare` 七个场景摘要逐位不变（参考场景 `2c1815b628c0921a` / `463c66aaa0da43f2`）。

- **真实硬件验证与实测（2026-12-01，Intel UHD Graphics 730；不改代码）**。此前所有像素摘要与帧时间都来自 SwiftShader，每一份汇报都以“真实硬件未测”收尾。这台机器本身有真实 GPU（Intel UHD Graphics 730，核显；Mesa 24.3.0，Vulkan `intel_icd`；X11 会话在 `:0`），验证浏览器此前一直被 `--use-angle=swiftshader-webgl` 强制走软件。用同一套检查脚本、同一份构建，在无头 Chrome for Testing 158 上以 `--use-angle=gl --ignore-gpu-blocklist --enable-features=Vulkan` 启动（独立端口 9334、独立配置目录），页面与脚本都不改，得到第一份硬件数据。**一致性**：`compare` 七个场景两后端在硬件上全部一致——平均差参考 0.058、建模 0.088、水花 4.633、时间结构 0.051、动态水花 5.272、雨滴 1.294、plume 0.051，与软件渲染的同一水平；WebGPU 拿到硬件适配器（`intel gen-12lp`），零错误，设备存活；`physics` 三十五条判据两后端在硬件上全部通过（70 项，0 失败）。硬件上的像素摘要与软件渲染的不同（驱动舍入不同），两套摘要分别记录在下一版设计稿的附录 A；**软件渲染那套仍是“默认帧逐位不变”的参照**，因为它跨运行可复现，硬件那套是第二份记录，用来判断同一平台上的改动前后是否一致。**帧时间**〔768×480，final 档，渲染后等 GPU 真正完成再读表（WebGL2 读 1 像素，WebGPU 等 `renderer.finish()`），30 帧的中位数；WebGL2 / WebGPU〕：参考 3.1 / 4.3 ms、建模 5.0 / 5.9、时间结构 4.1 / 5.1、plume 4.2 / 4.9、雨滴 16.3 / 31.6、动态水花 18.2 / 29.6、水花 22.2 / 31.8。同一把 `agentfield.profile` 的尺子在硬件上的逐通道（水花，30 帧平均）：阴影 4.1、不透明 6.7、解析 1.6、SSR 重画加体积 8.7、半透明 6.6、bloom 0.2、present 0.7 ms，整帧 33.2；plume 整帧 14.4，其中 SSR 重画加体积所在的标记 2.9 ms；软件渲染上这两个场景是 486 与 309 ms，硬件快 11–22 倍。静帧：水花 16 样本 WebGL2 约 0.37 s、WebGPU 约 0.49 s（软件渲染 11.7 s）。**由此得出的六条**：① 动态播放是现实的——最低一档的核显在 768×480 上直通路径 3–6 ms，最重的三个场景 16–32 ms；② 帧尺寸上限已于 H4 放开到 1920×1080，默认与验证尺寸仍是 768×480；1080p 在核显上填充型通道涨 3–5 倍，页面的 final 档仍固定在 768×480，没有跟随画布的显示分辨率；③ WebGPU 在离屏场景上比 WebGL2 慢 1.5–2 倍（雨滴 31.6 对 16.3），原因未知——软件渲染上两者相近，从未暴露，而 WebGPU 还没有逐通道计时；④ 场求值第一次成为可见成本：水花场景一个 16³ 场走 8 步各向异性，每个新 tick 的求值在水花场景约 2.8 ms（动态水花 3.1、plume 1.4），其中八成是场求值，同一 tick 的重复读取已由缓存消掉；⑤ WebGPU 帧不是 CPU 瓶颈——40 帧水花的 CPU 剖面里主线程 75% 是空闲（等 GPU），JS 约 3.6 ms、wasm 约 2.4 ms（我一度从“提交时间约等于总时间”误判成 CPU 瓶颈，是把等待时间算进了提交，剖面纠正了它）；⑥ 在硬件上页面能把 WebGPU 呈现到自己的画布（页面以 WebGPU 启动），“不能呈现”是 SwiftShader 特有的。**方法上的两条**：`agentfield.profile` 对 WebGPU 只报 CPU 提交时间（硬件上 0.6–3.6 ms，对应的帧是 4–32 ms），WebGPU 的帧时间必须等 `renderer.finish()` 之后再读；两个平台的摘要各自成立，“默认帧逐位不变”在哪个平台验证就用哪个平台的记录。后续计划的方向由这些数字决定，计划见下一版设计稿 §14（已批准）。

- **后续计划 H：把硬件验证变成日常（批准计划 §14.4 的 H，2026-12-01；WebGPU 的三个 SSR 场景摘要重录，其余逐位不变）**。**H1 启动器**：`node scripts/check/browser.mjs software|hardware [--stop]` 起、停两个环境的验证浏览器（SwiftShader 在 9333，真实 GPU 在 9334），各自一个一次性的配置目录，`--stop` 只结束用它启动的进程；两套像素摘要都记在下一版设计稿的附录 A。**H2 WebGPU 逐通道计时**：WebGPU 没有可同步的读回，改用前缀计时——每一遍只画到第 k 个通道就提交并等 GPU 完成，相邻两遍之差就是该通道的耗时；第 0 遍是空提交，它到 GPU 的往返（2–3 ms）从第一个通道里扣掉；每遍的第一帧热缓存不计。`renderer.profilePasses(plan, graph, frames)` 实现它，`agentfield.profile(frames)` 改为返回 Promise，两个后端都给出逐通道表（WebGL2 仍是逐通道读像素）。〔本机 Intel UHD 730，离屏替身渲染器，30 帧〕雨滴 29.4 ms = 阴影 0.3 + 深度 0.1 + 不透明 3.1 + **overlay 5.1** + **reflect 14.8** + 合成 3.2 + present 0.1，加约 2.5 ms 基线。**“WebGPU 比 WebGL2 慢 1.5–2 倍”由此拆成三份**：① overlay 为了给 SSR 准备反射源把所有几何重新画进一个 4× 目标，每帧 5–7 ms——WebGL2 只是把已解析的不透明颜色和深度拷贝过去；② 同一个 SSR 锥采样着色器在 Vulkan 路径上约是 WebGL2 的两倍（reflect 11–14 对 6–7 ms）；③ 页面自己的渲染器还要为画布呈现路径付 2–3 ms（一个不接画布的替身渲染器上 present 只有 0.1 ms），这不是引擎的通道。**修掉①**：WebGPU 的 overlay 改成与 WebGL2 同样的语义——`copyTextureToTexture` 拷贝已解析的不透明帧、只给不透明几何做一遍深度、其余的组以单采样画进去。overlay 6.7 / 5.1 → 2.3 / 0.6 ms；真实帧时间（30 帧中位数，WebGL2 / WebGPU，H 之前 → 之后）水花 22.2 / 31.8 → 23.5 / 27.6，动态水花 18.2 / 29.6 → 20.2 / 23.5，雨滴 16.3 / 31.6 → 16.6 / 24.2；两端的差距从 1.5–2 倍降到 1.2–1.5 倍。反射源在两个后端都是单采样了，所以三个 SSR 场景的 WebGPU 摘要变了、WebGL2 的没变：软件渲染水花 `cdfff41656d40800`、动态水花 `e9d97ebeecd04856`、雨滴 `00ab4676c6b3c250`；硬件水花 `c1959a84081ed29a`、动态水花 `f808c564f3ed279a`、雨滴 `33f0291c5a5453ee`；两个环境的 `compare` 七场景仍全部一致，平均差不变（水花 4.636、动态水花 5.276、雨滴 1.294）。② 与 ③ 如实留作已知差距。**H3 计划求值缓存**：同一 revision 的同一 tick 只求值一次（`plan_valid` / `plan_tick` / `plan_revision`），`renderAt` 到已缓存的 tick 直接返回；拾取、`updateMesh`、网格构建这些不经命令就能改变计划的路径把缓存作废；回滚的 revision 落回原来的键，计划仍然有效。**它纠正了上一条里的一个数字**：那里报的“`renderAt + renderPlan` 约 5–6 ms”是两次求值的和；真实硬件上每个新 tick 的求值是水花 2.8 ms（其中场求值 2.2）、动态水花 3.1、plume 1.4、雨滴 0.1，同一 tick 重复读计划为 0。**H4 帧尺寸上限**放开到 1920 × 1080（`MAX_FRAME_WIDTH` / `MAX_FRAME_HEIGHT`，默认与验证尺寸仍是 768 × 480；Protocol / Plan 不变，规格表与 `llms.txt` 更新）。1080p 是 6.75 倍像素，在核显上的倍率（WebGL2 / WebGPU）：参考 2.8 / 2.5、建模 2.9 / 3.0、时间结构 3.4 / 3.5、plume 5.0 / 3.6、雨滴 3.7 / 2.9、动态水花 4.1 / 3.2、水花 4.0 / 3.2——填充型通道随像素线性增长，几何与 CPU 部分不随之增长，所以低于 6.75。核显在 1080p 上只有直通场景能到 60 fps（10–19 ms），重场景 61–92 ms，质量档在这里有实际意义。**H5 自动质量档在硬件上**：播放中开自动档，雨滴全程 final、零切换（帧 17–27 ms）；动态水花 16 秒里切换 4 次——帧时间 16–33 ms 低于 40 ms 的降档线，但周期性爆发把某个 12 帧窗口的平均抬过了线，降到 preview 一两秒后又升回来。行为符合设计，也说明 12 帧的窗口对周期性爆发偏敏感，是一个已知的待改进点。**踩到并修掉的问题**：① 剖析器在通道处提前返回时已经结束并提交了编码器，回到 `render_webgpu_plan` 后又结束一次，整帧被丢——加 `encoder_flushed` 标记；② 深度专用管线是按 `depth32float` 建的，overlay 起初用 `depth24plus`，每个绘制都被拒绝；单采样的 HDR 管线又默认是 `depth24plus`——三者统一到 `depth32float`；③ 计划缓存起初用 −1 表示“没有计划”，`renderAt(-1)` 因此命中缓存而不拒绝非法 tick——改用独立的 `plan_valid`；④ 缓存命中时跳过了 `ensure_installation`，换绑渲染器后网格没有安装（`compare` 检查正是这样用的）——命中也先确认安装。MoonBit 83/83，Node 92/92（新增一条：缓存命中、新 tick、命令、拾取、暂存与回滚）；两个环境各 `compare` 七场景一致、`physics` 70 项通过；`wgsl` 通过。

- **结构派生的材质场（批准计划 §14.4 的 5，2026-12-01；Protocol / Plan 不变，默认逐位不变）**。这是两条主线的交汇：几何派生的场成为参数域上扩散填充的边界条件。**5a 射线投射与烘焙**（`core/mesh_bake.mbt`）：网格构建完成后用定长数组建一棵中位分割的 BVH（叶 ≤ 4 个三角形，节点用两个数组存包围盒与子节点，遍历用定长栈，`bake_cast` 不分配），`MeshStore::bake(id, channels, rays, seed, max_thickness)` 逐顶点烘焙三样：**AO**（余弦加权半球射线，条数 1–64，方向来自 (seed, 顶点, 样本) 的整数哈希，所以确定）；**曲率**（同一位置的各顶点法线之间的平均角度，0 平、三个面成直角的立方体角 ≈ 0.67、棱 ≈ 0.5）；**厚度**（沿法线反向的首个命中距离，封顶 `maxThickness`）。烘焙挂在网格记录上、进网格内容哈希（所以进安装哈希）与安装清单（`meshes[].bake`，每通道每顶点一个值），`engine.bakeMesh(id, { ao, curvature, thickness, rays, seed, maxThickness })` 设置或清除，`engine.meshBake(id)` 读回；**不改 8 浮点的顶点格式**。**5b 参数域上的场**（`core/mesh_paint.mbt`）：每个 texel 中心落在哪个三角形的 uv 里就取其三顶点的重心插值（重叠的布局取平均），得到值与**引导**——每个 texel 四个浮点：平均法线三个加一个标量（曲率 + 缺失的遮挡）。2D 边缘保持扩散与三维共用 `scatter_edge_rate`：一步 `out = here + Σ rate/(1 + (Δ/edge)²) · ( neighbour − here )`，Δ 是相邻 texel 引导的差——法线的弦长的一半加标量差——所以地板块内不受阻、折痕两侧被挡住；零通量边界、固定 texel 保持。**由粗到细**：显式扩散一步只走半格，细网格上几百步都铺不满一个域，所以每层宽减半直到 8×8，每层的结果双线性上采样作为下一层的初值；最粗层跑 1024 步（64 个格子，代价可忽略）、每细一层四分之一步，不少于用户给的 `iterations`。**5c `engine.paint`**：`{ meshId, channel, resolution, iterations, diffusivity, edge, seeds }` → `{ code, id, hashHex, width, height, diagnostics }`，贴图进纹理库，同一网格内容上的同一规格返回同一张（桥接层按网格哈希加规格缓存）。`channel` 决定贴图承载什么：`color`（种子的 rgb）、`roughness`、`height`（种子的值，灰度）走填充，种子是一个个固定的 texel；`ao`、`curvature`、`thickness` 把烘焙通道映射成灰度图，不需要种子，接缝向外延展（最近邻一层层扩张）。一张贴图一个量，正好对上现有的槽：基色读 rgb，粗糙度读绿通道，高度与 AO 读红通道。**5d** 不烘焙、不填充时清单与哈希不变；`updateMesh` 用原配置重烘焙。**判据**：MoonBit 四条烘焙——BVH 与暴力求交在 800 条随机射线上逐一相同；平面的 AO 全为 1、曲率为 0；L 形内角靠墙 0.1 的地板顶点 AO < 0.6（闭式约 0.5）、远处 > 0.75（闭式约 0.85，墙的角高度随方位变小）；单位盒子的厚度处处 1（5%），封顶 0.5 时读到 0.5；立方体角曲率 > 0.6、面内 0；同配置同哈希、改配置换哈希、清空回到原哈希、几何放大一倍厚度随之变成 2。MoonBit 四条填充——无引导时阶跃扩散到十余格、有引导不超过 4 格、法线转折同样挡住、一行质量守恒到 1e-4、固定源保持并喂邻居；红蓝两个种子把分割布局的地板与墙各自填满，折痕边缘格混入约一成对方颜色（粗层平均法线所致，见 20.2）；同一规格逐字节相同、换种子不同；AO 灰度图靠墙 < 180、远处 > 200、墙面 > 240；非法规格 −5。Node 两条（烘焙、填充各自的往返、哈希、清单、诊断与跨引擎一致）。GPU 两端 `bakeMap`：挂着自己烘焙出的 AO 贴图的地板，只有环境光时靠墙处与远处之比 0.629，对闭式 0.608（贴图比值 0.545 / 0.969 = 0.563，再算上不动的镜面环境份额），误差 3.4%；不挂贴图 0.971；只有主光时贴图的影响 0.0%。**代价〔本机 Node〕**：AO 每条射线约 3 µs——2079 顶点 / 3904 三角形的球 32 条 198 ms、64 条 380 ms；4096 顶点 32 条 417 ms、64 条 807 ms；厚度 14–21 ms，曲率 2 ms。填充 8 次迭代：64² 149 ms、128² 238、256² 570、512² 1985；烘焙通道灰度图 64² 3 ms、128² 9、256² 31、512² 121。**踩到并修掉的问题**：① 从棱上顶点沿面走的厚度射线恰好落在对面三角形的边上，被严格的重心判定拒绝——给 uv 判定加 1e-5 的容差（BVH 与暴力求选两处一致）；② 射线方向分量为零且起点恰在包围盒边界平面上时，slab 区间退化成 near > far 被误判为不相交——零分量改为判断起点是否在两层之间；③ 曲率与 AO 在墙角的贴图缝上没有差别（墙底与地板远端的 AO 都接近 1），扩散从缝里漏过去（边缘格红 116 / 蓝 139）——引导加法线；④ 粗层 16 步远未收敛（8×8 角上 0.056），细层再迭代也回不来——粗层跑到收敛；⑤ 粗层把法线平均后差减半，`edge` 每层也减半才能保持锐度（先写成了加倍，更糟）；⑥ `moon test -f <文件>` 选不中测试，整包跑；`0..<n * n` 要加括号（又一次）；`where` 是保留字；`Float` 没有 `cos` / `sin` / `acos`，走 `@math`；`Byte` 用 `to_int()`；⑦ `bakeMesh` 不是协议命令，观察的 `lastError` 槽是上一条命令的——失败时显式写回自己的错误码；⑧ `paint` 的诊断：规格表能命名的参数（channel、resolution、iterations、edge）给 AF202，“2 的幂”“至少一个种子”“烘焙通道不带种子”表表达不了，走 AF200 并把规则原文带在消息里；种子内部的字段由桥接层自己给出 `seeds[i].u` 这样的参数名；⑨ **更正上一条记录里的一个错误归因**：当时说 reset 会丢掉桥接层的贴图列表，复核（Node：上传、reset、绑定、进清单）证明贴图在 reset 之后仍然可用，“未安装”的真正原因是 WebGL2 的 `sync_custom_textures` 漏了槽位分支。MoonBit 91/91，Node 94/94（新增两条）。

- **体积着色（批准计划 §14.4 的 5b，Protocol 40 / Plan 41；默认逐位不变）**。让第二条像素来源开始像物质。`engine.scatter` 多两个每场参数：**`anisotropy`**（0–1，Henyey–Greenstein 相位函数的 g，0 各向同性）与 **`lightSteps`**（0–16，主光从每个采样点穿过场的步进数，0 关闭自阴影）。默认都是 0，着色器走原来的分支。着色（两端同一套式子）：从采样点向主光方向在场的盒子里再步进 `lightSteps` 步，累积光厚度 τ = Σ ρ·Δℓ，主光份额乘 `exp(−τ·extinction)`（Beer–Lambert）；再乘相位函数 `4π·HG(cosθ) = (1 − g²) / (1 + g² − 2g·cosθ)^{3/2}`，按 4π 归一是为了 g = 0 时读数 1，与原分支的份额一致；cosθ 取视线方向与“采样点指向主光”方向的夹角，所以前向散射（g > 0）在逆光方向更亮。环境光那一份不动。体积本来就在线性 HDR 缓冲里合成（`uLinear` 分支），这一点没有改——此前文档里“显示空间混合、还没有线性 HDR 场景缓冲”那句过时了，已更正。ABI：`CMD_SCATTER` 53 → 61 字节，SCATTER 区每个场的头 17 → 19 字（17 = anisotropy，18 = lightSteps），区版本 2 → 3；core 的状态哈希只在两者非默认时纳入它们。WGSL 的 `VolumeUniforms` 多两个 vec4（`shading`、`lightPosition`），后处理的 uniform 缓冲 32 → 40 个浮点。**判据**（两端，沿用 `volumeAlpha` 的办法：页面内的参考步进器读渲染器拿到的同一张密度与颜色纹理，同一条射线、同样的 48 步，再加上光步进与相位，累积出着色器应加的线性辐射度；体积在中心像素的辐射度 = 暗背景渲染 − (1 − α) × 无场渲染）：`volumeLight`——主光放在场后方、8 步：实测 0.3709 对参考 0.3709（误差 0.0%）；不 marched 时同一点 0.4732，自阴影把它压到 78%。`volumePhase`——g = 0.6：朝光方向的辐射度是各向同性的 5.02 倍（参考 4.90），背光 0.66（参考 0.66），朝光比背光亮 7.6 倍。默认参数下原有四条体积判据数值不变。**没做的**（如实列出）：体积在地面上投影（接收方要改两个后端的主着色器与绑定，给每个着色片段再向主光步进一次）、体积半分辨率进质量档（硬件上整个体积通道 0.5–2 ms，一帧 5 ms，收益小）、按密度自适应步数（已有空样本跳过取样与透射率早停）。**踩到并修掉的问题**：① 参考步进器把环境光的十六进制字符串直接移位，得到 0，量到的绝对值因此是参考的 3.6 倍——两端一致地偏离正是参考有误的信号；用测得值反推 `S = 1 − 透射 = 0.7137`、`S × 1.1 = 0.786` 与着色器逐位吻合，才定位到参考。② MoonBit 里给同一个记录写两个 `rule:` 字段是编译错误，新规则要并进原来那条。③ 状态哈希含命令计数，比较两个引擎要构造相同的命令序列。MoonBit 91/91，Node 95/95（新增一条）。
- **ABI 单一来源与阶段 6 设计稿（批准计划 §14.4 的 S 首项与 6；Protocol 40 / Plan 41 不变，默认逐位不变）**。新建 `core/abi.mbt` 作为手写 ABI 的唯一来源：版本号（`PROTOCOL_VERSION` / `PLAN_VERSION`）、帧尺寸上下限、全部线性内存区域地址、全部魔数、头与实体字数、`ENT_*` 全部 62 个实体字偏移、`METRIC_*` 全部 49 个观察槽位、以及 7 个贴图槽位表（`TEX_SLOT_*`、`TEXTURE_SLOT_COUNT`、`Entity::texture_slot`、`texture_slot_field`）。`wasm/engine.mbt`、`runtime/model.mbt`、`runtime/bridge.mbt`、`runtime/scatter.mbt`、`runtime/time.mbt`、`runtime/instancing.mbt`、`runtime/webgl2.mbt` 与 `runtime/webgpu.mbt` 统一引用 `@core.*`；安装哈希、安装清单引用检查、实例分组键、WebGL2 `sync_custom_textures` 与 WebGPU `sync_gpu_custom_textures` 全部改按 `0..<@core.TEXTURE_SLOT_COUNT` 枚举，避免再出现新增贴图槽时某处漏分支。**去掉 37 个位置参数的 `host_entity` 宿主回调**：`wasm` 现在只剩 `agentfield.metric` 一个宿主导入；`emit_observation` 复用了与 `emit_install` / `render` 同一份 `write_entity_at` 把实体写入 `OBSERVE_ADDRESS`（1 752 768，紧接在 `INSTALL` 后 32 KiB 处，不碰 `INSTALL` 区也不改写 `install_hash`），运行时 `observe_state` 用同一份 `read_entity(..., with_matrices=false)` 读回，并保留 `observe()`（已发布世界）与 `observeActive()`（暂存候选）的隔离。`core/abi.mbt` 自带一条布局不变式测试（偏移末端对齐、各内存区不重叠、贴图槽位表唯一且完整）。验证：`WebAssembly.Module.imports` 确认只剩 `agentfield.metric`；MoonBit 92/92，Node 95/95；`wgsl` 4/4；软件渲染与真实硬件（Intel UHD 730）的 `compare` 七场景摘要全部与改动前逐位一致，`physics` 38 × 2 = 76 项在两个环境全部通过。同期把阶段 6（状态时间）的完整设计写入 `agentfield-next-version-design.md` §15。
- **M1–M5 打磨与 S 支撑项推进（2026-12-01；默认帧在两个环境均逐位不变）**。① **M5 2D 扩散填充修复与双边上采样**（`core/mesh_paint.mbt`）：修掉 `paint_fill` 里从第 2 步起输入输出指向同一 `buffer` 造成的原地不对称扫描 bug，把引导降采样独立为 `paint_downsample_guide`（避免固定像素覆盖引导法线 x 分量并归一化粗层法线），上采样升级为引导感知联合双边上采样 `paint_upsample_bilateral`，同时去掉过压地板内部梯度的 `edge / 2^level` 缩放——在 `paint_corner_mesh` 接缝测试上地板色差跨度从 58（原上限 70）降到 24，`edge_r = 231`、`edge_b = 24`（完全收敛无黑边缺口）。② **M4/M5 高度图导出法线扰动**（`runtime/webgl2.mbt`、`runtime/webgpu.mbt`）：当 `heightScale > 0` 时在视差偏移后的 uv 处用中心差分 `textureSize` / `textureDimensions` 求 `(dh/du, dh/dv)` 并按正交切空间公式扰动 `baseNormal`；`heightScale <= 0` 保留原有 `normalize(mix(vNormal, ...))` 表达式，避免多一次归一化带来的末位 ULP 舍入，全部 7 个 `compare` 场景摘要逐位不变。新增 `heightBump` 判据（两端、双环境通过：线性斜坡左右光照比 **1.564 对闭式 1.563，误差 0.1%**，平图 1.000；原 `heightParallax` 仍精确通过）。**残差排查记录**：第一版判据以理想斜坡 `dh/du = 1` 推闭式 5/3 = 1.667，实测 1.540（误差 7.6%，贴着 8% 容差通过），未加解释；复核时发现两处测试侧的偏差——① 光源 `0x202020` 太暗，中心像素落在 `36 / 22` 的 8 位暗部，单字节舍入就把比值压到 1.54，改到中灰 `0x606060` 后这一项消失；② 真正的残差来自测试贴图的 **8 位量化**：斜坡 `round(255·(x+0.5)/64)` 在 texel 31→32 处是一个 3 级短台阶（其它相邻处 4 级），着色器在中心像素做的中心差分读到 `dh/du = 0.8784` 而非 1，斜率 `0.8784 / 4 = 0.2196`，与从实测反推的 0.215 吻合。把闭式改为从量化后的斜坡自身推出（并用与着色器一致的 `1/64` texel 步长），判据才真正在检验“着色器按中心差分倾斜法线”，容差也从 8% 收紧到 4%。结论：着色器的法线倾斜是正确的，残差全在判据的期望值里。③ **M4 自动质量档爆发滞回**（`runtime/app_quality.mbt`）：单帧间隔钳在 120 ms，且要求连续 2 个 12 帧窗口超过 40 ms 才降档。**真实硬件实测（Intel UHD 730，WebGPU，16 秒自动档）**：雨滴全程 `final`（22.1–30.5 ms），**0 次切换**；动态水花前 11 秒稳住 `final`（21.5–36.0 ms），第 12 秒降档 1 次后 5 秒内没有升回，16 秒共 **1 次切换**（滞回之前是 4 次）。它把周期性爆发引起的反复降档压下去了，但没有消除：降档要连续两个慢窗口、升档要连续四个快窗口，帧时间贴着阈值波动的场景会停在低档（见 20.2）。同时把推进逻辑抽成纯函数 `quality_step` 并导出 `simulate_quality_auto`，在 `tests/state.test.mjs` 新增自动化测试覆盖单窗口爆发不降档、1000 ms 单帧尖峰钳制、连续 2 慢窗口降档与连续 4 快窗口升回。④ **S 按组快照哈希缓存实例缓冲**（`runtime/instancing.mbt`、`runtime/webgl2.mbt`、`runtime/webgpu.mbt`）：`group_snapshot_hash(group)` 按组内实体矩阵与粒子流单独算哈希，两端渲染器改用它替代整帧 `snapshotHashHex`，静止组在动画播放中不再重传缓冲；Node 新增一条测试验证动一个实体不影响静止组哈希。⑤ **S 实体 `label`**（`runtime/model.mbt`、`runtime/bridge.mbt`、`runtime/schema.mbt`）：`engine.label(id, text)`（≤ 64 字符，空串清除），支持暂存/提交/回滚/删除/重置，进观察、安装清单与帧计划，不进 `stateHash` 也不拆分实例组；Node 新增一条测试。
- **阶段 6 · 状态时间第一刀 (a) + (b)（批准计划 §14.4 的 6 与 §15 设计稿，Protocol 41 / Plan 42；默认关闭、默认帧逐位不变）**。**第一刀 (a) 定点 Q16.16 碰撞粒子**（`core/sim.mbt`、`core/particles.mbt`、`core/protocol.mbt`、`wasm/engine.mbt`）：`engine.emitter` 新增 `collide`（默认 `false`）、`restitution`（0–1，默认 0.25）、`friction`（0–1，默认 0.25）、`drag`（0–4，默认 0）、`settleSpeed`（0–2，默认 0.0625），`CMD_EMITTER` 57 → 77 字节；`collide = false` 时五项不入 `state_hash`、完全走原有闭式弹道。`collide = true` 时由 `core/sim.mbt` 的 Q16.16 定点状态表（`MAX_PARTICLE_TOTAL = 1024`，零浮点）以固定步长 1/60 s 半隐式 Euler 步进，对声明了 `engine.collider` 的球与定向盒（含静态与动态碰撞体速度）做最多 2 次接触迭代（反弹、切向摩擦、静态面休眠 `SLEEPING` 与支撑消失唤醒）；拖尾按速度线性回推（零额外 checkpoint 内存）；`World::particle_state` 统一接缝让碰撞粒子自动进入实例渲染、散点场与 `snapshot_hash`（混入 `sim.digest`）。**指数间距 Checkpoint 与物理作者哈希隔离**：`SimCache` 最多保留 32 份 checkpoint（≤ 1.3 MiB），按距当前 tick 距离分层（10 / 30 / 150 / 600）确定性淘汰；`World::sim_author_hash()` 仅覆盖碰撞体、碰撞发射器及驱动它们的轨道，修改相机/灯光/材质不作废缓存。**步进预算保护与事务隔离**：单次同步步进上限 `MAX_SIM_STEPS_PER_CALL = 3600`（超限返回 `ERR_SIM_BUDGET = -8` 与诊断 `AF206`），配 `engine.warmSimulation(targetTick, budgetSteps)` 分段推进；`begin_revision` 不拷贝已发布缓存，`rollback_revision` 丢弃临时缓存零污染，`commit_revision` 按物理作者哈希决定保留或接管。**第一刀 (b) 页面侧外部驱动进回放范围**：`engine.updateMesh` 推送记录 `(tick, meshId, meshHash)` 累进 `externalFeedDigest`，观察与 `RenderPlan` 报告 `timeMode`（`"analytic" | "stateful" | "external-driven" | "mixed"`）、`simVersion`、`simDigestHex`、`externalFeedDigest`。`METRIC_SLOTS` 50 → 56，规格表与 `llms.txt` 同步更新。**证据**：MoonBit 新增 4 条核心模拟测试（至 **96 / 96**：反弹高度比 `e²`、切向摩擦与休眠、跨引擎与 checkpoint 回退逐位等价、物理作者哈希隔离、预算保护与 `warm`、球碰撞体）；Node 新增 3 条（至 **98 / 98**：按组快照哈希、实体 `label`、状态时间端到端含散点场联动与外部驱动回放范围）；GPU 新增 `heightBump` 与 `particleCollide`（`physics` 增至 **40 × 2 = 80 项**，软件与真实硬件 Intel UHD 730 均全绿）；`compare` 七场景两环境全部 28 个摘要与改动前逐位一致。**回放校验与规格表（S）**：`scripts/agent/agent.mjs` 的 `gym` 观察报告带回放范围（`replayEnvelope: { timeMode, simVersion, simDigestHex, externalFeedDigest }`，`watched` 里的实体带 `label`）；会话的任一步可写 `expectedFeedDigest`，回放时不匹配即报 **`AF205`**（错误级，`gym step` 以状态 1 退出），匹配则静默并把首次看到的摘要写回会话文件；Node 测试用篡改过的会话验证了这条诊断。规格表补上 `buildMesh` 的全部种类与参数签名，以及 7 个 ML 扩散接口的真实位置参数签名（`diffusionReset` / `diffusionLearn` / `diffusionLearnTexture` / `diffusionLearnTextures` / `diffusionDenoise` / `diffusionEvaluate` / `diffusionTextureField`），并把其中 7 个独立有界参数（`epochs`、`passes`、`strength`、`channel`）写入 `params` 表；在 `tests/authoring.test.mjs` 新增位置参数边界探测测试验证表与内核/桥接逐一吻合（Node 总数升至 **100 / 100**），`llms.txt` 重生成。`renderAt` / seek / checkpoint / Replay Envelope 的落地语义已写进权威文档 §12.2.1。
- **项目模块化分包、`demo/` 统一迁移与三个独立动态建模演示（2026-12-02；Protocol 41 / Plan 42 不变，零行为回归）**。① **模块化分包**：将原先平铺的 3 个 MoonBit 包拆分为 9 个单向无环包：`core/fixed`（Q16.16 数学、`Vec3`、`Mat4`、`ERR_*`、哈希与边缘权重）、`core/assets`（网格与纹理资产、烘焙与 2D 扩散）、`core/ml`（ML 扩散网络）、`core/`（权威 `World` 与 `reexports.mbt`）、`wasm/`（`engine.wasm`）、`runtime/ffi`（JS `#external` FFI 与共享模型）、`runtime/authoring`（`schema` / `diagnostics` / `lint`）、`runtime/renderer`（双后端渲染器、渲染图与实例化）、`runtime/`（纯引擎运行时入口 → `web/runtime.js`，零页面/演示代码）、以及独立的 **`demo/`**（页面壳与全部演示统一归口 → `web/demo.js`，`web/index.html` 改从 `./demo.js` 启动，`scripts/check/gpu.mjs wgsl` 改扫 `runtime/renderer/webgpu*.mbt`）。② **三个独立动态演示**（均纯用本引擎现有 API、零第三方库）：`demo/city_demo.mbt`（模拟光追城市 + 双层 16³ 体积云：360° 日落天球、256² 幕墙四件套+高度凹凸+BVH 烘焙 AO 主塔、湿路 SSR、3 盏投影灯、1280×720 16 样本静帧 1.37 s）、`demo/hilbert_demo.mbt`（对标 `threejs webgl_lines_colors`：内置 `buildMesh("tube")` 3×2 六条 3D 希尔伯特曲线、`emissiveTexture` + `uvOffset` 流光 + 交替旋转轨道）、`demo/stratosphere_demo.mbt`（大气平流层 + 实时日光反应：弧形地球 + 同心透射/Fresnel 大气壳 + `lightPosition` 日出/正午/日落轨道 + 同步 `color`/`emissive`/`lampIntensity` 轨道 + 双层 16³ 体积平流层前向散射与自阴影）。搭建 `hilbert` 与 `stratosphere` 严格不绕路、不改引擎内核，暴露出的 7 项引擎真实缺口统一记入 §20.2 待后续修复。验证：WebGPU 与 WebGL2 零错误跑通全部演示；`npm test` 96/96 + 100/100；双环境 `wgsl` 4/4、`compare` 原有 7 场景全部摘要逐位不变、`physics` 40 × 2 = 80/80 全绿。
- **演示缺口修复第一轮（2026-12-02，Protocol 42 / Plan 43；全部默认关闭、默认帧逐位不变）**。针对上条记录的 7 项缺口在引擎层修复 5 项，每项配判据，两个后端同实现。**R1 `buildMesh("tube")`**：路径上限 256 → 1024 点（`MAX_TUBE_POINTS`），新增 `subdivide`（0–16，Catmull-Rom 样条细分，闭环与开环都支持）与 `miter`（布尔，90° 折角按斜接比例 `1 / cos(θ/2)` 外推截面，消除中心差分切线造成的对角线压扁）；core 测试：320 点正弦管、直角弯 `miter` 后外伸 0.1414 对 0.1、`subdivide 4` 顶点数 9×7、`subdivide 17` 拒绝 −5。**R2 `opacityMode: "additive"`**（`OPACITY_ADDITIVE = 3`）：片元输出 `surface × opacity`、混合 `ONE/ONE`、不写深度、不进阴影投射；WebGL2 走 `gl_blend_func(ONE, ONE)`，WebGPU 新增三条加色管线（直通 / HDR 4× / HDR 单采样）。**R3 散点场 `edgeFade`**（0–1，默认 0）：盒内每格密度乘 `smoothstep(0, fade, 到最近盒面的归一化距离)`，光步进同步乘，消除 AABB 切边；`CMD_SCATTER` 61 → 65 字节，场头 19 → 20 字，区版本 3 → 4。**R4 `lightColor` / `ambientColor` 可轨道驱动**（`target: 0`，`TRACK_LIGHT_COLOR = 17`、`TRACK_AMBIENT_COLOR = 18`，值域 rgb 各 0–1，相对叠加后裁剪回 0–1 再量化为 8 位），求值后的主光色与环境色进快照哈希。**R5 `environment({ skyBackground })`**（0–1，默认 0）：不透明通道最前面画一遍解析天空——瑞利式天顶 `amb × (0.28, 0.50, 1.18)` 到地平线 `amb × 1.45` 的梯度、按太阳对齐与太阳高度混合的暖色地平线、米氏日晕 `0.30·c^12 + 1.60·c^96 + 7·smoothstep(0.9985, 0.9996, c)`，地平线以下连续过渡——线性 HDR 输出，随 `lightPosition` / `lightColor` / `ambientColor` 轨道实时变化；`CMD_ENVIRONMENT` 76 → 80 字节，帧请求头 66 → 67 字（第 66 字），`METRIC_SLOTS` 56 → 57；WebGL2 新增 `SKY_BG_FRAGMENT_SOURCE` + `render_gl_sky_bg`（深度关、不写深度），WebGPU 在 `VOLUME_SHADER` 加 `skyBgMain` + `sky_bg_pipeline`（与体积管线同一 `postVertex` 全屏三角形，`depth24plus` + 4× 与不透明通道一致，`depthCompare: always`、不写深度），在 opaque pass 里第一笔画。**判据**（两端，`physics` 增至 **43 × 2**）：`additiveBlend`——一层 `opacity 0.5 × emissive 0.024` 的加色四边形对同光通量的不透明参考读 **1.000×**；`skyBackground`——朝太阳 4.666、背太阳 0.411（>2×）、关闭 0.037；`volumeEdgeFade`——`edgeFade 0.4` 时盒角 0.156 对无衰减 0.927（<0.5×）、中心 1.697 对 1.847（>0.7×）。**踩到并修掉的问题**：① `sky_bg_pipeline` 第一版用 `vertexMain` 入口并引用了 `VOLUME_SHADER` 里不存在的 `VolumeInput` 结构，编译能过是因为只有 `gpu.mjs wgsl` 才用 Tint 校验，画面全黑；改为与体积管线相同的 `postVertex` + `@builtin(position)`。② 天空 `dir.y = 0` 处上下两支取值不同，地平线出现一条硬缝；改为同一 `horizon` 项并在地平线下按 `exp(-|dir.y|·18)` 衰减米氏项。③ `additiveBlend` 判据第一版用 `emissive 0.25` 两层叠加，一层就落在 ACES 肩部、两层饱和，反推辐射度被截断得出 19.5× 的假象；改用 `patchRadiance` 并把光通量压回线性段才量准。**仍开着的一条**见 20.2 第 8 项（WebGL2 多实例加色组偏亮）。Node 新增一条（加色模式往返、`skyBackground` 门控与范围、`edgeFade` 范围、两条颜色轨道改变快照哈希，总数 **101 / 101**）；MoonBit **97 / 97**。演示同步升级：希尔伯特曲线下排用 `subdivide 5`、上排用 `miter`，全部 `additive`（4,608 → 11,904 三角形，接近 Three.js 原版的圆滑曲线与锐利折线对比）；平流层演示按“写实飞机舷窗云海”重做——`skyBackground 1.0` 的物理天空 + `lightPosition` / `lightColor` / `ambientColor` 三条同步轨道（日出金橙 → 正午湛蓝 → 日落紫铜）+ `grid` 云海（fBm 起伏 + 两座高斯积云塔，BVH 烘焙 AO）+ 云絮高度图 + 前景机翼与翼尖频闪灯，Intel UHD 730 上 768×480 约 82 ms 一帧、三时刻 1280×720 静帧见 `/tmp/plane-v5-{dawn,noon,dusk}.png`。

- **演示缺口修复第二轮：写实度（2026-12-02，Protocol 43 / Plan 44；新效果全部默认关闭、默认帧在 SwiftShader 逐位不变）**。针对“写实感太弱、偏向几何堆砌”，在引擎层落四项机制并修三个缺陷，每项配判据、两个后端同一套式子。① **R7a 资源上限**：`MAX_MESH_VERTICES` 4096 → 8192、`MAX_MESH_INDICES` 12288 → 49152、`MAX_MESH_BUILD_DATA` 4096 → 16384，`TEXTURE_INPUT` 移到 3 276 800，wasm 内存上限 512 → 1024 页；`grid` 高度场从 40×40 提到 90×90（100×100 仍 `ERR_CAPACITY`），这是 20.2 第 9 项的解。② **R6 大气透视 `environment({ haze, hazeDistance })`**（0–1 默认 0；0.25–64 默认 10）：两套主着色器里表面的线性辐射度按 `haze × (1 − exp(−视深 / hazeDistance))` 混向**沿视线方向的天空色**——就是 `skyBackground` 的解析模型本身（地平线色、天顶色、暖色带、米氏光晕项，不含日盘），所以雾量趋近 1 时远处表面与背后的天空无法区分，云海边缘不再有台阶；`haze = 0` 时分支跳过，原来的硬编码雾逐字保留。判据 `haze`（两后端）：光放在相机正上方且为黑色，使暖色混合与光晕项为零、地平线色成为闭式 `linear(ambientColor) × ambientIntensity × 1.45 + (0.18, 0.24, 0.34)`；视深 4 读 0.364 对闭式 0.365，视深 14 读 0.554 对 0.553，半强度 0.282 对 0.282。第一版判据踩了两个坑：黑光下 `mix(A, lightColor × 1.15, warmMix)` 是向黑过渡（会压暗），所以光必须放在 `sunAlign` 与 `lowSun` 都为零的位置；`pow(dir.y, 0.48)` 在地平线上奇异，取样要挪到线下几像素。雾色最初是 CPU 预混的“环境色 × 1.35 + 太阳暖色”，与天空对不上，远处云海边缘一直有一道台阶，改成同一天空模型后才无缝。③ **天空暖色带贴地平线**：`warmMix` 乘 `exp(−3 × 仰角)`；此前它只看方位夹角与太阳高度，太阳低时整片天空连天顶都掺了 26–50% 的太阳色，与蓝一混成品红。④ **R8 材质散射 `material({ scatter })`**（0–1 默认 0；实体字 62，`CMD_MATERIAL` 29 → 33 字节，进实例组键，非默认才入哈希）：薄介质近似，两项加在直接光上、同样受阴影。**包裹漫反射**：`mix(nDotL, (nDotL + w) / (1 + w), scatter)`，`w = scatter / 2`，权重沿用 Lambert 项的 `kd`，在 90° 处与漫反射连续；**背光透射**：`albedo × (1 − metallic) / π × radiance × scatter × behind⁴`，`behind = clamp(dot(−l, v), 0, 1)`，约 33° 宽的前向瓣。透射项必须用漫反射反照率份额而不能用 `kd`：光在视线正后方附近时半程向量落在表面平面内，Schlick 的掠射项把 `kd` 压到零而与 `F0` 无关，透射恰好在最需要它的地方消失（探针：正后方 1 级、偏 3° 20 级、偏 60° 80 级）。判据 `scatterLight`（两后端）：`specular 0` 的正对相机 quad，光距固定；偏离法线 80° 时漫反射辐射度是正对单位的 0.175（Lambert 0.174），`scatter 0.5` 时 0.257（闭式 0.256），`scatter 1` 时 0.451（闭式 0.449）；光在薄层正后方时透过整个正对漫反射辐射度 1.000，不开散射 0.000。⑤ **半程向量退化保护**：`normalize(v + l)` 在光正好与视线反向时是 NaN，整个像素变黑；两套着色器（含补光循环）改为 `dot(v + l, v + l) < 1e-8 ? n : normalize(v + l)`（WGSL 用 `select`），只改变恰好退化的像素。⑥ **WebGL2 present 通道继承混合状态**：加法组画完后 `ONE/ONE` 一直保持到 `present_scene` 之后才关，而离屏路径的清屏发生在 FBO，present 把解析后的场景加到了默认帧缓冲上一帧的残留上（中心像素 `[5,5,5] + [17,20,26] = [22,25,31]`，逐字节吻合）。`present_scene` 现在先关 `BLEND`。⑦ **20.2 第 8 条关闭**：“WebGL2 多实例加色 1.650×”是两个判据缺陷叠加的假象：`plane` 是水平建的，未旋转的 quad 侧对相机，中心像素读的是背景；再加上⑥的残留叠加。判据 `additiveBlend` 重写：quad 转向相机，发光强度足够大（不透时辐射度 1.004），背景从没有 quad 覆盖的角落读出并从加色像素里扣掉。真实规律是两个后端在线性 HDR 路径上对**线性辐射度**求和再统一色调映射：一层 opacity 0.5 的加法 quad 加上同一 quad 不透时的一半辐射度，两层叠起来加全部——单层 0.498×、双层 0.994×，两后端到三位小数一致，角落像素保持背景色。⑧ **C2 平滑噪声**：`tile_noise` / `mesh_noise` 是 smoothstep 插值，格点处二阶导跳变，当作凹凸高度图时格子以矩形面片显形（“折纸感”的一个来源）；新增五次插值的 `tile_noise_smooth` / `mesh_noise_smooth`（core 测试：周期、有界、跨格线连续），旧函数不动以免改变既有场景。⑨ **容量**：全部演示跑完占 20 张纹理 3.85 MiB，云海再加 3 张 256² 就越过 4 MiB 总预算，compare 的第八个场景因此报 `ERR_CAPACITY`；预算提到 8 MiB（`MAX_TEXTURE_TOTAL_BYTES`），网格上限 64 保持（演示合计 35 个）。通用文案 `ERR_CAPACITY` 原来写“entity capacity reached”，改成“a capacity limit is reached”。⑩ **平流层云海演示重做**（`demo/stratosphere_demo.mbt`）：90×90 高度场，云形改为**平底云海 + 圆顶云塔**（`smoothstep` 截断再取 0.7 次幂，低频“云带”调制幅度），不再用 billow 山脊和高斯炮塔；256² 平滑 billow 的颜色图与高度图（视差 + 凹凸）、烘焙 AO 16 射线 + `paint` 的 AO 图 256²；`scatter 0.5`、`haze 0.6 / 9`、`ambientModel "sky"`、`skyBackground 1`、`shadowSoftness 1`、`exposure 0.85`；太阳位置 / 颜色 / 环境色三条 pingpong 轨道走黎明 → 正午 → 黄昏；舷窗框（闭合圆角矩形 `tube`）与四块舱壁交代视角。Intel UHD 730 实拍黎明 / 正午 / 黄昏：地平线无缝、暖色带贴地平线、云影蓝灰、云顶桃色；性能未单独计量（页面窗口被遮挡时呈现被节流，`finish()` 读数按 19 ms 量子跳变，多次测量的最优值约为建模场景的 1.3 倍）。⑪ **门禁**：MoonBit 98/98、Node 103/103（新增 haze、scatter 两条）、`wgsl` 4/4、`compare` 八场景在 SwiftShader 与 Intel UHD 730 上都 match（原七个在 SwiftShader 逐位不变；平流层软件摘要 `0a46300f3f2f7169` / `5a302def0085492d`，硬件 `4ad075fa66490dd6` / `9676c33420e33446`）、`physics` 45 × 2 在两个环境全过（新增 `haze`、`scatterLight`）。硬件上参考 / 建模（WebGL2）/ 雨滴的摘要各变了：对照构建（剥掉新代码）逐个回到旧值，两套构建的帧逐像素比较每个场景恰好 1 个像素差 1 级，是 Intel 驱动对多了不执行代码的着色器整体舍入不同；新硬件摘要连同证据记在 `agentfield-next-version-design.md` 附录 A。

- **阶段 7 · 大域程序化密度场（2026-12-02，Protocol 44 / Plan 45；默认帧与发射器场在 SwiftShader 逐位不变；视觉写实度待用户实拍判定）**。以层积云海为基准补齐体积主线的三项通用引擎机制（“云”只留在 `demo/stratosphere_demo.mbt`），不动 16³ 网格上限（§11 第 5 条留给用户决定）。① **M1 程序化密度场**：`engine.scatter({ target, source: "noise", octaves, frequency, seed, coverage, detail, warp, baseFeather, density, ... })`（默认 `source: "emitter"` 走原路径，不需发射器）；新增 `core/assets/noise.mbt`（3 条 core 测试：周期、值域、确定性）生成 48³ RGBA8 可平铺 3D 噪声纹理（R/G 周期 6 的五次值噪声与 Worley F1，B/A 周期 12），新增线性内存 `NOISE` 区域（`NOISE_ADDRESS = 5_373_952`，2 槽各 442 384 字节，按 seed 缓存，结束于 6 258 720 < `MODEL_INPUT` 6 291 456）；帧纹理契约扩展 `wrap: "repeat"` 与 `static: true`（噪声纹理按键 `noise-<hash>` 只拷贝与上传一次）；`CMD_SCATTER` 65 → 113 字节，散点区头每场 20 → 37 字（含实体色、求值后的 `uvOffset` 与噪声键），区域版本 4 → 5；`sampleScatter` 由 wasm 按同一配方求值。Node 等价判据：12³ 格逐点对独立 JS 配方最大误差 ≤ 2e-3，漂移随 `uvOffset` 轨道生效，非发射器场拒绝 `scatterIterations`/`scatterDiffusivity` 轨道；修复 WebGPU `gpu_create_sampler_filtered` 缺失 `addressModeW` 导致 3D 纹理 W 轴 clamp 的缺陷。判据 `fieldDensity`（两后端，对同一噪声纹理字节的参考步进器，容差 10%）：实测 0.668 对 0.651（误差 2.7%）。② **M2 多次散射光照与体积大气透视**：`scatterOctaves`（1–4 默认 1，`Σ_{i<n} 0.6^i · HG(θ, g^{i+1}) · exp(−τ · extinction · 0.6^i)`）、`powder`（0–1 默认 0）、`ambientGradient`（0–1 默认 0，默认分支逐字保持原式）；体积步进复用 `environment({ haze, hazeDistance })` 在采样点按视线方向的天空色做线性混合，空射线不着雾、远端与表面雾同闭式。判据 `fieldLight`（容差 12%）：4 八度多次散射 0.4046 对参考 0.4126（误差 1.9%，为单次散射 0.2007 的 2.02×）；`powder 0.7` 0.0411 对 0.0392（误差 4.8%，压到无 powder 0.1284 的 32%）；判据 `fieldHaze`（容差 5%）：视深 4 读 0.152 对闭式 0.153（0.7%）、视深 14 读 0.310 对 0.311（0.5%）、关雾 0.000。③ **M3 大域自适应步进与半分辨率体积通道**：仅噪声场走新路径（发射器场保持 48 步整分辨率旧路径）；步长沿射线进度自适应（近细远粗且保证 `maxSteps` 覆盖全跨度）、按像素确定性 IGN 抖动消除切片条纹、连续空域倍增步长跳空（上限按噪声特征尺度封顶并命中回退，避免跳过薄云）；当 `volumeResolution < 1` 时画入单采样 `rgba16float` 半分辨率目标（预乘输出），再经深度感知 4 点双边上采样（`ONE / ONE_MINUS_SRC_ALPHA`）合成到场景，避免前景舱壁与机翼边缘渗色（修复 WebGL2 首次建半分辨率 FBO 覆盖 `TEXTURE0` 深度绑定的问题）；`renderer.setQuality({ volumeResolution, volumeSteps })` 与 `features` 两端声明，页面档位 final `0.5 / 64`、preview `0.5 / 40`、interactive `0.25 / 28`。判据 `volumeHalfRes`（两后端）：0.5× 相对 1.0× 全图平均差 0.38 / 0.37 级（限 3.0），前景遮挡物边缘渗色 0.00 级（限 2.0）。④ **硬件预算与平流层演示定稿**：`demo/stratosphere_demo.mbt` 删除 90×90 高度场与 256² 贴图代码，改为单个板状噪声场（31.8×3.1×27.8，5 八度，4 八度多次散射，随 `uvOffset` 轨道漂移），只调场景参数；Intel UHD 730（768×480，final 档，30 帧中位数）：V2 整分辨率 48 步 38.0 / 31.5 ms（WebGL2 / WebGPU）→ V4/V5 半分辨率 0.5× 64 步 **27.3 / 19.2 ms**（WebGPU 体积通道 8.48 ms），双后端均在 33 ms 预算内。⑤ **门禁**：`moon fmt --check` 通过、MoonBit 101/101、Node 104/104（含 schema 边界与 `llms.txt` 一致）、`wgsl` 4/4、`compare` 8 场景在 SwiftShader（原七个逐位不变，平流层 `f8f3a815c66de0cf / 19bbf13bbe3e2699`）与 Intel UHD 730（平流层 `3b3b37b4d2d08d06 / bf79d6c1bc49a693`）均 match、`physics` 49 × 2 在两环境全过、零 GL/WebGPU 错误。

- **8 阶渐进演示集、展厅网站重构与两处渲染器一致性修复（2026-12-02，Protocol 44 / Plan 45 不变）**。删除全部 8 个旧演示文件（`model/splash/water/rain/scatter/city/hilbert/stratosphere_demo.mbt`），重建由浅入深的 8 阶渐进演示集与共享底座 `demo/scene_common.mbt`（`01 studio` 静态 PBR 材质矩阵、`02 lens` 镜头语言与 32spp 薄透镜景深、`03 forge` 程序化建模 lathe/tube/extrude/sdf 与烘焙填色/视差凹凸、`04 gallery` 多灯投影/折射吸收/SSR 镜面/cutout/additive、`05 orrery` 父子层级与 5 类确定性轨道浑天仪、`06 physics` 声明式碰撞体/碰撞粒子状态时间/各向异性散点场、`07 atmosphere` 舷窗大域 3D 噪声体积云海与三轨追光、`08 atrium` 终章时空光追中庭：动态水池 `updateMesh` + 焦散 + SSR + 3 盏投影灯 + 折射水晶 + 烘焙雕塑 + 碰撞飞沫 + 体积晨雾 + 32spp 景深静帧）；全集连续切换两轮实测仅占 23 网格（限 64）与约 1.3 MiB 贴图（限 8 MiB），全部 8 场景 `checkPhysics()` 零告警。网站（`web/index.html`、`web/style.css`、`demo/app*.mbt`）重构为暗色单屏「展厅舞台 + 左侧 01–08 章节目录 + 底部播放/Tick 进度条/一键静帧 + 右侧可折叠三标签检视抽屉」，打开抽屉时舞台自动让位不遮挡控制条；`window.agentfield` 统一暴露 `scenes` / `loadScene` / `currentScene` / `play` / `pause` / `seek` / `still` / `setQuality` / `profile` / `deliverPng` 等接口。**新演示集顺带挖出并修复两处原有双后端一致性缺陷**：① WebGL2 `run_bloom` 与 `run_ssao` 未关 `BLEND`，当场景含 `opacityMode: "additive"` 组（`gallery` 光幕）时，bloom 继承 `ONE/ONE` 混合并逐帧叠爆成白光（`run_bloom` 增关 `DEPTH_TEST` / `BLEND`，`run_ssao` 增关 `BLEND`）；② WebGPU `patternFactor` 的 `select(0.58, 1.0, parity < 1.0)` 参数写反，棋盘格明暗与 WebGL2 相反（改为 `select(1.0, 0.58, parity < 1.0)`）。`scripts/check/gpu.mjs compare` 全量切至新 8 场景；验证：`moon fmt --check` 通过、MoonBit 101/101、Node 104/104、`wgsl` 4/4、双环境（SwiftShader 与 Intel UHD 730）`compare` 新 8 场景 8/8 match（平均差 0.059–3.174，0 错误）、`physics` 49 × 2 全过；Intel UHD 730（WebGPU，final 档 768×480，30 帧中位数）：`studio` 16.8、`lens` 48.8（32spp 静帧 1.26 s）、`forge` 16.7、`gallery` 61.9、`orrery` 45.8、`physics` 19.9、`atmosphere` 20.3、`atrium` 35.1 ms（32spp 静帧 0.80 s），双环境新摘要记入下一版设计稿附录 A。

- **第 09 章 · 太阳系天体系统（2026-12-03，Protocol 44 / Plan 45 不变；不改 `core/` 与着色器）**。在展厅里新增 `demo/scene_09_solar.mbt`：30 个实体、36 条轨道、48 600 个三角形，全部由现有引擎机制拼成。**太阳**：自发光球（程序化米粒组织贴图 + `uvOffset` 漂移 + `lampIntensity` 噪声轨道）+ 一层 `additive` 日冕壳（`scale` 噪声轨道），两盏挂在太阳上的灯做中心点光，让行星、卫星、环与小行星有真实昼夜晨昏线。**八颗行星**各有程序化贴图（地球：大陆 / 极冠 / 云纹；木星：条纹 + 大红斑；土星：条纹 + 极区；火星：铁锈地貌 + 极冠）、自转与轴倾角（地球 23.4°、土星 26.7°、天王星 97.8° 侧躺）、`scatter` 薄介质。**巨行星环**：一张共享的双面环盘网格（径向 uv），土星用 256×16 的卡西尼环缝 alpha 贴图（C 环 / B 环 / 卡西尼缝 / A 环 / 恩克缝），木星、天王星（随母星侧躺成垂直环）、海王星用淡环贴图，`parent` 挂在母星上。**卫星**：月球、木卫一、土卫六、海卫一、冥卫一，`parent` + `orbit`。**矮行星**：谷神星在主带内，冥王星 + 冥卫一与阋神星走高倾角轨道——`orbit` 给平面椭圆，再叠一条 `relative: true` 的 y 轴 `keys` 轨道做倾角。**小行星带**：主带内外两层各 220 颗、柯伊伯带 220 颗，每颗是带随机顶点抖动的 12 顶点二十面体，整带烘进**一个**网格（每带 2640 顶点 / 3960 三角形），靠两条不同周期的 `rotation` 轨道做差速公转；共 660 颗真实 3D 岩石只占 3 个实体。另有 420 颗八面体星点的星空球、9 条黄道轨道引导线与两条倾斜轨道引导线（`additive`）。网站加 `?scene=<id>` 直达参数，章节计数 01–09，`compare` 增至九场景。**踩到并修掉的问题**：① `orbit` 轨道的 `phase` 单位是 **整数 tick**（`cfg_int`），不是弧度——第一版按弧度传 `0.1..5.8`，全部截断成 0–5 tick，四颗巨行星与两颗外矮行星挤在 5° 扇区里连成一线；改为按周期比例取整（如水星 62/90、海王星 585/720）后散开。② `checkPhysics` 的 `teleport` 规则（单 tick 位移超过 1 单位）对轨道半径 12–15 的外行星会告警——周期 360 tick 时每 tick 位移 12–15 单位；外行星周期放缓到 720 tick 后全部 9 场景零告警。③ `Int32` 字面量 `2891336453` 越界，哈希函数改用 `UInt32` 运算。④ `observe()` 报告的实体 `position` 是作者姿态而不是求值后的位置，核对轨道相位要看渲染帧或 `sampleTracks`。**实测**（Intel UHD 730，WebGPU，768×480，final 档，30 帧中位数）：9.3 ms 一帧；32 样本景深静帧约 240 ms。**门禁**：MoonBit 101/101、Node 104/104、`wgsl` 4/4、`compare` 九场景在 SwiftShader 与 Intel UHD 730 上全部 match（`solar` 平均差 4.56 / 4.68，95.0% 像素在 16 级内，零 GL / WebGPU 错误）、`physics` 49 × 2 在两个环境全过；全集循环两轮网格 id 最高到 43（上限 64），太阳系占 9 张贴图 440 KiB（上限 8 MiB）。

- **独立根仓库 `a3dfm` 标准化工程重构（2026-12-03，Protocol 44 / Plan 45 不变；零行为变更）**。彻底弃用外层旧工作区与 `agentfield-min/` 套娃目录，在 `/home/superShuai/code/3dEngie/a3dfm/` 建立独立根仓库（对应 `https://github.com/asdshuaishuai/a3dfm` 仓根），将工程按职责规范划分为 `packages/{core,wasm,runtime}`（纯引擎模块）、`demo/{src,web}`（独立演示工程与静态展厅）、`docs/`、`scripts/{dev,check,agent}` 与 `tests/`；MoonBit 模块名升级为 `asdshuaishuai/a3dfm`，npm 包名升级为 `a3dfm`，同步更新全部 10 份 `moon.pkg`、构建与校验脚本、11 份 Node 测试及 `.github/workflows/deploy-pages.yml`（直接在仓根运行并部署 `demo/web`）。验证：`moon fmt --check` 通过、MoonBit 101/101、Node 104/104、`wgsl` 4/4、双环境（SwiftShader 与 Intel UHD 730）`compare` 九场景全部 36 份像素摘要与重构前逐位一致。

- **动态演示无缝循环、相机视角交互改造与 AGPL-3.0 协议切换（2026-12-03，Protocol 44 / Plan 45 不变；不改 `core/` 与着色器）**。① **无缝循环播放**（`demo/src/app_time.mbt`）：`playback_frame` 改为连续递增 tick（`% 5_184_000`），不再在进度条到达 `play_length` 处硬复位到 0，消除 `pingpong` 轨道与碰撞粒子在末尾的跳变；进度条以 `tick % play_length` 周期映射，拖动进度条在播放中保持继续播放。② **视角交互与防误暂停**（`demo/src/app.mbt`、`demo/web/index.html`）：动态场景下左/右键拖动直接环绕相机、滚轮缩放、彻底禁止实体拖拽/旋转/缩放，且鼠标点击、拖动与滚轮绝不暂停播放；用户接管相机时自动清除场景的 `cameraPosition`/`cameraTarget` 轨道并以等比向量钳制在 `±15.75` 内防越界，点击「重置」恢复默认自动运镜；静态场景保留实体拖拽并支持空白处/右键环绕。③ **开源协议**：`LICENSE`、`package.json`、`README.md` 切换为 **GNU AGPL-3.0（`AGPL-3.0-only`）**。验证：真实浏览器（Intel UHD 730 WebGPU）模拟左键拖动、滚轮缩放与跨末尾循环全部通过；MoonBit 101/101、Node 104/104、`wgsl` 4/4、双环境九场景 `compare` 全部 36 份摘要逐位不变。

- **第 09 章太阳系开普勒天体力学重构、资源库事务回滚与 V2 路线图立项（2026-12-03，Protocol 44 / Plan 45 不变）**。① **太阳系天体力学修复**（`demo/src/scene_09_solar.mbt`）：引入牛顿迭代开普勒方程求解器（$M = E - e\sin E$），为全部 11 颗行星/矮行星统一生成逆时针 3D 椭圆倾角轨道与同源引导线（48 段线性关键帧、太阳居焦点、周期严格按 $T \propto a^{3/2}$ 从水星 101 递增至阋神星 1740），金星改为 177.4° 倾角 + 顺时针超慢逆向自转（周期 175 > 公转 162）并配专属硫酸云纹理，5 颗卫星改挂无自转透明锚点（海卫一 `triton` 顺时针逆行公转）。CDP 实测：11 颗天体全为逆时针（`ccw: true`）、水星近日/远日速度比 `1.515`（理论 `1.518`，误差 0.17%）、金星自转 `ccw: false`、海卫一 `ccw: false`、`checkPhysics()` 零告警。② **资源库事务回滚**（`packages/core/assets/{mesh,texture}.mbt`、`packages/wasm/engine.mbt`、`packages/runtime/{ffi/browser,ffi/model,bridge}.mbt`、`packages/runtime/renderer/{webgl2,webgpu}.mbt`）：`MeshStore::truncate` / `TextureStore::truncate` 与桥接层资源缓存纳入 `beginRevision`/`rollbackRevision`/`transact` 暂存与回滚，失败事务自动回收网格与贴图 ID 及字节配额；WebGL2 / WebGPU 自定义网格与贴图同步加入 `digest` 哈希与尺寸校验，防止回收 ID 复用命中旧 GPU 缓存（新增 `tests/state.test.mjs` 第 21 项回归测试）。③ **文档与 V2 规划**：更新 `README.md` 边界与实测基准，新增 `docs/deterministic-hash-spec.md` 与 `docs/agentfield-v2-roadmap.md`（动态分层实体预算 64→4,096、大世界 Q40.24 浮动原点、强化扩散渲染与低端性能榨取）。④ **第 10 章 · 机械臂自动化封装产线仿真**（`demo/src/scene_10_assembly.mbt`）：双轨滚动传送带、4 轴逆运动学（IK）多关节层级机械臂与气动双指平行夹爪同步抓取产品装入开放纸箱、龙门压合封箱与激光扫码站，26 实体 / 23 轨道 / 1 432 三角形、`checkPhysics()` 0 告警；CDP 实测抓取中心误差 `0.0000`、装盒误差 `0.017`。验证：`moon fmt --check` 通过、MoonBit 101/101、Node 105/105、`wgsl` 4/4、双环境（SwiftShader 与 Intel UHD 730）`compare` 十场景全部 match（前 8 场景摘要逐位不变，`solar` SwiftShader `1d6986b749eadd53 / e23c380c865c01a6` 均值差 4.448、硬件 `976a6483153aef69 / 74489ff60036da48` 均值差 4.421；`assembly` SwiftShader `7c41b77a7e52eb82 / 0ae37381b4ab151b` 均值差 0.348 / 99.57%，硬件 `b979061a99af5f62 / b04d99f7d2321665` 均值差 0.357 / 99.50%，零错误）。
- **第 09 章自转系统按 IAU 自转极重建、金星可辨识性与无头场景回归（2026-12-03，Protocol 44 / Plan 45 不变；不改 `core/`、`runtime/` 与着色器）**。起因：用户质疑金星的自转方向。**实测结论**（CDP 读 `renderAt(tick).draws[].model`）：上一版金星的自转在数值上确为逆向（$\omega_y<0$、周期 175 tick），但昼面被两盏太阳灯（8.0 + 6.5）打到纯白饱和（中心亮度 252/255、纹理对比为零）而无从辨认；同时查出三处真实缺陷——地球/火星/土星/海王星把倾角写进欧拉角再驱动偏航，受 $R_y R_x R_z$ 乘法顺序影响自转轴随公转进动漂移 47–57°（土星环每约 13 tick 翻滚一次）、天王星只有 `uvOffset` 滚动没有刚体自转、五颗卫星均未潮汐锁定。**修复**（`demo/src/scene_09_solar.mbt`）：① **自转层级**——每颗行星由“轨道锚点（开普勒位置轨道）→ 自转轴锚点（固定姿态，+Y 指向角动量极）→ 行星（纯偏航自转轨道）”组成，倾角与黄经取 IAU WGCCRE 2009（$\alpha_0,\delta_0$ 加 $W$ 的增减，换算到 J2000 黄道）：水星 7.04°/318.24°、金星 178.76°/210.19°、地球 23.44°/90°、火星 26.72°/352.91°、木星 2.22°/247.82°、土星 28.05°/79.53°、天王星 97.72°/77.65°、海王星 28.03°/319.24°、冥王星 112.82°/137.35°（相对黄道法线而非各自轨道面，故与常见的 177.4°/97.8°/122.5° 略有出入）；自转周期水星 67 tick（3:2 共振）、金星 175（逆向，长于公转 162），其余按真实比例统一放慢 176.6 倍（地球 116、火星 119、木星 48、土星 52、天王星 83、海王星 78）。② **卫星潮汐锁定**——每颗卫星挂“轨道锚点（开普勒轨道）→ 轨道法线锚点（+Y 为轨道角动量方向）→ 卫星（每公转一圈自转一圈）”，朝向主星的张角只剩偏心率带来的光学天平动（月球 $4e\approx12.6°$ 峰谷、土卫六 6.6°、木卫一 0.9°，近圆轨道的海卫一 0.04°、冥卫一 0.4°）；冥王星–冥卫一互锁，冥卫一轨道在冥王星赤道面内。③ **相位**取 2026-12-03 历元（JPL 近似根数的平近点角：水星 92.67°、金星 323.32°、地球 328.44°、火星 131.82°、木星 116.56°、土星 286.56°、天王星 257.52°、海王星 318.81°、冥王星 53.96°）。④ **光照**：两盏太阳灯 8.0/6.5 → 0.96/0.78、曝光 1.06 → 1.12、金星基色 0x8C8C8C 配高对比 UV 云纹贴图、土星环自发光 0.34 → 0.22；同机位实测金星昼面亮度范围 [246–254] → [67–211]。⑤ **机位与运镜**：机位改按“被照亮比例”对整段播放搜索方位与仰角，取黄经 315°、仰角 50°（七颗主行星平均照亮 0.71、土星环开角 30.8°）；新增 `solar_camera_tour`，相机轨道改为 `loop`、长 972（= 6 × 金星公转 162）：tick 200–253 俯冲、253–377 停在金星上方（黄道北侧 0.75 单位、向太阳倾 35°；关键帧与金星 48 段开普勒轨道的节点对齐，特写期间金星零漂移居中）、377–427 拉回，其余时间全景漂移；`play_length` 720 → 972。**判据**：`demo/src/app.mbt` 导出 `headless_build_scene(engine, id)`（`create_app_state` 拆出 `new_app_state(query, scene)`，无 DOM 即可建场景），`tests/time.test.mjs` 新增两项——九颗行星模型 +Y 轴等于 IAU 角动量极（倾角/黄经误差 < 0.01°，tick 11/37/121/400/777 漂移 < 0.001°，绕自轴正向转动，倾角 > 90° ⟺ 逆向）、五颗卫星朝向主星的张角波动 < $4e + 1.5°$；变异验证：把金星改成顺时针后测试以 `venus: retrograde` 失败。门禁：MoonBit 101/101、Node 107/107、`checkPhysics()` 0 项、52 实体 39 轨道。**像素证据**：`compare` 十场景在 SwiftShader 与 Intel UHD 730 均双后端 match；与 HEAD（`2d60358`）的基线构建逐场景对比只有 `solar` 变化——SwiftShader 摘要 `1d6986b749eadd53 / e23c380c865c01a6` → `f97565a0673fc22a / b2d20d1397911c31`，核显 `976a6483153aef69 / 74489ff60036da48` → `3322b36ecccd9280 / c6dcbd20362ff9e2`（WebGL2 / WebGPU，`compareTick` 120）；2026-12-03 晚更正：实例缓存修复后核显 WebGPU 摘要为 `696603cf7b5b1047`，SwiftShader 不变，见“第 10 章”一条，draws 35 → 52，双后端平均像素差 4.45 → 3.68；其余九场景逐位不变。**如实说明**：特写里金星的“太阳日”只有 84 tick（1.4 s），因为场景把金星一年压到 162 tick（2.7 s）；时间压缩是既定取舍，自转/公转的周期比是对的，特写的意义在于从黄道北侧俯视时能直接看到标记顺时针移动。

- **第 10 章按真实厂房重建、场景级分辨率与自动质量档、实例缓存淘汰缺陷修复、场景断言整改（2026-12-03，Protocol 44 / Plan 45 不变）**。起因：用户要求机械臂一章“更清晰一些，模拟真实工厂场景和流水线”。**改前实测**：内部帧 768×480 被 CSS 拉伸到约 1500 px 的视口；机位距机械臂约 13 个单位；场景是一块悬在黑背景里的地板（26 实体、8 网格、2 贴图）；顶灯自发光 2.6 配 4.2 强度的灯过曝。**场景**（`demo/src/scene_10_assembly.mbt`）：① 标准化厂房——21×17 的环氧地坪（256² 程序贴图，伸缩缝与亚格线）、四波纹彩钢墙与钢构屋架合并成一个网格实体（立柱、墙梁、檩条、拉杆、高棚灯壳与吊杆、门框、窗竖梃、踢脚）、加色平面做的屋面板（不遮挡主光）、带警示条纹的卷帘门与两根防撞柱、高窗带、安全出口与人员门、红蓝两根管线；② 工位——黄色安全围栏（框架与加色网片各一个实体）、三盏高棚灯（各挂一盏灯，0.62/0.68/0.62）、托盘货架与四处带标签的瓦楞纸箱垛、HMI 控制柜（自发光流程图屏幕与急停）、封箱龙门上的三色安灯（黄灯呼吸）、挪到上游进料口的光电传感器龙门（产品经过时状态灯闪一次）；③ 传送带——护栏、支架、脚盘、挡板与电机并入机架网格，末端滚筒，带防滑条纹的皮带贴图，皮带 `uvOffset` 与所载物同速同向（进料 −8.07/42 tick、出料 −11.71/180 tick，皮带一格 12.7/16 = 0.794 单位）；④ 机位——沿产线正面的巡航抬高到 3.1–4.2、贴近到 5.7–6.5 个单位，传感器龙门不再挡住机械臂；⑤ 布光——主光 0xF5F7FB、环境光 0x8898AC×0.86 加 0.22 天穹、曝光 1.02、Bloom 0.10/1.60。**清晰度**：`SceneMeta.frame_scale`（assembly 2.0，`final`/`preview`/`interactive` 分别为 1536×960 / 1152×720 / 768×480，其余九章 1.0 不变）与 `SceneMeta.auto_quality`（assembly 默认进入自动质量档；`AppState.quality_pinned` 记住用户的手动选择，手选后跟随到每一章）。**SSR 开销**：反射 pass 会重画所有粗糙度 ≤ 0.7 的组，厂房里钢构、机架、喷漆全是“光面”时整帧都在追迹——WebGL2 真机 1536×960 一帧 605 ms，把反射留给环氧地坪（其余材质 ≥ 0.72）后 152 ms。**夹爪对位（旧版即有的缺陷）**：机械臂轨道每 5 tick、产品轨道每 6 tick 一帧，两条折线在不同节点上逼近同一条曲线，而关节角线性插值走出的是圆弧，搬运中产品与夹爪中点最多错开 0.12 单位（夹爪单侧间隙只有 0.025）；改为在搬运窗口共用节点（`assembly_robot_knots`：摆臂每 tick、升降每 3 tick、其余稀疏，60 帧；`assembly_product_knots` 45 帧），现在摆臂段逐 tick 重合，升降段偏差 ≤ 0.008。**引擎缺陷（`packages/runtime/renderer/`）**：`compare` 在两个环境都报 assembly MISMATCH，WebGPU 校验错误 `[Buffer (unlabeled)] used in submit while destroyed`，WebGPU 摘要在 SwiftShader 与核显上完全相同（`33409dc578850193`，即一帧全黑）。根因是 `INSTANCE_CACHE_LIMIT = 32`：assembly 有 46 个绘制组，同一条帧里创建第 33 个组时 LRU 淘汰会**立刻销毁**最老的实例缓冲区，而本帧较早的 pass 已把它编码进尚未提交的命令流，整次提交被拒、画布全黑且没有任何 JavaScript 错误；solar 有 31 个组，渲染器缓存里残留上一场景的条目时（`compare` 的共用替身、页面里切换场景）同样越界。修复：上限提到 64 并绑定 `@core.MAX_ENTITIES`（一个计划最多每组一个实体，正在绘制的计划内部不再淘汰，也消除了 WebGL2 的每帧重建）；WebGPU 被淘汰的缓冲区先进 `retired_buffers`，三处 `queue.submit` 之后再销毁。**像素证据**：修复后 SwiftShader 与 Intel UHD 730 的 `compare` 均 10/10 match、WebGPU errors 0——assembly 1536×960、draws 60/60、triangles 6300，双后端平均差 0.917 / 0.915、98.26% / 98.28% 像素在 16 以内，摘要 SwiftShader `8899d439e0a7b99b / d338bee8b4049cfc`、核显 `ad1bbbee71b26302 / 7d4180bf9b8c9235`（HEAD 基线 `7c41b77a7e52eb82 / 0ae37381b4ab151b` 与 `b979061a99af5f62 / b04d99f7d2321665`，768×480）；studio 至 atrium 八场景与 HEAD 基线逐位一致；solar 的 WebGL2 摘要两环境均不变，SwiftShader 的 WebGPU 摘要不变（`b2d20d1397911c31`），核显的 WebGPU 摘要由 `c6dcbd20362ff9e2` 变为 `696603cf7b5b1047`（两次运行一致），而其跨后端统计量——平均差 3.674、95.75% 像素在 16 以内、最大 208、24066 个亮点——与修复前逐位相同，即只有极少数像素的微小变化。此后把上限改绑到 `@core.MAX_ENTITIES`（仍为 64），SwiftShader 摘要逐位不变；核显上又连跑三次，assembly 等九场景每次逐位稳定，solar 的 WebGPU 摘要却在等价构建下取了两个值——`696603cf7b5b1047` 四次、`b725047406257ada` 一次——跨后端统计量每次逐位相同（3.674 / 95.75% / 208 / 24066）：这块核显上该帧有极少数像素的运行间差异，核显摘要不能单独当作稳定标识，以跨后端统计量与 SwiftShader 摘要为准。`physics` 判据在两个环境各 49 项 × 双后端全部通过（GL error 0、WebGPU errors 0）。**测量方法上的三条教训**：其一，页面的 WebGPU 画布不能用 `canvas.toDataURL()` 判断（studio、solar 也读成全黑），也不能用 `requestAnimationFrame` 回调计数判断出图（黑屏时照样 60 次/秒）——此前据此报出的“WebGPU 端到端 60 fps”予以撤回，WebGPU 真正出图只由 `compare` 读离屏纹理证明；其二，验证浏览器的 GPU 进程在连拍后空转（80% CPU）以及同一块核显上的其它窗口会把每次回读放大几十倍（对照场景 `studio` 读 105 ms，记录值 3.4 ms），此时只有同轮交错测得的比值可信；其三，SSR 的成本跟随参与反射的组的屏幕面积。**帧耗（机器有负载时的相对值，每帧 `renderAt`+`draw`+`finish`/回读，30 帧取最小值）**：WebGPU `studio` 18.5–25.7 ms、旧 assembly 41.5–52.2、新 assembly 768×480 37.2–49.1、1536×960 139.7–152；WebGL2 `studio` 30.3、旧 59.7、新 768×480 74.2、1152×720 104.9、1536×960 157.5。即同分辨率下新章约为旧章的 1.0–1.25 倍（缓存上限提到 64 之前是 1.8–2.4 倍），1536×960 约为 768×480 的 2–3 倍。**场景断言整改**：`tests/helpers.mjs` 的 `near()` 只返回布尔值，`tests/time.test.mjs` 里有五处裸调用（太阳系相机三处、皮带两处）一直不是断言；包进 `assert.ok` 后暴露两件事——金星特写的相机距离实为 0.735–0.770 而非 0.75（`solar_visit_point` 沿三维径向倾斜、抬升却加在世界 Y 上，二者不垂直，实际倾角约 37°，并随金星轨道倾角漂移），改为在黄道面内取径向后全程 0.75（插值弦长最多短 0.0016）、抬升 0.6144；“相机到原点约 18”这条断言本身写错（全景弧半径 11.6±0.4，合成距离 17.77–18.28），改为断言弧半径与高度 13.8。新增回归测试“the assembly hall fits the scene budgets, reflects on the floor alone and keeps its line in step”：预算、地坪以外无光面组、相机全程在厂房内且高于围栏、两条皮带速度（容差 0.0005）、搬运 62–120 tick 每一帧产品落在夹爪中心（< 0.012）与取放点坐标；变异验证六项各自失败——一面光亮的墙、一个偏低的相机关键帧、任一条皮带速度、摆臂节点改稀、金星倾角 38°。**门禁**：MoonBit 101/101、Node 108/108、`checkPhysics()` 0 项、60 实体 24 轨道 3 盏灯 17 网格 9 贴图（十章合计 57/64 网格、28/32 贴图、2.41 MiB）。**如实说明**：没有在无负载条件下测到真机的绝对帧时，所以不给出“本机核显能否在 `final` 档满帧”的结论——自动质量档会按实测帧间隔在 1536×960、1152×720、768×480 之间自行落位；WebGL2 回退后端在这一章仍偏重，弱设备上会自动降到 `interactive`；1536×960 下“渲染静帧”的耗时未测；页面自身画布的 WebGPU 截图没有取得（`toDataURL` 不可用），WebGPU 出图的证据是 `compare` 的离屏读取。
- **黑洞组件（史瓦西零测地线）、第 11 章「西海岸·鹈鹕骑车」、第 12 章「史瓦西黑洞」，以及两处数值边界缺陷（2026-12-04，Protocol 45 / Plan 46）**。起因：用户要求再增加两个经典场景——西海岸鹈鹕骑车、遵守天体物理学规则的黑洞。① **黑洞组件**（新增 `packages/core/blackhole.mbt`、`packages/runtime/blackhole.mbt`、`tests/blackhole.test.mjs`；`packages/core/{abi,protocol,world}.mbt`、`packages/wasm/engine.mbt`、`packages/runtime/{bridge,ffi/model,authoring/schema,renderer/instancing,renderer/webgl2,renderer/webgpu,renderer/webgpu_post}.mbt`）：`engine.blackHole({ target, radius, diskInner, diskOuter, temperature, brightness, stars, timeScale, loop, turbulence })` 把一个实体变成史瓦西黑洞——实体是锚点，给出中心与盘法线（自身的 +Y），自身不产生 draw；`clearBlackHole` 移除；一个世界最多一个（第二个替换第一个），删除仍被引用的实体返回 `ERR_BUSY`。ABI：`CMD_BLACK_HOLE` 41 字节、`CMD_BLACK_HOLE_CLEAR` 5 字节，安装头 39→55 字（39–54 为黑洞字），帧请求头 69→85 字（69–84），`METRIC_SLOTS` 59→75（59–74）；黑洞字仅在黑洞存活时参与 state / install / plan 三个哈希，无黑洞的场景哈希与像素全部不变。**物理在着色器里**（WGSL、GLSL 各写一份，无共享 IR）：以视界半径为单位，光线沿中心力方程 $a = -\frac{3}{2}h^2 x / r^5$（史瓦西零测地线的精确形式）做 RK4 积分（448 步，$b > 32$ 以外走弱场捷径），相机在有限距离 $D$ 处经 $\sin\psi = \sin\alpha\sqrt{D/(D - 1 + \sin^2\alpha)}$ 由局部静止系进入形状空间；盘以开普勒角速度 $\Omega = 1/\sqrt{2r^3}$ 转动，采样点的频移 $g = 1/(u^t\sqrt{1 - 1/D}\,(1 - \Omega l))$、$u^t = 1/\sqrt{1 - 1.5/r}$，迎面一侧更亮更蓝、引力红移使内缘更暗更红；Shakura–Sunyaev 剖面 $\tau(r) = u^{-3/4}(1 - \sqrt{1/u})^{1/4}/0.488$ 给出能量 $(\tau g)^4$，颜色取普朗克轨迹在 $T_0\tau g$ 处；盘上图案是 12 个对数间隔的噪声带按所在半径的 $\Omega$ 转动，每个 `loop` 内恰好整数圈，逐帧确定。该 pass 是天空槽位里的一次全屏绘制，位于不透明组之前，黑洞存活时取代解析天空背景并像体积一样强制离屏路径；`features.blackHoleModel` 双后端同为 `"schwarzschild-null-geodesics"`。② **判据，以及判据自身的一次错误**（`scripts/check/gpu.mjs`，`physics` 49→53 项）：`blackHole near / mid / far` 让静止观察者站在 6 / 13 / 30 个视界半径处，阴影半径对 Synge 闭式解 $\sin\alpha = b_c\sqrt{1 - 1/D}/D$（$b_c = 3\sqrt{3}/2$）——要求最远的黑像素与最近的亮像素在 0.02 px 内夹住闭式解；`blackHoleDisk` 用页面里逐像素的 Binet 轨道方程参考图 `orbitReference`（与着色器不共享代码）对比每个盘像素。首轮真跑时四个判据在两个后端上同样失败、隔离复现却通过；根因是判据代码自己——`holeScene(distance, lift, disk)` 闭包捕获 `engine`，三处调用却写成 `holeScene(engine, distance, …)`，相机位置算出 `NaN` 并被引擎悄悄读成 0（见 ⑤），三个阴影场景的相机因此都落在黑洞正上方，参考行进器也拿到错误的相机。修正签名后通过。此后 `blackHoleDisk` 仍差一项：迎面/背离亮度比实测 4.691、参考 4.437，偏 5.7%。把那一帧 dump 下来离线复核：整帧与参考在显示级上吻合到每通道平均 0.25 级，迎面侧亮像素（> 24 级，113 779 个通道样本）实测/预期 = 1.0020；背离侧却平均只有 0.86 级，一级量化就使从 8-bit 像素反解出的辐射度摆动约四分之一——参考值同过一遍舍入后两侧实测/参考为 1.0032 与 1.0014。这是判据写法的量化偏置而不是渲染误差；改为把参考值也过一遍同样的 8-bit 舍入再比较，实测 4.691（真机 4.693）对 4.683。③ **第 11 章「西海岸·鹈鹕骑车」**（`demo/src/scene_11_pelican.mbt`，循环 720 tick）：落日海岸公路，鹈鹕、自行车与海岸地貌全部由程序化网格生成——地形瓦片（路面、中线与虚线、砾石路肩、悬崖、四道陆地色带、护栏、灌木与两棵棕榈）与车轮、腿节、鸟身各占一个网格槽，一张 64×64 的 4×4 调色板贴图给同一网格上的 14 种颜色（UV 落在色格中心，导数为零故颜色精确）；车架用内建圆柱与球体搭成。双腿按两连杆逆运动学逐 tick 求解（大腿 0.46、小腿 0.44，膝盖只向前弯），脚始终落在踏板上；车轮每 120 tick 恰转两圈、曲柄每 180 tick 两圈（齿比 1.5），轮缘滚过的弧长严格等于路面行程。预算：42 实体、18 条轨道、1 盏灯、1 个噪声源体积云场、5 个新网格、1 张新贴图；十二章共用一个资源库后网格库恰好 64/64（第 1–10 章 59 个 id，含大气章机翼两次挤出加合并留下的 2 个孤儿），贴图 29/32。`tests/time.test.mjs` 断言上述每个关系，并断言 `renderAt(720)` 的快照哈希与 tick 0 相同、逐实体模型矩阵在 1e-6 内重合。写这一章时踩到的结构约束（已记入 AGENTS.md）：旋转轨道的取值受 ±16 rad 约束且欧拉角分量逐个线性插值、不做角度回绕，所以一条轨道一段里最多转两圈，连续旋转要靠“长度为两圈周期、且整除场景循环”的轨道（轮 120、曲柄 180、地面 360、海面 240）；位置受 ±16 约束，滚动地形一个周期最多 16 个单位，更远的地块靠 `parent` 挂接；非均匀缩放的父实体会把旋转的子实体 skew（脚掌倾斜 0.269 rad），带旋转子节点的肢体必须用未缩放的专用网格。④ **第 12 章「史瓦西黑洞」**（`demo/src/scene_12_blackhole.mbt`，循环 2160 tick）：半径 0.5 的黑洞，盘自 3 至 9 倍视界半径、5600 K、亮度 0.6，星场与湍流全开；相机沿一条 61 帧、每 36 tick 一帧的环形轨道巡航（距离 7.4 ± 1.5，抬升 $\sin\pi\phi$，倾角 $0.12 + 0.78\sin^2\pi\phi$），每圈从盘面附近升到俯视再落回。`frame_scale` 定为 1.25（960×600）：逐像素零测地线积分的代价随像素数线性增长，真机 `final` 档 40 帧中位数在 768×480 / 960×600 / 1152×720 分别是 21.9 / 27.4 / 34.2 ms（WebGPU）与 19.8 / 23.9 / 33.0 ms（WebGL2），而 1.5 倍时页面的自动档在测量中就降到了 preview（864×540，25.2 ms）。⑤ **数值边界缺陷（非数值输入被悄悄读成 0）**：② 里的 `NaN` 相机能生效，是因为 `fixed()` 对非有限值做 `to_int()` 得 0、`js_vec3` 对短数组直接 panic、`from_js` 到 Int32 按 JavaScript 语义把 `4294967301` 回绕成 5。逐项探测后确认这不是个例：`opacity(id, NaN)` 让实体隐形、`material` 的 `roughness: NaN` 变成 0、轨道关键帧/环境参数/灯强度/发射器速度里的 `NaN` 都被当成 0 接受，`cameraFocal([0, 4])`、`scale(id, [2, 2])` 抛出 MoonBit panic，`renderAt(NaN)` 渲染 tick 0。修复（仍由 core 担任拒绝的权威）：`fixed()` 把非有限值或超出字的值编码为 `2^31 − 1`（`outside_every_range`），它超出每个有界参数的范围，core 照常返回 `ERR_INVALID_VALUE` / `ERR_CAMERA`；`js_whole()` 对整数做同样的事（布尔值是读作 0/1 的标志），42 个直接取 `Int32` 的 JS 入口改走它；`js_vec2` / `js_vec3` / `js_numbers` 把缺失或非数值的分量读成 NaN 而不是 panic 或强转；没有范围覆盖的字（种子、碰撞体标志、烘焙通道、构建参数、静帧的 tick / 光圈 / 对焦、扩散网络的种子与场值）在读取处显式拒绝；`diagnostics_for` 把 NaN、非数值与超出 Int32 的数都判为越界并点名参数（`AF202`，自由参数也包括在内）。新增 `tests/authoring.test.mjs`「a value that is not a number is rejected, never read as zero or wrapped」逐条钉住。⑥ **布尔构建标志恒为开（旧版即有的缺陷，⑤ 的附带发现）**：最终构建的 `compare` 里 forge 的摘要在两个环境都变了（三角数 4036→3980）。用提交 `2d60358` 单独构建对照：差异只在 `miter-tube-arch` 一个网格——旧运行时 504 个三角、包围盒 x ±1.69，新运行时 448 个、x ±1.516。原因是旧 `cfg_flag` 编译成 `cfg_int(...) === 0 ? 0 : 1`（严格相等），而 `from_js` 到 Int32 原样透传，于是 `false === 0` 为假，**写成布尔值的 `closed / caps / miter` 一律被读成开**：交叉实验里旧运行时下 8 种布尔组合全部 504 个三角，新运行时下分别是 420（开口）/ 448（加端盖）/ 504（闭合）。forge 的拱管写的是 `closed: false, caps: true, miter: true`，基线里它一直被建成闭合管；现在按场景代码的本意构建。第 07 章的 `closed: true, caps: false` 在闭合管上端盖不产生三角，故像素不变。新增 `tests/mesh.test.mjs`「boolean build flags are read as given」把 420 / 448 / 504 钉住。**验证**：MoonBit 103/103、Node 116/116、`wgsl` 4/4；SwiftShader 与 Intel UHD 730 上 `physics` 均为 53/53 × 双后端、GL error 0、WebGPU 错误 0，黑洞判据的数字两个环境逐位一致——近 227.201–227.237 px（闭式解 227.215）、中 103.298–103.317（103.304）、远 45.105–45.128（45.121）；盘 207 178 个像素、52 910 个远侧像、平均显示误差 0.244 级、无一像素偏差超过 8 级、21 908 个被捕获像素无一点亮、频移 g 0.495–1.430。`compare` 十二章双后端全部 match：旧十章里九章摘要逐位不变（SwiftShader `e140987362094acf` / `ed49da4aa4431538` / `d9c3af4544ada3d9` / `c74663237415534f` / `22daa8539c6a2957` / `e844b85920e4b5c1` / `2991ad2e3f3cd7a8` / `f97565a0673fc22a` / `8899d439e0a7b99b`），forge 按⑥变更（SwiftShader `feca68c9e2b6b36d / 3b1912472797b3b3` → `2fd6416d75ffbc0b / 1d97421cc86791ce`，真机 `a1995ea789773f67 / eb46a042897fdba0` → `7906835ba0b3d1fb / 494ab196130d2c26`）；新场景 pelican（768×480）SwiftShader `f9dbccf93310a0c9 / 4388b3aa39d2d81e`、真机 `8e2fb04ce4fea29e / 5202a8bece61dc1a`，blackhole（960×600）SwiftShader `0f2ee7d7e93a9a71 / bf8756a890a6a9e0`、真机 `f08670cdcc5655e5 / 66b8386dbfca42ed`（双后端平均色差 0.001 级、100.00% 的像素在 16 级内）。真机 `final` 档 40 帧中位数（WebGPU / WebGL2）：`pelican` 23.3 / 28.5 ms，`blackhole` 28.0 / 25.1 ms；SwiftShader 768×480 下一帧黑洞（含回读）0.22–0.80 s。

- **第 11 章重做：精修到圆滑细腻的程序化角色、资源上限与渲染器网格表、低角度软阴影（2026-12-04，Protocol 45 / Plan 46 不变）**。起因：用户评价首版鹈鹕“只能说是一个几何的堆砌，没有达到那种惊艳的动画质感和立体质感”，并给出一张照片级参考，同时定下规则——**动物、植物、人物这类高级建模必须精修到圆滑细腻的程度，用户不应该需要提供参考图才做得到**（已写入 `AGENTS.md`）。① **角色**（`demo/src/scene_11_pelican_{bird,body,parts,skin,bike}.mbt`，替换上一条的鸟身网格与调色板贴图）：鹈鹕是一张逐 tick 重填的蒙皮网格，5705 顶点 / 9356 三角形，姿态是 tick 的纯函数（`pel_bird_pose(tick)`），循环 720 tick，tick 720 与 tick 0 的网格逐位相同，全部 720 个 tick 上没有非有限值，Node 上每次 2.6–3.6 ms / tick；网格上传一次，`show_tick` 里经 `updateMesh` 推送。所有部件出自同一个放样器 `s_loft`（当时名 `pel_sink_loft`，环 + 每环一个“背面点”来定向法线，环可以收缩成点，收拢成点的环带该点唯一的法线）：蛋形躯干、带头部权重的 S 形颈样条、带眼窝凹陷的头、上下眼睑、长喙与下垂的喉囊（喙 29 环、喉囊 33 环：16 环时喉囊下缘能看出折线）、层叠的体羽与黑色飞羽、两连杆逆运动学的腿和踩在踏板上的蹼足、随踏频飘动的围巾。皮肤是一张按页面会话生成的贴图集（`scene_11_pelican_skin.mbt`，Node 上 0.5–0.7 s，整章约 0.8 s）：颜色 1024×512、法线与粗糙度各 512×256，13 块矩形之间留 3 纹素间隔，各按局部坐标 (a, b) 程序化绘制——扇贝状羽毛场（相邻行错开半根羽毛，羽尖边缘起伏最高、被下一排压住处下沉）、翼带、头部条纹与眼环、喙脊、喉囊褶、领巾斜纹、画上去高光的眼盘——外加 16 行、每行 4 纹素的纯色色阶块（色阶块起初与眼盘矩形重叠 2 纹素、行距又不是整纹素，采样器读到相邻两行的混合，现移到 (912, 160) 的空闲区并对齐纹素）。自行车是车架、镀铬件、轮胎、轮辐、曲柄五个网格，轮胎外半径 0.36 即轮轴高度，轮缘弧长严格等于路面行程（首版的踏板与腿每 180 tick 只转一圈而曲柄转两圈，现一致）。镜头改为焦距 3.5 的长焦跟拍（帧高 = 2d / 焦距，4.4 单位处 2.5 单位高），主光改为 (6.5, 4.6, 7.5) 处的四分之三侧暖光加一盏 0.22 的冷色补光（首版把“太阳”放在 3.6 单位外、软阴影开到 0.6，车影淡到消失）；天空为蓝天与被暖光照亮的云带（云的各向异性 0.5→0.1：太阳在相机一侧时后向散射会把云染紫），棕榈树冠改为叶轴加 13 对窄小叶，尘土贴着地面（`tilt` 1.3）。预算：42 实体、36 条轨道、1 盏灯、1 个噪声源体积云场、8 个新网格、6 张新贴图（3 965 312 字节）。**眼睑返工四次，教训如下**：(a) 首版上眼睑的行进方向就是反的（`top = open + travel × lid`，眨眼时眼睛反而睁大），所以此前“tick 95 闭合已验证”的说法不成立；这次在场景机位下逐 tick（90–100）重新验证，闭合与睁开时虹膜都在眼睑之内。(b) 两后端的深度比较都是 `LEQUAL`，重合面由绘制顺序决定，“双面”不能是两张重合放样（冠羽的一面因此全黑），要给薄片一个闭合的透镜状截面。(c) 闭合的眼睑是眼球外侧 0.0035 球面上的带，相邻顶点相隔超过约 40° 弧时弦会沉入眼球（`0.0595 × cos 20° < 0.056`），虹膜从眼睑里透出来；所以拆成在眼球极点相接的两条带，极点顶点的法线回退为“离开背面点”。(d) 眼睑边缘在眼睛中段随开合行进，两端停在眼角，过半后才交给闭合缝的眼角（`stick` / `hand`），否则眨眼中段眼睑两端会横穿瞳孔。(e) Float32 的 `sin(π)` 比零小几个 ulp，开方得 NaN，网格被存储拒绝（−5），而页面事务是在下一条命令处以 `meshId 0` 的名义失败的。(f) **收拢成点的环的法线**：放样器在环的切线为零时回退成“指向极点的径向”，法线躺在面内，躯干胸端（颈根处）因此有一条 2 × 4 像素的暗缝——真机截图放大四倍后才看见，用射线对网格求交定位到胸端极点的扇面，改软阴影它不动；同一缺陷还在头顶、眼球后极、膝盖球、围巾结与尾尖上。现在取邻环切线 × 指向极点的方向、绕一圈平均、再背离背面点，`tests/time.test.mjs` 断言十四个收拢环各自只有一个单位法线（原先组内相差 170°）。**精修的角色要在放大后的真机画面上评判**，只在场景自己的尺寸下看会漏掉它。眼睑的下片在睁眼时仍有半毫弧宽的一条细片压在瞳孔中心（顶点数固定），场景尺度下 0.006 像素。(g) **张开的口腔是一块纯黑**：鸣叫那几帧里，口腔底面（`pel_bird_pouch` 里连着上喙与下摆喉囊的那条带）朝下，主光被上喙挡住，环境光只分到暗的下半球，看上去是个洞而不是嘴。引擎不算 bounce，页面层用现成的机制补：第四张皮肤贴图是自发光图（512×256，除喉舌区域外全黑），鸟的材质 `emissive` 0.5——着色器里加的是 `emission × emissive × 2`，所以只有口腔发光；口腔底面的 uv 落在这块区域里，喉深、舌尖、中间一条较亮的舌带。把底面法线翻向上没有用：默认环境光是沿反射视线取的半球，从下方看到的底面把视线反射到地平线以下。这是演示里第一个用 `emissiveTexture` 的场景，两个后端在真机上画得一样；`compare` 取的 tick 嘴是闭着的，所以它从没见过这块黑。② **引擎侧的四处**：(a) 两个渲染器的自定义网格表和 id 检查仍写死 64。内核上限提到 128 后，十二章在一个页面会话里连续打开时，鹈鹕第一个大于 64 的网格 id 让两个后端都抛 `Invalid custom mesh identity`（`compare` 以退出码 2 停下），而无头测试全绿——渲染器没有自动化测试。现在表和检查都随 `@core.MAX_MESHES`，`tests/mesh.test.mjs` 加了一条读两个渲染器源码的哨兵。(b) 网格数据必须有限：`uploadMesh` / `updateMesh` 遇 NaN / Infinity 返回 −5 且不触碰存储；两者与 `uploadTexture` 接受类型化数组（一次原生拷贝）。(c) 资源上限 64→128 网格、32→64 纹理，wasm 内存上限 1024→2048 页（128 个最大网格约 59 MiB 堆）；这是按“先预测需求、再按需扩充”的既定意见做的——十二章后 67 / 128、34 / 64、贴图 6 496 256 / 8 388 608 字节——新增 `scripts/check/budget.mjs` 逐章报告用量，而不是去削旧章节。(d) 低角度软阴影：8° 光下柱子的软阴影被冲淡到消失。两个着色器改为把采样点吸附到纹素，并给每个采样点随半径增长、随朝向收窄的容差（`tapAllowance`），新增判据 `grazingSun`（软阴影保住硬阴影 15 个暗采样中的 15 个，阴影旁地面 30 点无一点被压暗）。同一改动里的受光面梯度项（`grad`，常数 1.203008）**未经推导**：按 `ortho(±12, 0.1, 40)` 从首性原理算应为 288 / 39.9 = 7.218，两者给出逐项相同的 54 项判据与（两位小数内）相同的地面探针，所以修好冲淡的是容差项；该常数原样保留并在 §20.2 记为待办。几乎每个章节都开着软阴影（0.45–1.0），因此除黑洞外每个场景的像素摘要都变了。③ **证据**。测试：MoonBit 103/103、Node 120/120（十二个文件）。SwiftShader（768×480，`compare`，WebGL2 / WebGPU）：把软阴影改动回退的对照构建逐位复现了八个旧场景 2026-12-03 的记录值——`studio` `e140987362094acf / 3605b67724887ca7`、`lens` `ed49da4aa4431538 / b59ad8ea900fb608`、`forge` `2fd6416d75ffbc0b / 1d97421cc86791ce`、`gallery` `d9c3af4544ada3d9 / b0dc0e967c4ee7ac`、`orrery` `c74663237415534f / 5611175dfe694177`、`physics` `22daa8539c6a2957 / 7d73d3755f87f47f`、`atmosphere` `e844b85920e4b5c1 / 395deca7fbf81e51`、`atrium` `2991ad2e3f3cd7a8 / 891ddb4ce28e5008`——所以摘要的移动只来自这一处改动。当前构建（同一环境连跑两次逐位相同）：`studio` `8d2973add625ba27 / 2059033d3daded9b`、`lens` `553c91da4454c890 / 61cad0dc0f9e1cc8`、`forge` `8af5513c4c6e35d6 / 5e1a4979a936f9a3`、`gallery` `1429aef389fb0d81 / 7f9e5c6b170b478b`、`orrery` `7e4cb4541270cee4 / e98b32913385a28d`、`physics` `43f2005cb3787f7e / fd50209fdcdf4e65`、`atmosphere` `c3cf9654457ce0ec / fea5064665c80c06`、`atrium` `5c8294ebf1c353e7 / c68f6a418bbbb7c9`、`solar` `5e5e37983e134160 / 7e997254d36cc0e0`、`assembly`（1536×960）`c987a5ac1de564ce / facbb876f3b24322`、`pelican` `3ec35fbb03bbd3eb / 487fbb500f372ecc`、`blackhole`（无软阴影）不变 `0f2ee7d7e93a9a71 / bf8756a890a6a9e0`；后端间平均差、16 级内占比：`pelican` 5.10 / 91.2%（最大的一项；原因没有单独测量，推测是细羽毛与窄小叶在两套软件光栅器下的 mip 舍入差异，仍在带贴图容差内），`solar` 3.68 / 95.7%，`gallery` 3.17 / 96.2%，`atrium` 3.05 / 94.8%，其余不超过 2.5。对照构建里 `solar` 是 `f97565a0673fc22a / b2d20d1397911c31`、`assembly` `8899d439e0a7b99b / d338bee8b4049cfc`，与上一条的记录相同；`solar` 相对 2026-12-03 记录的差异只来自本轮早些时候的金星云纹与自转极改动（当时未重新记录），与阴影改动无关。`physics` 54 / 54 × 两后端，GL error 0、WebGPU 错误 0；`wgsl` 4 / 4。真机（Intel UHD 730，同上，WebGL2 / WebGPU）：`studio` `f0003c39ac228703 / 88114d32ffba0aaa`、`lens` `2f1dfe471d321d6f / b82cb80150d450d7`、`forge` `c2073f32ec5037a8 / 6b3f1e0b9a4516f9`、`gallery` `5d225323a44889cb / 83bb89bd3c8c40a3`、`orrery` `53266e3e756aa352 / 48d2c2e84f62f17a`、`physics` `47d7b00a7093e270 / d46eedb6745f218c`、`atmosphere` `a5a61b30018dbe22 / fbc4a3d847d86238`、`atrium` `2b7cb86c23eb1b24 / b265214dd186592f`、`solar` `6216419c2cd82548 / 0cc531fee78536da`、`assembly` `b2f48fe92cb23585 / fb4d33970cc0ba95`、`pelican` `15581fb248310e20 / d44d6bc9ce42644d`（平均差 5.05，91.3% 在 16 级内）、`blackhole` 与上一条相同 `f08670cdcc5655e5 / 66b8386dbfca42ed`；`physics` 54 / 54 × 两后端，GL error 0、WebGPU 错误 0。`solar` 的 WebGPU 摘要在真机上同一天三次运行取了三个值（`d1b10041c8bc59ef`、`1c33c751253c78eb`、`0cc531fee78536da`），而它两后端间的统计量逐位相同（3.674 / 95.75%）、WebGL2 摘要不动——这是已记录的硬件端不稳定项，其余十一章没有动。鹈鹕在真机上的帧时间（768×480，final 档）：页面路径走一个 tick（水面、蒙皮网格重算、计划求值、提交、时间轴界面）的 CPU 侧是 1.9 ms（WebGPU）/ 1.7 ms（WebGL2），等 GPU 完成一帧 18.3 / 14.8 ms；页面自己播放时两个后端都是稳定的 60 fps（4 秒 241 帧，间隔中位数 16.7 ms）。与上一条同一把尺子（`renderAt` + `draw` + 回读，40 帧中位数，页面的播放循环同时在跑）是 24.6 / 28.0 ms（WebGPU / WebGL2；首版 23.3 / 28.5）。逐通道（`agentfield.profile`，固定计划）：WebGPU 27.5 ms，其中不透明 12.0、体积 3.3、AO 2.9、bloom 2.2。(f) 和 (g) 都是在放大后的真机页面截图上才看到的：SwiftShader 的离屏截图和 `compare` 的 tick 都没有露出它们。

- **泛通用化（一）：公共建造器离开场景文件（2026-12-04，Protocol 45 / Plan 46 不变）**。起因：用户追问黑洞与鹈鹕两章“是不是又做了针对性适配、没有泛通用化”。核对代码：引擎里没有一行提到鹈鹕，为它改引擎的地方都是通用修复；但约 900 行与鹈鹕无关的建造器（放样、样条、标架、旋转、管/球/软管、圆盘、挡泥板、贴图集坐标）都是 `scene_11_pelican_*.mbt` 的私有函数，下一个角色或车辆只能复制，而 `solar`（35 个私有函数）、`assembly`（37 个）也是各自为战。用户定了四项：提取公共建造器；引擎补连续旋转与无限滚动；引擎补蒙皮与逐顶点颜色；黑洞不再作为专属槽位或专属着色器，而是“光线穿过时空结构”渲染出来的结果，只对天体类保留物理规则行为（设计、ABI 与各项状态见下一版设计文档 §17）。① **提取**：新增 `demo/src/shape_common.mbt`（数学小函数、网格汇 `MeshSink`、旋转 `MeshRot`、环与样条与标架、`s_loft` / `s_tube` / `s_ball` / `s_hose` / `s_disc` / `s_fender`、缓存上传 `s_sink_upload`）与 `demo/src/skin_common.mbt`（`s_atlas_uv` / `s_atlas_local` / `s_atlas_store` / `s_atlas_ramp_uv`）。建造器一律收“从环号与点号到纹理坐标的函数”作参数，不认识任何贴图集：鹈鹕只留下知道自家贴图集的薄包装（`pel_sink_tube` / `pel_sink_ball` / `pel_sink_hose` / `pel_sink_disc` / `pel_sink_fender`、`pel_skin_uv`、`pel_row_uv`），调用点未动。搬移只搬整块、公式逐 token 保留，改名去掉 `pel_` 前缀（`pel_sink_loft` → `s_loft` 等 40 余个）。**证据**：用提取前的源码单独构建一次，把鹈鹕交给引擎的全部内容做哈希——清单里 10 个静态网格的顶点与索引、7 个 tick 上的鸟身网格、4 张皮肤贴图、4 个 tick 的计划矩阵与哈希——再与提取后的构建比较，除构建耗时外逐字节相同；`moon check` 无错误无警告，`tests/time.test.mjs` 15/15；软件渲染的 `compare` 十二个场景与提取前逐位相同（鹈鹕 `3ec35fbb03bbd3eb / 487fbb500f372ecc`）。

- **泛通用化（二）：周期性——角度轨道与空间环绕（机制 B，2026-12-04，Protocol 45 / Plan 46 → 46 / 47）**。起因见上一条与下一版设计文档 §17.3：旋转轨道的值域沿用属性的 ±16 rad，一条轨道转不了两圈以上；位置轨道的 ±16 让无限延伸的路面只能靠父子瓦片拼接。① **机制**（`core/time.mbt`）：`engine.track` 增加两个默认关闭的开关，只在取值落到实体上的那一步生效。`angles: true`（仅旋转）让关键帧与弹簧、噪声轨道的可达范围写到 `TRACK_ANGLE_LIMIT = 4096` rad，落到实体上时每个分量按 2π 取模到 [−π, π)（`TAU = 411775`，整数取模加一次加减）；`wrap: [wx, wy, wz]`（仅位置，每个分量 0 或在 (0, 32] 内）把相对作者位置的偏移对周期取模到 [−P/2, P/2) 再加回去，环绕轴上的关键帧可写到 ±32。两个开关只在置了的时候进入 `temporal_hash` 与状态时间仿真的作者哈希，所以没有任何既有场景的哈希变化；`sampleTracks` 报告的仍是未取模的轨道值。`CMD_TRACK` 33 → 49 字节（第 33 字节是标志字，第 37 / 41 / 45 是三个环绕周期）。② **场景**：鹈鹕的车轮与曲柄改用 `angles` 轨道，领头的那块地面带 `wrap` 轨道，父子瓦片的拼接删掉。③ **证据**：MoonBit 新增 `angle tracks turn past one revolution and wrapped tracks come back round`（取模边界 ±2π、−π、负角、多圈）；Node 新增 `tests/time.test.mjs` 同名的一条（一圈之内相差整圈的两个 tick 上旋转矩阵逐位相同、720 tick 的接缝上快照哈希与第 0 tick 相同、环绕轨道在窗口边缘跳变而在接缝处连续、越界值 −5 且不动状态）。`compare` 其余场景的摘要不变（鹈鹕的摘要随场景内容变化），`physics` 全绿；本批最终的一套数字见下一版设计文档附录 A。

- **泛通用化（三）：时空结构与天体物质取代黑洞槽位（机制 D1，2026-12-04，Protocol 46 / Plan 47）**。用户的原则（原话见下一版设计文档 §17.1）：黑洞不该是一个专属槽位，它是“通过时空结构渲染出来的”，只对天体类保留物理规则相关的行为。① **删除**：内核里的黑洞记录、两条命令、安装清单 / 帧请求 / 观察里的 16 个字、两个后端各一份专属着色器与一次专属绘制。② **机制**（`core/spacetime.mbt`）：`engine.spaceTime({ target, metric: "schwarzschild", radius, extent })` 把一段史瓦西时空挂在载体实体上（载体是一个位姿，用 `opacityMode: "hidden"` 隐藏，lint `AF317` 提醒被画出来的载体），`engine.celestial({ target, kind: "accretionDisk", … })` 把天体物质挂在该载体上，`environment({ starField })` 把星场放进天空模型；这些字只在记录存活时进入状态、安装与计划哈希。渲染上两个通道都在天空背景的位置、不透明几何之前画（`spaceTimeMain` 在 WGSL 的 `VOLUME_SHADER`，`space_time_fragment_source()` 在 GLSL）：穿过结构出来的光线落在场景自己的天空（`ambientColor`、灯光方向、`skyBackground`）与星场上，沿线采样天体物质；积分终止的光线什么都没带回来。`features.spaceTimeModel` 两个后端都是 `"schwarzschild-null-geodesics"`。③ **落地时的两处返工**：WebGPU 天空背景通道的 40 字 uniform 少了三个零（`density.w` 整体后移，天空全黑，而打包正确的时空通道逐位不变），现在按字段逐个数；GLSL 的 `uField` 重排后吸积盘仍从 `.w` 读湍流（那里是 extent），WebGL2 上对参考图偏了 13 级。④ **证据**：Node 新增 `tests/spacetime.test.mjs` 六条（无结构的世界处处没有结构的字；结构的校验、哈希、替换与删除保护；物质只在结构里；隐藏的载体进计划而不画；修订暂存；同一命令序列同一哈希），MoonBit `core/spacetime.mbt` 两条。`physics` 的四条黑洞判据改名为 `spaceTime near / mid / far` 与 `celestialDisk` 并保持同样的闭式参考（阴影半径 227.215 / 103.304 / 45.121 px，容差 0.02 px；盘对逐像素 Binet 轨道方程参考图平均显示误差 0.244 级，迎面 / 背离亮度比 4.691 对 4.683），新增 `structureSky`（红色环境光下透镜里的天空比绿通道多 128.4 级红色、绿色环境光下反过来多 145.1 级；被弯折的天空与不弯时最多差 111 级；星场点亮阴影外 253 855 个像素、阴影内 0 个；`extent` 取四个半径时远景 191 062 个像素移动而阴影边缘仍在闭式解上）。SwiftShader `compare`：`blackhole` 的摘要与旧着色器逐位相同（`0f2ee7d7e93a9a71 / bf8756a890a6a9e0`），其余十一个场景不变——这是“删掉专属着色器、换成结构与物质”没有改变画面的直接证据。真机（Intel UHD 730，与（四）合并跑的一轮）：`physics` 116 / 116（GL error 0、WebGPU 错误 0），阴影半径三条与 `celestialDisk` 的读数和 SwiftShader 逐位相同（迎面 / 背离亮度比 4.693，与旧着色器时的真机记录相同），`structureSky` 的三个颜色差（128.4 / 145.1 / 111 级）与阴影半径相同，逐像素的计数在两套光栅器之间本来就差几十个像素（星场点亮 253 790 / 253 792 个，SwiftShader 253 855；远景移动 191 128 个，SwiftShader 191 062）；`compare` 十二章全部 match，`blackhole` 仍是 `f08670cdcc5655e5 / 66b8386dbfca42ed`，与专属着色器时的真机记录逐位相同，原来十章也与“第 11 章重做”那一轮的记录逐位相同，只有 `pelican` 随（二）的场景改动而变（`15581fb248310e20 / d44d6bc9ce42644d` → `8ef657f55cb48661 / a568d98b07fe75d9`，平均差 5.05、91.30% 在 16 级内）。D2（几何穿过结构的立方体探针）未开始，设计在 §17.5。

- **泛通用化（四）：骨骼蒙皮与逐顶点颜色（机制 C，2026-12-04，Protocol 46 / Plan 47）**。设计见下一版设计文档 §17.4。① **机制**（`core/skin.mbt`、`packages/wasm/engine.mbt`、`runtime/skin.mbt`）：`engine.skin(id, { bones, indices, weights })` / `engine.clearSkin(id)`——骨骼就是实体，绑定姿态是骨骼的作者姿态，调色板 `inverse(model_root(t)) · model_bone(t) · inverse(model_bone(authored)) · model_root(authored)` 由 wasm 在 `render` 时求值写进 `BONE` 区（上限 4096 个槽位，即任何世界的最坏情况，所以没有容量规则），`plan.bones` 是它的视图，每张绘制带 `boneBase`，蒙皮绘制不合批；`engine.vertexColours(id, colours)`——RGBA8 逐顶点一个字，缩放基色；`engine.opacityMode(id, "hidden")`——实体完全不画。顶点格式 32 → 44 字节（颜色 RGBA8、骨骼下标 4 × uint8、权重 4 × unorm8，位置号 10 / 11 / 12），两个后端的主、阴影、深度程序都蒙皮：WebGL2 用 512 × 32 的 RGBA32F 调色板纹理（单元 13），WebGPU 用只读存储缓冲（binding 23），阴影、补光阴影与深度前置通道共用一个绑定组布局并各用自己的动态偏移（第一版共用第 0 段，主光阴影图被相机的矩阵画了出来，WebGPU 的全部摘要都变了）。② **判据暴露的三个缺陷**（都已修）：(a) wasm 写调色板时把浮点矩阵当成 Q16.16 除以 65536，蒙皮网格缩成一个点；(b) `tests/skin.test.mjs` 的调色板断言调用的是 `near`——`tests/helpers.mjs` 里它是一个**返回布尔值的谓词**，不是断言——所以 (a) 存在时测试照样全绿，此前“Node 测试读回了正确的调色板”的说法不成立；现在每条都是 `assert.ok(near(…), …)`，两条从没真正执行过的期望也改正了；(c) 重建的场景找不到自己装饰过的网格：`MeshStore::build` 用记录的完整哈希去匹配规格，而烘焙、顶点色、蒙皮都会改这个哈希，于是 `reset` 之后重建出一个没装饰的重复网格（烘焙过的网格自烘焙功能落地起每次重启都在悄悄重复、占一个存储槽），桥接的 `cache_built_mesh` 又对同一个 id 再压一条宿主记录，清单与两个渲染器读第一条、`skin` / `vertexColours` 写最后一条，蒙皮网格以全零权重绘制、缩成一个点。现在按只含几何的哈希匹配（`Mesh.geometry`），宿主每个 id 一条记录、原地刷新，清单里每个网格只列一次；属性变了而大小没变的网格在两个渲染器上原地重传顶点缓冲，缓存的实例 VAO 保持有效，顶点色标志跟着内容走。③ **证据**：MoonBit 108 / 108（`core/skin.mbt` 三条，`core/assets` 新增 `a rebuilt spec finds the mesh it baked, coloured or skinned`），Node 130 / 130（十三个文件；`tests/skin.test.mjs` 七条）。SwiftShader `physics` 116 / 116（58 条 × 两后端，GL error 0、WebGPU 错误 0），新增 `skinTurn`（绕 z 转 90° 后离投影点 0.96 / 1.36 px，WebGL2 / WebGPU，上限 1.5；半程落在角平分线上 0.80；两骨各半、其中一根转到半程时落在弦的中点 0.71——线性混合蒙皮的收缩，不是单位半径上的角平分线）、`skinShadow`（俯视、光在斜上方，每像素对照没有杆子的同一幅地面：转动前 58 × 11 px 即 5.3，绕 y 转 90° 后 11 × 58 px 即 0.19，卸掉蒙皮后同一轨道下仍是 5.3；最暗像素是无遮挡地面的 28%）、`vertexColour`（红色顶点色覆盖的一半 [235, 0, 0]，另一半 [235, 235, 235]，不带顶点色时同一半是白的，黑色基色上两边都是 0）。SwiftShader `compare` 十二个场景在两个后端上的摘要与本轮之前逐位相同，`wgsl` 4 / 4。真机（Intel UHD 730）：`wgsl` 4 / 4，`physics` 116 / 116（GL error 0、WebGPU 错误 0）——`skinTurn` 的 90° 旋转离投影点 0.71 px（两个后端相同），半程 0.80 px、两骨混合 0.71 px，`skinShadow` 与 `vertexColour` 的读数与 SwiftShader 逐位相同；`compare` 除 `pelican` 外的十一个场景与本批之前逐位相同（见（三））。④ **没做**：鹈鹕的骨架仍是每 tick 在 CPU 上重算后 `updateMesh`；拾取、lint 与碰撞体按绑定姿态判断；顶点色的 alpha 恒为 255。

- **泛通用化批次的帧时间对照，以及一处既有的软阴影开销（2026-12-04）**。下一版设计文档 §17.6 要求每一项在真实硬件上对照帧时间，（二）（三）（四）合并量了一次。**量法**：Intel UHD 730，`final` 档，768×480，40 帧中位数，WebGL2 / WebGPU。① **页面路径**（每帧 `seek` 到新 tick + `draw` + 等 GPU 完成）：当前工作树 `studio` 30.2 / 34.1、`forge` 23.1 / 29.2、`solar` 16.0 / 19.1、`atmosphere` 41.2 / 38.8、`atrium` 80.3 / 71.7、`pelican` 58.1 / 47.8 ms，`blackhole`（960×600）40.6 / 39.6，`assembly`（1536×960）232.1 / 313.3。这把尺子把每 tick 的计划求值和等待完成的往返都算在内，读数比 §20.1 以前用“固定计划 + 回读 / `finish`”记录的高，两者不能直接比；它只用于同一把尺子下的前后对照。② **本批没有可测的开销**：把上一个提交 `2d60358` 单独构建出来，页面场景各自的布光、固定计划、画一帧并等完成（`studio`、`forge`）：WebGL2 / WebGPU `studio` 10.2 / 14.0 → 15.1 / 18.8 ms，`forge` 10.0 / 10.9 → 11.0 / 15.4 ms，工作树确实更慢；再把工作树去掉（四）的蒙皮与顶点色着色器代码做一次对照构建，页面路径上它与完整的工作树没有可分辨的差别（`studio` 28.8 / 33.0 对 31.3 / 30.9，`forge` 23.4 / 29.5 对 23.8 / 28.0，`solar` 17.0 / 19.5 对 17.0 / 19.2）。③ **开销来自软阴影**：参考场景（地板、12 颗球、3 个几何，关掉 SSR、AO 与 Bloom）、离屏替身渲染器、固定计划、画一帧并等完成，只切换 `shadowSoftness`，两轮——硬阴影（0）下上一个提交与工作树相同（WebGL2 3.4–3.5 ms，WebGPU 3.9–4.1 ms），软阴影（0.8）下工作树更慢：WebGL2 3.8 / 3.9 → 5.6 / 5.7 ms（约 +47%），WebGPU 5.0–5.3 → 6.2 ms（约 +20%）。自上一个提交以来主着色器的软阴影路径只有一处改动——“第 11 章重做”② (d) 的采样点吸附、`tapAllowance` 与两个采样循环里的受光面梯度项——所以这是一处当时没有量出来、这次才暴露的开销，不是本批引入的；几乎每一章都开着软阴影，它影响的是全部章节的不透明通道。`tapAllowance` 与梯度项各占多少没有分开量，记入 §20.2。

- **紧凑观察（V2 工作包 1.1，D6 / AGT-7，2026-12-04，协议不变：46 / 47）**。动机见下一版设计文档 §18.3 的 AGT-7 与 V2 路线图 D6：`observe()` 每次返回整份对象，Agent 一步只改一个实体也要读完整张场景，也没有任何“上次之后变了什么”和“渲染 / 导出是否过期”的信号。① **机制**（`packages/runtime/observe.mbt`，宿主侧；不进内核，不动 ABI）：`engine.observeText({ all? })` 返回 `{ text, stateHashHex, planHashHex, installHashHex, sequence, revision, tick, staged, changed, added, removed, unchanged, planStale, stillStale, lastError, diagnostics }`。引擎在宿主侧留一份上一次观察的快照：每个实体 38 个字（实体记录里去掉派生矩阵与骨骼槽位），浮点字先还原成 Q16.16 整数，再按四位小数用整数运算格式化，所以同一状态在任何后端打印出同一串字节。文本依次是头行（`ok seq= rev= tick= entities= state=`）→ 变化的实体（`~ e3 position=[…]` 只列变化的字段，新实体 `+ e7` 给摘要，删除 `- e5`，标签变化 `label=`）→ 世界（`camera` / `light` / `environment` 只列变化的键，`tracks= lamps= scatters=`，`lamp e6 …`）→ `unchanged: N entities and world` → 只在过期时出现的 `sync:` 行。② **读的是求值后的状态**。落地时发现 `observe()` 报告的是 authored 状态（`runtime.world`），轨道驱动的运动在它里面看不到；所以 `observeText` 求值当前 tick 的帧计划，从 PLAN 区读实体记录，相机、主光、环境和灯也取自同一份头部。隐藏实体不在帧计划里，沿用上一次的求值位姿，不产生幽灵移动。③ **失败的命令只带诊断，且不推进快照**。失败时文本只有 `error <命令> (code N)` 与缩进的诊断行；失败之前没被观察到的成功改动，在下一次成功的观察里照常报出。失败记录在下一次成功命令（或成功的事务、修订操作）时关闭；事务抛出异常而其中没有命令失败时记为 `error transact: the transaction threw (code -1)`。④ **`sync:`**。`renderPlan` / `renderAt` 交给渲染器的最后一份计划与 `still` 的最后一次静帧，各记下修订号、tick 与安装哈希，任一与当前不同才打印这一行（`sync: plan=r12@t0 stale still=r10@t0 stale`）；`observeText` 自己的计划求值不算“交给渲染器”。⑤ **接入**。规格表新增 `observeText` 一行（`npm run llms`）；`agent.mjs observe scene.mjs [--tick N] [--json]` 输出一个场景的紧凑清单，`gym step --compact` / `gym reset --compact` 把一步打印成这一步自己的 delta（基线取在上一步结束处），完整投影不变。⑥ **证据**。`tests/observe.test.mjs` 十二条：无改动两次字节相同且不超过 120 字节；移动一个实体只多一行且不超过 600 字节；失败只带诊断且基线不动；清单里每个值都能在完整对象里按同一精度找到（含由轨道求值的 `uvOffset`，对照 `renderPlan().draws`）；轨道运动按求值位姿报告；标签、灯、隐藏、删除、重置、暂存与回滚；`sync:` 的出现与消失；未知键的 AF201 警告随观察返回；`agent.mjs` 的 `observe` 与 `gym --compact` 子进程往返。参考场景（16 个实体）实测：完整 `observe()` 的 JSON 11 856 字节、完整 `renderPlan()` 13 311 字节；紧凑形式首次清单 1 697 字节、无变化 91 字节、移动一个实体 155 字节（含 `sync:`）。全量门禁 `npm test` 通过：MoonBit 108/108，Node 142/142（十四个文件）。本工作包没有动着色器与通道，但改了页面每帧都走的 `renderPlan` / `renderAt` 闭包，所以在 SwiftShader 上重跑了 `compare`：十二个场景两后端一致、退出码 0，24 个像素摘要都能在此前的 §20.1 与附录 A 里逐一找到，即逐位相同。⑦ **已知边界**：轨道自身的定义与采样值不在文本里（只有 `tracks=` 计数，细节走 `sampleTracks`）；emitter / collider / scatter 这些附件的变化不逐项列出（散点场只有 `scatters=` 计数）；隐藏实体的轨道运动不可见；`boneBase` 不列（它是调色板槽位，只会产生噪音）。这些按需留给 V2.1 的 MCP 服务器（工作包 1.3）。

- **批量场景协议（V2 工作包 1.2，D1 / AGT-1，2026-12-04，协议不变：46 / 47）**。动机见下一版设计文档 §18.3 的 AGT-1 与 V2 路线图 D1：Agent 建一张场景要几十次调用，每次都是一趟工具往返。① **机制**（`packages/runtime/scene_batch.mbt`，宿主侧；不进内核，不动 ABI）：`engine.applyScene({ seed?, ops })` 在一个暂存修订里先 `reset`（种子默认 1）再按序执行 ops，提交后场景从 tick 0 开始；`engine.patchScene({ ops })` 在当前状态上执行 ops。每个 op 是 `{ method, args }`，调用同名的引擎方法，参数校验走的正是直接调用时的那条路。返回 `{ code, ops, failedOp, failedMethod, error, diagnostics, state }`：`state` 是提交或回滚之后的完整观察，每条诊断带 `op`，说明它来自第几个 op。② **原子性**。第一个被拒绝的 op 让整批回滚：此前 op 生成的实体、轨道、灯、标签、网格与贴图全部收回，回滚后状态哈希、tick、修订号与计划哈希都与批前相同。`applyScene` 里的 `reset` 也在回滚之内——内核的 `rollback_revision` 不恢复它改掉的运行时 tick，桥接层的外部馈送哈希也不在修订里，所以这两样由批量协议自己保存和恢复。在 JS 侧抛异常的 op（缺参数的 `camera()`、`environment(null)` 一类）同样按拒绝处理，修订不会留在打开状态。③ **先校验再执行**。整批在任何修订开始之前检查完：`ops` 不是数组（AF202）、超过 512 个（AF301）、op 不是对象 / 缺 `method` / `args` 不是数组（AF102）、方法名不是场景命令（AF101，带 “did you mean”），这些情况一个 op 都不会执行；op 里多出来的键是 AF201 警告，op 照常执行。④ **白名单**。50 个方法：会改动作者状态或暂存修订上的资源、回滚能全部收回的命令——规格表里的场景命令，加上 `delete`、`color`、`parent`、`uvTransform`、`clear*`、`upload*` 这些没进规格表的同类。不收的三类各有原因并写在消息里：`reset`（`applyScene` 自己做的第一件事）、`frameSize` / `updateMesh`（运行时状态与外部馈送哈希，回滚不撤销）、只读 / 渲染 / 训练类（`observe*`、`renderPlan`、`still`、`lint`、`diffusion*`）。`transact` 里不能套批量，批量里也不能套 `transact`（修订已打开）。⑤ **与逐条调用等价，代价可量**。同一串命令经批量与逐条调用得到相同的 `sequence`、`stateHashHex` 与 `planHashHex`。〔Node〕512 个 op、64 个实体：批量 99 ms，逐条 51 ms，多出的是每个 op 都在候选副本上执行的开销，约每个 op 0.1 ms。⑥ **证据**。`tests/scene_batch.test.mjs` 九条：等价性（`applyScene` 与 `patchScene` 各一次）；中途失败整体回滚并点名 op（实体、轨道、灯、标签、网格都收回，紧凑观察的报错行是 `error patchScene op 6 (move) (code -4)`）；抛异常的 op；失败的 `applyScene` 保住原场景、tick、标签与修订号，成功的从 tick 0 开始并仍能用此前建的网格；整批先校验；512 上限；每条诊断带 op 序号；不能嵌套；白名单恰为场景命令（逐个探测引擎的 100 个方法，并钉死规格表里每条命令要么可批量、要么在明示的排除清单里）。全量门禁 `npm test` 通过：MoonBit 108/108，Node 151/151（十五个文件）。本工作包没有动着色器、通道和渲染路径，所以没有重跑 `compare`；`transact` 的三个修订辅助函数提到了包级别与批量协议共用，行为不变，事务相关的既有测试全部通过。⑦ **已知边界**：`observeText` 在批量之后报的是整批相对上一次观察的差异，不是逐 op 的；`gym step --actions` 仍逐条执行、不回滚，那是它既有的契约。

- **MCP 服务器与渐进披露（V2 工作包 1.3，D3 / AGT-2 的一部分，2026-12-04，协议不变：46 / 47）**。动机见下一版设计文档 §18.3 的 AGT-2 与 V2 路线图 D3：Agent 一次要读完整份规格，每改一步都要一趟工具往返，工具面没有 token 预算。① **协议**（`scripts/agent/mcp.mjs`，零依赖的 stdio JSON-RPC 2.0）。规范现行版本是 2026-07-28：没有协商握手，每个请求在 `params._meta` 里带 `io.modelcontextprotocol/protocolVersion`，`server/discover` 必须实现，不支持的版本回 `-32022`；2025-11-25 及更早的客户端仍走 `initialize` 握手。服务器做成**双时代**：带 `_meta` 的请求按 2026-07-28 无状态地服务；不带它的请求属于旧版客户端，`initialize` 为本进程打开旧版语义（回应客户端请求的版本，不认识的版本回最新的旧版 2025-11-25），此后 `tools/list` / `tools/call` 不需要 `_meta`；既无 `_meta` 又未 `initialize` 的请求回 `-32002`，旧版客户端探测 `server/discover` 得到的是非现代错误 `-32601`，于是回落到 `initialize`。未知工具与坏的参数是 JSON-RPC 错误（`-32602`），工具运行后被引擎拒绝是 `isError: true` 的结果并带诊断——模型能据此修复。规范站讲 `_meta` 必填字段的那一页当天四次取不到，所以“缺 `_meta` 怎么回”是本文的选择而不是核对过的条文；`structuredContent` 不再镜像成第二个文本块，是为省 token 的有意取舍。② **六个工具与预算**。`applyScene`（`ops`、`mode` replace / patch、`seed`，即批量协议）、`observe`（紧凑观察的增量）、`inspect`（无 `topic` 是专题索引；一个专题返回那部分规格；`examples` 是场景模板与自修复；`diagnostics` 是代码表；`lint` 是当前场景的取景与物理发现）、`tx`（begin / commit / rollback）、`gym`（step / reset）、`sheet`（接触表，按需拉起验证浏览器与演示服务器，退出时收回）。`tools/list` 共 2 557 字节，按字节 / 4 约 640 token，在路线图 1 200 的预算内（测试断言不超过 4 800 字节）；完整规格不进 schema，由 `inspect(topic)` 按需披露。每个工具的应答都带 `stateHash` / `planHash` / `installHash` / `tick` / `staged` 与 `diagnostics`。③ **同源分组**。`CommandSchema` 多了 `topic` 字段，规格表 45 条命令分在十个专题里（scene、camera、material、light、time、volume、spacetime、mesh、authoring、diffusion）；`llms.txt`、`inspect` 的索引与专题文本由 `scripts/agent/lib.mjs` 里同一组函数写出，顺序由库里的 `TOPICS` 定，成员由规格表定，测试钉住两者相等。`llms.txt` 末尾是三个场景模板与六条自修复，每一条都被测试在引擎上跑过：模板 `applyScene` 后没有 error 级诊断且 tick 0 与 60 的 lint 没有 error，自修复的“错法”确实得到引述的诊断，“改法”确实成功。实测大小：索引 1 621 字节，专题 246（camera）到 4 629（mesh），示例 4 610，`llms.txt` 全文 28 485。④ **会话可回放**。`--log` 把每次工具调用记成一行 JSONL（参数、code、tick、staged、三个哈希；文件已存在则拒绝启动，一个文件就是一次会话）；`--replay` 把其中改动状态的调用喂给一个新引擎，逐个比对八个字段，第一处不同即退出 1。实测：六次改动调用回放后完全一致，篡改一个哈希后报出 `stateHash: logged "0000000000000000", replayed "…"`。⑤ **为此加的引擎支撑**（都在宿主侧，不动 ABI）。a. 批量可以**加入** `beginRevision` 打开的修订：成功时留在暂存态（`joined: true`，`state` 是候选世界），失败时把整个打开的修订回滚——它无法只撤销自己那几个 op；`transact` 自己的修订仍然拒绝套批量。为此桥接层把 tick 与外部馈送摘要的保存与恢复从 `applyScene` 提到了 `stage_revision_state` / `rollback_revision_state`，于是手工 `rollbackRevision` 也把暂存期被 `reset` 挪走的 tick 带回来（此前留在 0），`transact` 里 `reset` 之后遇拒同样回到原处；计划缓存只在真的恢复了 tick 时失效，空转的 begin / rollback 仍保留它（既有测试钉着这一点）。b. 批量结果多了 `created`：`[{ op, method, id }]`，取自引擎自己的返回值（`spawn` 的 `lastSpawned`，`buildMesh` / `upload*` / `paint` 的 `id`），Agent 由此知道第几个 op 造出了哪个实体、网格或贴图；回滚的批量它是空的。c. 诊断的四处缺口：`material(id, config)`、`opacity`、`bakeMesh` 这类 id 走位置参数的命令查不到 id 时曾报 `(id an unsupported value: …)`，因为诊断去配置对象里找不在那里的 id；`AF203` 的话术只说“位置与目标不能重合”，而坐标越界也是同一个码；`camera` / `cameraFocal` 没有调用 `note_config`，直接调用被拒时 `diagnostics` 是空的（批量里有 `AF203` 只是沾了上一个命令名）；`beginRevision` / `commitRevision` / `rollbackRevision` 成功后没有清上一条命令的诊断，随后成功的观察在 `diagnostics` 里还带着旧的错误。另有两处顺手：`AF200` 在没有可列的键时不再以空的 “Accepted: ” 结尾；`sheet` 曾先 `renderAt` 再 `setRenderer`，计划是在没有渲染器时求值的，安装清单从没交给它，含自定义网格的场景因此报 “Custom mesh is not installed”——现在先绑定渲染器。⑥ **证据**。`tests/mcp.test.mjs` 九条，起子进程走真实的 stdio：现代客户端 `server/discover` 与六个工具（含预算）；旧版客户端握手、同一条工具清单、通知不应答、2024-11-25 的结果没有 `structuredContent`；版本与形状错误是 JSON-RPC 错误且 stdout 只有协议消息；一次 `applyScene` + `observe` 往返的三个哈希与直接调 API 相同（`created` 也相同）；被拒的批量是 `isError: true` 且哈希不变；`tx` 暂存、加入、提交与回滚（提交后的状态哈希等于直接 `patchScene`）；打开的修订里被拒的批量把它整个回滚并关闭；`gym` 的计划哈希等于直接 `renderAt(60)`；日志回放一致而篡改被查出。`tests/authoring.test.mjs` 多一条钉住专题与示例，`tests/scene_batch.test.mjs` 多一条钉住加入修订。全量门禁 `npm test` 通过：MoonBit 108/108，Node 162/162（十六个文件）。`sheet` 实测（本机当时的浏览器只有 puppeteer 缓存里的 chrome-headless-shell 158，经 `CHROME` 指给启动脚本）：演示服务器与浏览器都不在，`sheet` 用 4.4 秒自己把两者拉起、渲染四个 tick、写出 813 KB 的 PNG 并返回图像块，服务器退出后 9333 与 4173 都已收回。token 实测（文本块 / 结构化内容）：16 个实体的首次应答 1 939 / 758 字节，而完整 `observe()` 是 11 856；改一个实体 165 / 218；无变化的 `observe` 116 / 196；被拒 127 / 361。⑦ **已知边界**。本工作包没有动着色器、通道和渲染路径，所以没有重跑 `compare`；`sheet` 只在软件路径上用 headless shell 验证过，没有在 Chrome for Testing 与真机上跑。工具没有声明 `outputSchema`，服务器从不主动发请求，一个进程只有一个引擎（会话状态在进程里，靠日志回放保证可复现）。写自修复示例时发现：规格表标为整数的参数被传成小数时，引擎按既有约定用 `cfg_int` **静默截断**（`track` 的 `phase: 1.5708` 就是 1 个 tick，没有诊断），这是全局约定而不是某一处的 bug，改不改需要用户定，记为 AGT-10。AGT-2 里还没做的：参考图对比、带自动修复的编辑循环、像素级帧门禁。
- **Agent 行为基准（V2 工作包 1.4，D7 / AGT-8，2026-12-04，协议不变：46 / 47）**。动机见下一版设计文档 §18.3 的 AGT-8 与 V2 路线图 D7：此前从没有量过一个 Agent 用这套 API 能不能把场景建对、要花多少 token 与轮次。① **十二个任务**（`scripts/agent/bench/tasks.mjs`），建模、时间结构、渲染参数、物理规则各三题：地面上的三根柱子、随骨骼转动的蒙皮杆、跟着木箱走的三块牌；椭圆轨道上的球、原地弹跳的球、阻尼弹簧滑块；带阴影的实用灯、调色与雾的环境、金属 / 玻璃 / 陶瓷三种材质；码放整齐的三个箱子、滚动的轮子、沉降的粒子。每个任务只有一段英文自然语言规格（模型拿到的全部，其中反引号是判据找实体用的标签）、按名字组织的闭式检查、参考解，以及每个至少两个“差一点”的反例（共 39 个），各在自己的那条检查上失败。② **判据只读求值后的状态**：`renderPlan().draws[].model` 的世界矩阵、安装清单里的 authored 位姿与网格数据、`plan.bones` 的蒙皮调色板、`plan.lamps` 与 `plan.environment`、`lint()` 与 `checkPhysics()`；时间用闭式解比对（椭圆、三角波、阻尼弹簧 `x(t) = to − (to − from)·e^(−ζωt)(cos ω_d t + ζω/ω_d·sin ω_d t)`，与引擎吻合到 1e-4）；滚轮按约束判：轴水平且垂直于前进方向，辐条绕 `ŷ × v̂` 累计转角等于行程除以半径。碰撞体在任何观察里都读不到，堆叠题改用**扰动**：把箱子连同其上的箱子抬高 0.3，动态碰撞体会被报成 floating，静态的与没有声明的不会，读完再把场景挪回去（只在跑完的运行上做）。死掉的粒子矩阵为零而 `particleCount` 不变，所以“沉降”只数活的粒子。③ **两种工具面**（`bench/surfaces.mjs`）：`mcp` 是六个工具在进程内走 `callTool`，规格靠 `inspect(topic)`，观察是增量；`raw` 是对照面，即批量协议、紧凑观察与专题之前的接口形态——一个通用工具 `call({ method, args })` 逐条调用并返回整份 JSON，系统提示里放整份平铺规格。④ **循环与报告**（`bench.mjs`、`bench/run.mjs`、`bench/model.mjs`、`bench/report.mjs`）：OpenAI 兼容的 chat-completions 端点、函数调用、温度 0、默认最多 24 轮；密钥只从环境变量读（配置文件里写的是变量名，文件可以分享）；`--surface mcp|raw|both`、`--tasks`、`--runs`、`--transcripts`；报告是一份 JSON 与 Markdown 两张表（按模型：每题的通过、pass@1、any@k、轮数中位数、token 均值、耗时与成本；按题：通过数与失败最多的检查）。留在未提交修订里的场景不算交付（检查名 `published`）。⑤ **工具自身的验证**（`tests/bench.test.mjs` 八条，不联网）。一个脚本假模型：它每发起一次工具调用，循环就得先答一次，于是“先建杆、读顶点、再绑皮肤”这类依赖观察的脚本走的是真实循环；它架在测试自己起的本地 HTTP 假端点上，在 `mcp` 与 `raw` 两种面上都跑通。其余几条钉住：适配器的 bearer token、限流重试与坏请求不重试；不调工具、调用不存在的工具、永不停下、留着未提交修订四种结局；报告的计数；命令行本身（`--list`、`--selftest`、坏名字退出 2、对端点跑一次两个面）。自检 `node scripts/agent/bench.mjs --selftest` 把 12 个参考解与 39 个反例各判一遍，51 个全部如预期。实测同一个三柱场景：`mcp` 2 轮 1 次调用，首个请求约 1 000 token（工具清单 2 645 字节）；`raw` 11 轮 10 次调用，首个请求约 7 000 token（平铺规格 25.9 KB）。⑥ **出题时暴露并补上的缺口**。a. 规格表缺 18 个批量可用的命令（`parent`、`delete`、`color`、五个贴图槽、`uvTransform`、`uploadMesh` / `uploadTexture` / `uploadProceduralTexture`、六个 `clear*`），Agent 读参考也学不到它们；现在 63 行，parity 测试钉住“批量接受的每个命令都在表里”，另有一条钉上传的尺寸与 2 MiB 的字节上限。`llms.txt` 从 28 485 字节到 33 958。b. 规则文本缺三件解题必需的事实：旋转的欧拉顺序（`rotation: [x, y, z]` 是 `R = Ry·Rx·Rz`，先 Z、再 X、最后 Y）、椭圆轨道的方向（俯视顺时针，+x 转向 +z）与阻尼弹簧的闭式解；`spawn` 的规则还写明圆柱的半径是 `scale.x = scale.z`、半高是 `scale.y`。c. `skin` 把键按位置参数传时抛出 “Cannot read properties of undefined”，而不是给出可修复的诊断；现在是 −5 加 `AF202 bones is missing`。d. MCP 的 `observe` 多了 `mesh: id`：列出网格的顶点位置（至多 512 个，32 个顶点 555 字节），否则蒙皮在 MCP 工具面上无解——Agent 看不到顶点就没法按高度分权重。e. 自检先抓出了判据自己的错：把 `draw.model` 的列长当成完整尺寸（它是缩放值，内置形状的完整尺寸是两倍），以及四处参考解写错的地方（骨骼的局部位置、地台的高度、弹跳的闭式解、循环接缝处的滚轮转角）。⑦ **与路线图文字的两处不同**：像素类判据第一版没有做——它要浏览器与 SwiftShader，每轮几分钟且带环境噪声，放进 Agent 循环里不现实；先做闭式判据，像素门禁仍在 AGT-2 的余项里。基线表（至少 4 个模型 × 12 个任务）需要模型端点与密钥，本地按需跑，不在这次提交里。⑧ **仍然读不到的东西**（记入 AGT-2）：子实体与隐藏实体求值后的世界位姿不在任何观察里——隐藏的骨骼不在 `plan.draws`，判据只能拿 `sampleTracks` 沿父链自己算；碰撞体是否声明、是否静态；`observe().entities[].model` 与 `normalMatrix` 一直是空数组。

- **受控 RSI 第一刀（V2 工作包 2.2，D8 / AGT-9，2026-12-05，协议不变：46 / 47）**。动机见下一版设计文档 §18.3 的 AGT-9 与 V2 路线图 D8：此前“静态 RSI”只是页面里的一个按钮——目标值与权重写死在页面代码里，九种变异按固定顺序各试一次，Objective Spec 不能传入，没有预算，不在引擎里，没有测试。现在它是引擎运行时里的机制 `engine.rsi(spec)`（`packages/runtime/rsi.mbt`），页面、脚本与 MCP 工具跑的是同一个循环。① **Objective Spec 一次给定、运行中不可改**（§11.3）：`{ target, tick?, seed?, metrics, hard?, mutations, rounds?, budget?, acceptance? }`。指标七种：`distance`（`from` / `to` 是 target、camera、cameraTarget、light 或字面量 `[x, y, z]`，加 `offset`）、`field`（实体的 scaleAverage、scaleX–Z、rotationX–Z、metallic、roughness、emissive、pattern、patternScale、clearcoat、opacity、transmission，或环境的 exposure、ambientIntensity，到某个值；角度走短弧）、`picking`（`columns × rows` 探针格：未命中计 `miss`、命中别的计 `offTarget`、中间探针不在目标上计 `centre`）、`lint`（错误发现数与视锥外实体数）、`coverage`（低于 `min` 的差）、`physics`（发现数）、`clearance`（与其他实体的间隙低于 `min` 的差之和）；每项带整数 `weight`（默认 1，可为 0 或负）与 `goal`。一项指标的值是它离目标的距离，计 `round(value × 1000)`，总分 `100 000 − Σ weight × term`，比较全是整数。硬约束四种：`lint`、`inView`、`physics`、`targetHit`——破坏者无论分多高都被拒，而保持硬约束的候选胜过破坏它的现任。② **候选一律在暂存修订上求值**（§11.6）：基线在一次性修订上读出后回滚；每个候选 `beginRevision` → 施加一个变异 → 求值 → 接受则 `commitRevision`（成为新修订），否则 `rollbackRevision`。被拒的候选不触碰已发布世界：`stateHashHex`、计划哈希、序列号、tick 与拾取选中全部不变。拾取探针会改写候选的选中项，wasm 为此新增一个标量导出 `note_query(id)`（候选暂存时写候选，否则写已发布世界；选中项不在状态哈希里），每次求值后把它还原，运行结束后把已发布世界的选中项与 tick 也还原。③ **受控的候选来源**（§11.4）：声明式变异算子 `cameraFocus`、`move`、`scale`、`rotate`、`material`、`light`、`environment`（各按 `rate` 向目标走一步；材质与环境算子带上实体已有的全部参数，不会把其余参数复位），确定性参数搜索 `sweep`（`from..to` 的 `steps` 个格点各一个候选），带种子的 `jitter`（偏移由 `seed` 与候选在时间表里的位置经哈希得出，幅度不超过 `amount`），以及显式提议 `set { ops }`（一批场景命令，经与 `patchScene` 相同的校验）。时间表按顺序试，`rounds` 遍。④ **接受策略与预算写在 Spec 里**（§11.6–11.7）：`score`（严格更优，容差 `tolerance`）或 `pareto`（在此之上任一项不比现任差过 `slack`）；`threshold` 是到达即停的分数；预算是候选数（默认 16，上限 512）与墙钟 `ms`（默认 0 即不限——墙钟让停点依赖机器，候选预算才可复现）。停止原因 `stopped`：`goal`（每项都在 `goal` 内）、`threshold`、`budget`、`time`、`done`。⑤ **只读结构，不读像素**：求值读 authored 实体（`observeActive`）、求值后的计划（相机、光、环境）、拾取、`lint_scene` 与物理报告，只算指标或硬约束要用到的部分，所以无头、无渲染器也能跑，Node、页面、MCP 三处一致。像素指标是第二步，§20.2 的 pixel-readback 预算基准仍开。⑥ **无头入口**：`engine.rsi`；`node scripts/agent/agent.mjs rsi scene.mjs --spec spec.json [--target N] [--tick N] [--json]`；MCP 第七个工具 `rsi({ spec })`（`tools/list` 从 2 645 字节到 3 117 字节，约 780 token，预算 1 200），带 `--log` 的会话里它随 `--replay` 重跑；页面的“静态 RSI”按钮改调同一机制的一份固定 Spec（取景、归一化材质、对光、曝光与环境光、中心探针在目标上），页面自己的评分与九种变异代码删除。修订已打开时运行被拒（`-7`），在 `transact` 里也一样，这时拒绝的理由交给事务去引用。⑦ **证据**：`tests/rsi.test.mjs` 十三项——同 Spec 同种子在两个新引擎上历史逐字节相同、`best` 相同，换种子则不同（D8）；被拒候选之后状态哈希、计划哈希、序列号、tick（含 `tick: 60` 的运行）与选中项全部不变（D8）；预算 3 个即停、默认 16 个即停、时间预算在两个候选之间停（D8）；已知场景（偏离相机目标的小球）两个候选内到达阈值 98 500（D8）；硬约束拒掉得分更高的候选、修复硬约束的候选以更低分被接受；`pareto` 拒掉拿一项换另一项的候选、`slack` 放行；十个算子逐一核对效果（短弧旋转、材质其余参数保持、环境其余键保持、`sweep` 逐步、`jitter` 确定且有界）；七种指标的读数；错误 Spec 的十七种拒绝各自点名参数（含 −2 / −3 / −4 / −5、打开的修订 −7、事务内 −7）；无头 CLI。`tests/mcp.test.mjs` 十项（七个工具、`rsi` 工具与直接调用同哈希、会话回放含 `rsi`）。页面按钮在无头浏览器（SwiftShader）里实测：`studio` 场景 17 个实体，44 个候选、31 个接受、5 轮到 `goal`，91 635 → 99 447 分，再点一次 0 个候选即停。`npm test`：MoonBit 108/108，Node 185/185（十八个文件）。不触及着色器与通道，`compare` 未重跑。⑧ **已知边界**：每个候选只是一个变异，硬约束需要单个变异能修复——两个变异合起来才能满足的约束会让运行停在原地（写成指标即可）；位置读的是 authored 值，轨道驱动的实体不按求值后的位姿评分；间隙用包围球估计，大地板会与一切“相交”；候选的 `planHash` 是暂存候选的身份（计划哈希含暂存标志与序列号），`baseline` 与 `best` 报的是已发布计划的哈希，可直接与 `renderPlan().hashHex` 对比；权重的粒度是千分之一的整数倍。

- **软阴影路径降本（V2 工作包 1.6，C4 / REN-1，2026-12-05，协议不变：46 / 47）**。动机是上面“泛通用化批次”那条记下的开销：参考场景 `shadowSoftness` 0.8 下 WebGL2 约 +47%、WebGPU 约 +20%，而三项新增（纹素吸附、`tapAllowance`、受光面梯度项）各占多少没有分开量。① **先立尺子**：`node scripts/check/gpu.mjs cost [--soft 0,0.8] [--frames N] [--limit webgl2=3.9,webgpu=5.3]`——参考场景、离屏渲染器、固定计划，每个软度在两个后端上报整帧（N 帧的中位数与最快一帧）和逐通道，超限退出 1。两把尺子的坑：WebGL2 的 `finish()` 只是等一帧回调，被 vsync 锁在 16.7 ms，要读一个像素才等到 GPU 完成；这台机器的核显与桌面共用，用户开着别的应用时中位数会从 3.7 涨到 10 ms，同一构建的软阴影差值在 7.7～9.6 ms 之间抖，所以尺子同时报最快一帧，比较两个构建时要在同一页面里交替帧。WebGL2 直通路径原先没有主通道的计时标记，补了 `opaque`。② **四个对照变体分开量**（真机，安静时段，整帧中位数；硬阴影 3.7 / 3.4 ms，WebGL2 / WebGPU）：全去掉（即返工前 `2d60358` 的着色器）4.1 / 4.8 ms；只留吸附 4.5 / **6.8**；只留 `tapAllowance` 4.5 / 5.1；只留梯度项 4.2 / 5.0；当时的工作树（三者都有）6.1 / 6.6。结论：WebGPU 上几乎是纹素吸附一项造成的；WebGL2 上单项各 +0.1～0.4，合起来 +2.0，是超可加的。③ **候选与取舍**（同一把尺子，300 帧）：三角函数 + 融合取数 4.7 / 5.5；常量表 + 旧吸附 4.4 / 5.5；常量表 + 融合取数 **4.6 / 4.8**（WebGPU 主通道 2.0 ms，原 3.1）；「先把比较阈值算完再取数」4.6 / 5.5——取数要尽早发出，等它回来的时候再算其余的，把阈值放在取数前面反而慢 0.5 ms。两条教训：负载下常量表显得更慢是争用造成的假象，安静时它省掉滤波循环里每个采样点的一对正弦余弦与一次开方；SwiftShader 把常量表当作逐次访问的内存，在那里它更慢，软件环境的帧时间不能当硬件指令数的代理。④ **改了什么**（两份着色器各一份）：采样点改在纹素空间里算——`texel = projected.xy × 1024` 每像素算一次，每个采样点 `index = floor(clamp(texel + offset, 0, 1023.9999))`，直接按索引取数（GLSL `texelFetch`，WGSL `textureLoad`，后者把行号翻成 `1023 − y`），不再经过「吸附到纹素中心再采样」那一串；Vogel 盘的 16 个点写成常量表 `(r cos a, r sin a, r, r²)`；`tapAllowance` 里对 `facing` 的除法与和半径的三个乘积每像素算一次；滤波循环的采样点用与阻塞搜索相同的旋转得到，不再每点算一对 `cos(a + angle)`。数学不变：同一个纹素、同一个比较式，只有浮点结合顺序不同。⑤ **证据**：`wgsl` 4 / 4；SwiftShader `compare` 十二章全部 match、`physics` 58 × 2 全部 pass（`penumbra` 1.423 对 1.585，`grazingSun` 15 / 15），GL error 0、WebGPU 错误 0；真机同样 12 / 12 与 58 × 2。与提交前的构建同一帧逐像素比（WebGL2，SwiftShader）：十章各 1～531 个像素不同（不超过 0.042%），最大通道差 1～11 级，没有超过 16 级的，`solar` 与 `blackhole` 没有差别——取整边界上的个别采样跳到了相邻纹素。摘要记在下一版设计文档附录 A 的末行。真机帧时间（参考场景，768×480，300 帧中位数，两轮一致）：硬阴影 3.6 / 3.4 ms 不变；软阴影 0.8 下 WebGL2 **5.9 → 4.6～4.7 ms**（软阴影的开销 +2.4 → +1.0 ms），WebGPU **5.9 → 4.8 ms**（+2.5 → +1.4），WebGPU 主通道 3.1 → 2.0 ms。路线图的门禁「WebGPU ≤ 5.3」达到，「WebGL2 ≤ 3.9」没有：返工前的着色器在同一把尺子下是 3.9 / 4.5，剩下的 +0.7 / +0.3 ms 是低角度修复本身的逐采样开销（纹素对齐、随斜率与半径增长的容差、梯度项），`grazingSun` 判据依赖它，不靠删功能去换。`tests/lighting.test.mjs` 读两份着色器源码，钉住两份常量表逐值相同、都是 Vogel 螺旋、每片着色器只有一个对 `facing` 的除法、两处按索引取数。⑥ **`grad` 常数的推导（REN-2 的第一项）**：受光面在采样点处的深度梯度——沿光的空间右轴在受光面上走 δ，深度变化 δ·(n·r̂)/(n·l)；一个 uv 单位是 24 个世界单位，深度 0–1 对应 39.9，所以梯度是 (24/39.9)·(n·r̂, n·û)/facing = 0.6015·(…)/facing。着色器取的是视图投影矩阵的行，而正交投影把行缩放了 1/12，所以按这份代码写应是 **288/39.9 = 7.218**；现有的 1.203008 = 48/39.9 是它的 **1/6**。`tapAllowance` 的斜率项 `r × slopeBias`（`slopeBias = tanθ × 1.2 × 0.0234/39.9`）正是同一梯度的各向同性形式，系数 1.2：两项职责重叠，把常数改对就得同时削掉容差里的斜率项，否则斜坡上重复补偿。实测「去掉梯度项」会改变每章 1%～11% 的像素（最大 41～79 级），不是可以顺手删的项。所以本包保留现状，把它写成待决的模型选择：全强度梯度加只剩余量的容差，或者不要梯度项。⑦ **仍未做**：REN-2 的其余三项（`shadowSoftness` 的语义、主光的太阳锚点、单一搜索半径与接触偏置）与 REN-3（补光阴影接软阴影、投射体排除）——它们改的是每一章的观感，或者需要新的字段，不在“降本”里顺手做。

- **资源释放（V2 工作包 1.7，A4 / MOD-5 / G5，2026-12-05，协议不变：46 / 47）**。v0.1 的两个存储只增不删：十二章共用一个资源库，一个页面会话里攒到 66 / 128 个网格、34 / 64 张贴图、6.2 / 8 MiB，再加演示就得抬上限；两个渲染器的 GPU 资源表也按 id 只增不删。现在有了显式的释放路径。① **语义**：`engine.releaseMesh(id)` / `engine.releaseTexture(id)` 返回 `{ code, diagnostics }`。仍被实体引用的资源拒绝释放：`-7`，诊断 `AF302` 点名那个实体（`mesh 3 is still used by entity 7: delete that entity, or point it at another mesh, first`）；id 里什么都没有是 `-4`，不是数字是 `-5`。释放不动任何实体，所以状态哈希、安装哈希、计划哈希都不变。引用检查是把活着的实体扫一遍（修订内扫的是候选世界），不是引用计数——实体上限 64，够用。两个方法都在批量协议的白名单里，回滚时与其它 op 一起撤销。② **槽位复用（默认决定，可改）**：释放把槽位置空，贴图同时回扣字节预算；下一次上传或构建取**最低的空闲 id**，所以一段命令序列在相同的历史之后总得到相同的 id 与哈希，一个 id 的含义是「最后放进去的那个资源」。`engine.meshCount()` / `textureCount()` 从「发过的最大 id」改成「在用数」；满仓的判定是「没有空闲槽位」，发满 128 个之后释放一个仍能上传。内核里的 `count` 仍是高水位，回滚的截断靠它。③ **修订**：修订开始时记下当时的空洞位图；回滚时先清掉修订填进旧空洞的记录，截掉修订新加的，恢复修订内释放的记录（按释放前的样子），最后覆盖修订内烘焙、上色、绑骨过的记录——既改又释放的网格回到修订开始前的样子。桥接层不再「弹出新增、再从 wasm 重新导出属性」，而是整体恢复宿主列表的快照（记录都是不可变的值，复制数组就够），资源记录按 id 有序存放，清单与历史无关；`uploadProceduralTexture` 与 `paint` 的规格缓存在释放时清掉指向该 id 的条目，否则同一规格会把「现在占据这个 id 的另一张贴图」当作自己的结果交出去。④ **两个渲染器**：GPU 资源只跟随安装清单，而清单只列被实体引用的资源。每次同步前先清扫，清单里没有的 id 删掉它的 GPU 记录（WebGL2 删 VAO 与两个缓冲或贴图；WebGPU 销毁缓冲或贴图并把 `sampler_version` 加一，缓存的绑定组随之重建）。WebGL2 的实例 VAO 指向网格的缓冲，而实体删掉又建回来时 `installHash|group.key` 会原样重现，所以清扫或重建任何网格记录时把实例 VAO 缓存整个清空。摘要变化时只有**索引数组还是同一个对象**（`updateMesh` 保留它）才就地重写顶点缓冲，否则销毁重建：id 复用之后另一副网格的顶点数与索引数可以恰好相同而索引表不同，就地只写顶点会把新顶点配上旧索引。替换贴图时销毁旧贴图。销毁是立即调用的，与既有的「数量不符时销毁旧缓冲」同一条路；`retired_buffers` 只是把销毁推迟到提交之后，并不等 GPU 完成，对这里没有额外的保护。⑤ **证据**：`tests/release.test.mjs` 八项——最低空闲 id 与历史无关、引用检查不改动任何东西、修订回滚（释放的回来、填洞的清掉、烘焙过的回到烘焙前、提交保留、失败的事务撤销）、复用的 id 对 `updateMesh` 与清单是一个新网格、贴图的字节回扣、规格缓存、满仓、批量协议；奇偶校验把两个 id 的上下界对着内核探过。GPU 判据 `releaseReuse`（`physics`，两个后端）：两张纸片顶点数与索引数相同而索引表不同——左边那张绕对角线 1–2 扇形三角化，右边那张绕 0–2——释放左边、把右边传进同一个 id 之后，左半读 `[6, 9, 15]`（背景），只有新索引表才盖住的楔形读 `[235, 235, 235]`（之前是背景）；红色自发光贴图释放、蓝色传进同一个 id 之后中心读 `[0, 0, 235]`（之前 `[235, 0, 0]`）；仍被引用时两个后端都是 `-7`。`wgsl` 4 / 4；SwiftShader 与真机的 `compare` 十二章 match，24 个摘要与 1.6 逐位相同；`physics` 59 × 2 在两个环境全过，GL error 0、WebGPU 错误 0；真机参考场景（`gpu.mjs cost`，300 帧中位数）硬阴影 3.6 / 3.3 ms、软阴影 0.8 下 4.3 / 4.6 ms，与 1.6 的 3.6 / 3.4、4.6 / 4.8 相比没有退化。`npm test`：MoonBit 111 / 111，Node 194 / 194（十九个文件）。⑥ **没有变的**：`reset` 仍不清空存储（场景重建靠它保持 id 与哈希），页面演示也没有调用释放——十二章共用一个资源库的 66 / 128、34 / 64 就是现状，要降下来得让页面在换章时释放，那是页面层的事；同一场景在不同的资源历史之后重放仍会得到不同的 id 与哈希，除非先把旧资源释放干净。

- **规范化回执摘要（V2 工作包 1.8，D5 / AGT-4，2026-12-05，协议不变：46 / 47）**。动机见下一版设计文档 §18.3 的 AGT-4 与哈希规范 §4：引擎对外的三个哈希是 64 位乘法摘要，是变更检测与缓存键，不是承诺；一份交付要能被第三方复核，需要规范化的密码学摘要。① **算法与实现**：SHA-256（FIPS 180-4）用 MoonBit 实现在内核里（`packages/core/fixed/sha256.mbt`：流式，一次一字、一字或一个 binary64），没有走 `crypto.subtle`——目标 WebView 未必是安全上下文，无头测试与 MCP 也没有它。四个测试块以 FIPS 的三个标准向量和 55 / 56 / 57 / 63 / 64 / 65 / 119 / 120 字节的分块边界钉住，另有一段字节与字混合的流。② **三份摘要**（`engine.canonicalDigest()`，`packages/runtime/canonical.mbt`）。`worldSha256` 是权威世界的版本化字流（`World::canonical_words`，`packages/core/canonical.mbt`）：魔数、规范化版本 1、协议，然后标量、实体、轨道、发射器、碰撞体、补光、散点场、时空结构八段，每段一个标签，每个字段不论默认与否都在流里，`label`、拾取与一切按 tick 求值出来的东西不在。`installSha256` 是安装区的字节加每个被引用的网格与贴图的内容字节（顶点、索引、烘焙、顶点色、骨骼、蒙皮、像素）：资源内容直接进摘要，不经过 64 位内容哈希，因为后者不是密码学的。`planSha256` 是当前 tick 的计划区字节。三段各有流标签，不会互相冒充。导出 `canonical_digest` 自己先 `emit_install()` 再 `render()`，三份属于同一份状态；修订内描述的是候选（`staged: true`）。计划在一次调用里渲染不出来时（碰撞粒子的场景，`-8`）`code` 带回它、plan 摘要只覆盖头部、诊断是 `AF206`，批量的 `diagnostics` 并入这条而 `code` 仍为 0——ops 已被接受。消息是小端 32 位字的序列，同一份状态在任何平台上是同一串字节；字节布局与各段的定义在哈希规范 §5。③ **入口**：`engine.canonicalDigest()`；`applyScene` / `patchScene` 的 `canonical: true`（`batch.canonical`，不要求时是 `null`）；页面 `deliverPng()` 的回执多一个 `canonical`；MCP `applyScene` 的 `canonical: true`（结构化结果、文本一行 `canonical sha256: world … install … plan …`，`--log` 记下它，`--replay` 比对它，伪造的摘要会让回放失败）。`canonicalDigest` 在规格表里（`llms.txt` 与 `SKILL.md` 同步），不进批量白名单：批量要回执用 `canonical: true`。`tools/list` 3 203 字节（约 801 token），预算 1 200 不变。④ **按需计算**：不挂在每次 `commit` 上。一次调用 = 一次计划求值 + 一遍已安装的字节（Node 实测）：小场景 3–7 ms，主要是那次 `render`；每 MiB 被引用的贴图字节约 50 ms（8 MiB 约 0.40 s）；二十个 8192 顶点的网格约 0.6 s。试过把旋转变换内联、给对齐的字加一条快速通道，都没有可测的收益，所以没有加。⑤ **证据**：`tests/canonical.test.mjs` 十项——确定性（同一引擎重读、两个引擎、`reset` 之后重建）；敏感性对照 163 对，只差一个命令的两个世界 world 摘要必然不同、状态哈希与它同变：实体表 27 对（含被拒绝的命令与 `label` 两个阴性对照）、世界标量与环境参数 27 对、轨道（四种轨道的每个字段）与发射器、碰撞体、补光、散点场（发射器源与噪声源）、时空结构与天体物质 103 对、资源内容 6 对（`updateMesh`、顶点色、烘焙、骨骼、贴图字节与过滤方式只动 install 摘要；未被引用的资源什么都不动）；计划摘要跟 tick 与画幅走；修订与回滚；批量的回执；成本上界；渲染不出计划的回执（碰撞粒子场景在 tick 3700 上改动物理授权：批量 `code` 0、回执 `code` −8、`AF206` 并入诊断，分块预热之后计划摘要回来而 world 摘要不变）。`tests/mcp.test.mjs` 的往返与回放两项各加了回执的部分，内核两项（`packages/core/canonical_tests.mbt`）。页面回执在三个环境里读到相同的三份摘要（默认场景，tick 0，17 个实体，`sequence` 47）：world `85eddc1e3858a0a3…`、install `cb4626e0b7ce8667…`、plan `85fcaa4558550a56…`，SwiftShader 的 WebGL2、真机的 WebGL2 与 WebGPU 一致，交付前后逐位相同，一次约 1.5 ms。`wgsl` 4 / 4；两个环境的 `compare` 十二章 match，24 个摘要与 1.7 逐位相同；`physics` 59 × 2 在两个环境全过，GL error 0、WebGPU 错误 0（没有动通道与着色器，重跑是为了让证据属于当前这份构建）。`npm test`：MoonBit 117 / 117，Node 204 / 204（二十个文件）。⑥ **核对时发现的三件事**：(a) 64 位 `stateHash` 不覆盖相机焦距，而哈希规范 §3 写着已覆盖。`tests/state.test.mjs` 的一项测试明确钉住了「焦距进计划哈希、不进状态哈希」，所以保留既有语义、改正文档；要不要覆盖列为路线图 §7.6 的待定项——引擎里没有缓存靠状态哈希区分焦距，而改的话每一个用了非默认焦距的既有场景都换掉状态哈希。(b) 回执摘要不做「非默认才混入」：`hazeDistance` 在雾关着时动 world 摘要（计划区带着每一个环境参数，所以 plan 摘要也动），状态哈希与 64 位计划哈希都不动；焦距动 world 摘要与两份计划摘要，状态哈希不动。这是有意的——回执描述的是写了什么，不是变了什么——测试钉住了这两例。(c) 原始 `uploadMesh` / `uploadTexture` 每次调用都新建资源，含原始上传的命令序列只有在资源 id 相同时重放才得到相同的摘要；`buildMesh` 与 `uploadProceduralTexture` 按规格去重，是幂等的。⑦ **没有做的**：BLAKE3（SHA-256 够用，标准向量也最现成）；把回执挂到每次提交上（成本见 ④）。

- **轨道上限（V2 工作包 2.1 第一步，ANI-4 的前提，2026-12-05，协议不变：46 / 47）**。动机见下一版设计文档 §18.3 的 ANI-4 与 V2 路线图 E1：引擎的骨骼蒙皮已经落地却没有场景在用，鹈鹕的骨架仍是页面层逐 tick 重算后 `updateMesh`；把它搬到骨架上要先量轨道够不够。① **量**：鹈鹕一章 42 / 64 个实体、35 条活轨道而 id 用到 54；搬到骨架上约 16–17 根骨骼、约 22 条轨道，64 以上只剩 10 个 id。键不是瓶颈：踏频 45 tick、身体起伏 22.5 tick 的快周期分量走相对循环轨道只要 23–46 个键。② **改动**：`MAX_TRACKS` 64 → 128，`MAX_TRACK_KEYS` 64 → 1024；空轨道共享一个空数组（`track_no_keys`），设置时按实际键数分配，`World::copy` 与 `World::new` 不再为键分配；键查找由线性扫描改成二分（键的 tick 严格递增，结果逐位相同）；`MAX_COMMAND_BYTES` 4 096 → 16 512（一条 253 个键以上的轨道命令此前会被判成 `ERR_MALFORMED`，是测试抓到的）；`abi.mbt` 的断言钉住「33 + 16 × 键上限 ≤ 命令上限」与「TIME 区不越过 SCATTER」。③ **实测**（Node，碰撞粒子场景每步）：无轨道 11.6 → 12.2 µs（轨道表从 64 槽复制成 128 槽），60 条轨道 34.0 → 30.5 µs（不再按上限分配键数组），键数 12 → 64 每条每步只多 0.02 µs。④ **证据**：内核新增一项（1024 个键逐段求值对线性公式、上限之外的 id 与键数被拒、空轨道与设置后的轨道各占多少）；`tests/time.test.mjs` 新增一项（第 128 条轨道、每 tick 一个键走满 1024 个、129 与 1025 个键被拒）；奇偶校验把 id 的两端对着内核探过。`npm test`：MoonBit 118 / 118，Node 205 / 205（二十个文件）。不动通道与着色器：SwiftShader 上 `wgsl` 4 / 4、`compare` 十二章 match 且 24 个摘要与 1.8 逐位相同、`physics` 59 × 2 全过，GL error 0；真机这一步没有重跑。⑤ **默认决定**（路线图 §7.6，可改）：抬上限而不是新增一种逐 tick 姿态的轨道。

- **鹈鹕搬到骨架上（V2 工作包 2.1 第二步，E1 / ANI-4，2026-12-05，协议不变：46 / 47）**。动机见上一条与下一版设计文档 §18.3 的 ANI-4：引擎的骨骼蒙皮自 v0.1 起落地并通过判据，却没有场景在用，鹈鹕的骨架是页面层逐 tick 重算再 `updateMesh`。① **做法**：页面只写一次网格（tick 0 的绑定姿态，5551 顶点、27 348 个索引），`engine.skin` 绑到 21 根隐藏的骨骼实体上（`demo/src/scene_11_pelican_rig.mbt`）；每根骨是父子链上的一个实体，姿态是时间结构——每条通道一条循环轨道、每拍一个键（721 个），键就是闭式姿态在该拍的值，所以引擎在整数拍上复现闭式姿态、页面层不再参与，seek 只是另一个 tick。骨是实体：这一章原有 42 个，加 21 根是 63 / 64；轨道 35 + 35 = 70 / 128。② **骨怎么分**：预算只有 64 个实体，每个部件取保住它的观感所需的最少骨数——身体、头、下颌、尾各 1；颈 3（第 5、10、13 环）；上眼睑每眼 1；腿每条 3（大腿、小腿、脚）；围巾飘带每条 3。③ **逐顶点对照抓出的五处，都不是蒙皮机制的问题，是闭式生成器的写法与刚性骨的差别**：(a) 头的网格绕「当拍的头心」写而头心自己在呼吸（y ±0.008、瞥视时 z、鸣叫时 +0.02），刚性的骨要站在「绑定时的头心被带到的地方」；(b) 口腔底面的中列在生成器里不随下颌转；(c) 脚相对踝的偏移在世界轴上是常量，挂在小腿下面会被小腿的转动带走，所以脚骨挂在鸟本身、位置轨道直接跟踝；(d) 下颌骨带缩放 `(1, pouch, 1)` 绕喙根撑起喉囊的鼓胀，袋体后端因此不随呼吸鼓胀；(e) **眼睑**：原来的上眼睑是一条「越闭越宽」的带，每个顶点沿自己的经线走，等价于绕一根随方位角转的轴转动；绕不同轴的转动做线性混合会向球心塌陷（两根轴相隔 60°、扫 2 弧度时塌近一半），加骨也救不回来。把眨眼峰值那一拍的顶点换算回眼球上的极坐标一看：带塌在一条经线上，盖过极点的那条带的内缘在离眼角 30° 的两个站位离极点还有 39°，「闭眼」时眼球两侧各露一块洞。改成经典做法：上眼睑是一个刚性球壳，绕眼角到眼角的线转动，每眼 1 根骨、逐顶点精确。**造型的变化**（路线图 §7.6，可改）：睁开时的上缘不再是手画的杏仁，而是下眼睑的缘转上来的同一条曲线（中点不变，离眼角 24° / 39° 处离眼轴近约 0.2 弧度，眼睛更圆一点）；闭合时壳从下眼睑的缘一直盖到眉下，深色的边缘贴在下眼睑缘的外侧 1.5 mm 处，闭眼缝仍是下眼睑的缘；眨眼途中眼缝是整体转动的杏仁，而不是先变平再翻过去。**壳自己先错了一版**：第一版的每一列沿下眼睑的经线向外伸 2.3 弧度，睁开时 118° 的转动把整片带到眼前，睁着的眼睛被盖住；保真测试没有发现它——生成器与骨架对同一条错误的带完全一致，对闭式姿态的测试看不见闭式姿态自己的错——是在真机放大的帧上看出来的（tick 90，眼睛睁开）。修正后每一列从下眼睑缘上的一点出发，沿转动的圆弧越过眼眶伸到眉下（`PEL_EYE_REACH` 2.31 弧度，7 行按平方间隔），睁眼时它就是从上缘退到眉下的那片皮。教训：先看放大的帧，再跑门禁；门禁跑在一个后来又改了的构建上，就得全部重来。**缘上的深色线也从来没有真出现过**：`pel_skin_ramp_uv(LID, 1)` 的采样点落在眼睑色与缘色两行的交界上，双线性过滤读成各一半，承载它的第一条带在场景相机下只有 0.6–1.5 px，被采样平均掉——闭眼峰值的帧上，圆顶的下缘只比眼睑暗 35 级。从相机向缘上每个顶点投射光线，前面什么都没有；把壳的各行投影到截帧上逐像素读亮度才看出来（保真测试与「深色缘压在下眼睑缘上」这句描述都不能代替在帧上读一个数）。改成缘那一行读缘色自身一行的中间（`pel_lid_row_uv`：整份、一半、眼睑色，上眼睑壳与下眼睑共用），缝的亮度 130 对眼睑的 190–200，睁开时下眼睑的缘同理有了一条细线。④ **保真度**（对 `pel_bird_debug(tick)`，每 15 拍加四次眨眼的每一拍共 130 拍，逐顶点，世界单位）：躯干、头、冠、喙、双眼 0.000（含眨眼峰值）；翅 ≤ 0.005（指头的颤动去掉了）；颈可见的 0–13 环 ≤ 0.013，藏进头里的第 14–15 环 ≤ 0.072（样条末端的朝向转得比头少）；尾 ≤ 0.025（九根羽一根骨，外侧羽尖）；喉囊 ≤ 0.044（鸣叫峰值）；围巾 ≤ 0.114（只有尾尖两节，是行波的相位，骨所在的三个站位精确）；腿逐顶点 ≤ 0.031 而按曲面 ≤ 0.014（膝球在生成器里是轴对齐的，顶点在球面上滑）。`tests/time.test.mjs` 新增一项按部件钉住这些上界，另钉「刚体件 < 1e-4」与「同一拍的调色板与之前到过哪些拍无关」。⑤ **被它牵出的引擎开销**：搬上去之后 `renderAt` 在 Node 里从每拍 0.50 ms 涨到 2.4 ms。拆开：调色板 0.19 ms、21 个实体 0.14 ms，而 35 条每拍一个键的轨道占 1.1 ms——不是求值（二分查找），是快照哈希：`snapshot_hash → state_hash → temporal_hash` 每拍把所有轨道的键重新哈希一遍，约 0.04 µs 一个键。键设置后不再改，所以 `World` 记住上一次读过的轨道哈希，设置、清除、`reset` 时作废，`World::copy` 带走它；哈希的值一个都没变（两个环境其余 22 个摘要逐位相同）。内核新增一项钉住它跟着每一种改法走（设置、换键、换 id、清除、复制、重置）。之后 `renderAt` 0.80 ms（最终构建，机器安静时）。⑥ **证据**：`npm test`：MoonBit 119 / 119，Node 206 / 206（二十个文件）。`wgsl` 4 / 4（两个环境）；`compare` 十二章在两个环境 match，只有鹈鹕的两个摘要变了（SwiftShader `f2007133fec53163 / add6a5cf42a148b1` → `39bb100de93b6a99 / 5920cb99ef5c7737`，真机 `da7bf1f4e8c25ab2 / fdd57272179d1c86` → `2d0eaac9f3cbdee1 / 233d71b04856aea6`），其余 22 个与之前逐位相同；`physics` 59 × 2 在两个环境全过，`skinTurn` / `skinShadow` 的读数与 1.8 逐字相同。⑦ **帧时间**：`gpu.mjs cost` 加了 `--scene <id>`（某一章在它的 compareTick 上，两个后端各一帧，外加页面自己在一拍上花的时间）。真机（768×480，final 档，tick 180，42 个 draw，40 帧取中位数；最终构建跑两遍，此前的构建上另有四遍）：页面每拍 7.70 → 3.00 / 3.00 ms（另四遍 2.90–3.70；最快 6.00 → 1.70 / 1.90）；一帧 WebGL2 34.4 → 35.0 / 34.3 ms（另四遍 34.3–35.6）、WebGPU 19.2 → 19.8 / 18.3 ms（另四遍 18.8–19.7），没有变——顶点着色器里的四骨蒙皮与原来每拍重传网格相抵，而这一章的帧时间本来由体积通道决定（WebGL2 的 volumes 10.7–11.6 ms，WebGPU 的 opaque 约 11 ms），归 2.5。SwiftShader（同一把尺子；最终构建一遍，此前的构建上一遍）：页面每拍 18.3 → 2.8 ms（先前 3.0；最快 8.1 → 1.9，先前 1.6；修轨道哈希之前的构建是 4.5 ms）；一帧 WebGL2 1139 → 1067 ms（先前 1084）、WebGPU 1384 → 1355 ms（先前 1364），在软件实现的噪声之内（这一章在 SwiftShader 上一秒多一帧）。Node：`renderAt` 0.50 → 0.80 ms，而页面层省掉的是每拍约 8.5 ms（写鸟 4.9 + `updateMesh` 3.6）；整章的搭建时间在机器抖动之内（1.0–1.6 s）没有变。⑧ **留下的**：实体预算——一个蒙皮角色要 21 个实体，这一章 63 / 64，再加一个角色、或者给围巾尾尖与尾羽各补一根骨，都得先做 A3（SCL-1）；下颌骨带非均匀缩放而法线取混合矩阵的 3 × 3 部分，鸣叫峰值处 45° 的法线偏约 8°；「把闭式姿态烘成逐拍轨道」的这一层仍是第 11 章的页面代码，沉淀为机制是 2.3；对偶四元数、法线逆转置、拾取按求值姿态没有做（ANI-5）。

- **骨架成为公共库（V2 工作包 2.3 第一步，E5 / MOD-3 的一部分，2026-12-05，协议不变：46 / 47）**。① **做法**：`demo/src/rig_common.mbt`，不认识任何场景。`RigBone` 是一根骨在某拍的世界位置、旋转与缩放；`rig_bind` 把一张骨表交给引擎——隐藏的实体按父子链 spawn、每条通道一条每拍一个键的循环轨道、`skin`；`RigSkin` 是四槽权重的填写器（`one` / `share` / `run`）；`rig_two_bone` 是两连杆肢体的关节（余弦定理：关节落在伸手方向与极点张成的平面内、朝极点一侧；够不着时伸直，近得折不到时折到极限，两种情况都如实报告够没够着）；`rig_euler` 与 `rig_rot_*` 是页面层的旋转与它交给引擎的欧拉角。场景只说自己知道的：每根骨在某拍站在哪（闭式姿态）、谁是谁的父、哪些顶点跟哪根骨。鹈鹕的 `scene_11_pelican_rig.mbt` 只剩骨表、`pel_rig_world` 与权重规则；向量绕轴转动与 `atan2` / `asin` 归入已有的公共文件（`s_rot_about_axis`、`s_atan2`、`s_asin`）。② **决定**（路线图 §7.6，可改）：骨架搭建、姿态烘焙与 IK 都放页面层的共用库，不新增引擎的轨道种类。引擎已经把最低一层的机制摆在授权者面前——实体、父子、轨道、`skin`，通过 `applyScene` 与 MCP 都够得着——「把闭式姿态烘成逐拍轨道」是写角色的人的便利；一个 `ik` 轨道种类要读另一个实体**求值后**的位姿，牵涉内核的求值次序、桥接、规格表与 MCP，等有场景要在运行中改目标（比如让 RSI 挪动脚踏）时再做。③ **搬动改了什么值：一个都没有**。同一把尺子量两个构建（提交 `7ea6813` 的构建与重构后的构建，各取十二拍）：状态哈希 `2b10402bc8c2ae18`、安装哈希 `f6bfdad3848e2516`、每拍的计划哈希与快照哈希、22 根骨的全部调色板、42 个 draw 的矩阵，逐位相同；两个环境的 `compare` 打出与上一条相同的 24 个摘要。④ **「哈希不变」抓出来的两处错**。我抄 `pel_rot_frame` 时把 `bz: z.y` 写成了 `y.z`：帧矩阵不再正交，颈骨与围巾骨在 tick 0 的旋转通道不再是 0（按定义应是 0），调色板在别的拍上差到 0.3。现有的 18 项测试**全部照常通过**——对闭式姿态的保真上界（颈 ≤ 0.013、围巾 ≤ 0.114）容得下一个错的绑定帧，对一次搬动来说它们不是门禁，哈希才是。顺藤摸瓜，新写的正交性测试又抓到提交里原有的一处：`pel_rot_unit` 的第 9 个分量写成了 `c1.y`（应为 `c1.z`），自 2.1 第二步起就在，却从没露出后果——`rig_euler` 只读其余分量，眼睑骨又不是谁的父节点。两处都修了，修后哈希不变。⑤ **新增三项 Node 测试**（`tests/time.test.mjs`，共 21 项）：两连杆求解（各段等长、朝极点一侧、平面内外的极点、极点落在伸手线上、够不着、近得折不到）；与鹈鹕腿部那个平面余弦定理公式在 12 个相位上逐坐标一致（2e-6）；旋转的正交性（帧把世界轴带到它的三个方向；绕轴转动保轴、保长、保角）。⑥ **证据**：`npm test`：MoonBit 119 / 119，Node 209 / 209（二十个文件）；`wgsl` 4 / 4、`compare` 十二章在两个环境与上一条的 24 个摘要逐位相同。没有碰着色器、通道与计划的一个字节，`physics` 与 `cost` 没有重跑。⑦ **留下的**：第二类角色还没做（第二步）；`rig_two_bone` 目前只有测试在用，鹈鹕的腿仍走它自己的平面公式——换成公共求解器要改哈希，留给第二个角色去检验。

- **眼与海鸥进公共层、`rig_carry`，第二类角色封存（V2 工作包 2.3 第二步，2026-12-05，协议不变：46 / 47）**。① **进主线的三件**：鹈鹕的眼——`s_eye_frame`、`s_eye_dir`、`s_eye_point`、`s_eye_cap`、`s_eye_margin`、`s_eye_lid`、`s_eye_shell`——从第 11 章搬进 `shape_common.mbt`，杏仁形的下缘与行的贴图映射由场景以函数传入；海鸥 `s_gull`（连同 `s_wrap_angle`）从第 11 章搬进 `scene_common.mbt`；`rig_common.mbt` 加 `rig_carry`——把一个方向转到另一个方向的最短转动，绕两者的叉积；正好相反时绕一条与起点垂直的世界轴转半圈（第一版的兜底是绕 x 轴，起点沿 x 时转多少圈都不动，是测试的第四个用例抓出来的）。② **不变**：搬动前后鹈鹕交给引擎的状态、安装、十二拍的计划与快照哈希、骨骼调色板与 draw 矩阵逐位相同，闭式网格在五拍的 1 440 000 字节逐位相同；两个环境 `compare` 的二十四个摘要与上一步相同；`npm test` 119 / 210。不动着色器与通道，`physics` 没有重跑。③ **封存的**：这一步原是做第二类角色来检验公共库。做出过一个提灯的守灯人——一张站姿网格绑在 21 根骨上，脚先落地再由两连杆解出膝盖的步态，会眨的刚性眼睑，挂在拳上始终竖直并落后一步摆动的提灯，滚动并表示前进的地面，按整周期回绕的系缆桩与货箱——循环接缝、脚落地、眨眼三个测试都过。但用户看过后定下精细度底线（路线图 §7.6）：动植物与人物的默认下限是一张手工雕、手工画的游戏角色。这个模型按该标准是几何堆砌，封存在本地分支 `park/keeper-character`，不进主线。④ **顺手量到的引擎上限**（Intel UHD 730，WebGPU，768×480，`final`；Node 里量存储与计划）：单网格 8 192 顶点 / 49 152 索引，超出返回 −5；拆成部件后几何量不是瓶颈——32 个顶格网格共 26 万顶点，上传约 4 ms 一个，修订后清单导出不超过 2.6 ms，`renderAt` 0.3 ms。主绘制通道加 13 万三角形多 7.5 ms（约 0.06 ms 每千三角形）；**屏幕空间反射通道多 50 ms（约 0.38 ms 每千三角形）**，原因没有查实，是 2.4 的一条实测动机。贴图单张最多 2 MiB（1024×1024 被拒）、全页 8 MiB（空库只放得下四张），只有 RGBA8。一个场景 64 个实体、128 条轨道。

- **屏幕空间反射改为参数通道 → 半分辨率追踪 → 替换，不再重画（V2 工作包 2.4 第一步，2026-12-05，协议不变：46 / 47）**。① **做法**：光滑的不透明面不再用完整主着色器在反射通道里重画一遍，换成三个通道。**参数通道**（WebGPU 的 `PARAM_SHADER`，WebGL2 的 `SSR_PARAM_VERTEX_MAIN` + `SSR_PARAM_FRAGMENT_SOURCE`）只画光滑的不透明组，把表面按 `fragmentMain` 同样的方式读到 f0 与粗糙度为止，写三张全分辨率 RGBA16F：材质（f0、粗糙度）、框架（顶点法线、到相机的距离）、着色（视线绕着色法线的反射方向、着色法线与视线的点积）；它对着一张只有不透明体的单采样深度做只读的 less-equal 测试——WebGPU 用预通道的深度，有透明组时用 overlay 的深度；WebGL2 自己先画一次不透明组的深度预通道——所以透明体不挡不透明体的反射，与原来一致。**追踪通道**（`SSR_SHADER` 的 `ssrTraceMain`，WebGL2 的 `SSR_TRACE_FRAGMENT_SOURCE`）在半分辨率上取每四个纹素里离相机最近的一个，发与原来相同的锥，输出命中颜色的均值与覆盖率，连同被追踪表面的距离与法线。**替换通道**（`ssrReplaceMain`，WebGL2 的 `SSR_REPLACE_FRAGMENT_SOURCE`）在全分辨率上按双线性的位置、距离、法线对四个纹素加权，只把差值 `(命中 − 解析天空) × fenv × 强度 × 覆盖率` 加到线性场景颜色上（ONE/ONE），再按主着色器的方式乘 `(1 − 大气透视量)`。透明组的内联追踪不动。主着色器模块（`SHADER` 与 WebGL2 的 `FRAGMENT_SOURCE`）一个字节没动，两个新模块各自独立；`features.screenSpaceReflectionModel` 两个后端都改成 `specular-cone-half-res`（WebGL2 没有浮点颜色附件时仍是 `specular-cone`，走原来的重画）。② **不变**：反射关闭时没有新通道。SwiftShader 与真机上，七个不含反射的章节（studio、forge、physics、atmosphere、solar、blackhole、pelican）两个后端的摘要与此前记录逐字节相同。五个反射章节的画面与各自后端的基线对照（真机，tick 240，768×480，整帧平均绝对差 / 255，WebGPU / WebGL2）：gallery 1.12 / 0.85、lens 0.25 / 0.22、atrium 0.15 / 0.09、orrery 0.27 / 0.20，差别在倒影的边缘与细碎的采样旋转噪声，没有错位。新摘要记在下一版设计附录 A。③ **判据**：`physics` 58 × 2 在两个环境各一轮全过。反射相关的五条：`reflection` 21.944 对 22.006（0.3%）、`reflectionAlpha` 15.472 对 15.657（1.2%）、`mirrorControl` 偏离镜像点 0.00 级、`ssrSpecular` 0.3–0.4%；`ssrBlur` 是越出镜像边缘的份额随粗糙度上升，0.05 / 0.2 / 0.35 / 0.5 四档：SwiftShader 0.000 / 0.000 / 0.118 / 0.375（WebGL2）与 0.000 / 0.000 / 0.092 / 0.399（WebGPU），真机 0.000 / 0.000 / 0.050 / 0.288 与 0.000 / 0.000 / 0.066 / 0.434（限值 0.15；改前真机 0.058 / 0.391 与 0.043 / 0.391）。静帧：`stillRepeat` 逐字节相同，8 个采样的静帧在两个后端上反射完好（真机 gallery 209 / 198 ms，WebGPU / WebGL2）。WebGL2 反射开启时 `getError` 为 0。`npm test` 119 / 210。④ **帧时间**（Intel UHD 730，`gpu.mjs cost`，40 帧完成后的中位数，WebGL2 / WebGPU）：基线与改动后逐章节背靠背量：gallery 44.0 / 58.1 → 26.7 / 22.2 ms；atrium 46.8 / 30.8 → 41.8 / 28.0；lens 33.6 / 44.2 → 19.9 / 16.7；orrery 35.5 / 42.2 → 19.8 / 14.9；assembly（1536×960）110.5 / 144.4 → 91.1 / 67.3；不含反射的 pelican 34.1 / 19.1 → 33.7 / 19.2（噪声内）。gallery 的反射通道改前 21.4 / 40.0 ms，改后三个通道合计 8.6 ms（WebGL2：参数 2.5、追踪 3.3、替换 2.8）与 3.7 ms（WebGPU：0.5、2.6、0.7；逐通道的前缀计时有 ±0.5 ms 的抖动）。反射开 / 关的整帧差（`agentfield.profile` 的帧时间，WebGPU 的前缀法）：gallery 4.8、lens 5.4、atrium 4.4、orrery 4.3、assembly 12.0 ms，改前同一方法量到 gallery 41 ms。WebGL2 上当时记的“约 20 ms（1536×960 下 60 ms）”是量法错了：`profile` 的帧时间在 WebGL2 上是逐通道读回标记的和，按净帧时间反射只占 5–8 ms（下一条）。SwiftShader 的 gallery（12 帧中位数）：一帧 1441 / 3268 → 827 / 1275 ms，反射从 795 / 2186 ms 降到 152 / 242 ms（WebGL2 / WebGPU）。路线图 C1 的两个验收数：gallery WebGPU 22.2 ms（另一次较空闲时量到 21.9，贴着 ≤ 22 的线），WebGL2 26.7 没到；atrium 28.0 / 41.8 没到——它的帧已经不由反射主导（WebGPU 上体积 3.2、合成 5.6、不透明 10.9 ms），要到 18 ms 得动别的通道。⑤ **过程中抓出并修掉的**（逐条记在 AGENTS.md 的反射一节）：overlay 的深度以 `discard` 存储后内容未定义；只读深度附件不能带 load / store；`ssrUv` 的 uv 自上而下，第一版世界坐标的反推上下镜像了；两个顶点着色器以不同的算式得到同一个深度，WebGL2 上 768×480 的地面隔行输给自己的深度，参数顶点现在朝相机偏 2e-6（GL 的裁剪范围里 4e-6，五个单位处约一毫米），两个后端都加；WebGL2 上没有颜色输出的程序不能在颜色附件是绘制缓冲时绘制；`meta` 在 WGSL 里是保留字；覆盖率被乘了两次——追踪存的是命中颜色的均值与覆盖率，替换把颜色按覆盖率加权后又乘了一次，镜面般的倒影（覆盖率 1）在所有演示帧里把它藏住，是 `ssrBlur` 判据以“模糊不再随粗糙度增长”的样子抓出来的；上采样的双线性权重写反了。⑥ **没有覆盖的**：半分辨率追踪对间距两个像素的细密倒影会混叠（gallery 格栅的倒影）；透明组仍是全分辨率内联追踪；WebGL2 没有浮点颜色附件时走原来的重画路径（下一条补测过一帧）；WebGL2 的反射目标与其它目标一样在改帧尺寸时不释放；深度金字塔试过、不采用，低端档位未做（下一条）。
- **反射的深度金字塔：做了、量了、不采用；反射的开销按净帧时间重新归因（V2 工作包 2.4 第二步，2026-12-05，代码未变：协议 46 / 47，两个渲染器仍是 `693f052` 的）**。① **做了什么（只在 WebGPU 上）**：深度金字塔——基底是半分辨率（追踪的每个纹素一格），取四个场景纹素的最近视深（线性的，不是原始深度：半精度的原始深度在远处差 0.25 个单位），天空记 1e4，基底乘 0.999 写入，保证“在格的前面”永远不会越过表面；往上逐级取小（3×3 窗口，奇数尺寸按比例划分，保守），两级分放在两张 r16float 的 mip 链里，因为一级要在被读的同时画下一级，同一个纹理对象在两个 API 里都不允许。分层步进写了两版：第一版“在格前面就跳到格边或格内最近深度并升一级，不在就降一级”；第二版“以原步长为底，每次迭代内部逐级向上找能接受的最大格，用能证明为空的最长一步加长步长”。② **第一版丢了倒影**：gallery 整帧对第一步差 2.09 / 255，最差的格子 31.8，底座与金色画框在地面里的倒影没了大半。原因不是跳步穿过了表面（跳步以格内最近深度封顶，这一条成立），而是贴着地面深度走的光线：粗格里总有一行更近的地面纹素，每升一级就被打回最细格，一次迭代只能挪两个纹素，迭代预算耗在半路。③ **第二版是等价的，但慢**：SwiftShader 上 gallery 整帧与线性步进逐字节相同（采样相位变了，命中没变）；真机 Intel UHD 730 上的追踪通道（同一构建内用临时开关切三种步进，各 3–6 轮取最小，WebGPU）：gallery 2.7–3.2 → 10.8–13 ms，lens 3.0 → 9.2，orrery 3.0 → 9.2，atrium 两侧都约 0（光滑像素很少）；整帧 gallery 23.4 → 32.5、lens 17.4 → 24.0、orrery 17.5 → 24.5。金字塔本身不超过 0.4 ms。慢在步进循环：这台核显上线性步进受一条串行的依赖读链约束，分层步进每次迭代在嵌套循环里多读 1–10 次动态 mip 的纹理；而离开地面的反射光线与地面的深度只差一行，每个粗格都拒绝它，迭代数并不下降。顺带量了“每次迭代不重算相机基向量、深度按 t 线性递推”的省算力写法：gallery 3.2 对 3.2、lens 3.0 对 3.0、orrery 2.5 对 3.0，量不出稳定的差别。④ **结论**：追踪保持线性步进，金字塔的代码没有留下（两个渲染器文件 `git checkout` 回到 `693f052`）。路线图 C1 里“56 步压到 12–16 步、吞吐 3×”的预期在这台核显上不成立，记录在案；换成本模型不同的目标硬件（动态 mip 读取不贵，或分辨率高到迭代数主导）时可以重开。⑤ **反射的开销按净帧时间重新归因**（不带逐通道读回标记：一帧是渲染加完成同步，WebGL2 读一个像素、WebGPU 等 `finish`；40 帧中位数、4 轮取最小；真机，768×480，tick 240，开 / 关，WebGL2 / WebGPU）：gallery 23.8 / 16.1 与 23.2 / 17.1 ms（反射 7.7 / 6.1 ms）；lens 15.2 / 10.1 与 17.9 / 11.9（5.1 / 6.0）；atrium 30.0 / 24.9 与 27.5 / 22.8（5.1 / 4.7）；orrery 15.5 / 10.4 与 17.7 / 12.9（5.1 / 4.8）。其中三个通道约 5 ms（gallery WebGL2 的剖面 1.79 + 3.04 + 1.92，每个标记含约 0.5 ms 的读回），其余是反射带来的深度预通道与 overlay 这条离屏路。gallery 的透明组通道在反射开 / 关时一样（WebGL2 2.15 ms 对 2.15 ms），据此曾把“透明组也走缓冲”取消；**这是错的**，同日用直接实验改正（⑨）。量这次时机器负载 2.5–3（用户的 gradle 测试在跑），绝对值比 `gpu.mjs cost` 记录的略高，开 / 关的差才是这里要的数。⑥ **真机着色器方差的又一个数据点**：同一条线性步进（原样）放进多了代码的模块里，SwiftShader 上与基线逐字节相同，真机 gallery 有 16 316 个像素差 1–4 级、约 700 个差到 148 级（整帧平均 0.18 / 255）——反射模块每改一次，真机摘要都会动，比“一个像素一级”大得多。同一构建在真机上是可复现的：基线相隔约 50 分钟的两次采集逐字节相同，当前构建的三次加载也相同，先加载别的章节再加载 gallery 不变。⑦ **补测**：WebGL2 没有浮点颜色附件时的重画路径——在页面里隐藏 `EXT_color_buffer_float` 与 `EXT_color_buffer_half_float` 后加载 gallery（WebGL2，`features.hdrScene` 为 `rgba8-display`，`screenSpaceReflectionModel` 为 `specular-cone`），地面里底座、柱子与格栅的倒影都在，`getError` 为 0，SwiftShader 与真机的统计相同；没有判据在这个模式下跑。⑧ **2.4 收口时仍留着的**：半分辨率对细密倒影的混叠；低端档位（单射线）与半分辨率的专门判据没做，因为没有证据说需要（`interactive` 档本来就关反射）；WebGL2 的反射目标在改帧尺寸时不释放。⑨ **改正⑤：透射组的内联追踪是反射在 atrium 里的主要开销**。⑤的依据是 gallery 一个章节和逐通道的剖面，而前缀剖面把这部分成本摊进了各通道的噪声里（atrium 的合成通道反射开 / 关是 4.26 对 4.02 ms）。直接实验：把一类实体临时调粗糙（粗糙度 0.75，主着色器就不追踪它们）再看净帧时间，四列依次是“反射开 / 透射体调粗糙 / 不透明光泽面调粗糙 / 反射关”（WebGPU，真机，页面的档位，三轮取最快）：atrium 26.7 / 23.4 / 26.3 / 21.8 ms（内联 3.3、缓冲 0.4）；lens 16.6 / 15.7 / 12.0 / 10.5（内联 0.9、缓冲 4.6）；gallery 22.2 / 20.8 / 18.8 / 16.0（内联 1.4、缓冲 3.4）；orrery 15.5 / 15.5 / 10.7 / 10.6（没有透射体，缓冲 4.8）；assembly（1536×960）67.9 / 68.0 / 55.1 / 54.9（缓冲 12.8）。结论：透射组（atrium 的水面与棱镜、lens 的透镜、gallery 的两件）在全分辨率主着色器里的内联追踪占 0.9–3.3 ms，搬进半分辨率的缓冲能省下大半；三个缓冲通道在 orrery、lens、gallery 占 3.4–4.8 ms，1536×960 下 12.8 ms。“透射组也走缓冲”恢复为 2.4 第三步的头一项。⑩ **尺子的一处修正**：`gpu.mjs cost --scene` 的 WebGL2 替身此前只拿到各向异性，体积按全分辨率 48 步量，而 WebGPU 替身按页面的档位（半分辨率 64 步）。两个替身同档之后（真机，40 帧中位数 / 最快）：atrium WebGL2 一帧 33.7 / 29.5 ms（体积 6.3，此前记 41.8，体积 10.3），WebGPU 26.9 / 22.9；atmosphere WebGL2 20.1 / 19.6（体积 9.9），WebGPU 17.5 / 13.5；gallery 没有体积，26.8 / 21.9 不变。
- **透射面也走缓冲、反射的曝光、0.6 这个上限（V2 工作包 2.4 第三步，2026-12-05，协议不变：46 / 47）**。① **做法**：全不透明的透射面（transmission > 0、opacity = 1、auto 模式）此前留在透明组里，由主着色器全分辨率内联追踪；现在和不透明光泽面一样进参数通道——画在不透明组之后，对着同一张深度测试，两个这样的面里近的赢（WebGL2 的参数深度预通道也画它们）——追踪不变，替换通道跑两次：不透明面在合成通道之前（`ssrReplaceMain`，写进 MSAA 场景），透射面在合成通道之后（`ssrReplaceTransmissiveMain`，单采样，写进 `final_frame`；WebGL2 两次都写 MSAA 场景；剖析名 `ssrThrough`）。两个替换靠参数通道的一个标记区分：透射面的 shading.w 存的是 nDotV + 2。主着色器把透射面的自身着色与透射来的背景按 weight 混合，反射随之只剩 (1 − weight)：这个份额由参数通道按主着色器同一条式子算出（transmission × 0.85，泡沫与天空菲涅耳各乘一次），写进第 4 个附件（R16F：WebGPU 的 `ssr_extra`，WebGL2 参数 FBO 的 COLOR_ATTACHMENT3），追踪把它乘进覆盖率，替换里的权重公式不用改。参数着色器从逐次绘制的 uniform（transmission > 0）知道自己画的是不是透射面，没有新 uniform。透明度小于 1 的混合组与加法组仍走内联追踪（它们的反射要按 alpha 缩放，内联路径天然如此）。② **顺带修掉三处**：(a) **替换通道的曝光**——场景缓冲里的颜色乘过曝光，替换减的解析天空没乘，命中处的反射偏暗 (1 − E) × 解析天空 × fenv × 强度 × 覆盖率（atrium 的曝光是 0.78，lens 0.96，gallery 与 orrery 0.98）；现在解析天空与光色都乘曝光，曝光 1 时逐位不变。(b) **内联追踪的曝光**——命中的颜色从场景缓冲读出时已带曝光，主着色器又把整个颜色乘了一次，命中项成了 E²；第一步之前所有反射都这样，现在只剩混合组。内联路径把命中色除回曝光（线性路径下除以曝光，LDR 路径为 1；曝光 1 时逐位不变）。(c) WebGPU 上透射镜面的反射偏强 33%（新判据 `reflectionThrough` 在改动前的构建上读 18.111，期望 13.614）。③ **一个量过之后不做的**：`group_glossy` 的上限是 0.6，主着色器的内联条件却是 < 0.7，粗糙度 0.6–0.7 的不透明面自第一步起只有解析天空（第一步之前 WebGPU 内联追踪它们）。把上限放到 0.7 试过：atrium 的地面（0.62）与柱廊（0.68）进缓冲，每纹素 8 条射线、占半幅画面，反射开 / 关的净帧差 4.5 → 9.3 ms，而它们的射线大多出屏，这个场景里地面区域的反射开 / 关只差 0.001–0.02 级。所以维持 0.6 并声明出来：`features.screenSpaceReflectionMaxRoughness` 两个后端都是 0.6（WebGL2 的 LDR 回退是 0.7）；内联路径的 0.7 不动，主着色器是逐位不变的锚。④ **判据**（新增三条，`physics` 59 → 62）：`reflectionThrough`——透射 0.5 的镜面地面，像按保留下来的份额（1 − 0.5 × 0.85）缩放：SwiftShader 13.778 对 13.614（1.2%），真机 13.833 对 13.614（1.6%）；`ssrExposure`——受光的光泽地面映着暗墙，曝光 0.5 下丢掉的是（曝光 × 解析天空 − 墙）× fenv：47.70 对 47.798（0.2%），真机 47.731 对 47.798（0.1%）；`ssrExposureBlend`——半透明的光泽单层薄片（仍内联追踪）在曝光 0.5 下映出红球的辐射乘 alpha：4.667 对 4.666。三条在改动前的构建（`5d466cc`）上：`ssrExposure` 偏 48.6%、`ssrExposureBlend` 偏 69.0%（两个后端），`reflectionThrough` 在 WebGPU 上偏 33.0%。`physics` 62 × 2 在两个环境各一轮全过；原有反射判据的读数不变（`reflection` 21.944 对 22.006、`reflectionAlpha` 15.472 对 15.657、`ssrSpecular` 70.269 对 70.524，`ssrBlur` 四档与第一步相同）。⑤ **不变**：两个环境里七章不含反射的章节摘要逐字节不变（主着色器只动了反射分支内部）；五个反射章节的摘要变了，记在下一版设计附录 A。反射关闭时改动前后的构建逐字节相同（atrium，真机）。⑥ **帧时间**（Intel UHD 730，768×480，净帧时间 = 渲染加完成同步、不带通道标记，反射开 / 关，改动前后背靠背量，三轮取最快）：atrium WebGL2 27.9 / 23.0 → 25.5 / 23.2 ms、WebGPU 26.2 / 22.0 → 24.0 / 22.4 ms（反射 4.2–4.9 → 1.6–2.3 ms）；gallery WebGL2 20.6 → 19.9、WebGPU 22.2 → 21.3（反射 5.3–6.4 → 5.4–5.7 ms）；lens 与 orrery 在噪声内（它们的反射主要来自不透明面）。量时机器负载从 5.9 降到 3.0（用户的 gradle 测试），绝对值偏高，前后的差才是要的数。⑦ **留下的**：一个纹素只放最前面的那个面，透射面底下的不透明光泽面不再有反射参数（此前 WebGL2 上有、WebGPU 上没有，现在两个后端一致）；半分辨率的混叠、WebGL2 的反射目标在改帧尺寸时不释放、LDR 回退没有判据，都照旧。
- **帧按特性拆开销；阴影只在光照得到的地方查（V2 工作包 2.5 第 0、1 步，2026-12-05，协议不变：46 / 47）**。① **拆法与结果**：2.4 收口之后帧时间的大头不在反射里了，细排 2.5 之前先量每个特性各占多少——在页面上一次关掉一个环境参数（净帧时间 = 渲染加完成同步、不带通道标记，两轮取最快，真机 768×480，WebGL2 / WebGPU，关掉某特性省下的毫秒；尺子随后进了 `gpu.mjs cost --scene <id> --ablate`）：atrium 原样 24.8 / 24.1 ms，全关 13.2 / 13.9，软阴影 4.8 / 4.1，反射 2.2 / 2.7，补光阴影 2.7 / 2.0，AO 1.1 / 1.5，其余（bloom、天空背景、大气透视、暗角）合计约 1；gallery 19.9 / 21.6，全关 7.8 / 8.1，反射 5.5 / 6.0，软阴影 2.4 / 2.9，补光阴影 1.5 / 1.5，AO 0.0 / 0.8；lens 13.7 / 15.6，全关 5.5 / 6.0，反射 3.8 / 5.2，软阴影 3.5 / 2.6，AO 0.6 / 0.9。反射之后最大的单项是软阴影（PCSS，2.4–4.8 ms，几乎每章都开着），其次补光阴影（1.5–2.7 ms，三盏灯各一张 512² 深度图加主着色器里每像素 9 次比较）；AO 连同它需要的深度预通道只有 0–1.5 ms，所以 C2 原定的 SSAO 联合双边是画质项，动不了帧时间；体积档位（final 0.5 / 64、preview 0.5 / 40、interactive 0.25 / 28）在 Protocol 44 / 45 那一步已经有了。atrium“全关的底”13–14 ms 里是不透明主着色、体积（WebGPU 3.1 ms）与合成（4.7 ms）：C1 / C2 给 atrium 定的 ≤ 18 ms 要动主着色器本身才够得着。② **做法**（两个后端的主着色器）：此前每个像素都查主光的阴影和三盏补光的阴影，背光面也查，而背光面的直接光已经是 0。现在 `nDotL > 0` 才查主光的（材质散射开着时除外：那两项跟着主光的阴影），`fillNDotL > 0` 才查补光的。③ **逐位不变**：被跳过的只是一次乘以 0 的阴影系数。SwiftShader 与真机上十二章的摘要都与 2.4 第三步的构建逐字节相同；`physics` 62 × 2 在两个环境各一轮全过；`npm test` 119 / 210。④ **帧时间**（前后构建交替量，三轮取最快，WebGL2 / WebGPU）：atrium 25.8 / 23.8 → 23.6 / 22.6 ms，gallery 19.9 / 21.6 → 19.9 / 20.4，lens 14.0 / 17.5 → 13.0 / 15.5，solar 6.5 / 6.8 → 6.4 / 6.7（它不用软阴影与补光阴影）。省下的是背光面在三章重场景里的阴影查找，1–2 ms。⑤ **顺带（WebGL2）**：WebGL2 体积通道里三处隐式 LOD 的采样（ marching 里的密度与颜色、每像素一次的场景深度）改成显式的 `textureLod(…, 0.0)`，WebGPU 一直是显式的：逐位不变（SwiftShader 十二章逐字节相同），真机成对量 atrium 24.2 / atmosphere 17.0 / physics 10.0 / pelican 20.0 ms 前后在 ±0.2 内；循环里的隐式导数按 GLSL 规范是未定义的，改掉是为了不依赖它。⑥ **2.5 收口时定下的**：SSAO 的深度-法线联合双边上采样（REN-8，画质）缓做——十二章的 AO 强度都在 0.30–0.55；把 atrium 的柱脚放到强度 1，放大三倍也看不出线性上采样与模糊在深度边缘的晕边。做法要在主着色器里每个像素多读 4 次（半分辨率的 AO 与它的深度），而主着色器是帧里最贵的一段。等有场景需要强 AO（接触阴影、洞穴）再做。 软阴影剩下的 2.0–4.0 ms 与补光阴影的 1.4–2.2 ms 属于模型选择（REN-2 的采样数与搜索半径、REN-3 的补光阴影接不接软阴影），按清单的排期走。
- **每拍 CPU 的归因；天光辐照表按输入分解；各向异性扩散共用面权（V2 工作包 2.6 第 0–2 步，2026-12-06，协议不变：46 / 47）**。① **归因**（量，不改代码；真机 Chrome，`engine.renderAt` 每个新 tick 的中位数，60 个 tick）：physics 3.5 ms、atrium 1.9、atmosphere 1.7、pelican 0.4、assembly 0.3–0.4、solar 0.2–0.3，其余六章 ≤ 0.2。atrium 与 atmosphere 的大头是**天光辐照表**：两章都是 `ambientModel: "sky"` 且环境色挂在 pingpong/smooth 轨道上，表的缓存键含环境色，8 位颜色一变就把 544 格 × 400 采样重新积分（清掉环境色轨道 2.0 → 0.4 与 1.7 → 0.1）。physics 的大头是**发射器场**：14³、8 步各向异性扩散约 3.0 ms（清掉场 3.5 → 0.5），128 颗碰撞珠子的仿真一步只有 0.2–0.3 ms。页面在 atrium 上每拍另有：水面顶点 1.13 ms（`pool_height` 每顶点五次）、WebGPU 一帧的提交 1.44、`updateMesh` 0.43（其中 1.7 万浮点逐个拷进 wasm 0.20）、`update_ui` 0.27；清单 SCL-2 说的“重导整份清单再全部重解析”只有约 0.30 ms。先前“改了第二个东西才变快”的对照是被相位带偏的：轨道端点附近环境色停在同一个 8 位值上，表命中缓存，所以每 120–150 tick 有一段 30–60 tick 是快的——量每拍成本要固定 tick 区间，并挑轨道正在动的区段。② **天光辐照表按输入分解**（`packages/core/sky.mbt`，从 `wasm/engine.mbt` 搬出）：表对环境色与光色是线性的——`环境色 × 几何项 + 光色 × 光晕项`，天穹关着时只剩 `环境色 × 几何项`。三组和（遮蔽项、天穹的物理色项、太阳光晕项）各自只是采样方向的函数，与光晕项另加光源方向，各积分一次后缓存；每次输入变化只做 544 × 3 次乘加。不见光的两组和取**自己的参考系**（方位角以 +x 为零），不再跟着光的方位走：天穹关着时表与光彻底无关。环境色轨道不再触发积分。**不是逐位不变**：和先累加再乘颜色，与逐采样带颜色的累加差在浮点末位，8 位量化后偶有一格差一级——60 组随机输入里 7 组有一格差一级，浮点相对差 ≤ 2e-5（MoonBit 测试 `sky_tests.mbt` 以逐采样的旧式子为参照钉住这两条）。参考系换了之后天穹**开着**的表在两极各行另有采样混叠的差异（每环 20 个采样与参考系相位混叠，最坏相对差 1.35e-3，即 0.34 级；40 组带天穹的输入里 36 组有格差一级，共 368 格 / 65 280）；天穹**关着**的表逐字节不变（20 组随机输入与六章都是 0 格）。逐章对照两个构建的表（`tmp/sky-diff.mjs`）：天穹关着的六章 0 格、`skyScale` 相同；开着的五章 studio 18、gallery 29、orrery 22、assembly 9、pelican 18 格（共 1632 格）各差一级。像素（SwiftShader，WebGL2，各自的 compareTick，前后两个构建的原始帧逐像素相减）：studio 123 / 368 640、gallery 35、orrery 17、pelican 505（0.137%）、assembly 640 / 1 474 560 个像素不同，**每一个都只差一级**；physics 与 atrium 0 个。③ **各向异性扩散共用面权**：一步扩散原来把同一个模板跑四遍（密度与三个颜色通道），每格每遍重算同样的六个面权（各两次除法）；面权只由密度差决定，现在每格每步按三个轴各算一次（相邻两格共用同一个面权），四个通道读同一组权，每个通道的乘加次序不变——**逐位不变**（MoonBit 测试以旧式子为参照，5³ / 7³ / 11³ 各 12 步逐位相同；physics 与 atmosphere 两章的帧逐字节不变）。场填满格子的 96–98%，空格早退没有可省的。④ **实测**（真机）：`renderAt` 每拍 atrium 2.0 → 0.3 ms、atmosphere 1.7 → 0.1、physics 3.5 → 1.7；`gpu.mjs cost --scene` 的“页面每拍那份”（提交不等 GPU）physics 14.0 → 12.5、atrium 8.3 → 6.6、atmosphere 2.6 → 0.8 ms。帧时间不动（没有动通道）：physics 10.0 / 10.1 → 10.0 / 9.9、atrium 26.2 / 21.8 → 26.3 / 21.6、atmosphere 17.9 / 14.3 → 17.9 / 14.6 ms（WebGL2 / WebGPU，200 帧中位数）。⑤ **门禁**：`npm test` 全过（MoonBit 126、Node 210）；`compare` 两个环境都是十二章里七章逐字节不变（lens、forge、physics、atmosphere、atrium、solar、blackhole），开天穹的五章换摘要（记在下一版设计文档附录 A）；`physics` 62 × 2 在两个环境各一轮全过。⑥ **取舍**：`updateMeshRange` 不做——它的两个用户（atrium 水面、鹈鹕蒙皮）每 tick 每个顶点都变，按区段上传没有省的余地，清单与上传合计 0.73 ms；Render Graph 带宽压缩、Uniform Ring Buffer 与绘制排序缓做，没有证据说它们是一笔开销。
- **播放节奏与自动档 V2（V2 工作包 2.6 第 3、4 步，2026-12-06，协议不变：46 / 47）**。① **问题**（第 0 步量到的）：assembly 是自动档的一章，final 下内部分辨率 1536×960，真机上一帧 WebGL2 80.7 ms、WebGPU 63.0 ms；页面按 requestAnimationFrame 每拍提交一帧，GPU 每秒只做得完 12–16 帧，浏览器在队列满了之后把主线程整段挡住——WebGPU 每 6–8 帧卡 367–417 ms，WebGL2 每 31–32 帧卡 800–817 ms，每次卡完 tick 一下跳 23–26 / 48–49 个；自动档 16 秒 0 次切换，因为它按“窗口末尾的平滑值”判慢，而慢的那几帧多半落在窗口中间。② **播放节奏**：每个渲染器报告在途的帧（`renderer.framePending()`，两个后端同一语义）——WebGL2 在每帧最后一条命令之后插一个栅栏（`fenceSync`），下一帧用不等待的 `clientWaitSync` 去问前一帧之前的那个栅栏；WebGPU 在每次提交后挂一个 `onSubmittedWorkDone`，记下在途帧数。页面的播放循环最多让两帧在途：第三帧只会在队列里等，而 GPU 排不空的队列会让页面整段停顿。帧还没离开 GPU 的那一次 requestAnimationFrame 直接跳过，主线程照常响应。实测：assembly 两个后端上连续 180 次 requestAnimationFrame 都是 16.6–16.8 ms，没有一次停顿；页面每隔一到两次 rAF 画一帧（在途两帧），tick 不再跳。③ **自动档 V2**（`demo/src/app_quality.mbt`）：内部分辨率改成一条 1/16 为一级的阶梯（4–16 级，即 1/4 到全分辨率），效果跟着分辨率走（低于 1/2 用 preview 的组合，低于 3/8 用 interactive 的组合），手动选档时三档的定义不变。每个 12 帧的窗口取出帧间隔的**均值**：超过 40 ms 立刻降两级（1/8；换档——关特效——仍要连续两个慢窗口），低于 20 ms 在连续两个快窗口之后升一级，什么都不变的窗口每 24 个也升一级。控制器因此停在“窗口不慢的最高一级”上：从上面被慢窗口压下来，从下面被快窗口或慢节拍托上去；一次瞬时停顿压掉的分辨率靠慢节拍回升，不再需要出现快窗口（旧控制器按窗口末尾的平滑值判定，贴着阈值时停在低档——清单 SCL-5）。模拟器（`simulate_quality_auto` 与新的 `simulate_quality_model`）配逐条断言。④ **实测**（真机）：assembly 自动档第一秒内 12 级（1152×720，窗口均值 52.7 ms）→ 10 级（960×600，约 31 ms，中性），24 个安静窗口之后升到 11 级（1056×660，35–37.5 ms，中性）停住；全程 final 档，0 次切换（没有关过特效）；WebGL2 一次落到 10–11 级，负载高的一次到 8 级。blackhole 与 pelican 停在 16 级（窗口均值 19.4–20.8 ms），0 次切换。帧时间不动：assembly 80.7 / 63.0 → 80.1 / 63.0、blackhole 20.4 / 18.7 → 20.5 / 18.7、pelican 20.0 / 17.9 → 20.0 / 18.3 ms（WebGL2 / WebGPU，`cost --scene` 200 帧中位数），页面每拍那份在 ±0.3 ms 内。⑤ **门禁**：`npm test` 全过（MoonBit 126、Node 211）；两个环境 `compare` 十二章摘要与第 1–2 步的提交逐字节相同（节奏与自动档在暂停时不碰像素），`physics` 62 × 2 在两个环境各一轮全过。⑥ **取舍**：自动档落在“窗口不慢的最高一级”（约 30 fps、尽量高的内部分辨率），不是“保住 60 fps 的最高一级”；阈值沿用 40 / 20 ms，慢节拍 24 个窗口，在途上限两帧——都是可改的数（路线图 §7.6）。

- **播放中的薄透镜景深（V2 工作包 2.7，2026-12-06，Protocol 47 / Plan 48）**。① **接口**：`environment({ aperture, focus })`——`aperture` 0–1（默认 0）、`focus` 0.25–200（默认 1）。两者进环境命令（`CMD_ENVIRONMENT` 88 → 100 字节）、帧请求头（第 70、71 字，结构区从 70 挪到 72）与观察（metric 第 80、81 槽）；`aperture` 为 0 时两者都不进状态、安装与计划三个哈希，不用景深的场景哈希与像素逐字节不变。② **两个后端各一条后期链，同一种模型**。**镜头深度通道**（全分辨率，一帧一次）：把深度预通道的深度读成“镜头读的深度”——每个纹素取它自己与上下左右四个纹素里最近的视深。**聚合通道**（半分辨率）：金角螺旋，每平方纹素 1.5 个采样（6–64 个），逐纹素用 IGN 转相位，螺旋靠逐次旋转递推、循环里没有三角函数；**每个采样是一次透镜采样**——读它落点的镜头深度，较清晰的一层按两个弥散圆之比把采样点向纹素中心收拢（射线落到它所遇深度层的位置），同深或较模糊的一层原地读；等权。**合成**按像素自己的弥散圆在清晰帧与半分辨率结果之间过渡；半分辨率结果按“模糊份额”预乘写入，对焦的纹素不往虚化的邻居里渗。聚合纹素自己的深度取它 2×2 覆盖的四个全分辨率纹素里最近的——它的中心颜色是这四个的均值（中心落在行边界上的双线性采样），深度必须与颜色说同一件事。`features.depthOfField` 是 `"thin-lens-gather-half-res"`；第 02 章带景深播放（光圈 0.12、对焦 3）。③ **判据抓出来的三处**（新判据 `lensDoF`：板面弥散圆的线扩散方差对闭式、光圈加倍时方差比 4、对焦在板上不留模糊）。(a) 第一版按“较近的采样在它自己的圆到达处计入、较远的在本纹素的圆到达处计入”做等权聚合：清晰物体在虚化背景上的轮廓只有物理值的四成（远处纹素的大圆盘里，近处采样只占面积比），并且**轮廓行泄漏**——轮廓行的颜色是多重采样的平均（半是板面），单采样的深度只看像素中心；中心落在棱外时它被读成远景，远处天空按自己的大光圈把它整行拉进来，拖出 1–2 级、7–14 px 的尾。判据场景的上棱落在第 223.525 行，离像素中心 0.025 px：SwiftShader 的 WebGPU 把这一行读成板面，其余三个“后端 × 环境”读成远景，同一份着色器于是 4.91 px 对 6.06 px（后者是靠泄漏凑到闭式附近的）。把板挪 0.4 px 让中心落进板内，同一后端的拖尾消失、方差 9.43 → 6.06，两个后端逐行三位小数一致——不是后端的差别，是刀刃上的相位。镜头深度通道修掉它。(b) 之后对焦在板上仍留 0.63 px²：半分辨率纹素的中心落在两条全分辨率行的边界上，中心颜色是两行的双线性平均（0.25），深度却只取其中一行；相位不同，这个纹素按天空保留 0.25，再被合成铺到本该有 50% 清晰板面的那一行上。纹素深度改取 2×2 覆盖里最近的之后，三种棱相位逐行相同。(c) 判据的“清晰参照”原来用光圈 0.0001，低于镜头路径的门槛，实际走的是直通路径，与它自己的注释相反；改成实测光圈的 1/20，参照与被测帧走同一条离屏路径。④ **证据**：`npm test` 通过（MoonBit 126 / 126，Node 212 / 212 共二十个文件）；`wgsl` 通过；`physics` 63 × 2 在 SwiftShader 与真机各一轮全过，`lensDoF` 两个环境四个后端都是 6.53–6.54 px（闭式 6.37，误差 2.6%–2.7%）、光圈加倍方差比 3.86、对焦在板上 0.000 px²；`compare` 两个环境都是十二章里十一章逐字节不变，`lens` 换摘要（SwiftShader `c8a01a48c9402576 / c970a2d126932d79`，真机 `da4d0ac6a40933ec / f483e68edbbf5928`，两后端平均差 0.14）。帧时间（真机，768×480，`cost --scene lens` 40 帧中位数，WebGL2 / WebGPU）：15.2 → 20.0 ms 与 15.0 → 19.2 ms，其中聚合通道 3.8 / 3.0–4.0 ms、镜头深度通道 0.6 / 0.4 ms。量过没采用的两种降本：采样密度减半，聚合 4.0 → 2.3 ms（开销与采样数成正比，密度是画质选择，保持 1.5）；采样落点的颜色与深度并行读、缩放后再读一次，5.3 / 4.6 ms，多出的一次读取代价更大。**声明的限制**：纯聚合——虚化的近景不往清晰的背景上化开，近景一侧的过渡由它自己的圆决定；半分辨率；没有时域降噪，稀疏采样是逐纹素的抖动；半径上限 7 个半分辨率纹素。
- **世界帧、渲染原点与静态场景的量程（V2 工作包 3.1 第 1–2 步，2026-12-06，Protocol 49 / Plan 50）**。① **第 1b 步（`91cc34a`，协议不变）**：内核里实体、相机（位置与目标）、主光的位置以 `Int64` Q16.16 存储（`Vec3L`），32 位的整数数学仍在围绕 `anchor` 的锚帧里跑（`anchored` / `placed`，锚默认 0、不进哈希）；状态哈希与规范化哈希里放得进 `Int32` 的轴仍是原来的一个字，所以现有场景的哈希与计划字节逐位不变（`npm test` 133 / 212，没有一条钉住的哈希改动）。② **第 1c 步（`a125ab9`，Protocol 48 / Plan 49）**：静态命令里的位置改为每个轴 8 个字节，桥接写 `Int64`；校验仍是 ±16（133 / 213）。③ **第 2 步的渲染原点**：相机的每一轴都在 ±16 盒内时取世界原点，否则取吸附到 1 单位格点的相机位置（半单位向上取整）。它是相机的纯函数——内核里没有对应的状态，所以 `render`、`query`、`physics_report` 不可能各取一个原点（第一版把它做成了 `World` 上的一个字段，蒙皮要的授权矩阵就得记得在另一个世界上也设一遍，改成纯函数后那一处改用 `world_matrices_from(origin)`）。`World::framed` 在 `Int64` 里相减以后才收窄，矩阵、拾取射线与物理规则的发现都在这一帧里。ABI：计划头 92 → 104 字（第 92–97 字是渲染原点，三个低/高字对；第 98–103 字是主光的世界位置；第 9–17 字从此是相机、目标、主光相对渲染原点的位置），实体 64 → 67 字（位置是三个字对：计划里是渲染帧 Q16.16 的 f32 加一个零，观察与安装里是世界坐标轴的低、高字），安装头 59 → 65 字（第 59–64 字是主光的世界位置），`METRIC_SLOTS` 82 → 88（第 82–87 槽是相机位置与目标的高字，低字仍在第 13–18 槽）。原点与主光的世界位置只在原点不是世界原点时进计划哈希，所以每一章的计划哈希不变；wasm 的安装与计划哈希里一个放不进 `Int32` 的轴写成“标记字加低、高字”，标记字取 −2147483648 的原字（按 Q16.16 缩放的整数，f32 的位不可能等于它，负零只来自零）。④ **量程**：`MAX_WORLD` = ±2^30 单位（`Vec3L::valid`；这个格式放得下约 ±1.4 × 10^14，收窄是为了让第 3 步轨道的“分数 × 差值”留在 `Int64` 里），`spawn` / `spawnMesh` / `move` / `camera` / `cameraFocal` / `light` 接受整个范围，规格表与 `llms.txt` 同步，AF203 的说明文字随之改写。⑤ **创作面上的位置走 `Double`**（`Vec3D`）。第 1c 步的 `fixed64` 收的是 32 位浮点：10^6 处只剩 1/16 单位的分辨率，第 0 步写下的“不超过 2^53 的数都精确”当时并没有做到；`wide_point` 还把负数读成 2^48 附近的正数（此前没有调用者）。现在命令里的位置按双精度读入再取整到 Q16.16 刻度，观察里的位置按 `Int64` 精确读回；紧凑观察（`observeText`）的快照按低/高字对保存位置，并把渲染原点加回计划里求值后的位置、相机与灯，它的每一行说的都是世界帧。⑥ **天空辐照表按渲染原点建**。着色器按“主光相对渲染原点”的方位角查表，wasm 此前按绝对主光建表，两边只在渲染原点为 0 时一致；现在 `emit_sky_table` 读 `World::light_position_framed`。边界如实记下：场景挪出盒子后，只有主光相对那个原点（而不是相对场景）不变，表才不变；`ambientModel: "sky"` 的场景里，跨过盒边界的相机轨道会让表里的太阳挪位。十章读这张表，换参考点是光照模型的改动，列在路线图 §7.6 待用户定。⑦ **与第 0 步验收 ② 的出入**：“放在原点”与“放在远处”不可能逐字节相同——原点在盒内是世界原点、在盒外是吸附后的相机，两份计划差一个相机离世界原点的偏移；逐字节相同的是两处都在盒外、彼此相差整单位的放置，`farOrigin` 判据（第 5 步）按这个定义，§17.7 已修订。⑧ **证据**：`npm test`——MoonBit 135 / 135，Node 219 / 219（二十一个文件；`tests/frame.test.mjs` 新增六项：两个都在盒外、相差整单位的放置，计划里实体的字逐字节相同、拾取相同，观察里的世界位置恰好差那个平移；格点外的平移相对相机处处相同；原点在盒内不动、出盒后吸附到格点，半单位向上取整；10^6 处写进去的每个 Q16.16 刻度都读得回来，相差一个刻度是另一个状态，±2^30 在界内而再远一个刻度是 −5；紧凑观察在世界帧里说话；天空辐照表的参考点）。`compare`——没有动通道与着色器，两个环境十二章与 2.7 终版逐位相同（SwiftShader `studio` `a80ea16c391985d0` / `e3490d9d3280ae41` … `blackhole` `0f2ee7d7e93a9a71` / `bf8756a890a6a9e0`；真机 `studio` `7355d2f23605f104` / `a9878030e791aef2` … `blackhole` `f08670cdcc5655e5` / `66b8386dbfca42ed`，摘要在下一版设计文档附录 A）。`physics` 63 × 2 在 SwiftShader 与真机各一轮全过，两份日志与 2.7 那一轮逐行相同；`wgsl` 六段着色器通过。`plan-bench`（`a125ab9` 对第 2 步，四轮，64 实体的 wasm 求值）：静态 298–311 → 312–319 µs，运动 358–386 → 373–389 µs，整帧 724 → 737 µs（约 +1.8%）——不是严格的零：实体记录多了三个字，每个位置多一次 `Int64` 相减。⑨ **第 3 步（Protocol 50 / Plan 51）：轨道在世界帧里求值**。轨道的每个键字都是 `Int64`。绝对的位置轨道（`position`、`cameraPosition`、`cameraTarget`、`lightPosition`）里，键、轨道的中心、弹簧的起止、噪声的基点都是世界位置，能在 ±2^30 的世界里到处的每一个值都对着世界校验；相对轨道的偏移与其余属性仍是 32 位的字，只是存进 `Int64`、用时读回。键、轨道、弹簧、噪声的求值全程在 64 位里做（`mul_wide` 是 `mul_round` 不收窄那一步），32 位帧里的结果与原来逐位相同。`wrap` 从实体的授权世界位置量起，半个周期要落在世界之内；`launch_pose` 在世界帧里求出生 tick 的位姿，再交回粒子飞的锚帧。ABI：轨道命令的键每个字 8 字节（`CMD_TRACK` 49 + 每键 32 字节，`MAX_COMMAND_BYTES` 16 512 → 32 900），`TIME` 区每条轨道 13 → 16 字（第 4–9 字是值的低/高字对，第 10–12 字速度，13 本地 tick，14 循环序号，15 相对标志；版本 2），`sampleTracks()` 对位置轨道从两个字里读回精确的世界位置。内核保留两个入口：`set_track` / `set_track_periodic` 收锚帧里的 32 位键，设置时把锚加到位置的字上（`track_keys_placed`）；`set_track_at` / `set_track_periodic_at` 收世界帧的键，协议走这条。时间哈希、物理作者哈希与规范化流里放得进 `Int32` 的键字仍是原来的一个字（`hash_axis`）。桥接层把轨道里的位置按 `Double` 读入（`track_place_word`）。落地时抓到一个 bug：锚帧入口取键的轴时，第二个键的 x 被当成了 y（应当是 `index % 4 − 1`），是“同一轨道的两种写法是同一条”那个测试抓出来的。证据：`npm test`——MoonBit 138 / 138（新增三项：四类位置轨道加一条相对轨道在 10^6 处求值的结果都恰好是原点处的结果加那个平移，相机轨道与主光轨道也是；世界帧的键与锚帧的键是同一条轨道，时间哈希相同；采样的低/高字对读回远处的位置，发射器的出发位姿在锚挪到处时与原点处相同），Node 221 / 221（新增两项：七条轨道在九个 tick 上的绘制位置、相机、主光、采样与拾取；10^6 处按刻度写进去的位置原样读回，世界的边缘上四种轨道各被拒一次）。`compare` 十二章在两个环境与第 2 步逐位相同（鹈鹕的轨道在内）。`plan-bench`（64 个运动实体的 wasm 求值，三轮）369–370 µs，对第 2 步的 373–389 µs 没有可测的变化。⑩ **第 4 步（Protocol 51 / Plan 52）：锚与交互内容**。`engine.anchor([x, y, z])`（`CMD_ANCHOR` 25 字节）设置 32 位整数数学的原点，一个世界位置；`observe().anchor` 报告它（`METRIC_SLOTS` 88 → 94）；`reset` 归零。规则：粒子、仿真、物理规则、散点场的盒子都是 32 位的工作，所以它们所依据的一切都要站在锚的 ±16 盒内——设置发射器、碰撞体、以目标自身粒子为源的散点场时校验（`World::near_anchor`），反过来给已经带着它们的实体设位置轨道时也校验（`track_near_anchor`：每个键、轨道的扫及范围、弹簧的过冲、噪声的基点 ± 2 × 幅度；相对轨道把偏移加在授权位置上）；锚自身只能挪到罩得住已有内容的地方（`anchor_reaches`），否则 −5，规格表里这几条命令的规则写明先挪锚。锚是求值参数：不给任何哈希添一个字，也不推进 sequence——状态哈希里有 sequence，第一版调用了 `succeed()`，“挪锚前后哈希不变”那条测试当场把它抓了出来；桥接层仍按每条命令作废清单与计划缓存，wasm 在锚命令上清仿真缓存（缓存的粒子状态写在锚自己的帧里）。计划全在渲染帧：粒子的位置与散点场的盒子在 wasm 里按“锚 − 渲染原点”搬过去（`shift_word`）；`SCATTER` 区的头从 4 字增至 10 字（版本 6），带着中心所相对的渲染原点，所以 `sampleScatter()` 报告世界的 `centre`，`plan.scatters[].centre` 仍是渲染帧的。物理规则改在锚帧里算（`world_matrices_from(anchor)`）：第 2 步之后它用的是渲染帧的矩阵配锚帧的发射器位置，远处的场景里两下对不上；现在 `outOfBounds` 指锚的 ±16 盒外或锚的地面之下，发射器在实体内的测试在同一帧里比较。与第 0 步的设计有两处出入：蒙皮不需要锚（它只依赖矩阵），噪声源的散点场也不需要（盒子直接给出，只跟随 `uvOffset`），所以没有为它们加校验。证据：`npm test`——MoonBit 140 / 140（新增两项：发射器、碰撞体、锚与位置轨道互相都留在锚的盒内，锚挪动前后状态哈希与时间哈希相同、重置归零；带碰撞体的场景在 10^6 处的物理发现与原点处逐字相同），Node 223 / 223（新增两项：带轨道的喷嘴、它的粒子与它的散点场，在两个都在盒外、相差整单位的放置里，绘制的字、粒子的整个区、散点区头之后的所有字节逐字节相同，拾取相同，`sampleScatter().centre` 恰好差那个平移；锚挪动不改任何哈希与 sequence，罩不住时被拒，盒子外的发射器、碰撞体与把发射器带出盒子的轨道被拒，重置归零）。`compare` 十二章在两个环境与第 3 步逐位相同。`physics` 63 × 2 在两个环境各一轮全过，与第 2 步的日志逐行相同。⑪ **第 5 步：判据 `farOrigin`**（`physics` 的第 64 条）。同一场景——一个受光的球、一块由轨道转动的板、一束粒子和放在场景处的锚——放置两次，相机都在 ±16 盒外，一处在 (20, −20, 40)，另一处再远 (10^6, −2 × 10^6, 3 × 10^6) 个整单位：两个渲染原点是 (20, −20, 46) 与 (1 000 020, −2 000 020, 3 000 046)，恰好相差那个平移；计划里实体的 804 个字节、粒子的 6428 个字节逐字节相同，帧的 1 474 560 个字节零差异，三个像素上的拾取相同（中央落在球上）。SwiftShader 与真机（Intel UHD 730）各一轮，WebGL2 与 WebGPU 都通过；其余 63 条与第 4 步逐行相同；`wgsl` 通过。**3.1 的五个步骤到此全部落地。** 代价：最终构建对 2.7 终版（`71b379a`，两个构建交替四轮，`plan-bench`）——wasm 计划求值 64 个运动实体 336–346 → 366–382 µs、64 个静态实体 287–300 → 314–333 µs、16 个 96–97 → 106–111 µs，约一成；64 个运动实体的整帧约 +28 µs（约 4%）。不是零：实体记录多了三个字，位置与轨道的键是 64 位，每个位置多一次减去渲染原点。留下的三件：天空辐照表的参考点（渲染原点，待用户定）；一个世界只有一个锚（相距更远的多处交互内容等 3.2）；实体上限 64（SCL-1 的另一半，等 3.3）。
- **天空辐照表以相机为参考，辉光改为闭式（V2 工作包 3.1 第 6 步，2026-12-06，协议不变：51 / 52）**。① **参考点**：表的索引是“主光的方位角”，此前的参考点是渲染原点（盒内即世界原点，盒外即吸附后的相机）——场景挪出盒子后只有主光相对那个原点不变表才不变，跨格点的相机轨道还会让表里的太阳跳一下。用户在路线图 §7.6 的三个候选里定了 (b) **相机相对**：wasm 按“主光 − 相机”建表（两个都是渲染帧里的位置，相减后仍在 ±32 之内），两个后端的主着色器按同一个方向转查表的方位角（`toward = normalize((lightPosition − cameraPosition).xz)`）。一个面从天光里取到什么只取决于主光相对观察者在哪里，所以同一个场景放在原点、四十单位外、10^6 单位外，表的每一个字节都相同，相机带着主光跨过单位格点表也不变。② **落地时看清：不能只换参考点**。辉光此前与另外两组和一起在同样的 400 个采样方向上求和，`cos^160` 的瓣只盖住其中两三个采样，主光方向一动和就跳 ±60%；参考点一改，相机每动一下主光的方向就变，每帧都要一张新表——按老办法每帧重新积分（一次 28 ms），照旧采样则每帧闪烁。所以辉光改成闭式：一个面收到的辉光只取决于它的法线与“面到主光”方向的夹角余弦——瓣整个在地平线以上（余弦 ≥ sin 20°）时是整个瓣的均值（半球上 `cos^160` 的积分是 1/161），在 −sin 20° 以下为零，中间是“瓣在地平线以上的份额”，对绕主光的每一圈环用大圆切割的闭式（`acos(−tan δ / tan θ) / π`）求出，做成 257 个字的一维表（`sky_lobe_build`，256 圈，一次约 12 ms），字间线性插值。每次建表只做 544 次查表与组合，不再积分：Node 里相机或主光挪动后的一次求值 0.33 ms，其中命令 0.05、计划重算 0.13、建表约 0.1–0.15；天穹开着的第一次求值 38.8 ms（一次积分 28 ms 的量级），天穹关着的 10.9 ms 不变。精度：对暴力二重积分（绕主光 400 圈 × 1440 个方位，逐点数在地平线以上的），最陡处（地平线边缘）差瓣均值的 0.16%，其余 ≤ 0.07%；对逐采样参考，表值最大差 5.1 × 10^-5（辉光逐采样时是 2 × 10^-5，差的这一截是字间线性插值，不到一级的百分之零点五）。写测试时参考自己错了一次：环被地平线切出的份额，两个饱和分支写反了，表与参考差 12%，瓣的表是对的——是“对暴力积分”那条测试先证明表，再回头改参考。③ **不是逐位不变**：开天穹的五章换摘要，天穹关着的七章逐字节不变（表与光彻底无关，与以前一样）。④ **测试**：`npm test` 142 / 223。MoonBit 新增两条——闭式对暴力积分（十四个余弦，最差 0.16% 的瓣均值，份额两侧相加是整个瓣）与“辉光随主光连续且只随主光相对相机的高度”（同方向两倍远、绕竖轴转都是逐字节相同；主光绕相机每步 0.04° 摆 8°，每一格的变化 < 1%，逐采样时一步就是辉光的一半）；积分次数 1 → 2 → 2 → 2（改前 1 → 3 → 4 → 4）。Node 的 `frame` 测试改写：同一场景在 0、40、10^6 单位外表逐字节相同，主光离相机远一格表就变，相机跟着动表回到原样，相机挪 0.01 每格最多差一级，天穹关着时主光不是输入。⑤ **判据**：`farOrigin`（第 64 条）的场景读这张表（`ambientModel: "sky"`、`skyStrength: 1`）——相距 10^6 的两个放置表逐字节相同（2176 字节），帧仍是 0 / 1 474 560 个字节不同、计划 804 字节与粒子 6428 字节相同；场景连相机带主光挪半个单位、相机跨进下一个单位格点：表相同（渲染原点 20 → 21），对照放置“只把主光挪离相机半个单位”得到另一张表；这一对的帧有 3 928 / 3 930 个字节不同（SwiftShader 3 917 / 3 914，WebGL2 / WebGPU），是场景相对原点的偏移变了以后边缘与高光采样的舍入，只报告不判定。新增第 65 条 **`skyAzimuth`**，管的是着色器按哪个方位角查表：一个左前方受光的白色哑光球，主光在 (−12, 6, 8)，明暗界线以后 20° 的环带里没有直射光，暗环境色下那里显示的基本就是表与辉光；场景连相机带主光挪 8 个单位，两个相机都在盒内（渲染原点都是世界原点），主光在渲染帧里的方位角转了 30°，而表是同一批字节。环带 182 个像素里两个后端各只有 6 个不同（最大 6 级）。把两个着色器改回按渲染帧里的主光查表构建一次对照：带内 182 / 182 个像素都变（最大 9 级），整帧 2 554 / 2 577 个字节——判据抓得住。`physics` 65 × 2 在 SwiftShader 与真机各一轮全过，GL error 0、WebGPU 错误 0。⑥ **摘要**：两个环境都是十二章 match、七章逐字节不变（lens、forge、physics、atmosphere、atrium、solar、blackhole），开天穹的五章换了——SwiftShader `studio` `f2fe9b7501d2bfd7 / 5b99e7b5a81a4625`、`gallery` `e8d39669169ee3cd / f79267e0fa5edfee`、`orrery` `02401dfb532a5a0f / 5b8495c6bd51eba8`、`assembly` `eefdfbf18f5ee8f3 / cf459e369eebbf8c`、`pelican` `9e24c9ee1203c676 / 543119ecb8c6fa46`；真机 `studio` `03fcf84875b0cbcc / 0ee679cea9de42de`、`gallery` `23ee4eee49f816f4 / 1839227db6831393`、`orrery` `cf5aa24f9aaef193 / a3e2b8caaf0526b4`、`assembly` `12c3e57981c45f7b / d57f9d41f76da039`、`pelican` `66586b2978ef5f05 / 8f3325a6b9b48e8c`。⑦ **帧时间**：成对交替量（真机 768×480，`cost --scene`，改动前后的构建交替各五轮，每轮 40 帧的中位数再取五轮中位数，WebGL2 / WebGPU）：atrium 29.9 / 22.6 → 29.9 / 22.4 ms，atmosphere 20.0 / 15.4 → 20.0 / 15.6，solar 9.8 / 7.0 → 8.5 / 6.7，studio 13.5 / 12.5 → 13.6 / 12.8；页面每拍那份（含相机移动时每拍重建一次表）atrium 8.3 → 8.3 ms、atmosphere 1.2 → 1.1、solar 2.8 → 2.9、studio 1.3 → 1.3——都在同一构建五轮之间的离散之内（例如 studio 的 WebGL2 单轮 11.5–14.0 ms），没有可测的变化。 ⑧ **顺带看见的两件**（留给 3.2）：主光的阴影相机从主光看向渲染帧的原点（`light_view_projection`，24 × 24 的正交盒子），盒外的场景里它看向吸附后的相机位置，又低又靠近相机的主光背着场景看、投影不出阴影——想用一块看不见的挡板把球完全遮住来做判据，就是这样没做成的（另一个原因：直射光被遮住后仍留 25%，`direct *= mix(0.25, 1.0, shadow)`）；跨单位格点不是逐字节相同，见 ⑤。
- **计划分两段：这一帧画的，与它放下的（V2 工作包 3.2，2026-12-06，Protocol 52 / Plan 53）**。① **范围**。路线图 A2 写的是“分块空间索引与视锥剔除”。开工前核对了现状（设计见下一版设计文档 §17.8）：实体 64 个，每帧的全部计划工作不到 1 ms，索引没有可省的东西；到 A3 的 4096 个实体真正要省的是画面外实体的求值与哈希（激活），而激活要改快照哈希的覆盖范围，必须与容量档位同时定。所以这一包落地**可见性契约**，分块索引放到 3.3 与激活一起做（路线图 §7.6 记为可改的默认）。② **判定**（`packages/core/view.mbt`）。一个实体对这一帧有影响，当它的包围球——球心在求值后矩阵把它放的位置，半径是它的形状在外接盒里、乘最大缩放（立方体 √3、球 1、环与圆柱按外接盒，网格取 `Mesh::bounds`）——与**视锥**相交（两个后端投影的那一个：近 0.05、远 200、画幅与焦距），或与**主光的阴影盒**相交（主光看向渲染原点，横向 ±12、纵深 0.1–40；盒外的投射体本来就被正交投影裁掉、不贡献纹素，所以留下盒内的投射体，阴影图逐字节不变），或（开着补光阴影时）落在某盏灯的**阴影锥**里（灯垂直向下看，半宽是深度的 3.73 倍，0.25–32 深）。影响超出自身表面的**从不放下**：带发射器的实体（粒子是它的 draw，画面外的喷嘴也能喷进画面）、散点场的目标、时空结构的载体。碰撞体可以放下（物理规则读的是世界）。相机正上正下看时没有视锥、主光站在渲染原点上时没有阴影盒：那时没有东西在外面。视锥、阴影盒与灯的八个数从渲染器的字面量搬进 `core/abi.mbt`（`CAMERA_NEAR`、`CAMERA_FAR`、`SHADOW_HALF`、`SHADOW_NEAR`、`SHADOW_FAR`、`LAMP_SHADOW_FOCAL`、`LAMP_SHADOW_NEAR`、`LAMP_SHADOW_FAR`），`camera_view_projection`、`light_view_projection`、`lamp_view_projection` 改读 `@core` 的常量：数值不变，从此只有一处。③ **计划的形状，以及落地时改正的一处**。初稿让计划只写用得上的实体、被放下的只留 id。第一批 Node 测试就照出不行：AGENTS.md 写明“`observe()` 报告授权状态，轨道求值后的位姿只在 `renderPlan().draws` 里与读计划的 `observeText` 里”——计划同时是引擎唯一的整世界求值读出。只写一段，太阳系测试里画面外的行星没处读模型，紧凑观察的快照里画面外的实体悄悄退回授权值，gym 的观察也少了它们。所以计划分两段：头部第 19 字数的是这一帧画的实体，它们按槽位顺序排在前面；其余跟在后面，**同样的 67 个字一个，连同矩阵**。计划的字节总数与计划哈希（按槽位顺序哈希全部活着的实体）都与分开之前完全相同。桥接层读成 `plan.draws` 与 `plan.culled`（同样的记录）与 `culledCount`；渲染器只画 `draws`（阴影与深度通道从同一份取）；`lint`、紧凑观察、gym 的观察读两段，所以它们说的与以前逐字相同（`observeText` 从“读第 19 字的个数”改成读计划的全部实体）。这一包省的是 **GPU 与分组**（画面外的实体不再成为绘制与实例组），wasm 写计划的字节没有省——那要到 A3 的激活。④ **测试**。`npm test` 148 / 230（MoonBit 新增 6 条：视锥的六个面与远平面前后的球、正上正下的相机、阴影盒的轴与纵深与横向、灯的阴影锥、实体半径、“发射器永不放下、其余按球”；Node 新增 `tests/visibility.test.mjs` 7 条：两段与计划的长度、实体在两段之间挪动、被放下的实体的求值位姿与紧凑文本、发射器与灯锥、lint、同一场景在 10^6 单位外、参考场景一个不落）。⑤ **判据**。`physics` 的第 66 条 `culling`：一块受光的地板与一个自发光的球；旁边放一个画面外、阴影盒外的大箱子——计划把它放下，帧 0 / 1 474 560 个字节不同；再放一个画面外、却在主光去地板的路上的小投射体——计划留下它，帧与前面相差的只有变暗的字节（SwiftShader 2 238 / 2 236 个，真机 2 234 / 2 232 个，WebGL2 / WebGPU），没有一个变亮。`physics` 66 × 2 在两个环境各一轮全过，其余 65 条与上一行逐行相同；`farOrigin` 的计划字节在相距 10^6 的两个放置仍然相同。⑥ **身份**。两个环境 `compare` 十二章 match，**十二章的摘要与上一行逐字节相同**（这一步不动任何像素）；十二章在各自的 compareTick 上只有鹈鹕一章有实体被放下（42 → 39 个 draw），太阳系在它循环的别的 tick 上有 6 个。`plan-bench` 的 wasm 计划求值（四轮）：16 个静态实体 106–111 → 109–115 µs，64 个静态 314–333 → 324–344，64 个运动实体 366–382 → 371–388——每个实体多一次球对五个平面与一个盒的判定，约 0.1 µs。帧时间：成对交替量（真机 768×480，`cost --scene`，改动前后的构建交替各五轮，每轮 40 帧的中位数再取五轮中位数，WebGL2 / WebGPU）：鹈鹕（少 3 个 draw）23.9 / 19.2 → 23.8 / 19.0 ms，太阳系（它的 compareTick 上没有被放下的实体）9.0 / 7.1 → 9.5 / 7.1；页面每拍那份 2.9 → 3.0 与 2.9 → 2.8 ms——都在同一构建五轮之间的离散之内，没有可测的变化（这台核显上帧是填充受限的，42 个 draw 里少 3 个量不出来）。 ⑦ **落地时踩到的三处**（都记进 AGENTS.md）：wasm 包里不能构造内核的结构体字面量（只读类型），与枚举构造器和 `mut` 字段一样要在内核里加函数（`World::frame_view`、`World::frame_matters`）；JS 后端里 `to_js(Array[JsValue])` 是恒等——MoonBit 的数组不是 JS 数组，`js_array_length` 读出 `undefined`，lint 一声不响地报了个空场景，要用 `js_array_from`；`spawn` 只收 shape、position、scale、rotation、color，写判据时给它传 `opacity`、`emissive` 只会得到一条 AF201 警告。
- **紧凑观察不再丢掉 id 超过 64 的实体（2026-12-06，协议不变）**。为 3.3 的容量分层摸底时发现：`observeText` 的快照按实体 id 在一张 64 格的表里各存一条记录，而 id 只增不减（`next_id`，`delete` 不回拨）。同一个世界里累计生成过 64 个实体之后，新实体从不进快照——探针：64 次生成加删除，再生成一个 id 为 65 的实体，挪动之后观察仍回答 "unchanged: world"。今天只有反复增删的场景会撞上，容量一放开，256 档里的第 65 个实体就会撞上，所以先修。快照的记录改为按“本次观察遇到各 id 的顺序”稠密分配，由 id → 记录起点的映射来查（`EngineState.observed_ids`）；上一次与本次的同一条记录起点不必相同，所以 `observed_changes` 多收一个上一次的起点；标签名同样按 id 存成映射（`observed_names`）；文本按 id 升序遍历“本次与上一次 id 的并集”，删掉的实体照旧报 `- e<id>`；隐藏实体沿用上一次位置与 uv 偏移的规则改成按映射去找上一次的记录。`npm test` 148 / 231（`tests/observe.test.mjs` 新增一条：id 为 65 的实体的新增、变更、与 id 更大的实体一起变更时的顺序、删除）。不动着色器与通道，浏览器门禁没有重跑。
- **一帧只拷贝一次世界（V2 工作包 3.3 第 0 步量出来的第一件，2026-12-06，协议不变）**。`evaluated_copy_checked`（`render` 与 `renderAt` 走的那条）每帧把世界拷贝两次：`active_copy()` 一次，再 `.copy()` 一次，因为仿真缓存要在轨道求值之前拿到授权姿态的那一份。其实第一次拷贝已经是这一帧私有的：先在它上面步进仿真，再在它上面求值轨道，一次就够。`npm test` 148 / 231 全过（钉住的哈希、仿真摘要与回放一个没动）；真机 `compare` 十二章逐字节不变，`physics` 66 × 2 全过。`plan-bench` 的 wasm 计划求值（四轮中位范围）：16 个静态实体 109–115 → 100–123 µs，64 个静态 324–344 → 315–334，64 个运动实体 371–388 → 363–371——64 个槽位的一次世界拷贝约 8–10 µs；按此外推，4096 个槽位时一次约 0.6 ms，这是容量分层之后要盯住的数。

- **实体预算由作者声明（V2 工作包 3.3 第 1–3 步，2026-12-06，Protocol 53 / Plan 54）**。① **动机与取舍**。实体上限 64 是建模上的限制而不是性能上的：骨是实体，鹈鹕一章用到 63 个。路线图 A3 原文带着一个“场景预算估算器”——按空间跨度、动态体数量、可合批比例去猜一个场景该用哪一档——那是按场景形状做的启发式；按用户 2026-12-06 的原则（通用 3d 引擎，尽可能不做场景的垂直适配）**不做**，换成作者声明：`engine.worldBudget({ entities })` 取四档（64 / 256 / 1024 / 4096）里最小的那一档，装不下时是一个写清楚怎么解的错误（设计在下一版设计文档 §17.9；AF318 与 SoA 缓做）。② **内核**。`World.capacity` 定八张按槽位的表的大小，内核与 wasm 宿主里 85 处循环数到世界的容量而不是 `MAX_ENTITIES`；`MAX_ENTITIES` = 4096 只做两件事：命令的校验上限、线性内存的布局大小。降档按**最后一个在用的槽位**判，因为改容量时实体保持原槽位。预算不进任何哈希：同样的命令数在三个档位里给出同样的状态、安装、计划哈希。③ **线性内存**按天花板布局（计划、安装、观察三个区各 4096 × 67 字，`PARTICLE` 搬出计划区单独成区，GC 堆的起点 8 → 12 MiB，内存初始 128 → 192 页）。调色板改按 draw 定预算（`MAX_PALETTES` 256 × 64 根骨 = 16 384 个槽，1 MiB），放不下时 `render` 在写计划之前返回 `ERR_CAPACITY`；原来按 `64 × 64` 留、恰好装得下最坏情况，从不检查。④ **落地时撞见的四件事**。渲染器自己也有一个 64——WebGPU 启动时建 64 个逐 draw 的 uniform 槽位、按下标取用，两个后端的安装检查写死 64 个实体；第一版只改了下标取用、仍拿“已有的槽位数”当容量，Node 的测试全绿，是新增的 `manyDraws` 判据在两个环境里同时报 `webgpu installation capacity exceeded` 才抓到的（Node 里没有渲染器，渲染器的资源上限只有浏览器判据兜得住）；现在是槽位按需建、安装检查读天花板。粒子模拟状态里的 `slot_offset` 表要按容量分配，否则大档位里高槽位上的碰撞发射器越界。判“能不能降”初稿写的是“活实体装得下”，测试一写就发现它会把高槽位上的实体悄悄丢掉。紧凑观察的快照按天花板留时，一次 `observeText` 配一次 `move` 从约 0.3 ms 变成约 1.7 ms，改成按容量分配后回到 0.32 ms（世界的字放在快照最前面）。⑤ **证据**。`npm test` 155 / 238（`tests/capacity.test.mjs` 七条：四档取最小、满表时 AF301 的话、跨档位三个哈希相同、降档被拒时点名槽位、暂存修订/事务/批量里的预算、4096 档的一帧、调色板预算的边界）。两个环境 `compare` 十二章与上一行逐字节相同；`physics` 67 × 2 = 134 项两个环境全过，GL error 0、WebGPU 错误 0；`manyDraws`：256 档里的 196 个自发光立方体，两个后端的中心读数都是 235，把最后一个藏起来后它的中心读 6、其余 195 个中心一个不动。⑥ **各档的成本**（`plan-bench`，Node，每一行都求一个新 tick，`wasm` / `桥接` / `分组`，每帧合计）：64 个实体 0.35 / 0.07 / 0.28 = 0.70 ms；256 个 1.33 / 0.31 / 0.94 = 2.57 ms；1024 个 4.93 / 1.31 / 3.52 = 9.76 ms；4096 个静态 19.7 / 8.1 / 12.9 = 40.7 ms。另有预算本身的固定开销：16 个实体放在 64 档里每帧 0.21 ms，放在 4096 档里 1.59 ms，空槽位每帧约 0.25 µs。⑦ **与路线图目标的差距，如实记**。A3 的目标是 1024 个运动实体的计划求值加分组低于 1 ms：实测 9.8 ms，差 9.8 倍。每个实体每帧约 10 µs：wasm 4.8（其中安装清单每帧重导占 2.5，它只随授权状态变、不随 tick 变）、桥接逐实体转 JS 对象 1.3、字符串分组键与线性查找 3.3。第 4 步按这三个数做，做完再量；做不到 1 ms 就写差距，不挑场景去凑数。

- **安装清单按授权状态留下，只读路径不再拷贝世界；回执的规范化摘要补上灯的字（V2 工作包 3.3 第 4 步 a，2026-12-06，协议不变）**。① **动机**（第 3 步量出来的）。`render` 每帧都重导整份安装清单，占每帧 wasm 耗时的一半（64 个实体 167 µs、1024 个 2478 µs、4096 个 10 270 µs），而它只随授权状态变、不随 tick 变；另外 `emit_install`、`observe_active`、`track_samples`、`sim_active`、`warm_simulation` 五个只读路径各拷贝一次整个世界。② **做法**。wasm 宿主把上一次导出的安装清单留下，键是五样：命令计数（`apply` 入口、开始/提交/回滚修订、三个换掉世界的导出各加一）、活动世界自己的 `sequence` 与暂存标志、两个资源库各自的改动计数（`MeshStore::changes` 与 `TextureStore::changes`：每个可能改动库的方法在入口加一，以后新加的改动方法也要数自己）。只读路径改读 `active_world()`。③ **新测试抓到的旧缺陷**。“同一段脚本跑两遍，一遍每步之后渲染、观察、读清单，一遍都不读，最后的摘要、清单、计划必须相同”这条测试第一次跑就不相同：回执的规范化 SHA-256 是对安装区与计划区的原始字节做的，而两份头里“每盏灯”的字只在有灯时才写——灯撤掉之后那几个字留着上一回的内容，摘要取决于历史而不是内容（回滚一次修订再重建、换章之后都会这样）。这与缓存无关，是 1.8 落地时就有的；现在每次导出都把灯的字写满，没有灯的槽写 0。④ **证据**。`npm test` 155 / 240（`tests/install.test.mjs` 一条、`tests/canonical.test.mjs` 一条；把修复拿掉，两条都失败）。两个环境 `compare` 十二章逐字节不变；`physics` 134 项两个环境全过。`plan-bench`（`wasm` / `桥接` / `分组` = 合计，每帧微秒）：64 个运动实体 348 / 73 / 276 = 697 → 194 / 62 / 277 = 533；256 个运动 1326 / 309 / 938 = 2573 → 731 / 284 / 966 = 1981；1024 个运动 4925 / 1313 / 3522 = 9760 → 2476 / 1211 / 3663 = 7350；4096 个静态 19 737 / 8083 / 12 906 = 40 727 → 9789 / 7282 / 11 685 = 28 756；16 个实体放在 4096 档 1107 / 411 / 72 = 1590 → 702 / 10 / 71 = 783。`observeText` 配一次 `move` 0.32 → 0.25 ms。

- **分组的键与组的快照哈希改成两个 32 位字，在桥接读计划字的时候混好（V2 工作包 3.3 第 4 步 c，2026-12-06，协议不变）**。① **动机**（量出来的）。分组每个实体每帧约 3.6 µs：键是一个拼出来的长字符串（二十几段插值，外加两次把 JS 字符串转成 MoonBit 字符串），再按字符串在组里线性查找；组的快照哈希把 25 个矩阵字逐个混进一个 `UInt64`——JS 后端上这是大整数运算——中间还把两个 JS 数组各转一遍 MoonBit 数组。② **做法**。`read_entity` 本来就把计划的每个字读一遍：顺手把决定着色的那些字（形状或网格、七个贴图槽、骨骼起点、颜色、金属度、粗糙度、自发光、不透明度、透射、吸收、图案与图案比例、清漆、高光、不透明模式、高度比例、材质散射、uv 缩放与偏移）混进两个 32 位字，作为分组的键；把 25 个矩阵字混进另外两个，作为这个 draw 这一帧的矩阵哈希。低位字过一个双射（乘奇常数加移位），高位字按模 2³² 乘加；两个都撞上才算撞上。分组按键的两个字比较（选中的 draw 另做标记，蒙皮的 draw 靠骨骼起点自成一组），`group.key` 与 `snapshotHash` 是这两个字的十六位十六进制。计划里的实体记录多出四个字段：`groupKeyLo`、`groupKeyHi`、`matrixHashLo`、`matrixHashHi`。③ **判据**。`tests/render-graph.test.mjs` 新增两条：二十三个着色的字逐个改动、形状、网格、蒙皮、选中，每一种都把两个孪生实体分成两组，不改是同一组；键是十六位十六进制、组间各不相同、场景不变则不变、另一个引擎里的同一场景给出同样的键与快照哈希。这条清单就是“键覆盖了哪些字”的成文：以后新增一个影响着的字的计划字，这条测试会点名。④ **证据**。`npm test` 155 / 242；两个环境 `compare` 十二章与上一行逐字节相同（真机有一轮 `solar` 的 WebGL2 摘要不同，见下一条）；`physics` 134 项两个环境全过。`plan-bench`（`wasm` / `桥接` / `分组` = 合计，每帧微秒）：64 个运动实体 194 / 62 / 277 = 533 → 195 / 87 / 21 = 302；256 个运动 731 / 284 / 966 = 1981 → 764 / 347 / 41 = 1152；1024 个运动 2476 / 1211 / 3663 = 7350 → 2518 / 1681 / 154 = 4353；4096 个静态 9789 / 7282 / 11 685 = 28 756 → 9675 / 10 313 / 496 = 20 484。分组从每实体 3.6 µs 降到 0.15，桥接多付约 0.25–0.5（读字时多混 52 次）。到这一步，1024 个运动实体每帧 9.8 → 4.4 ms：剩下的是 wasm 的计划（约 2.5 ms）与桥接逐实体的 JS 对象（约 1.4–1.7 ms）。
- **真机上 `solar` 的 WebGL2 帧是双稳的（2026-12-06 记录，REN-15，与改动无关）**。给上一条跑真机 `compare` 时，一轮里 `solar` 的 WebGL2 摘要是 `bf0dfb8742ec5e83` 而不是 `6216419c2cd82548`，帧的每一项统计量都相同（平均差 3.674、95.75% 在 16 级内、最大 208、24 066 个亮像素），WebGPU 一律 `0cc531fee78536da`。同一构建重跑 11 次又出现 1 次，总是同一个替代值；换成本天 14:17 的旧构建（Protocol 52，3.3 之前）跑 12 次出现 2 次，替代值相同。所以它是这一章在这一块 GPU（Intel UHD 730）的 WebGL2 路径上本来就有的：大约六次里有一次落到另一个稳定结果，像是某个像素有两个取值，SwiftShader 上从不出现。像素还没有定位；真机的摘要与记录不同时先重跑，再把改动当成原因。两个值都记在下一版设计文档附录 A 里。

- **逐帧的循环数到最后一个在用的槽位为止（V2 工作包 3.3 第 4 步 b，2026-12-06，协议不变）**。① **动机**（量出来的）。预算本身有固定开销：空槽位每帧约 0.25 µs，16 个实体放在 4096 档里每帧 1590 µs，64 档里 210 µs——拷贝、求值、求矩阵、哈希、写计划、判可见，每一趟都数到容量。② **做法**。`World.used` 是最后一个有活实体的槽位的下一个：两条生成路径把槽位变成活的时把它撑开，`delete_entity` 清空槽位后从顶端往下收。凡是“过一遍活实体”的循环——内核与 wasm 宿主里的全部——都数到它；`World::copy` 只带走在用的槽位，其余留成新表的样子（空槽位的实体本来就是空的，这些槽位的 `launch` 值从不被读）。仍数到容量的是三样：命令的校验范围、按槽位分配的表的大小（改容量时分配的数组、粒子模拟的 `slot_offset`）、父链深度的护栏。`find_index` 与 `free_index` 也只在在用范围里找：范围里的空槽就是第一个空槽，范围外的第一个槽在表还有余量时就是它。③ **判据**。`packages/core/capacity_tests.mbt` 新增一条：六百步的确定性游走（生成、按序号删、拷贝、求值、升降档），每一步都要求记着的范围与扫全表得到的相同、范围之外没有活实体；外加几个手写的情形（顶端删掉范围收缩、底下删掉不收缩、补进最低的空槽不扩张）。④ **证据**。`npm test` 156 / 242；两个环境 `compare` 十二章逐字节不变；`physics` 134 项两个环境全过。`plan-bench`：16 个实体放在 4096 档，`wasm` / `桥接` / `分组` = 合计 702 / 10 / 71 = 783 → 108 / 25 / 5 = 138 µs（64 档里是 50 / 32 / 8 = 90）；密集的场景不动，在往返之间。⑤ **3.3 第 4 步收尾**。三件做完，每帧（`wasm` / `桥接` / `分组` = 合计）：64 个运动实体 348 / 73 / 276 = 697 → 194 / 86 / 14 = 294 µs；256 个 1326 / 309 / 938 = 2573 → 719 / 364 / 42 = 1125；1024 个 4925 / 1313 / 3522 = 9760 → 2676 / 1472 / 149 = 4297；4096 个静态 19 737 / 8083 / 12 906 = 40 727 → 10 043 / 11 214 / 486 = 21 742。路线图 A3 的目标（1024 个运动实体低于 1 ms）还差 4.3 倍：剩下的是 wasm 的计划（每实体约 2.6 µs）与桥接逐实体转 JS 对象（约 1.4 µs），再往下是“计划怎么到达渲染器”的改法，不是又一遍修边。3.3 没做的还有四样，各要各的设计：激活（画面外的实体不求值，快照哈希的覆盖范围随之改）、分块索引、逐块的局部帧、主光的阴影盒跟随可见内容。

- **旋转走最短的路：分量最短路径、四元数球面插值与接缝的速度（V2 工作包 3.4 a，2026-12-06，Protocol 54 / Plan 55；设计在下一版设计文档 §17.10）**。① **动机**。ANI-1：旋转的关键帧是欧拉角逐分量线性插值，从 3.0 转到 −3.0 会倒着转 6 个弧度；没有球面插值。ANI-2：转一整圈的轨道在循环接缝处取值从 2π 跳回 0，中心差分报出一个巨大的负尖峰。② **先按用户的原则过**：最短路径与球面插值是运动的一般概念，角速度是周期量的导数，做；没有场景形状的猜测。③ **求值进哈希的量只用整数**。不同 JS 引擎的浮点三角函数在最后一位上可以不同，所以 `core/fixed/quat.mbt` 全是整数定点：`asin_q` 在 `sin_q` 上二分，`atan2_q` 由点的模长取角，欧拉角与四元数的互转按引擎自己的顺序（先 z、再 x、后 y，`qy * qx * qz`，与 `rotation_matrix` 逐项对过），`quat_slerp` 走短弧。落地时学到的两件事：定点正弦在两端是平的，只从正弦读角会差千分之三（`asin_q(ONE)` 比 π/2 少 182 步）——改成从正弦与余弦里较小的那个取角；万向锁附近 y 与 z 合成一个量，y 带着它、z 读 0，朝向不变而数字变了，这是欧拉角表示的性质。④ **两个插值档**。`interp: "shortest"`：设轨道时把每个键改写成离前一个键最近的角度，分量各自走最短的一步，键上不跳；改写后读数出性质的量程是 −5（`angles: true` 除外）；整圈等于不转，要转整圈用 `linear`。`interp: "slerp"`：两个键之间沿最短弧，只许绝对轨道（相对轨道是逐分量相加，对“两个朝向之和”没有意义）。`linear` 与 `smooth` 一个字节不动。⑤ **接缝的速度**。旋转轨道的速度改成按 `TAU` 取最短差：转一整圈的 `angles` 轨道在接缝前后都是 1.570 rad/s（以前接缝处是一个约 −93 的尖峰）；首末键本来不同的循环照旧报出跳变（位置轨道从 2 回到 0，接缝读 −58）。位置与标量轨道的速度不变。⑥ **证据**。`npm test` 161 / 247（`core/fixed/quat_tests.mjs` 五条：已知角与扫描、240 点欧拉角往返在 1/256 弧度内、万向锁处朝向不变、短弧与匀角速度在 2% 内、四元数的矩阵与引擎自己的 `rotation_matrix` 逐项相同；`tests/rotation.test.mjs` 五条）。两个环境 `compare` 十二章与上一行逐字节相同；`physics` 134 项两个环境全过。代价（Node，64 条轨道）：`shortest` 每帧不花钱（活儿在设轨道时干完了）；`slerp` 每条每帧约 3 µs（234 → 436 µs），`sampleTracks` 里每条约 10 µs（它求三个 tick）。

- **规则检查把盒子当成它本来的盒子（V2 工作包 3.4 b，2026-12-06，协议不变；PHY-1 的一部分）**。① **动机**。规则检查一直把每个实体当成包住它的那个正立的盒子：转过的盒子只用空着的角碰上另一个盒子就报碰撞，球或发射器落在那个空角里就算“在盒内”。② **做法**。`shape_of` 从实体求值后的矩阵取三列作为盒子自己的轴（网格的包围盒带着中心偏移骑在这三根轴上），两个盒子沿能分开它们的十五个方向（六个面、九条棱叉积）比较，球与盒子按盒子上离球心最近的点算，`emitterInside` 也问盒子自己的轴；几乎共线的两条棱不指方向，跳过。③ **落地时学到的**。深度是“两者沿最浅方向共享的长度”，规则一直报的就是这个：埋进立方体的地板仍读它整条 0.5 的厚度，而不是把立方体拉出去所需的 0.75——分离测试的标准定义给的是后者，第一版报的是它，已有的测试立刻指出（`tests/physics.test.mjs`：最浅的轴是地板自己的 0.5 厚）。`floating`、`outOfBounds`、`teleport` 仍读正立盒子：谁在谁下面是个竖直的问题。④ **判据**。`tests/obb.test.mjs` 五条：转 45° 的盒子在 2.6 处只以角相碰不报、在 2.0 处角戳进面里报；同样转法的两个盒子沿公共轴的深度是 2 − 0.707（正立盒子会说 2.328）；球心在盒子自己的轴上 1.697 处、另两轴为 0 时深 0.303（正立盒子会说 1）；落在空角里的发射器不在盒内、落在盒身里在；正立盒子的读数与从前逐项相同。⑤ **证据**。`npm test` 161 / 252；两个环境 `compare` 十二章逐字节不变；`physics` 134 项两个环境全过。⑥ **没做的两样**，各要各的设计：转动的非静态碰撞体的表面速度（粒子仿真是进哈希的整数运算）；可选的“违规阻断发布”（改修订的契约）。

- **规格表说是整数的参数不再被悄悄截断（AGT-10，2026-12-06，协议不变；用户定“不该静默截断，改为拒绝并点名，适度做”）**。① **动机**。`cfg_int` 把小数截成整数部分而不报诊断：`phase: 1.5708` 读作 1 个 tick（太阳系场景当年把弧度当相位就是这个错），`entities: 64.5` 就是 64；规格表说整数，引擎却照单全收。② **做法**。`js_whole`（`cfg_int`、`js_int_or` 与每个位置参数里的 id 都走它）对不是整数的数给出“超出所有范围”的字，命令以 −5 失败（找不到的 id 是 −4），诊断点名参数：`AF202 track: phase must be an integer; got 1.5707964`。规格表把 `id`、`target`、`meshId`、`textureId`、各个 `seed` 与轨道的 `period` / `phase` 声明成整数（`whole_free`，`llms.txt` 与 `apiSchema()` 里读作 integer）；`-4` 的分支也先看有没有整数参数写了小数。③ **逐参数探测钉住**。`tests/authoring.test.mjs` 新增一条：表里 111 个整数参数分布在 52 条命令里，每个都取一个合法值加半个去试（截断的话本来会被接受）——配置对象里的 53 个要求“被拒绝且 AF202 点名”，位置参数里（或跟在 id 后面的配置里）的 58 个要求“被拒绝、不抛异常、状态哈希不变”，另有 10 个表里没列的位置整数（移动类命令的 id、光的颜色、仿真预算、上传网格的索引）同样探测；覆盖断言要求每个整数参数进了两张表之一，以后新加的整数参数不进表就红。它找出了三处会把那个字当成值的漏洞：轨道的 `period` 只要大于零就通过，于是 `period: 60.5` 变成最长的那个周期；程序化纹理的边长拿去算 `width × height`，数组长度溢出，直接抛 `RangeError`；`warmSimulation` 的预算被夹到上限。三处都改成在桥接层拒绝。**读整数又不做范围检查的编码器必须自己拒绝这个字**——它就是 `Int32` 的最大值，所以那个数本身也在所有范围之外。④ **依赖截断的旧场景**。`s_track_orbit` 的 `phase` 从 `Float` 改成 `Int32`，页面代码自己说真话。gallery 第二盏灯的相位写的是 `3.14159`（作者要的是对面），被截成 3 个 tick，240 个 tick 的轨道上等于跟着第一盏灯走；改成 120（半个周期）是一个真 bug 的修复，gallery 的像素因此变了。orrery 的行星相位 `1.4 × i` 原本被截成 `floor(1.4 × i)` 个 tick，相机与月亮的相位 0.45 与 0 都截成 0；按同样的取整写成整数，像素不变。⑤ **行为基准与参考**。近失误“相位写成弧度”不再是引擎会收下的场景（近失误是“引擎收下了、按它自己的毛病判不过”），换成“相位差四分之一圈”（60 个 tick，起点不在 (3, 1, 0)，判据加了一条“starts at (3, 1, 0)”）；`tests/bench.test.mjs` 另外断言弧度相位被拒绝并点名；`llms.txt` 的自修复示例加了一条，`SKILL.md` 里“小数被截断”的那句改了。⑥ **证据**。`npm test` 161 / 253；两个环境 `compare` 十二章 match，十一章逐字节不变；gallery 的新摘要是 SwiftShader `f734bb1bbb9b5e45 / db2cf18799d9ec17`（原 `e8d39669169ee3cd / f79267e0fa5edfee`）、真机 `1fbaf6514c9d9c71 / 68fd4288bb724642`（原 `23ee4eee49f816f4 / 1839227db6831393`，六轮相同）；`physics` 134 项两个环境全过。⑦ **留着的限度**。位置参数里的整数被拒绝时报的是命令的总说明（AF200，id 是 AF204），因为诊断只看得到配置对象；上传仍只回代码、不带诊断；混合的嵌套数组（`keys`、`skin` 的 `indices`、`uploadMesh` 的 `indices`）逐个元素读，拒绝但不点名。

- **计划直达渲染器，再按量出来的数修 wasm（V2 工作包 3.3 第 4 步 d、e，2026-12-06，协议不变，计划的字节与哈希逐字节不变；用户定“按最佳方案做”，设计在下一版设计文档 §17.9）**。① **先量**。带消融位的探针构建（未提交）在同一进程里让基线与掩码交替计时：1024 个实体（128 个在轨道上）的 wasm 一帧 2.65 ms 里，世界矩阵 717 µs、计划哈希循环 790（其中法线矩阵 301、`entity_framed` 调了三次 198）、写入循环 710（其中法线矩阵 244），轨道求值 143、快照哈希 105、世界拷贝 93、可见性 86。② **桥接只读头**。`read_plan` 的校验照旧，然后把计划区拷成计划自己的字节（`Int32Array` 与同一片上的 `Float32Array`），不再逐实体建对象；视图挂在计划对象上，是不可枚举的属性；`draws` / `culled` 是取值器，第一次读到才建对象并记在缓存的计划上，所以测试、lint、RSI 与页面都不用改。拷贝是为了让交出去的计划是它那一帧的快照——计划区一渲染新的一帧就被覆盖。落地时撞见一件事：`to_js` 是恒等，带可变字段的记录在 JS 里是访问器属性的类实例，在它上面 `defineProperty` 会顶掉 setter，下一次给字段赋值就抛“only a getter”，所以交出去的是一份普通拷贝（`plan_public`）。③ **分组按字走**。`plan_group_key` / `plan_matrix_hash` 是混键与矩阵哈希的唯一出处；一个计划只分一次组，结果记在计划对象上；每组只为代表实体建一个对象；实例矩阵直接从 `Float32Array` 拷；`build_instance_groups` 输出的 `draws` 也是读到才建；没带字的计划（手写的、展开出来的）走旧路。桥接从每实体 2.2 µs 降到 0.2；分组从 0.1 涨到 0.34 ms（52 次混字挪到了 JS，每字约 6 ns）。④ **按量修 wasm**。法线矩阵每帧只算一次（`Mat4::normal_matrix_into` 写进每个槽位自己的九个浮点）；实体在渲染帧里的位置只取一次；世界矩阵写进宿主常驻的逐槽位 `Mat4`（`World::write_world_matrices`、`write_trs_q`）；`write_entity_at` 的闭包换成普通函数。⑤ **逐位不变的证据**。内核测试两条（六组位姿逐字相同，含奇异矩阵；三层父子链逐槽位相同）；差分脚本对六个场景二十帧比较计划区的每一个字、计划哈希、状态哈希、安装哈希与建出来的对象，新旧构建 0 处不同；两个环境 `compare` 十二章逐字节不变（gallery 是 AGT-10 之后的摘要）；`physics` 134 项全过。⑥ **数字**。wasm 一帧 1024 个实体 2.65 → 1.84 ms（矩阵 717 → 494、哈希循环 790 → 386、写入 710 → 471）；`plan-bench` 1024 个运动实体每帧 4297 → 2324 µs、4096 个静止实体 21 742 → 9298、256 个运动实体 1125 → 728；新旧构建同进程交替计时 5.26 → 2.37 ms（2.2 倍）。⑦ **如实记差距**。路线图的目标“低于 1 ms”还差 2.3 倍，逐位不变的修边用完了：剩下的是每个实体每帧六次三角函数宿主调用、六十一字的两遍折叠与六十七字的写入，TurboFan 编译的 wasm 里每个基本操作 3–4 ns（把写入循环的存储全去掉只省 0.28 ms，地址运算提前算好没有可测的差别）。再往下是结构改动，各要一次 Plan 升版、等用户定：wasm 写入时顺手混好组的键与矩阵哈希（记录加四个字）；帧间增量（计划哈希是顺序折叠，复用静止实体的贡献要换哈希构造）；计划记录瘦身。

- **激活：计划只为这一帧画的实体做完整的工作（V2 工作包 3.3 第 5 步，2026-12-07，Protocol 55 / Plan 56；用户定“做”，设计在下一版设计文档 §17.11）**。① **动机与更正**。路线图把激活写成“画面外的实体不求值，快照哈希的覆盖范围随之改”。量出来的是：轨道求值按轨道做、整世界 0.14 ms，快照哈希读整数、0.13 ms，贵的不是它们，是每个实体的计划工作（矩阵、法线矩阵、每个量的哈希折叠、六十七个字的写入），1024 个实体一帧 1.84 ms 里占 1.3。所以求值与快照哈希保持整世界不变，改的只是计划——比原计划更小的契约改动。② **做法**。每帧先读位置（`World::frame_places`：根实体自己的位置，与它矩阵的平移列逐位相同；子实体连带祖先链的矩阵一起写），可见性按位置判、规则不变，所以哪些实体进画面与之前完全一样；只为画的实体做矩阵、法线矩阵、哈希与记录，放下的每个写四个字——id 与它自己的位置——跟在记录后面，个数在头部新增的第 72 字；计划哈希对画的实体照旧折叠每一个量，对放下的只折叠四个字。被放下时要用的东西照样做：蒙皮网格的骨（可以隐藏、可以在画面外）的求值矩阵为调色板做出来，时空载体与天体载体的矩阵在写结构字之前做出来，灯座被放下时灯的位置与灯锥读位置。③ **契约**。计划的字节不再带画面外实体的完整记录；要读整世界求值状态的工具走**求值读出**（`observe_evaluated(tick)`，按需导出，一帧一次都不调）。`plan.culled` 对工具没有变：第一次读到时按计划的 tick 调求值读出、核对快照哈希、把放下的实体补成与从前一样的对象；场景改过之后的旧计划补不出来，只给自己的字。gym 的观察、`observeText`、lint 与读 `plan.culled` 的测试保持原义。④ **落地时撞见的**。被放下的实体的位置先取成了“链把它放到的世界位置”，而它的记录会写的是“自己的位置”——差分脚本在带父子的场景里照了出来；隐藏的时空载体的矩阵第一版没做（结构的轴全成了零），是时空的一条测试照出来的；按 `DataView.length` 数记录数出了一张空表。⑤ **证据**。`npm test` 164 / 256；差分脚本七个场景二十六帧：画的实体相同、记录逐字节相同、放下的实体与位置相同、快照哈希相同、补出来的对象与旧记录逐字段相同、调色板相同；两个环境 `compare` 十二章像素逐字节不变、每章的 draw 数不变；`physics` 134 项全过。⑥ **数字与如实的话**。`plan-bench`：1024 个运动实体 2324 → 1975 µs，4096 个静止实体 9298 → 6676，256 个运动实体 728 → 613。在一个 ±16 的世界里主光阴影盒（横向 ±12）留住了大部分实体——五种摊满盒子的摆法被放下的只有 0 到 224 个（共 1024）——所以激活在密的场景上省一到三成，没有稀疏的一行可加；它的量级要等“主光阴影盒跟随可见内容”与多块的世界。⑦ **Plan 升版的代价**。`PLAN_VERSION` 进计划哈希，所以每个场景的计划哈希都换了；头部 105 个字；钉着这些的测试跟着改（版本号、头部 104 → 105、计划长度的式子）。

### 20.2 未覆盖项

（2026-12-04 起本节是历史与索引。用户于当日确认当前目标达成，见本节末尾；下列条目逐项的现状与去向以 [`agentfield-next-version-design.md`](agentfield-next-version-design.md) §18.3 为准——个别条目写于更早的日期，已被 §20.1 的后续条目部分或全部解决，这里不逐条改写。）

- **演示暴露的引擎缺口（2026-12-02 记录；第 2–5 项已在同日修复，见 20.1；其余仍开）**：
  1. **部分解决（2026-12-04） · 缺少原生线元（`LINE_STRIP` / 宽线）**：~~逐顶点颜色属性~~ **已落地**——`engine.vertexColours`（RGBA8 逐顶点一个字、缩放基色，见 20.1 的“泛通用化（四）”），按 3D 坐标逐顶点着色现在做得到；线元仍没有，画曲线只能用 `buildMesh("tube")` 近似成棱管，带宽线的折线与线框仍做不了。原记录：顶点格式固定 8 浮点（无 `rgba` 通道），画彩色曲线只能用 `buildMesh("tube")` 近似成棱管并以 1D 自发光贴图按弧长 `v` 映射，无法按 3D 坐标 `-x` / `-y` 逐顶点着色（`webgl_lines_colors` 的 4 条按坐标明度着色曲线只能退化为按弧长着色）。
  2. ~~`buildMesh("tube")` 路径上限 256 点、无内置样条平滑、90° 拐角捏扁~~ **已修复**（1024 点、`subdivide`、`miter`）。
  3. ~~缺少加色混合~~ **已修复**（`opacityMode: "additive"`）；**仍开 · 径向/掠射衰减大气材质**：封闭半透明球体不开背面剔除会前后混合两次，轮廓边缘没有按 `pow(1 - |n·v|, p)` 衰减到 0 的机制，同心大气壳外缘仍是硬切边。
  4. ~~缺少可轨道驱动的 `lightColor` / `ambientColor`~~ **已修复**。
  5. ~~缺少物理瑞利/米氏天空背景通道~~ **已修复**（`skyBackground`，解析近似而非完整瑞利积分；`below` 分支是经验衰减）。
  6. **部分解决（2026-12-02 阶段 7） · 散点体积的 `16³` 网格上限仍保留（用于发射器场），大域场景改为程序化噪声源**：`source: "noise"` 不占网格、用 48³ 可平铺噪声纹理在着色器里求值，配多次散射、半分辨率与自适应步进，平流层云海已切回体积场并删除高度场替身；发射器场分辨率上限仍为 16³。
  7. **仍开 · 内置 `"orb"` 图元面数偏低且世界坐标受限于 `±16`**。
  8. ~~WebGL2 多实例加色组偏亮~~ **已关闭（2026-12-02）**：是两个判据缺陷叠加的假象——`plane` 水平而建、quad 未转向相机，中心像素读的是背景；加上 WebGL2 的 present 通道继承了加法组的 `ONE/ONE`（已修）。两个后端都在线性 HDR 路径上对线性辐射度求和，单层 0.498×、双层 0.994×，一致（见 20.1）。原记录：同一加色实例组含 2 个以上实例、且两层在屏幕上重叠时，WebGL2 读数为参考的 **1.650×**，多出的 0.65 与第二层自身的 opacity 无关（把它从 0.5 降到 0.25 读数不变），分成两个组也不变；单实例加色精确 1.000×，WebGPU 单/双实例都精确 1.000×。在 SwiftShader 与 Intel UHD 730 上读数相同，是后端行为而非驱动差异。`additiveBlend` 判据只对单层加色门控，双层读数仅报告。原因未定位（已排除：混合函数、alpha 通道、深度测试、实例化、blend equation、背面剔除）。
  9. ~~`MAX_MESH_INDICES = 12288` 卡住了大高度场~~ **已修复（2026-12-02）**：上限提到 49152 索引 / 8192 顶点，`grid` 到 90×90（见 20.1）。原记录：`grid` 云海最多 40×40（9126 索引），48×48 因 13254 索引被 `ERR_CAPACITY` 拒绝，在 28×26 单位跨度上每格 0.7 单位，云海表面呈明显的低多边形褶皱，离“写实”仍有距离；抬上限或给高度场一条非索引的独立路径待定。
- **体积着色的边界（阶段 7 后更新）**：多次散射（`scatterOctaves`）、粉末项（`powder`）、高度环境光梯度（`ambientGradient`）、体积内大气透视与半分辨率深度感知上采样已落地；**仍未做（阶段 7 明确不做）**：① 体积向几何表面投影与接收几何阴影（云海下方无被照几何；投影需改主着色器）；② 云隙光/体积光柱；③ 穿云（相机进入云层内部时的近平面与低频采样）；④ 散点场跨 tick 延续（等 §14.5 第 4 条）。另：补光不参与体积自阴影与相位；发射器场颜色纹理仍存原始 sRGB 字节；阶段 7 的“是否像自然体积云层”视觉判定待用户审阅三时刻实拍。
- **结构派生的材质场的已知边界**：填充在粗层平均法线，贴图布局里相邻而法线不同的两块面在边缘格混入约一成对方颜色（把 `edge` 调到 0.0625 仍有一成，0.25 时四成），种子挨着缝放可以钉住；内置图元把每个面都映射到整个 uv 方块（六面重叠），参数域贴图区分不了各个面，只有对称的形状能共用；AO 烘焙每条射线约 3 µs，`updateMesh` 逐 tick 重烘焙带 AO 的网格不可行（4096 顶点 32 条 0.4 s），动态网格只适合带厚度与曲率；烘焙只看网格自身，两个实体之间的遮挡不进 AO；高度图仍不扰动法线；§11 第 4 条（2D 薄片作为散点源）未做。
- **Scatter–Diffusion 落地到第三层的上屏为止，仍有明确的空档**：场已能由两个后端画成体积，但体积不投影、不接阴影；扩散有各向同性、各向异性、对流三种固定算子，学习算子在阶段 3 的填充实验里没有过门槛（见 20.1），没有可替换的算子接口，也没有 2D 变体；散点源只有发射器，颜色只取实体基色；分辨率 ≤ 16³、最多 2 个场；§3.3 的“diffusion operator ID 与参数”没有进计划（场的参数在旁挂区的头信息里）；学习扩散算子（727 参数）仍然只在演示里出数，不参与任何渲染，“扩散填充硬表面材质”没有开始；体积通道在软件实现上约 185 ms/帧（真实硬件上 plume 的 SSR 重画加体积合计 2.9 ms），没有半分辨率或自适应步数；逐格 7 个浮点里的法线上屏时没有用到；帧纹理目前只有场这一个来源，页面层推送帧纹理前要先解决它的像素如何进哈希。
- 时间结构的状态时间只落了第一刀：碰撞粒子（`collide: true`，Q16.16 定点、对声明的碰撞体反弹 / 摩擦 / 休眠、指数间距 checkpoint、物理作者哈希隔离、单次 3600 步预算）已落地，默认关闭的发射器仍是弹道闭式解。**仍未做**：粒子间作用（碰撞、聚合）；散点场跨 tick 延续（“流体记住上一个 tick”，取决于扩散求值是否上 GPU）；刚体 / 软体与约束求解；非静态碰撞体只有平移速度、没有转动带动的表面速度；checkpoint 只在 wasm 内存里，不跨会话持久化；时间连续性度量。**步进成本**〔本机 Node，一个静态盒地板〕：一次 3600 步的 `warmSimulation`，1 个粒子 48 ms、64 个 224 ms、256 个 773 ms——约 11 µs/步的固定开销（每步复制一次作者世界并重新求值轨道，世界不能原地重复求值）加随粒子数线性增长的部分，按 1024 粒子上限外推约 3 s，所以 `MAX_SIM_STEPS_PER_CALL = 3600` 对大发射器并不安全，调用方要按规模传更小的 `budgetSteps`；预算值没有按发射器规模自适应。旋转轨道是欧拉角逐分量线性插值（无四元数插值；`angles` 轨道让一条轨道可以连续转任意多圈、`wrap` 轨道让位置按周期环绕，取模之前的插值仍是逐分量线性的，见 20.1 的“泛通用化（二）”）；绝对轨道替换值、相对轨道在其上叠加并裁剪（相对轨道已落地），但同一属性的绝对轨道之间仍是编号大的覆盖编号小的；派生速度是中心差分，在首末关键帧取值不同的循环接缝处会报告跳变；同一实体的同一属性被多条轨道绑定时，编号大的覆盖编号小的；拾取不检测单个粒子；动画交付是页面内的 contact sheet，没有视频编码（WebCodecs 仍是未决策项）。
- 逐帧路径仍是“wasm 导出计划 → 桥接逐实体转 JS 对象 → 字符串分组”，开销随实体数线性增长（64 实体约 0.58 ms/帧；2026-12-06 更新：实体上限已改成作者声明的四档预算，见 20.1，各档的数字在下一版设计文档附录 A，上千实体时这条路径仍是瓶颈）。实例缓冲的失效已改为**按组**快照哈希（`group_snapshot_hash`：组内实体矩阵与粒子矩阵流），静止的组在动画播放中不再重传缓冲；但整帧的快照哈希仍是渲染器判断“这一帧有没有变”的入口，上千实体仍需要渲染器直接消费线性内存与数值键分组。
- 物理规则检测是建议式的：只输出发现，不阻止暂存或提交；相交测试用的是轴对齐包围盒（旋转过的盒子偏保守，容器与内容物需要靠“不声明碰撞体”来区分），没有连续碰撞，也没有 furnace test（没有 GI 的光栅器做不了经典炉测试）。粒子现在可以作为碰撞的**一方**（碰撞粒子对声明的碰撞体反弹，`particleCollide` 判据），但粒子不是碰撞体、不参与规则检测。渲染对照物理目前有五十八条解析判据（不覆盖透射、环境光与补光阴影）。
- 屏幕空间反射的边界：只反射屏幕内的物体（边缘淡出，未命中退回解析天空）；按粗糙度的模糊是固定核的锥采样（最多 8 条射线），粗糙度到 0.4 以上时样本稀疏、有颗粒，没有时域降噪，扩散半径也不随粗糙度无限增大；射线沿几何法线、法线贴图的细涟漪不扭曲反射；反射源是“没有反射效果的场景”，所以光滑表面在别的表面的反射里看不到它自己的反射；只替换间接镜面，没有多次弹射；它放大了两个软件光栅器的贴图差异（见 20.1 的 compare 数字）；在 SwiftShader 上每帧多一次深度前置通道与一遍半透明几何，反射通道的成本主要来自把光泽像素用整个主着色器重算一遍（水花约 194 ms），真实 GPU 上的开销未测。渲染器不剔除背面、alpha 绘制不写深度，封闭网格因此被混合两次（水花片的两层与飞沫都靠这一点才是半透明的），这个模型没有厚度、没有折射角。
- 光影是一盏投影主光加最多 3 盏补光：补光的阴影是可选项（`lampShadows`），每盏灯只有一张垂直向下的透视深度图，走硬边 3×3 PCF、不接 `shadowSoftness`，灯座大于近平面时会遮住自己的灯（没有按实体排除投射体）；没有面光源与面光源的软阴影、没有反射探针；景深只有静态累积这一条路（`engine.still`），播放中的帧没有；高度图做视差偏移查找，并按中心差分**扰动法线**（判据 `heightBump`，见 20.1 的残差说明），但没有视差遮挡的多步搜索，也没有各向异性或自阴影。噪声轨道的循环靠交叉淡化，后半个循环里两路独立噪声按权重混合，振幅在窗口中点最低降到约 0.707 倍；弹簧与噪声轨道仍是闭式解（状态时间只落在粒子上）。软阴影是单一搜索半径的 PCSS 近似：过渡呈斜坡而非 S 曲线，遮挡距离接近搜索半径时半影偏宽，宽核在接触处有随斜率增大的偏置（阴影与遮挡物根部轻微分离）；半影判据只覆盖“遮挡距离在搜索半径之内”的区间。上千实体需要渲染器直接消费线性内存、数值键分组，以及跨帧缓存实体矩阵与计划字。
- texture array 上传与 atlas 自动打包（UV transform 已提供图集子区采样基础）；各向异性过滤已落地（两端 1–16×，`features.maxAnisotropy` 16）；贴图总预算 8 MiB（2026-12-02 从 4 MiB 提高：页面里全部演示合计约 3.9 MiB；显式释放路径于 2026-12-05 落地，见 §20.1）。
- 屏幕空间折射为单次场景采样近似：多界面折射与体积散射（in-scattering）尚未实现；吸收已落地但基于屏幕空间深度差的单层厚度估算，不含真实介质网格或多次界面路径。
- IBL 与完整 post-processing stack：SSAO、bloom、吸收与色彩分级均已在 WebGL2 落地（AO 半分辨率单尺度无时域累积；bloom 为三级 mip 链，无时域累积；grading 为 ACES tone + lift/gamma/gain + saturation/contrast/vignette 三阶段），IBL/reflection probe 与时域 bloom 仍缺失；WebGPU 的 AO / bloom / 吸收 / 调色现已与 WebGL2 同算法，但仍只在 SwiftShader/Dawn 上验证，真实硬件上未验证（深度前置通道多画一遍不透明几何，真实 GPU 上的开销未测）。
- WebGPU 已在 SwiftShader/Dawn 与一块真实 GPU（Intel UHD 730）上验证过（`compare` / `physics` 通过，页面能呈现到画布），其他 GPU 与目标 WebView 仍未验证；有贴图的场景两个后端并非逐像素一致（见 20.1 的容差与原因）；WebGPU 在真实硬件的 SSR 场景上仍比 WebGL2 慢 1.2–1.5 倍：同一个 SSR 锥采样着色器在 Vulkan 路径上约是 WebGL2 的两倍，画布呈现路径另付 2–3 ms（overlay 重画几何的那一份已经修掉，逐通道计时两个后端都有了）。
- 资源释放有了显式路径（2026-12-05，工作包 1.7：`releaseMesh` / `releaseTexture`，仍被引用时拒绝，槽位按最低空闲 id 复用，GPU 资源跟随安装清单），但 `reset` 仍不清空存储、页面演示也不调用它：一个页面会话里打开全部十二章之后仍是 66 / 128 个网格、34 / 64 张贴图；同一场景在不同的资源历史之后重放仍会得到不同的 ID 与哈希，除非先把旧资源释放干净（程序化构建同规格幂等，只保证同一场景反复重放一致；原始 `uploadMesh` / `uploadTexture` 重复上传仍是不同资源）。引用检查是对实体的扫描，不是引用计数。
- 页面层的水面是高度场：没有翻转浪、没有多相、没有飞溅的体积，网格 46×46；物体不随水面浮沉，粒子与水面只有“落下触发脉冲”一种交互；页面侧每 tick 重算并整体上传顶点（约 1.7 万个浮点数），没有增量上传。页面侧推送的网格内容现已进入回放范围（每次 `updateMesh` 的 `(tick, meshId, meshHash)` 累计进 `externalFeedDigest`，观察与计划报告 `timeMode`，`gym` 会话可断言 `expectedFeedDigest`，不匹配报 `AF205`）；但推送的**内容**仍由页面代码产生，引擎只做内容寻址与校验，不追踪页面侧的状态本身——确定性依旧依赖页面代码是 tick 的纯函数。水花片仍是程序化双面薄壳（靠轨道升降与摆动），不是由流体形成的；漫溢与飞沫是弹道粒子，甲板上没有水渍贴花；焦散贴图是静态的。静态验收场景“水花”保留原样未动。
- agent 闭环仍差几项：规格表现在覆盖授权命令（spawn、material、灯、发射器、轨道、环境、碰撞体、`label`、`warmSimulation`）、`buildMesh` 的全部种类与参数、以及 7 个 ML 扩散接口（`diffusionReset` / `diffusionLearn` / `diffusionLearnTexture` / `diffusionLearnTextures` / `diffusionDenoise` / `diffusionEvaluate` / `diffusionTextureField`，7 个独立有界位置参数 `epochs`/`passes`/`strength`/`channel` 已入 `params` 表并由独立位置参数边界测试探测）；内核的错误码本身不携带“哪个字段失败”，解释发生在 JS 边界；没有 MCP 服务器（three-live 把同类工具做成 stdio MCP），没有对参考图的 IoU / 轮廓差对比，没有带自动修复的编辑循环，没有像素级帧门禁；lint 是保守的包围盒估计，不看遮挡与光照；gym 只是确定性的 tick 步进（现在带回放范围校验），没有可交互的场景模拟（角色控制、目标、触发区）；`llms.txt` 是从规格表生成的参考，不是教程，没有 few-shot 模板与系统提示片段。
- 着色器的环境光：漫反射的辐照度可以按法线查解析天空的积分表（`ambientModel: "sky"`，16 方位 × 32 高度、8 位量化，默认仍是半球模型），镜面环境光仍按反射方向取解析天空（或被屏幕空间反射替换）；没有探针、没有来自场景的间接光，参考图那种来自周围物体的柔和补光复现不了，只是竖直墙面不再注定偏暗；为此场景把光挪到接近头顶偏前，并用盆材质的少量自发光托起背光面。
- SDF 薄壁（小于 2–3 个单元）会产生非流形边；SDF 分辨率上限 48。
- 自动质量档对持续性超预算已经稳定（真实硬件 16 秒：雨滴全程 final、0 次切换），但长尾仍未完全消除：动态水花在 11 秒里稳住 final（21.5–36.0 ms）后，连续两个窗口越过 40 ms 线，第 12 秒降到 preview 后 5 秒内没有升回（16 秒共 1 次切换，滞回之前是 4 次）。降档要求连续两个慢窗口、升档要求连续四个快窗口，这个不对称在帧时间贴着阈值波动的场景上会停留在低档；窗口长度或爆发感知的规则仍待定。
- adapter-capable WebView 上的真实 WebGPU WGSL/pipeline/shadow/MSAA/clearcoat/transmission/AO 验证。
- 更大规模场景、动态上传与 RSI pixel-readback 预算基准。
- ML 扩散已升级为 727 参数空洞卷积残差网络（权重共享、dilation-2 第三层、9×9 感受野、空间相关噪声 + 程序化 checker/stripe 纹理课程），并支持以上传纹理的亮度场为训练目标（`diffusionTextureField` / `diffusionLearnTexture`）、1–8 个纹理的确定性轮转课程（`diffusionLearnTextures`）与单通道材质目标（channel 0–4：luminance/R/G/B/A）；64×64 最大场单纹理训练已覆盖（8 epochs 门禁），但长时训练预算与多噪声大场质量门禁仍未建立：当前仍为单通道场、逐纹理顺序 epoch 更新（无跨纹理批量梯度平均），多通道联合目标（如 RGB 三通道共享网络同时拟合）尚未实现；相比 U 形网络或更深分层结构仍浅。

- **写实度的剩余缺口（2026-12-02 记录，均仍开）**：① 自适应曝光（`autoExposure`）：曝光是固定值，黎明/黄昏朝太阳方向的云顶会局部过曝；做成“每帧纯函数”的版本需要在 GPU 侧量测帧亮度再喂回 present 通道，WebGPU 的 post 绑定组要加一个新绑定，暂未做。② 云海演示的机翼是一块挤出多边形，没有发动机短舱、没有曲面高光；没有卷云层。③ 高度图的凹凸来自屏幕空间导数，掠射角下导数不稳定；云海细节仍以 90×90 几何加 256² 高度图为主，没有几何派生的密度场。④ 材质散射只是薄介质近似（包裹 + 单瓣透射），没有厚度/密度加权的多次散射，也没有相位各向异性。⑤ 资源仍没有释放路径，演示数量继续增加时存储还会再满（上限 2026-12-04 提到 128 个网格 / 64 张纹理，十二章后为 67 / 34，贴图 6.2 MiB / 8 MiB；`node scripts/check/budget.mjs` 逐章报告用量）。
- **精修角色暴露的缺口（2026-12-04 记录；② 与 ⑤ 于同日部分解决，其余仍开）**：① **播放时的景深**：参考图那种“主体清晰、背景化开”的观感来自镜头景深，而景深目前只在 `engine.still` 的静帧累积里有（薄透镜抖动），播放路径没有；要在两个后端的后期链里加一圈按深度算弥散圆的模糊（`environment({ aperture, focus })`，默认 0 时逐字节不变），这是一个独立的引擎特性，本次没有做（**2026-12-06 落地**：V2 工作包 2.7，`environment({ aperture, focus })` 与两个后端的后期链，见 §20.1）。② **蒙皮与逐顶点颜色——场景这一半已解决（2026-12-05）**：引擎的骨骼蒙皮与逐顶点颜色已落地（20.1“泛通用化（四）”），鹈鹕已在引擎的骨架上（20.1“鹈鹕搬到骨架上”：21 根骨、每拍一个键的轨道，页面层不再重算，姿态进快照哈希、由 GPU 蒙皮）。**仍开**的是算法与预算：线性混合蒙皮在两根骨骼各转一半时体积收缩（`skinTurn` 里弦的中点 0.71 px 对角平分线 0.80 px），没有对偶四元数；蒙皮后的法线取混合矩阵的 3 × 3 部分，骨骼里不能放非均匀缩放（鹈鹕的下颌骨为喉囊的鼓胀放了一个，鸣叫峰值处 45° 的法线偏约 8°）；骨是实体，一个蒙皮角色 21 个，鹈鹕一章 63 / 64，同屏多个角色要先做 A3。③ **软阴影的受光面梯度项常数未经推导**（1.203008 对首性原理的 7.218，见 20.1），且 `shadowSoftness` 是角尺寸而非物理太阳参数；④ 主光没有“太阳锚点”参数：辐射按 `180 / (1 + 0.12 d²)` 衰减，场景只能把太阳放在约 12 单位处，更远就暗、更近就过曝。⑤ 程序化角色只有一只鹈鹕：规则（“动物、植物、人物必须精修到圆滑细腻”）已写进 AGENTS.md，放样器与贴图集工具已于同日提取到 `demo/src/shape_common.mbt` / `skin_common.mbt`（见 20.1 的“泛通用化（一）”），IK、姿态与把闭式姿态烘成轨道的那一层（`scene_11_pelican_rig.mbt`）仍是第 11 章的页面代码（引擎的蒙皮机制已落地、鹈鹕已在用它，见 ②；沉淀成机制是 V2 的 2.3）。⑥ **软阴影路径的硬件开销（2026-12-04 量出）**：“第 11 章重做”② (d) 的返工修好了低角度软阴影被冲淡的缺陷，但真机参考场景在 `shadowSoftness` 0.8 下主通道 WebGL2 3.8 → 5.6 ms（约 +47%）、WebGPU 5.0–5.3 → 6.2 ms（约 +20%），硬阴影路径不变（证据见 20.1 的“泛通用化批次的帧时间对照”）；几乎每一章都开着软阴影。`tapAllowance` 与梯度项各占多少没有分开量；降下来的时候要保持 `grazingSun` 的像素证据，并重新记录摘要。

**2026-12-04 用户确认当前目标达成**（原话与三项能力的对照见 [`agentfield-next-version-design.md`](agentfield-next-version-design.md) §18.1–18.2）：v0.1 到此收尾，本节的条目不再是当前版本的缺口，而是下一版本的输入——逐项的现状、证据与去向汇总在该文 §18.3，落位在 [`agentfield-v2-roadmap.md`](agentfield-v2-roadmap.md) §五。此后新发现的缺口写进那份清单，落地时在本文件 §20.1 记证据，不再往本节追加。

### 20.3 恢复顺序

（2026-12-04 起本节不再作为推进顺序：当前目标已由用户确认达成，下一步的顺序在 [`agentfield-v2-roadmap.md`](agentfield-v2-roadmap.md) §五、§六。以下保留为历史。）

下一版本的依赖顺序提案在 `agentfield-next-version-design.md` 的 §12：先把散点场在 GPU 上画出来并与 wasm 场做等价测试，再做扩散算子；光影与 agent 闭环并行作为支撑。执行的顺序以批准的计划为准（`agentfield-next-version-design.md` §12；阶段 0–4 已全部完成，后续计划在该文 §14，已批准）。涉及通道的改动从现在起在软件渲染与真实硬件各跑一遍 `compare` / `physics`，并附帧时间前后对比。原顺序：阶段 0–4、后续计划的 H、5（结构派生的材质场 + M5 引导双边上采样与高度图法线扰动打磨）、5b（体积着色）、S 的「ABI 单一来源 / 按组快照哈希 / 实体 `label`」以及阶段 6（状态时间）的第一刀 (a) 碰撞粒子与 (b) 外部驱动回放范围均已落地；下一步可按需继续阶段 6b（场跨 tick 延续，取决于扩散求值是否上 GPU）与 S 中剩余支撑项里资源释放路径、网格构建参数与 ML 进规格表、MCP 服务器也已落地（V2 工作包 1.7、1.4、1.3），还差 `updateMesh` 增量上传。

1. 光影与材质：补光阴影的软阴影（每灯阴影与按粗糙度模糊的反射已落地）、灯阴影的投射体排除、反射探针、反射与时域降噪、播放中的景深（静态累积的景深已落地），以及更接近 OpenPBR 的材质参数；每加一项都配一条解析判据（阴影几何、能量守恒、菲涅尔单调性、透射），把“对照物理”继续扩成一组。
2. 物理规则检测从建议式走向可配置的准入（违规可阻止发布），并用定向盒替换轴对齐包围盒。
3. 继续补**通用**的时间与几何机制，而不是产品：程序时间（弹簧与噪声轨道已落地；流场与更多解析函数作为可参数化的轨道）、页面侧状态时间进入 replay envelope（上传内容随 tick 入哈希与回执）、动态网格的增量上传；补旋转的四元数插值与循环接缝的速度语义（相对轨道与 `angles` / `wrap` 的周期性已落地）；把鹈鹕的骨架从页面代码改到引擎蒙皮上（骨骼实体加轨道，改完之后 `updateMesh` 只留给真正的外部内容）；决定动画交付格式（WebCodecs 或图像序列）。水面产品本身（浮力、入水、流体形态的水花片）在页面层用这些机制去做。
4. 把 agent 闭环补全：MCP 服务器、参考图对比（IoU）、带修复建议的编辑循环；把网格构建参数纳入规格表；lint 扩展到光照与可达性。
2. 逐帧路径规模化：渲染器直接消费线性内存、数值键分组、跨帧缓存实体矩阵与计划字（实体上限 2026-12-06 已放宽为作者声明的预算，Protocol 53 / Plan 54）；保持 hierarchy、instancing、hash、query、receipt 契约。
3. 资源释放路径已落地（2026-12-05，工作包 1.7：显式释放、槽位按最低空闲 id 复用、两个渲染器的 GPU 缓存跟随安装清单）；还差的是让页面在换章时真的释放，以及「同一场景在任何历史之后重放都得到相同哈希」——它取决于历史里留下的资源有没有释放干净；在此基础上继续 texture array/atlas 自动打包与各向异性过滤。
4. 把验收场景继续向前推：水花的主体已经是场（见 20.1），剩下的是体积的着色（投影、接阴影、按法线受光）、泡沫、折射，以及让水珠不再排成珠串。
5. 在真实硬件上做 WebGPU 验证（含深度前置通道与后处理链的开销；已在 Intel UHD 730 上落地为常规步骤）；软阴影在真实 GPU 上的开销已量出——返工后的软阴影路径让参考场景的主通道 WebGL2 多约 47%、WebGPU 多约 20%（见 20.2），先把它降下来并保住 `grazingSun` 的像素证据；随后引入 IBL/reflection probe 与更完整的 post stack（环境光模型对竖直面的补光已落地为 `ambientModel: "sky"`）。
6. 再补规模基准与动态上传预算。
7. 继续 ML 扩散：增加第四个空洞卷积阶段（更大感受野，checkpoint 升版）与跨纹理批量梯度平均、多通道联合目标，并补长时训练预算门禁；checkpoint 版本机制已就绪（当前 version 3）。
