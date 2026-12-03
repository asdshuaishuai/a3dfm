# a3dfm — Agent Operate 3D with Moon

[![Deploy Demo to GitHub Pages](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml/badge.svg)](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml)

**a3dfm**（*Agent Operate 3D with Moon*）是一套完全用 **[MoonBit](https://www.moonbitlang.com/)** 从零编写、面向 AI Agent 操控的确定性 3D 空间渲染引擎，运行于浏览器 **WebAssembly + WebGPU（优先）/ WebGL2（自动降级）**，零第三方 3D 渲染库依赖。

- **在线展厅 Demo（GitHub Pages）**：<https://asdshuaishuai.github.io/a3dfm/>
- **直达第 09 章 · 太阳系天体系统**：<https://asdshuaishuai.github.io/a3dfm/?scene=solar>
- **直达第 10 章 · 机械臂自动化封装产线**：<https://asdshuaishuai.github.io/a3dfm/?scene=assembly>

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
  - BVH 逐顶点烘焙（AO / 曲率 / 厚度）与参数域边缘保持扩散填色（`paint`）
  - 发射器散点体积场（各向同性 / 各向异性 / 对流）与 48³ 程序化 3D 噪声体积场（多次散射、Powder、半分辨率双边上采样）
- **确定性时间结构与状态时间**：
  - 整数 tick（60 Hz）闭式轨道（`keys / orbit / spring / noise / relative`）+ 事务暂存/提交/回滚 + 确定性内容哈希
  - Q16.16 定点碰撞粒子与指数间距 Checkpoint 回退
- **面向 Agent 的操控接口**：
  - 强类型原子命令与结构化诊断（`AF101`–`AF316`）、自动生成 [`llms.txt`](llms.txt)、场景 Lint、确定性 `gym` 步进与 Contact Sheet 工具。

---

## 10 阶内置演示展厅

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
| 09 | `solar` | 太阳系天体系统：开普勒方程 3D 椭圆倾角轨道（全员逆时针公转、太阳居焦点、$T \propto a^{3/2}$ 递减）、金星 177.4° 超慢逆向自转、解耦轨道锚点与海卫一逆行卫星、四大巨行星环系与 660 颗 3D 小行星带 |
| 10 | `assembly` | 工业机械臂自动化封装产线：双轨滚动传送带、4 轴逆运动学（IK）多关节机械臂与气动双指平行夹爪同步抓取装盒、龙门自动压合封箱与激光扫码站 |

---

## 设计边界、一致性说明与实测基准

为避免概念混淆，明确当前 v0.1（Protocol 44 / Plan 45）的工程边界与实测结果：

1. **确定性真值与 PNG 回执的区别**：
   - `stateHash` / `planHash` 由 `engine.wasm` 内的 Q16.16 定点权威世界产生，跨浏览器、跨 GPU 逐位一致；内部采用高速 64 位非密码学乘法摘要（详见 [`docs/deterministic-hash-spec.md`](docs/deterministic-hash-spec.md)），用于变更检测、缓存键与确定性回归，不作为密码学防篡改签名。
   - 导出的 PNG 回执中的 `output.sha256` 是对本次生成的 PNG 文件字节流计算的标准 SHA-256，用于验证交付文件完整性；跨机器复现一致性请比对同回执中的 `stateHash` 与 `planHash`。
2. **双后端“物理一致”的精确粒度**：
   - 并非跨 WebGPU / WebGL2 逐像素 bit-exact，而是通过 `scripts/check/gpu.mjs` 中的 **49 项解析物理判据（双后端共 98 项，线性辐射度与几何闭式解容差 1%–5%，0 失败）** 以及两档像素比对容差门禁（无贴图场景平均色差 `≤ 0.5/255` 且 `≥ 99%` 在 16 级内；带贴图场景因硬件 mip 舍入差异为 `≤ 8/255` 且 `≥ 88%` 在 16 级内）。
   - Agent 决策所依赖的 `observe()`、`query()`、`lint()`、`checkPhysics()` 与 `renderPlan()` 全部来自 `engine.wasm`，与 GPU 后端无关。
3. **两类扩散能力的状态区分**：
   - **已交付可用**：2D 参数域几何引导边缘保持扩散填色（`engine.paint`）与 3D 散点/噪声体积场（`engine.scatter`：`isotropic / anisotropic / advect / noise`），均为纯确定性数学算子并通过双后端物理判据。
   - **实验性研究**：`packages/core/ml/ml_diffusion.mbt` 中的 727 参数学习型扩散网络目前处于实验阶段（实测未达到替代固定扩散算子的质量门槛），不参与场景渲染。
4. **当前空间、资源与事务边界**：
   - **空间范围**：当前权威坐标采用 Q16.16 定点并主动限幅在 `±16.0` 世界单位（最小步长 `1.526e-5`），面向中小型展台与归一化场景；**大世界扩展（64 位 `Q32.32` + 相机相对浮动原点）已列入 [V2 架构路线图](docs/agentfield-v2-roadmap.md)**。
   - **事务回滚**：`engine.transact()` 与 `beginRevision/rollbackRevision` 覆盖 `World` 状态、实体标签以及事务内新建的网格/贴图配额（失败回滚自动回收 ID 与字节配额，双后端 GPU 缓存按内容哈希校验）。
   - **测试分层**：`npm test` 与 GitHub Actions 自动运行 101 项 MoonBit 内核测试 + 104 项无头 Node 桥接/协议/契约测试（含 `llms.txt` 与 schema 逐字节同步门禁）；GPU 着色器与双后端像素/物理验证由 `scripts/check/gpu.mjs` 在 SwiftShader 与真机上执行。
5. **实测性能基准**：
   - **CPU 计划求值与分组**（`node scripts/check/plan-bench.mjs`，Node 22）：16 实体静态 `66 µs/帧`；64 实体静态 `242 µs/帧`；64 实体全动态 `625 µs/帧`。
   - **真实核显帧时间**（Intel UHD Graphics 730，Mesa 24.3.0，768×480 `final` 档，WebGPU 30 帧中位数）：`solar` `9.3 ms`、`forge` `16.7 ms`、`studio` `16.8 ms`、`physics` `19.9 ms`、`atmosphere` `20.3 ms`、`atrium` `35.1 ms`、`orrery` `45.8 ms`、`lens` `48.8 ms`、`gallery` `61.9 ms`（重 SSR 场景优化见 [V2 路线图](docs/agentfield-v2-roadmap.md)）。

---

## 目录结构

```text
a3dfm/
├── moon.mod                 # MoonBit 模块清单（asdshuaishuai/a3dfm）
├── package.json             # 根级脚本入口（check / build / test / dev / llms / agent）
├── llms.txt                 # Agent API 规格（自动生成）
├── packages/                # 引擎核心模块（纯引擎，零演示代码）
│   ├── core/                #   后端无关权威世界（fixed / assets / ml / world / protocol / time / sim / scatter）
│   ├── wasm/                #   Wasm ABI 出口（编译为 demo/web/engine.wasm）
│   └── runtime/             #   纯 JS/ESM 运行时（ffi / authoring / renderer[webgpu & webgl2] / bridge）
├── demo/                    # 独立演示工程与静态展厅
│   ├── src/                 #   暗色展厅外壳与 01–09 渐进场景（编译为 demo/web/demo.js）
│   └── web/                 #   静态站点入口（index.html / style.css）
├── docs/                    # 中文设计与演进文档（见 docs/README.md）
├── scripts/                 # 工具链：dev / check / agent
├── tests/                   # Node 领域自动化测试（104 项）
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

本项目采用 **[GNU Affero General Public License v3.0 (AGPL-3.0)](LICENSE)** 强传染性开源协议：任何分发、修改或通过网络/Web 服务向用户提供本引擎衍生作品的商业或非商业项目，均须在同等 AGPL-3.0 协议下完整公开其源代码。
