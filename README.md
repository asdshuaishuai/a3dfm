# a3dfm — Agent Operate 3D with Moon

[![Deploy Demo to GitHub Pages](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml/badge.svg)](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml)

**a3dfm**（*Agent Operate 3D with Moon*）是一套完全用 **[MoonBit](https://www.moonbitlang.com/)** 从零编写、面向 AI Agent 操控的确定性 3D 空间引擎——更底层的建模、渲染与物理规则保障引擎，而不是游戏引擎；对它而言静态的内容是空间结构，动态的内容是时空结构。运行于浏览器 **WebAssembly + WebGPU（优先）/ WebGL2（自动降级）**，零第三方 3D 渲染库依赖。

- **在线展厅 Demo（GitHub Pages）**：<https://asdshuaishuai.github.io/a3dfm/>
- **直达第 09 章 · 太阳系天体系统**：<https://asdshuaishuai.github.io/a3dfm/?scene=solar>
- **直达第 10 章 · 机械臂自动化封装产线**：<https://asdshuaishuai.github.io/a3dfm/?scene=assembly>
- **直达第 11 章 · 西海岸鹈鹕骑车**：<https://asdshuaishuai.github.io/a3dfm/?scene=pelican>
- **直达第 12 章 · 史瓦西黑洞**：<https://asdshuaishuai.github.io/a3dfm/?scene=blackhole>
- **未列入目录的第 13 章 · 守望者**（精修暂停，排入 V2.1，只能按地址打开）：<https://asdshuaishuai.github.io/a3dfm/?scene=watcher>

---

## 核心特性

- **纯 MoonBit 引擎内核与运行时**：后端无关的权威世界运行在 `engine.wasm`（Q16.16 定点数状态、单一 `agentfield.metric` 宿主导入）；渲染器、桥接与演示层全部编译为纯 ESM。
- **双后端物理一致的现代管线（WebGPU / WebGL2）**：
  - PBR（GGX / 清漆 / 镜面强度 / 次表面散射 / 折射与深度吸收 / Cutout & Additive 混合）
  - 解析天空辐照度积分、物理天空背景与大气透视（`haze`）
  - PCSS 软影、多盏可移动投影补光（`lampShadows`）、半分辨率间接漫反射 SSAO、GGX 锥采样 SSR、多级 Bloom
  - 静态多样本累积与薄透镜景深（`engine.still`）
- **程序化几何、烘焙与散射扩散**：
  - 内置 `plane / box / sphere / cylinder / capsule / torus / lathe / tube(subdivide+miter) / extrude / grid / merge / sdf` 建模器
  - 骨骼蒙皮（骨骼就是实体，绑定姿态即作者姿态，姿态由轨道驱动、进快照哈希）与逐顶点颜色；两个后端的主光阴影、补光阴影与深度前置通道一并蒙皮
  - BVH 逐顶点烘焙（AO / 曲率 / 厚度）与参数域边缘保持扩散填色（`paint`）
  - 发射器散点体积场（各向同性 / 各向异性 / 对流）与 48³ 程序化 3D 噪声体积场（多次散射、Powder、半分辨率双边上采样）
- **时空结构与天体物质**：`engine.spaceTime` 把一段史瓦西时空挂进场景，每个像素的光线沿零测地线积分，穿过它看到的是场景自己的天空与星场；`engine.celestial` 挂上遵守天体物理规则的吸积盘（开普勒转动、相对论频移与增束、Shakura–Sunyaev 剖面、普朗克颜色）。黑洞是时空结构渲染出来的结果，不是专属组件。
- **确定性时间结构与状态时间**：
  - 整数 tick（60 Hz）闭式轨道（`keys / orbit / spring / noise / relative`）+ 事务暂存/提交/回滚 + 确定性内容哈希
  - `angles` / `wrap` 周期性轨道：一条轨道连续转任意多圈、位置按周期环绕（无尽滚动的路面）
  - Q16.16 定点碰撞粒子与指数间距 Checkpoint 回退
- **面向 Agent 的操控接口**：
  - 强类型原子命令与结构化诊断（`AF101`–`AF317`）、自动生成 [`llms.txt`](llms.txt)、场景 Lint、确定性 `gym` 步进与 Contact Sheet 工具。
  - 批量场景协议 `engine.applyScene({ ops })` / `engine.patchScene({ ops })`：一次调用声明整张场景或增量修改，每个 op 是 `{ method, args }`，整批在一个事务里执行、只提交一次；第一个被拒绝的 op 让整批回滚并点名是第几个，`applyScene` 连 `reset` 一起回滚（失败时原场景、tick、标签原样保留）；单次上限 512 个 op，只收会改动场景的命令。
  - 资源释放 `engine.releaseMesh(id)` / `engine.releaseTexture(id)`：释放没有实体再引用的网格或贴图，返回 `{ code, diagnostics }`；仍被引用的拒绝（`-7` / AF302，点名那个实体）。释放后的槽位被复用——下一次上传或构建取最低的空闲 id；修订内释放的资源在回滚时回来；两个渲染器只为安装清单里的资源保留 GPU 资源。页面演示换章时并不调用它，十二章共用一个资源库（66 / 128 个网格、34 / 64 张贴图、6.2 / 8 MiB）。
  - 规范化回执 `engine.canonicalDigest()`：三份 SHA-256——`worldSha256`（权威世界的版本化字流，每个字段不论默认与否都在）、`installSha256`（安装区加每个被引用网格与贴图的内容字节）、`planSha256`（当前 tick 的计划），由内核里的 MoonBit 实现（`packages/core/fixed/sha256.mbt`，FIPS 向量钉住）计算，同一份状态在任何平台、任何后端上是同一串字节；`applyScene` / `patchScene` 的 `canonical: true`、页面 `deliverPng()` 的回执与 MCP 的回执都带它。按需计算（小场景 3–7 ms，每 MiB 被引用的贴图字节约 50 ms），不在每帧路径上；64 位的 `stateHash` / `planHash` 仍是引擎内部的缓存键与场景的名字。流的定义见 [`docs/deterministic-hash-spec.md`](docs/deterministic-hash-spec.md) §5。
  - 紧凑观察 `engine.observeText()`：只回报相对上一次观察的变化（读的是轨道求值后的状态；数值由 Q16.16 整数按四位小数格式化，同一状态在任何后端打印出同一串字节）；失败的命令只带诊断且不推进基线；帧计划或静帧比当前修订旧时给出 `sync:` 行。参考场景（16 个实体）无变化 91 字节、移动一个实体 155 字节，对照完整 `observe()` 的 11 856 字节。
  - Agent 行为基准 `node scripts/agent/bench.mjs`：十二个只有自然语言规格的任务（建模、时间结构、渲染参数、物理规则各三题）与求值状态上的闭式判据，`mcp` 与 `raw`（批量协议之前的接口形态）两种工具面对照，OpenAI 兼容端点适配器，JSON 与 Markdown 报告；`--selftest` 不联网验证十二个判据。
  - MCP 服务器 `node scripts/agent/mcp.mjs`：零依赖的 stdio JSON-RPC 2.0，双时代（2026-07-28 的每请求 `_meta`，与 2025-11-25 的 `initialize` 握手）；七个工具的 schema 合计约 801 token（预算 1,200），规格按十个专题由 `inspect(topic)` 渐进披露；`--log` 记录会话、`--replay` 按哈希回放校验；`applyScene` 的 `canonical: true` 另带三份 SHA-256 回执，回放一并比对。
  - 受控改进 `engine.rsi(spec)`：把目标写成指标（取景距离、材质与环境字段、拾取命中、lint、物理、间隙），Objective Spec 一次给定、运行中不可改；候选一律在暂存修订上求值，接受才提交、拒绝即回滚，已发布状态、tick 与拾取选中不被触碰；声明式变异算子、确定性参数扫描（`sweep`）、带种子的偏移（`jitter`）与显式提议（`set`），预算与接受策略写在 Spec 里；同 Spec 同种子得到逐位相同的历史，无头、不读像素。入口：`node scripts/agent/agent.mjs rsi scene.mjs --spec spec.json`、MCP 的 `rsi` 工具与页面的“静态 RSI”按钮，跑的是同一个循环。

---

## 12 阶内置演示展厅

打开在线展厅后可通过左侧目录或 `?scene=<id>` 直达任一章节：

| 章节 | 场景 ID | 展示能力 |
| --- | --- | --- |
| 01 | `studio` | 静态构图、金属度/粗糙度 PBR 矩阵、清漆、次表面散射、天空辐照度与软影 |
| 02 | `lens` | 光学纵深柱阵、相机轨道推拉、32spp 薄透镜景深静帧 |
| 03 | `forge` | `lathe / tube / extrude / sdf` 程序化建模、BVH 烘焙 AO、边缘保持扩散填色与视差凹凸 |
| 04 | `gallery` | 3 盏移动投影补光、折射吸收玻璃体、三档粗糙度 SSR 锥反射、镂空光栅与加色光幕 |
| 05 | `orrery` | 天文浑天仪：父子层级变换、全部 5 类确定性轨道与 UV 刻度环 |
| 06 | `physics` | 声明式静/动碰撞体、定点碰撞粒子弹跳休眠与各向异性散点场薄雾 |
| 07 | `atmosphere` | 舷窗俯瞰 48³ 程序化噪声体积云海、4 八度多次散射、半分辨率双边上采样与三轨追光 |
| 08 | `atrium` | 终章时空光追中庭：动态水池 `updateMesh` + 焦散 + SSR + 体积晨雾 + 32spp DoF |
| 09 | `solar` | 太阳系天体系统：开普勒方程 3D 椭圆倾角轨道（全员逆时针公转、太阳居焦点、$T \propto a^{3/2}$ 递减，相位取 2026 年 12 月），自转轴取 IAU WGCCRE 2009 真实自转极——金星 178.8°、天王星 97.7°、冥王星 112.8° 逆向自转，卫星绕各自轨道法线潮汐锁定，运镜每圈降至金星上方俯视其顺时针转动；四大巨行星环系与 660 颗 3D 小行星带 |
| 10 | `assembly` | 工业机械臂自动化封装产线：标准化厂房（波纹彩钢墙、钢构屋架、三盏高棚灯、卷帘门与高窗带）内的双轨流水线，4 轴逆运动学（IK）多关节机械臂与气动平行夹爪同步抓取装盒、龙门封箱与激光扫码；黄色安全围栏、三色安灯、HMI 控制柜、托盘货架与地面标线按真实车间布置；本章以 2× 内部分辨率（`final` 档 1536×960）渲染，并默认按帧时间自动选择质量档 |
| 11 | `pelican` | 西海岸 · 鹈鹕骑车：太平洋海岸公路上，系红领巾的鹈鹕蹬着青色巡航车。鹈鹕是**引擎骨架上的一个蒙皮网格**（5551 顶点 / 9116 三角形，页面层只在 tick 0 写一次，绑在 21 根隐藏的骨骼实体上；每条通道是一条每拍一个键的循环轨道，由引擎在任意 tick 直接求值，循环 720 tick 首尾一致）：圆润躯干、S 形粗颈、会眨眼的眼睑、长喙与下垂喉囊、层叠覆羽与黑色飞羽、飘动的围巾、按两连杆逆运动学蹬车的双腿与踩在踏板上的蹼足；羽毛、喙、喉囊、领巾与眼睛画在同一张程序化皮肤贴图集上（颜色 1024×512 + 法线、粗糙度、自发光各 512×256）；自行车由车架、镀铬件、轮胎、轮辐、曲柄五个网格组成，车轮每 120 tick 恰转两圈、曲柄每 180 tick 两圈（齿比 1.5），踏板始终在曲柄末端，路面滚动距离严格等于轮缘滚过的弧长；噪声源体积场做云带，三分之四侧的暖色主光加冷色补光，长焦镜头跟随拍摄 |
| 12 | `blackhole` | 黑洞 · 史瓦西时空：黑洞不是专属组件或专属着色器——`engine.spaceTime` 把一段史瓦西时空挂在载体实体上，每个像素的光线沿零测地线做 RK4 积分（阴影半径 2.598 倍视界半径，Synge 闭式解，误差 < 0.02 px）；穿过结构看到的是**场景自己的天空**（跟着环境光、灯光方向与 `starField` 变），`engine.celestial` 挂上的吸积盘是沿光线采样的天体物质：星场弯成爱因斯坦环，吸积盘远侧的像弯到阴影上下；薄盘自 ISCO（3 倍视界半径）起按开普勒速率转动，迎面一侧因相对论多普勒增束与引力红移更亮更蓝，按普朗克黑体谱着色（`celestialDisk` 判据逐像素对独立 Binet 轨道参考，平均显示误差 ≤ 0.3 级；`spaceTime` / `celestialDisk` / `structureSky` 判据对照 Synge 闭式解与页面里的参考图） |
| 13（未列入目录） | `watcher` | 守望者 · 程序化角色（**按参考图还没有达标，2026-12-11 起从目录里隐藏**，只能用 `?scene=watcher` 打开；差距评估与方案见[下一版设计文档 §17.38](docs/agentfield-next-version-design.md)）：星夜露台上的类人角色，完全由页面层的参数面片写成——开襟长外套、百褶裙、成缕的长发和一张逐纹素画出来的脸，五个网格绑在一副 24 根骨骼上；姿态是闭式的（双脚钉地、两段逆运动学解膝与肘、抬手指星、裙摆与头发慢一拍、眨眼、提灯闪烁）。露台铺着石板，立着车削的圆柱和一台指向星空的黄铜望远镜。引擎没有为它新增任何机制。 |

---

## 设计边界、一致性说明与实测基准

**v0.1 收尾（2026-12-04）**：当前目标已达成——初级建模、时空结构的动画效果、游戏制作的基础能力（现阶段指骨骼动画，以及动植物和人物的精细化建模）。遗留问题已写进 V2 计划，V2 的开发近期起步，见[下一版设计文档 §18](docs/agentfield-next-version-design.md)与 [V2 路线图](docs/agentfield-v2-roadmap.md)。

为避免概念混淆，明确当前 v0.1（Protocol 46 / Plan 47）的工程边界与实测结果：

1. **确定性真值与 PNG 回执的区别**：
   - `stateHash` / `planHash` 由 `engine.wasm` 内的 Q16.16 定点权威世界产生，跨浏览器、跨 GPU 逐位一致；内部采用高速 64 位非密码学乘法摘要（详见 [`docs/deterministic-hash-spec.md`](docs/deterministic-hash-spec.md)），用于变更检测、缓存键与确定性回归，不作为密码学防篡改签名。
   - 导出的 PNG 回执中的 `output.sha256` 是对本次生成的 PNG 文件字节流计算的标准 SHA-256，用于验证交付文件完整性；跨机器复现一致性请比对同回执中的 `stateHash` 与 `planHash`。
2. **双后端“物理一致”的精确粒度**：
   - 并非跨 WebGPU / WebGL2 逐像素 bit-exact，而是通过 `scripts/check/gpu.mjs` 中的 **59 项解析物理判据（双后端共 118 项，线性辐射度与几何闭式解容差 1%–5%，0 失败）** 以及两档像素比对容差门禁（无贴图场景平均色差 `≤ 0.5/255` 且 `≥ 99%` 在 16 级内；带贴图场景因硬件 mip 舍入差异为 `≤ 8/255` 且 `≥ 88%` 在 16 级内）。
   - Agent 决策所依赖的 `applyScene()`、`patchScene()`、`observe()`、`observeText()`、`query()`、`lint()`、`checkPhysics()`、`rsi()` 与 `renderPlan()` 全部来自 `engine.wasm`，与 GPU 后端无关。
3. **两类扩散能力的状态区分**：
   - **已交付可用**：2D 参数域几何引导边缘保持扩散填色（`engine.paint`）与 3D 散点/噪声体积场（`engine.scatter`：`isotropic / anisotropic / advect / noise`），均为纯确定性数学算子并通过双后端物理判据。
   - **实验性研究**：`packages/core/ml/ml_diffusion.mbt` 中的 727 参数学习型扩散网络目前处于实验阶段（实测未达到替代固定扩散算子的质量门槛），不参与场景渲染。
4. **当前空间、资源与事务边界**：
   - **空间范围**：权威坐标是 Q16.16 定点（最小步长 `1.526e-5`）；实体、相机与主光的世界位置以 `Int64` 存放，量程 ±2^30 单位，相机离开 ±16 的盒子后，计划里的位置改以吸附到整单位的相机位置为原点（V2 工作包 3.1，2026-12-06）。粒子、碰撞体与散点场写在一个 32 位的锚帧里（`engine.anchor`，±16 的盒子），锚可以放在世界任何地方；一个世界只有一个锚，相距更远的多处交互内容等 3.2 的分块，见 [V2 架构路线图](docs/agentfield-v2-roadmap.md)。
   - **事务回滚**：`engine.transact()` 与 `beginRevision/rollbackRevision` 覆盖 `World` 状态、实体标签以及事务内新建的网格/贴图配额（失败回滚自动回收 ID 与字节配额，双后端 GPU 缓存按内容哈希校验）。
   - **数值校验**：任何不是数的值——`NaN`、`Infinity`、字符串、缺分量的向量、超出 Int32 的整数——在每条命令入口被拒绝（`-5` / `-6`）且不触碰状态，诊断点名参数（`AF202`）；在此之前 `cameraFocal([0, 6, NaN])` 会把相机放到目标正上方并返回 0。
   - **测试分层**：`npm test` 与 GitHub Actions 自动运行 119 项 MoonBit 内核测试 + 210 项无头 Node 桥接/协议/契约/场景回归测试（含时空结构与天体物质的校验、哈希、替换与删除保护，周期性轨道（`angles` / `wrap`）的取模边界与循环接缝，骨骼蒙皮的调色板闭式值、阴影随骨骼转动与重建的场景找回自己装饰过的网格，第 11 章断言轮缘弧长等于路面行程、踏板始终在曲柄末端、鹈鹕的闭式生成器在全部 720 个 tick 上有限且循环首尾逐位一致、引擎骨架上的鹈鹕对它逐部件不超出上界（刚体件与双眼精确）、脚始终落在踏板上、皮肤贴图集每个纹素不透明且色阶行是整行纯色、法线贴图逐纹素为单位向量、自发光贴图只在口腔区域亮且喉深舌亮、收拢成点的环各自只有一个法线、循环接缝逐实体重合、十二章共用一个资源库仍不超限，两个渲染器的自定义网格表随内核上限（128）而不是写死的 64，非数值输入在每条命令入口被拒绝且不触碰状态，`closed / caps / miter` 等布尔构建标志按给定值读取）（含无头构建第 09 章断言各行星自转轴等于 IAU 自转极且金星逆向、第 10 章断言场景预算、地坪以外的材质不参与屏间反射、皮带与产品同速、搬运全程产品落在夹爪中心）（含 `llms.txt` 与 schema 逐字节同步门禁）；GPU 着色器与双后端像素/物理验证由 `scripts/check/gpu.mjs` 在 SwiftShader 与真机上执行。
5. **实测性能基准**：
   - **CPU 计划求值与分组**（`node scripts/check/plan-bench.mjs`，Node 22）：16 实体静态 `66 µs/帧`；64 实体静态 `242 µs/帧`；64 实体全动态 `625 µs/帧`。
   - **真实核显帧时间**（Intel UHD Graphics 730，Mesa 24.3.0，768×480 `final` 档，WebGPU 30 帧中位数）：`solar` `9.3 ms`、`forge` `16.7 ms`、`studio` `16.8 ms`、`physics` `19.9 ms`、`atmosphere` `20.3 ms`、`pelican` `24.6 ms`、`blackhole` `28.0 ms`（960×600，内部分辨率 1.25×；逐像素零测地线积分的代价随像素数线性增长）、`atrium` `35.1 ms`、`orrery` `45.8 ms`、`lens` `48.8 ms`、`gallery` `61.9 ms`（重 SSR 场景优化见 [V2 路线图](docs/agentfield-v2-roadmap.md)）。各值记录于 2026-12-02 至 12-04 的不同轮次；2026-12-04 的低角度软阴影返工让主通道在真机上变慢（参考场景 `shadowSoftness` 0.8 下 WebGL2 约 +47%、WebGPU 约 +20%，硬阴影不变）；2026-12-05 的降本（尺子是 `node scripts/check/gpu.mjs cost`，300 帧中位数）把同一场景软阴影 0.8 下的整帧从 5.9 / 5.9 ms 降到 4.6 / 4.8 ms（WebGL2 / WebGPU；硬阴影 3.6 / 3.4 ms 不变）。上表没有按这两次改动重测，请当作量级而不是当前值。

---

## 目录结构

```text
a3dfm/
├── moon.mod                 # MoonBit 模块清单（asdshuaishuai/a3dfm）
├── package.json             # 根级脚本入口（check / build / test / dev / llms / agent / mcp）
├── llms.txt                 # Agent API 规格（自动生成，按专题分组，末尾带场景模板与自修复示例）
├── SKILL.md                  # Agent 技能文件：MCP 工作流与常见陷阱
├── packages/                # 引擎核心模块（纯引擎，零演示代码）
│   ├── core/                #   后端无关权威世界（fixed / assets / ml / world / protocol / time / sim / scatter）
│   ├── wasm/                #   Wasm ABI 出口（编译为 demo/web/engine.wasm）
│   └── runtime/             #   纯 JS/ESM 运行时（ffi / authoring / renderer[webgpu & webgl2] / bridge）
├── demo/                    # 独立演示工程与静态展厅
│   ├── src/                 #   暗色展厅外壳与 01–12 展示章节（编译为 demo/web/demo.js）
│   └── web/                 #   静态站点入口（index.html / style.css）
├── docs/                    # 中文设计与演进文档（见 docs/README.md）
├── scripts/                 # 工具链：dev / check / agent
├── tests/                   # Node 领域自动化测试（210 项）
└── .github/workflows/deploy-pages.yml
```

---

## 本地构建与运行

环境要求：**MoonBit CLI**（`moon`）与 **Node.js 22+**。

```sh
npm run check   # 全目标类型检查
npm run build   # 编译 engine.wasm / runtime.js / demo.js 并复制到 demo/web/
npm run dev     # 启动本地展厅服务：http://127.0.0.1:4173/
npm test        # 完整门禁：格式检查 → MoonBit 测试 → Release 构建 → Node 测试
```

---

## License

本项目采用 **[GNU Affero General Public License v3.0（AGPL-3.0-only）](LICENSE)** 强传染性开源协议：任何分发、修改或通过网络/Web 服务向用户提供本引擎衍生作品的商业或非商业项目，均须在同等 AGPL-3.0 协议下完整公开其源代码。页面页脚的「源代码」指向构建该页面的那个提交。

### 第三方软件与声明

发布的 `demo/web`（`engine.wasm`、`runtime.js`、`demo.js`）里有两样不属于本项目的东西。本项目的 AGPL 不能代替它们的许可义务，所以随发布物一同给出声明：

- **MoonBit 标准库**（[moonbitlang/core](https://github.com/moonbitlang/core)）：Apache License 2.0，每个源文件带 International Digital Economy Academy 的版权头，它自己的 `NOTICE` 里是改编自 fdlibm、V8、Go、musl、FreeBSD 的那些部分的归属。按 Apache-2.0 第 4(a)、4(c)、4(d) 条，发布物附上许可证副本（`licenses/Apache-2.0.txt`）与上游 NOTICE（见 [NOTICE](NOTICE)）。
- **MoonBit 编译器的运行时**：编译器在它生成的代码里嵌入的那部分。编译器按 MoonBit Public Source License 授权，其「编译器例外」允许嵌入部分按 MIT 传达；`NOTICE` 里引用了这条例外并附 MIT 全文。

声明随发布物放在三个地方：

- **站点根的原文**：`LICENSE`（项目的 AGPL）、`NOTICE`（上游 NOTICE 原文、编译器例外与 MIT 全文）、`licenses/Apache-2.0.txt`。页面页脚的「许可全文」「第三方软件声明」打开的是显示同一份文字的页面（`license.html`、`notice.html`），页面上可以下载原文；「源代码」指向构建该页面的那个提交。
- **每个发布物自身**：两个 JS 文件开头是一段许可注释，`engine.wasm` 末尾是一个名为 `license` 的自定义节（引擎忽略自定义节，去掉它之后与构建输出逐字节相同，`tests/license.test.mjs` 守着这一点）。
- **仓库里的参考副本**：[NOTICE](NOTICE) 与 [licenses/Apache-2.0.txt](licenses/Apache-2.0.txt)。站点上发布的那份由 `npm run build` 从**构建它的那套工具链**现场生成（`scripts/dev/licenses.mjs`），因为 `moon` 总是安装最新的标准库，不同版本的 NOTICE 不一样；`npm run licenses` 检查仓库里的副本覆盖了已安装工具链的全部声明，`node scripts/dev/licenses.mjs --write` 重新生成。
