# AgentField 引擎设计：Space–Time–Render 与受控 RSI

- 状态：设计讨论稿，未获实现授权
- 前置分析：`docs/vork-source-analysis.md`
- 目标平台：WebView
- 核心：MoonBit / Wasm
- 渲染：自研 WebGPU/WGSL 优先，自研 WebGL2 GPU 降级
- 明确禁止：Canvas2D 渲染、第三方引擎/渲染框架、CPU 作为渲染后端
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
- 用 Canvas2D 或 CPU 软件光栅化冒充 GPU 渲染；
- 第一版就允许无边界自治 Agent 自改引擎或无限递归。

### 1.1 硬约束

- WebGPU 是首选 GPU 后端；
- WebGPU 不可用时使用自研 WebGL2 GPU 后端；
- 禁止使用 Canvas2D 作为渲染方案；
- CPU 只用于 Wasm 世界计算、协议/状态测试与评分，不进行像素渲染；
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
| Raster/shading/post | 不参与 | GPU 主 | GPU 主 |
| Path/high-quality transport | 规划 | WGSL compute/软件 BVH | 第一版不支持或明确近似 |
| Pixel readback | 不参与 | 输出/诊断 | 输出/诊断 |
| Receipt/hash/replay | 主 | 提供 timing/error | 提供 timing/error |

原则：

- Wasm 最擅长的是确定性计算、结构规划、query、hash 和 RSI 评分；
- GPU 最擅长的是像素、并行 deformation/simulation、shading 和 post；
- 不把所有几何计算塞进 GPU，也不把所有像素工作塞进 Wasm。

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

WebGL2 是 GPU 降级，不是 Canvas2D。无法支持的效果必须：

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

当前静态 RSI mutation 集包括：camera-focus、entity-toward-target、scale-normalize、rotation-normalize、roughness-normalize、pattern-step 和 light-focus；评分同时覆盖空间、材质与灯光误差。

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

### 阶段 4：WebGL2 GPU 降级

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
3. Time 第一版以轨迹为主，还是同时引入 fixed-step simulation？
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

## 18. 可行性评估

### 18.1 当前 WebView 实证

本次在当前内置 WebView 中探测：

- `navigator.gpu` 存在；
- `requestAdapter({ powerPreference: "high-performance" })` 返回 `null`；
- WebGL2 上下文可用，版本为 WebGL 2.0 / OpenGL ES 3.0 Chromium；
- 最大 texture size 16384，最大 vertex attributes 16；
- WebGL2 clear + readPixels 成功，GL error 为 0。

结论：**WebGPU API 存在不等于 GPU adapter 可用；WebGL2 是当前环境必须真实可用的 GPU 后端。**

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

## 20. 当前收尾审计与恢复点（2026-11-28）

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
- 最终自动化结果：MoonBit **31/31**，Node **38/38**（新增卷积反向传播有限差分梯度对照、dilation-2 感受野测试、相关噪声平滑性门禁、AO、bloom 三级 mip 链、color grading（含 lift/gamma/gain 与 ACES tone curve）的参数贯通与边界拒绝测试，absorption 状态/分组/回滚测试，上传纹理亮度场训练/边界/确定性重放门禁，多纹理课程训练与未训练基线对照门禁，64×64 最大场训练/去噪门禁，材质通道（R/G/B/A）场推导与训练门禁，以及 ML 优化器状态恢复重放、多噪声质量门禁、程序化纹理场训练与 24×24 大场基准门禁）。

### 20.2 未覆盖项

- texture array 上传与 atlas 自动打包（UV transform 已提供图集子区采样基础）；
- 屏幕空间折射为单次场景采样近似：多界面折射与体积散射（in-scattering）尚未实现；吸收已落地但基于屏幕空间深度差的单层厚度估算，不含真实介质网格或多次界面路径；WebGPU 透射/吸收 pass 未实现；
- IBL 与完整 post-processing stack：SSAO、bloom、吸收与色彩分级均已在 WebGL2 落地（AO 半分辨率单尺度无时域累积；bloom 为三级 mip 链（1/4+1/8+1/16，无时域累积）；grading 为 ACES tone + lift/gamma/gain + saturation/contrast/vignette 三阶段），IBL/reflection probe 与时域 bloom 仍缺失；WebGPU `ssao: false`、`bloom: false`、`absorption: false`，grading 仅 scene-fragment 结构实现（无 adapter，未真机验证）；
- adapter-capable WebView 上的真实 WebGPU WGSL/pipeline/shadow/MSAA/clearcoat/transmission/AO 验证；
- 更大规模场景、动态上传与 RSI pixel-readback 预算基准；
- ML 扩散已升级为 727 参数空洞卷积残差网络（权重共享、dilation-2 第三层、9×9 感受野、空间相关噪声 + 程序化 checker/stripe 纹理课程），并支持以上传纹理的亮度场为训练目标（`diffusionTextureField` / `diffusionLearnTexture`）、1–8 个纹理的确定性轮转课程（`diffusionLearnTextures`）与单通道材质目标（channel 0–4：luminance/R/G/B/A）；64×64 最大场单纹理训练已覆盖（8 epochs 门禁），但长时训练预算与多噪声大场质量门禁仍未建立：当前仍为单通道场、逐纹理顺序 epoch 更新（无跨纹理批量梯度平均），多通道联合目标（如 RGB 三通道共享网络同时拟合）尚未实现；相比 U 形网络或更深分层结构仍浅。

因此当前目标**未完整达成**，不能标记 complete。

### 20.3 恢复顺序

1. 继续扩展 texture array/atlas 自动打包，并在吸收基础上推进多界面折射/体积散射等更真实的水体透射，保持现有 hierarchy、instancing、hash、query、receipt 契约。
2. 在 SSAO/bloom/吸收/色彩分级基础上引入 IBL/reflection probe 与更完整的 post stack，并补齐 WebGPU 对应 pass（当前 `ssao: false`、`bloom: false`、`absorption: false`）。
3. 任务 `#41`：在具备 WebGPU adapter 的 WebView 上执行真实 GPU 验证。
4. 再补规模基准与动态上传预算。
5. 继续 ML 扩散：上传纹理亮度场、1–8 纹理确定性轮转课程、单通道材质目标（R/G/B/A）与 64×64 最大场基准已完成；下一步为增加第四个空洞卷积阶段（更大感受野，checkpoint 升版）与跨纹理批量梯度平均、多通道联合目标，并补长时训练预算门禁；checkpoint 版本机制已就绪（当前 version 3）。
