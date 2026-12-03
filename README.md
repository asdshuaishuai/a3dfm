# a3dfm — Agent Operate 3D with Moon

[![Deploy Demo to GitHub Pages](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml/badge.svg)](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml)

**a3dfm**（*Agent Operate 3D with Moon*）是一套完全用 **[MoonBit](https://www.moonbitlang.com/)** 从零编写、面向 AI Agent 操控的确定性 3D 空间渲染引擎，运行于浏览器 **WebAssembly + WebGPU（优先）/ WebGL2（自动降级）**，零第三方 3D 渲染库依赖。

- **在线展厅 Demo（GitHub Pages）**：<https://asdshuaishuai.github.io/a3dfm/>
- **直达第 09 章 · 太阳系天体系统**：<https://asdshuaishuai.github.io/a3dfm/?scene=solar>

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

## 9 阶内置演示展厅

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
| 09 | `solar` | 太阳系天体系统：太阳日冕与中心光照、八大行星与卫星、土星卡西尼环与天王星垂直环、谷神星/冥王星/阋神星、660 颗 3D 主小行星带与柯伊伯带 |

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
