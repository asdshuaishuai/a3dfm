# AgentField 渲染能力差距与补齐路线

- 状态：设计讨论稿，未开始实现
- 当前代码：`/home/superShuai/code/3dEngie/agentfield-min`
- 目标：从“全链路 Demo”推进到“完整自研 GPU 渲染器”
- 硬约束：WebView-only、MoonBit/Wasm core、自研 core/renderer、无第三方引擎、WebGPU 优先、WebGL2 GPU 降级、暂不引入时间结构

## 1. 结论

当前实现证明了 AgentField 的静态空间链路可运行，但它还不是接近 vork 或 Three.js 的渲染器。

主要差距不在 Agent 操作层，而在渲染基础设施：

1. 只有 cube/orb 两种几何，没有通用 mesh、场景层级和 instancing。
2. 材质只有单一颜色，没有 PBR、纹理、normal/AO/emissive/opacity 等。
3. 灯光只有一个点光，没有阴影、环境光、面积光、IBL 和间接光。
4. 没有 Render Graph、资源图、pass 依赖和 backend capability model。
5. 没有 HDR、ACES、bloom、FXAA、DOF、SSAO 等后处理。
6. WebGPU 与 WebGL2 各自复制了一套简单 shader，没有共享的场景/材质/光照语义。
7. 没有 golden scene、视觉容差、性能预算和渲染能力 receipt。

因此下一阶段不应继续扩展 RSI 或 UI，而应进入**渲染器 completeness milestone**。

## 2. 当前实现的真实能力

### 2.1 空间与几何

当前核心只有：

- `MAX_ENTITIES = 64`（2026-12-06 起是作者声明的四档预算 64 / 256 / 1024 / 4096，`MAX_ENTITIES` 4096 只是天花板；本节是方向不是现状）；
- `SHAPE_CUBE`、`SHAPE_ORB`；
- 平铺 Entity：position、scale、rotation、color。

证据：`core/world.mbt:1-3`、`core/world.mbt:20-27`。

这意味着当前没有：

- 任意 triangle mesh；
- parent/child hierarchy；
- instance batch；
- curve、SDF、implicit field；
- geometry cache 与 LOD；
- frustum culling；
- spatial acceleration structure 用于渲染。

### 2.2 材质与光照

当前 WGSL/GLSL fragment 都是简单 Blinn-Phong：

- 一个点光；
- diffuse；
- 固定指数 specular；
- 距离 fog；
- 单一 base color。

证据：`web/webgpu-renderer.js:70-80`、`web/webgl2-renderer.js:59-64`。

当前没有：

- metallic/roughness PBR；
- texture sampling；
- normal mapping；
- AO；
- emissive；
- transparent/transmissive；
- clearcoat、sheen、anisotropy；
- 多光源；
- shadow map；
- environment/IBL；
- area light 或 line light；
- indirect/GI。

### 2.3 渲染架构

当前 renderer 是：

```text
Frame Plan
  -> for each entity
       -> set uniform
       -> draw indexed mesh
```

没有：

- Logical Render Graph；
- pass/resources/lifetime；
- pipeline variant；
- material cache；
- shadow pass；
- HDR intermediate target；
- post chain；
- readback/encode 分离；
- WebGPU compute/indirect；
- WebGL2 capability fallback 的显式契约。

### 2.4 双后端现状

WebGPU 与 WebGL2 是两份独立 shader 和资源代码。它们目前只共享非常薄的 Frame Plan，没有共享：

- material 语义；
- light 语义；
- camera 语义；
- post 语义；
- quality/omission 规则；
- capability receipt。

这会导致后续每个效果都复制两遍，并逐渐漂移。

### 2.5 不能在现有 draw-list 上继续叠加

当前 render-facing 模型还有四个结构性问题：

1. Q16.16 适合确定性协议，但会限制通用 PBR、纹理坐标、大场景和浮点材质参数；渲染值应改为 Float32，CPU 变换/求值可使用 Float64 累加。
2. `renderPlan()` 同时承担 install、frame request 和 draw list，没有资源 manifest、pass 生命周期和 backend installation。
3. 每次 UI draw 都同步 `finish()`、重复生成 plan；WebGL2 使用 `preserveDrawingBuffer`。这会破坏异步流水线，并让 readback 依赖 canvas 保留。
4. device/context loss 只报告，不恢复；没有 prepare → validate → publish → retire 的资源生命周期。

因此正确动作是**替换 render-facing model**，不是继续在现有 shader 上加 PBR。

## 3. 目标架构

### 3.1 总体分层

```text
Agent Intent
  -> Spatial Scene IR
  -> Material / Light / Environment IR
  -> Logical Render Graph
  -> Backend Lowering
       -> WebGPU/WGSL
       -> WebGL2/GLSL
  -> Post / Output
  -> Observation / Receipt
```

关键原则：

- MoonBit/Wasm 拥有场景与渲染意图；
- GPU backend 只拥有可重建的执行资源；
- 两种后端消费同一 Logical Render Graph；
- backend 差异通过 lowering 和 capability receipt 显式表达；
- 不引入 Three.js/Babylon/PlayCanvas 或第三方 PBR/后处理库。

### 3.2 Scene IR

Scene IR 需要从平铺 Entity 升级为真正的空间结构：

- Node：transform、parent、children、visibility；
- Geometry：mesh、primitive、curve、implicit；
- Instance：geometry + material + transform；
- Camera：perspective/orthographic、exposure、DOF 参数；
- Light：directional、point、spot、area/line 近似；
- Environment：solid color、procedural sky、equirectangular texture；
- Material：PBR 参数与纹理槽；
- Post：tone mapping、bloom、FXAA、vignette、DOF。

Scene IR 是静态空间权威，不包含时间轨道。

数值约定：

- render/material/UV 使用 Float32；
- CPU transform/intersection 可使用 Float64 累加；
- 拒绝 NaN/Infinity；
- hash 使用 canonical Float32 bits；
- 坐标统一为 right-handed、Y-up、metres；
- 两种后端共享 winding、projection 和 depth range。

### 3.3 Material IR

第一版统一材质模型建议为 metallic-roughness PBR：

- baseColor；
- metallic；
- roughness；
- normal；
- AO；
- emissive；
- opacity；
- optional clearcoat/sheen/anisotropy 后置；
- texture slots：baseColor、metallicRoughness、normal、AO、emissive、opacity。

不直接让 Agent 写任意 shader。第一版使用固定 Material IR + 自研 shader 模板，后续再开放受限程序 ABI。

### 3.4 Shader IR

为避免 WGSL/GLSL 两份语义漂移，建议增加自有、受限的 Shader IR：

- 不是通用编程语言；
- 只描述 material features、light types、texture bindings、post features；
- core 生成 feature mask；
- backend 将 feature mask lower 成 WGSL/GLSL variant；
- 固定数学函数：PBR BRDF、tone mapping、shadow、noise、blur。

第一阶段不必做完整 compiler，但必须避免“每个效果手写两套 shader”。

### 3.5 Logical Render Graph

Logical Render Graph 至少包含：

- shadow depth pass；
- HDR color pass；
- environment/IBL pass；
- transparent pass；
- post-source pass；
- bloom downsample/upsample；
- tone mapping；
- FXAA；
- output/readback。

每个 pass 声明：

- reads；
- writes；
- enabled condition；
- resource format；
- quality level；
- backend requirement。

WebGPU 与 WebGL2 分别生成 executable commands，但共享 pass 语义。

### 3.6 Install / Backend Installation / Frame Request

现有 all-in-one Plan 应拆成三层：

1. **Install Manifest**：geometry/material/texture payload、batch key、RenderGraph、resource limits；
2. **Backend Installation**：pipeline、GPU buffer/texture、binding layout、shadow/IBL transients；
3. **Frame Request**：camera、visible draw range、quality、output target、readback 请求。

安装采用异步生命周期：

```text
prepare candidate resources
  -> validate compilation/allocation/completion
  -> publish revision
  -> retire old resources after in-flight release
```

Frame Request 不重复上传 texture bytes 或完整资源 manifest。Wasm/JS ABI 使用有界 aligned binary slab、exact length、offset/generation 校验，并逐步用 revision delta 替代整 world copy。

## 4. WebGPU 与 WebGL2 能力矩阵

| 能力 | WebGPU | WebGL2 | 默认策略 |
|---|---|---|---|
| Raster PBR | 支持 | 支持 | parity floor |
| Instancing | 支持 | 支持 | parity floor |
| Shadow map | 支持 | 支持 | parity floor |
| HDR render target | 支持 | 扩展支持 | capability-gated |
| IBL | compute 预滤波 | CPU/GPU 预计算或简化 | 明确质量档 |
| Compute simulation | 支持 | 不支持 | WebGPU-only |
| Storage buffer | 支持 | 不支持 | WebGPU-only |
| Indirect draw | 支持 | 扩展/有限 | WebGPU 优先 |
| MRT/AOV | 支持 | 支持但受限 | capability-gated |
| Post chain | 支持 | 支持 | parity floor |
| Ray/path | 可软件 BVH | 不支持 | WebGPU-only 高级档 |
| Timer query | 支持 | 扩展可选 | best-effort |

规则：

1. WebGPU adapter/device 可用时优先选择 WebGPU。
2. WebGPU 不可用或初始化失败时选择 WebGL2。
3. 后端在 session 开始时固定，不在 frame 间静默切换。
4. WebGPU 缺少某 required feature 时，拒绝或显式选择兼容 WebGL2 profile。
5. 两种 GPU 都不可用时报告 unavailable，不使用 Canvas2D。

## 5. 材质与光影补齐顺序

### 5.1 PBR 基础

先实现：

- metallic-roughness BRDF；
- baseColor、metallic、roughness；
- point/directional/spot light；
- distance attenuation；
- camera exposure；
- ACES tone mapping。

验收场景：三个材质球 + 地面 + 两个光源，能清楚表现金属、粗糙塑料和发光材质差异。

### 5.2 阴影

实现：

- directional/spot shadow map；
- PCF 软阴影；
- normal bias；
- shadow camera fitting；
- WebGPU depth texture；
- WebGL2 depth texture/packing。

验收场景：物体投影随光源位置变化，阴影边缘稳定，无明显 acne/peter-panning。

### 5.3 IBL 与环境

实现：

- environment color；
- procedural sky；
- equirectangular texture；
- diffuse irradiance；
- specular prefiltered mip chain；
- ambient occlusion。

WebGPU 使用 compute 预滤波；WebGL2 使用 CPU 预计算或简化 mip 近似，并在 receipt 中声明。

### 5.4 纹理与材质槽

实现：

- baseColor texture；
- metallicRoughness texture；
- normal map；
- AO；
- emissive；
- opacity；
- UV transform；
- texture cache 与 sampler 管理。

### 5.5 后处理

第一版 post chain：

- HDR color；
- bloom；
- ACES；
- vignette；
- FXAA；
- optional chromatic aberration/grain 后置。

第二版：

- DOF；
- SSAO；
- motion blur（需要时间结构，当前不做）。

## 6. 几何与场景完整度

### 6.1 几何格式

第一版支持：

- cube；
- orb；
- plane；
- cylinder；
- capsule；
- torus；
- 自定义 triangle mesh。

自定义 mesh 使用自有二进制格式，避免首版引入 glTF 第三方库。后续再决定是否实现 glTF/OBJ importer。

### 6.2 场景层级

增加：

- parent/child；
- local/world transform；
- stable node ID；
- hierarchy validation；
- cycle refusal；
- bounds propagation。

### 6.3 Instancing 与裁剪

增加：

- instance batch；
- frustum culling；
- mesh/material cache；
- draw key；
- WebGPU indirect draw；
- WebGL2 CPU/Wasm draw list。

## 7. 第一个“真实渲染器”里程碑

建议第一个 completeness milestone 定义为 **PBR Material Lab**，而不是继续加 Agent 功能。

固定场景：

- 一个地面；
- 三个材质球：金属、粗糙塑料、自发光；
- 一个 directional light；
- 一个 point/spot light；
- 一个 environment；
- shadow；
- HDR + bloom + ACES + FXAA；
- 一个可旋转/缩放的相机；
- 同一场景在 WebGPU/WebGL2 上输出可比较的图像与 receipt。

通过标准：

1. 材质差异清晰可见；
2. 阴影稳定；
3. 高光、曝光、tone mapping 正常；
4. 无 Canvas2D；
5. WebGPU/WebGL2 共享 Scene/Material/Render Graph；
6. receipt 声明 backend、quality、omissions、timings；
7. golden scene 截图与结构 query 一致；
8. resize 与 device/context loss 后可重新安装 authored revision；
9. 输出通过显式 FBO/staging readback，不依赖 `preserveDrawingBuffer`。

这个里程碑完成后，AgentField 才可以被称为“具备基础完整性的 GPU 渲染器”。

## 8. 后续里程碑

### M1：共享 Render IR

- Scene IR；
- Material IR；
- Light/Environment IR；
- Logical Render Graph；
- Shader feature mask；
- capability receipt。

### M2：WebGPU PBR Renderer

- PBR；
- multi-light；
- shadow；
- IBL；
- HDR/post；
- mesh/instancing；
- frustum culling。

### M3：WebGL2 Parity

- 同一 Scene/Material IR；
- PBR/shadow/post；
- capability subset；
- golden comparison；
- explicit omissions。

### M4：资产与性能

- custom mesh format；
- texture pipeline；
- resource cache；
- pipeline variants；
- memory budget；
- timing report；
- large scene benchmark。

### M5：高级 VFX

- compute deformation；
- visibility buffer；
- SDF/implicit；
- software BVH path；
- advanced material；
- advanced post。

## 9. 性能预算

在扩展效果前先定义预算：

- draw calls；
- triangles；
- texture bytes；
- HDR/post texture bytes；
- shadow map size；
- PBR samples；
- post passes；
- CPU planning time；
- GPU frame time；
- readback size。

每个 quality profile 必须声明：

- enabled passes；
- sample counts；
- shadow resolution；
- post chain；
- omitted effects；
- backend requirement。

建议初始 interactive 预算：

- 1280×720，DPR 上限 1.5，60 Hz；
- 10,000 instances，250,000 visible triangles，32 batches；
- 4 个直接光，1 个 1536² directional shadow；
- 128 MiB texture，256 MiB 总 renderer 预算；
- p95 core/JS submission ≤3 ms，GPU ≤10 ms；
- 每帧动态 command ≤1 MiB，变更 upload ≤8 MiB。

不能用一个 profile 名称掩盖实际能力差异。

## 10. 验证策略

### 10.1 Golden Scenes

至少固定：

1. Material spheres；
2. shadow corridor；
3. textured PBR；
4. transparent/emissive；
5. instancing stress；
6. post-processing；
7. WebGL2 fallback。

每个场景保存：

- scene hash；
- plan hash；
- backend；
- settings；
- output hash；
- structured query；
- warnings/omissions。

### 10.2 视觉比较

- 基本构图与颜色容差；
- 材质响应差异；
- 阴影稳定性；
- HDR/tone mapping；
- temporal 不参与当前阶段。

### 10.3 能力回执

receipt 必须记录实际执行：

- backend；
- adapter；
- material features；
- light features；
- shadow type；
- IBL type；
- post chain；
- omitted/substituted effects；
- timings；
- output digest。

### 10.4 跨后端视觉容差

跨后端比较不能只看 hash。建议先采用：

- region-masked、tone-mapped 后的 MAE；
- 初始目标约 2/255；
- shadow boundary 等已知差异区域单独 mask；
- 阈值在 capability spike 后校准。

WebGL2 是当前 WebView 的可执行参考实现；WebGPU 必须在可用硬件上通过同一 golden suite，运行时优先级仍保持 WebGPU 第一。

## 11. 主要风险

1. **Shader IR 设计不足**：如果继续手写 WGSL/GLSL，效果增加后会产生语义漂移。
2. **WebGL2 能力高估**：HDR、float texture、depth、MRT、timer 都需要扩展检测。
3. **PBR 成本失控**：多光源、IBL、shadow、post 会迅速增加带宽和 shader 成本。
4. **资源生命周期复杂**：texture、shadow、HDR、post、instance buffer 需要统一 ledger。
5. **输出一致性不足**：不同 backend 的像素差异需要 golden suite，而不是只比较 hash。
6. **范围膨胀**：不能同时做 PBR、path tracing、SDF、animation、asset import。
7. **WebGPU 无法本机验证**：当前 WebView 无 adapter，需要保留 WebGL2 作为可运行参考，并尽早寻找可用 WebGPU 环境。

## 12. 推荐决策

建议先确认以下默认方向：

1. 以 **PBR Material Lab** 为下一个里程碑；
2. 先做共享 Scene/Material/Render Graph/Shader feature mask；
3. WebGPU 作为完整参考后端；
4. WebGL2 作为必须可用的 parity backend，而不是简单降级；
5. 暂不做 time、path tracing、SDF、glTF importer；
6. 不引入第三方引擎、PBR 库或后处理库；
7. 先替换 render-facing model，再实现 M1/M2/M3；
8. M1/M2/M3 通过后，再继续 Agent RSI 和高级 VFX。

在这些方向确认前，不继续堆当前 Demo 的小功能。
