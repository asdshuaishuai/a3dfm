# a3dfm — Agent Operate 3D with Moon

[![Deploy Demo to GitHub Pages](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml/badge.svg)](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml)

**a3dfm**（*Agent Operate 3D with Moon*）是一套完全用 **[MoonBit](https://www.moonbitlang.com/)** 从零编写的确定性 3D 引擎。**正式定位**（用户，2026-12-25）：**以时空结构为基础、扩散填充为核心的底层 3D 建模、渲染与设计引擎**——类 Blender 与 three.js 那一类，而不是游戏引擎；对它而言静态的内容是空间结构，动态的内容是时空结构；AI Agent 用类型化的命令与轨道在它上面搭确定性的场景。运行于浏览器 **WebAssembly + WebGPU（优先）/ WebGL2（自动降级）**，零第三方 3D 渲染库依赖。

- **在线展厅 Demo（GitHub Pages）**：<https://asdshuaishuai.github.io/a3dfm/>
  - 展厅页面的引擎（两个 wasm 构建）从发布标签在 CDN 上的 `dist/` 取——地址写在 `demo/web/index.html` 里，发版时换成新引擎版本的标签——标签就是版本号（现在是 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.25/dist/`，线上展厅加载的也是它），页面自己只带页面层的代码；仓库里 `npm run dev` 跑的是你这次检出的构建。
- **直达第 09 章 · 太阳系天体系统**：<https://asdshuaishuai.github.io/a3dfm/?scene=solar>
- **直达第 10 章 · 机械臂自动化封装产线**：<https://asdshuaishuai.github.io/a3dfm/?scene=assembly>
- **直达第 11 章 · 西海岸鹈鹕骑车**：<https://asdshuaishuai.github.io/a3dfm/?scene=pelican>
- **直达第 12 章 · 史瓦西黑洞**：<https://asdshuaishuai.github.io/a3dfm/?scene=blackhole>
- **直达第 13 章 · 暮光港湾 · 浮光之城**：<https://asdshuaishuai.github.io/a3dfm/?scene=city>
- **直达第 14 章 · 黑龙尼德霍格与世界之树**：<https://asdshuaishuai.github.io/a3dfm/?scene=yggdrasil>
- **直达第 15 章 · 雨夜奥丁阻击战 · 父亲断后**：<https://asdshuaishuai.github.io/a3dfm/?scene=rain>
- **直达第 16 章 · 工业级法兰圈 · 精密机加工**：<https://asdshuaishuai.github.io/a3dfm/?scene=flange>
- **当前引擎版本 `alpha.26.12.25`**（预发布；引擎按年月日发布，版本号就是标签；agent 插件追随它，版本号是引擎版本加序号）：引擎产物在 [`alpha.26.12.25`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.25)（`engine-gc.wasm`、`engine.wasm`、`runtime.js` 与 `SHA256SUMS`——也在这个标签的树里的 `dist/` 下——以及 `llms.txt`、许可文本与 `quickstart.zip`），agent 插件在 [`alpha.26.12.25.ver1`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.25.ver1)（`a3dfm-plugin-alpha.26.12.25.ver1.zip`：命令行 + MCP 服务器 + 技能 + 钩子 + 判据，不内置引擎）；完整的[《使用说明》](docs/usage.md)。版本号、兼容窗口与发布做法在[《分支与发布》](docs/branches-and-releases.md)，每一次发布了什么在[《发布记录》](docs/releases.md)。

**当前版本**（Protocol 74 / Plan 75，2026-12-24；`main`、`dev` 与归档分支在同一条基线上——2026-12-24，用户定分支的当前基线是一条；此前这次发布算一个里程碑，`main` 合入了它之后的第 15 章九镜头版、它的加强与这次发布，展厅随之重新部署）：V2.1 开发计划已闭合——阶段一的建模机制（资产预算、骨架声明与绑定、细分与拓扑报告、雕刻、UV 参数域、新轨道与逆运动学）和阶段二的风格化着色都在 `main` 上，其后的加固与深化也在：稳健几何内核、两套着色器的孪生测试与只有一个来源的光照核心、精确的颜色管线与能量守恒的 BRDF（可选）、成本模型、带成本与解析辐射度的逆设计、场景的固化与加载、两个引擎构建、不改画面的块级剔除；每个工作包的终态、读数与留给下一版的输入见 [V2.1 开发计划](docs/archive/v2.1-dev-plan.md) 第十一节；V2 各工作包的进度、剩余内容与 **V2 新计划**（游戏级建模、高清化与多元化建模、引擎内的 3DGS、骨架绑定进引擎）都在[一页纸](docs/agentfield-status-and-plan.md)；游戏级建模的差距评估在[下一版设计文档 §17.38](docs/agentfield-next-version-design.md)。V2 是开发阶段的代号，不是版本号；从 `alpha.26.12.23`（2026-12-23）起引擎按年月日发布、版本号就是标签，agent 插件追随它（`alpha.26.12.23.ver1`）；此前的几次发布按用户的决定删除、从头再来。怎么用见[《使用说明》](docs/usage.md)。

---

## 怎么用

完整的说明在[《使用说明》](docs/usage.md)（随发布物一起发）。三条路：

- **接进网页**：引擎是个普通的 web 依赖包，三种引入任选，接好以后写法一样。**CDN**——页面里一行 import map，指向 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.25/dist/`；**npm**——`npm install https://github.com/asdshuaishuai/a3dfm/archive/refs/tags/alpha.26.12.25.tar.gz`（从 GitHub 的引擎标签装，纯 HTTPS，不需要发包），引擎在 `node_modules/a3dfm/dist/`；**离线**——从[引擎的发布页](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.25)下载 `engine-gc.wasm`、`engine.wasm` 与 `runtime.js` 放进工程。`load_agent_field` 加载引擎（有 WasmGC 的设备取 `engine-gc.wasm`，其余取 `engine.wasm`），WebGPU 优先、WebGL2 回落，一帧是 `renderAt` → `build_render_graph` → `render` 三步。写法见《使用说明》第 2.1 节与[插件的 README](plugin/README.md)；让 agent 替你接：`node plugin/bin/a3dfm.mjs engine install`。
- **给 MoonBit 工程**：引擎的 wasm 包在 MoonBit 的包管理（mooncakes.io）上——`asdshuaishuai/a3dfm@0.0.0-alpha.26.12.25`，预发布，2026-12-24 推上去；只支持 wasm（`wasm`、`wasm-gc`）。写法见《使用说明》第 1.4 节（三步，`moon.work` 那一步不能省）。
- **让 agent 搭场景**：用 agent 插件——`plugin/` 目录，按 [Agent Plugins](https://agent-plugins.org/) 标准，发布时打成 `a3dfm-plugin-<插件版本>.zip`，挂在插件标签的发布页上（[`alpha.26.12.25.ver1`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.25.ver1)）。把插件目录交给支持这个标准的客户端，或手工把 `node <plugin>/bin/a3dfm.mjs mcp` 配进 MCP 客户端。插件追随引擎的一个版本、兼容窗口里更旧的几个（至多共 5 个；`plugin/engine.json`）而不内置它：项目里的引擎在窗口里就原地用（比跟随的版本旧的，`a3dfm engine install` 按需升上去），在窗口外就拒绝并提醒 agent 该升级哪一边，在引擎仓库自己的检出里则核对构建的 ABI；工具从工程自己的依赖管理里拿引擎（npm 工程、CDN 页面、离线打进工程的文件各走各的），还没有就由 `a3dfm engine install` 按工程的方式集成进去。搭场景的工作流在 [`plugin/skills/a3dfm-scene-authoring/SKILL.md`](plugin/skills/a3dfm-scene-authoring/SKILL.md)，改引擎的在 [`plugin/skills/a3dfm-engine-change/SKILL.md`](plugin/skills/a3dfm-engine-change/SKILL.md)（规范卡、轮次与钩子），每条命令的规格在 [`llms.txt`](llms.txt)，判据与规范在[四条基准线](docs/baselines-and-repair-workflow.md)。
- **从源码构建**：见下文“本地构建与运行”。

---

## 核心特性

- **纯 MoonBit 引擎内核与运行时**：后端无关的权威世界运行在引擎的 wasm 里（Q16.16 定点数状态、单一 `agentfield.metric` 宿主导入）——同一份源码构建两次，需要 WasmGC 的 `engine-gc.wasm` 与普通 WebAssembly 的 `engine.wasm`，页面按设备取其一，两者给出的摘要、计划与产物逐字节相同；渲染器、桥接与演示层全部编译为纯 ESM。
- **双后端物理一致的现代管线（WebGPU / WebGL2）**：
  - PBR（GGX / 清漆 / 镜面强度 / 材质散射 / 双界面折射与内散射 / 高度场的视差遮挡 / Cutout & Additive 混合）
  - 解析天空辐照度积分（按法线查表，以相机为参考）、物理天空背景与星空、大气透视（`haze`）、自动曝光、大气壳（`engine.shell`）
  - PCSS 软影、跟随可见内容的阴影盒、多盏可移动投影补光（`lampShadows`）、SSAO、参数通道加半分辨率追踪的 SSR、多级 Bloom、屏幕空间宽线
  - 风格化着色（V2.1）：`shading: "toon"` 与 `toonSoftness`、屏幕空间描边 `engine.outline`、`lightRamp` 色阶贴图、各向异性高光、材质折射率 `engine.ior`；默认参数下每一帧与之前逐字节相同
  - 质量杠杆：后期抗锯齿与法线方差高光抗锯齿、`ssrDenoise`、`aoBilateral`、`volumeDenoise`、播放中的薄透镜景深（`environment({ aperture, focus })`）、静态多样本累积（`engine.still`）；页面三档质量加自动档
- **程序化几何、烘焙与散射扩散**：
  - 内置 `plane / box / sphere / cylinder / capsule / torus / lathe / tube(subdivide+miter) / extrude / grid / merge / sdf / petal / ripple / polyline` 建模器；网格与贴图可以释放（`releaseMesh` / `releaseTexture`）
  - 骨骼蒙皮（骨骼就是实体，绑定姿态即作者姿态，姿态由轨道驱动、进快照哈希）与逐顶点颜色；两个后端的主光阴影、补光阴影与深度前置通道一并蒙皮；V2.1 的骨架声明 `engine.skeleton`、自动绑定 `engine.bind`（空气缝门控、测地距离权重、刚性连通块）与 `engine.skeletonReport`（关节限位与 ±30° 探针）已在引擎里，页面改用它们（K1）尚未做
  - BVH 逐顶点烘焙（AO / 曲率 / 厚度）与参数域多重网格扩散填色（`paint`，零渗色）
  - V2.1 建模机制：资产预算两档（`engine.assetBudget`：默认档 / 主角档 6 万顶点、4096² 贴图、150 骨、500 轨）；Catmull-Clark 细分 `engine.subdivide` 与拓扑报告 `engine.meshTopology`（按位置焊接：建造器为 UV 接缝复制的顶点算同一处的一个顶点，接缝留在 UV 里，不裂也不起折痕）；雕刻笔刷 `engine.sculpt`、发丝与线缆 `engine.strand`、布料 `engine.drape`；UV 参数域 `engine.unwrap`（切缝 + LSCM + 货架装箱）与 `engine.uvCharts`
  - 发射器散点体积场（各向同性 / 各向异性 / 对流，可跨 tick 延续）与 48³ 程序化 3D 噪声体积场（体积法线着色、多次散射、Powder、半分辨率去格纹）；体积与几何互相投影
- **时空结构与天体物质**：`engine.spaceTime` 把一段史瓦西时空挂进场景，每个像素的光线沿零测地线积分，穿过它看到的是场景自己的天空与星场；`engine.celestial` 挂上遵守天体物理规则的吸积盘（开普勒转动、相对论频移与增束、Shakura–Sunyaev 剖面、普朗克颜色）。黑洞是时空结构渲染出来的结果，不是专属组件。
- **大世界与帧路径**：世界位置是 `Int64`（量程 ±2^30 单位），渲染原点跟随相机，交互内容住在一个可以放在任何地方的锚的 ±16 盒子里；实体预算由作者声明（四档 64 / 256 / 1024 / 4096）；计划分 `draws` 与 `culled` 两段，静止的实体帧间不重算，快照哈希按部分合成。
- **确定性时间结构与状态时间**：
  - 整数 tick（60 Hz）闭式轨道（`keys / orbit / spring / noise / relative`）+ 事务暂存/提交/回滚 + 确定性内容哈希
  - `angles` / `wrap` 周期性轨道：一条轨道连续转任意多圈、位置按周期环绕（无尽滚动的路面）
  - V2.1 的轨道与逆运动学：`oscillate`（正弦；`loop` 模式要求长度 × 频率是整周期，否则拒绝）、`rate`（逐拍积分的速度）、`pattern`（跨接缝回插的循环图样）；多骨链逆运动学 `engine.solveIK`（FABRIK）与 `engine.bakeIK`（把接触窗口烘焙成轨道）
  - Q16.16 定点碰撞粒子与指数间距 Checkpoint 回退；跨 tick 延续的散点场（`carry`）走同一套确定性状态时间；规范化回执（三份 SHA-256）
- **面向 Agent 的操控接口**：
  - 强类型原子命令与结构化诊断（`AF101`–`AF319`）与就绪检查（`lint({ readiness: true })` 的九条尺子）、自动生成 [`llms.txt`](llms.txt)、场景 Lint、确定性 `gym` 步进与 Contact Sheet 工具。
  - 批量场景协议 `engine.applyScene({ ops })` / `engine.patchScene({ ops })`：一次调用声明整张场景或增量修改，每个 op 是 `{ method, args }`，整批在一个事务里执行、只提交一次；第一个被拒绝的 op 让整批回滚并点名是第几个，`applyScene` 连 `reset` 一起回滚（失败时原场景、tick、标签原样保留）；单次上限 512 个 op，只收会改动场景的命令。
  - 资源释放 `engine.releaseMesh(id)` / `engine.releaseTexture(id)`：释放没有实体再引用的网格或贴图，返回 `{ code, diagnostics }`；仍被引用的拒绝（`-7` / AF302，点名那个实体）。释放后的槽位被复用——下一次上传或构建取最低的空闲 id；修订内释放的资源在回滚时回来；两个渲染器只为安装清单里的资源保留 GPU 资源。页面换章时调用它们：离开一章时释放下一章不再列出的网格与贴图，所以一个会话只持有一章的资源（十五章逐一打开，最后一章打开时是 28 / 128 个网格、1 / 64 张贴图）。
  - 规范化回执 `engine.canonicalDigest()`：三份 SHA-256——`worldSha256`（权威世界的版本化字流，每个字段不论默认与否都在）、`installSha256`（安装区加每个被引用网格与贴图的内容字节）、`planSha256`（当前 tick 的计划），由内核里的 MoonBit 实现（`packages/core/fixed/sha256.mbt`，FIPS 向量钉住）计算，同一份状态在任何平台、任何后端上是同一串字节；`applyScene` / `patchScene` 的 `canonical: true`、页面 `deliverPng()` 的回执与 MCP 的回执都带它。按需计算（小场景 3–7 ms，每 MiB 被引用的贴图字节约 50 ms），不在每帧路径上；64 位的 `stateHash` / `planHash` 仍是引擎内部的缓存键与场景的名字。流的定义见 [`docs/deterministic-hash-spec.md`](docs/deterministic-hash-spec.md) §5。
  - 紧凑观察 `engine.observeText()`：只回报相对上一次观察的变化（读的是轨道求值后的状态；数值由 Q16.16 整数按四位小数格式化，同一状态在任何后端打印出同一串字节）；失败的命令只带诊断且不推进基线；帧计划或静帧比当前修订旧时给出 `sync:` 行。参考场景（16 个实体）无变化 91 字节、移动一个实体 155 字节，对照完整 `observe()` 的 11 856 字节。
  - Agent 行为基准 `node scripts/agent/bench.mjs`：十二个只有自然语言规格的任务（建模、时间结构、渲染参数、物理规则各三题）与求值状态上的闭式判据，`mcp` 与 `raw`（批量协议之前的接口形态）两种工具面对照，OpenAI 兼容端点适配器，JSON 与 Markdown 报告；`--selftest` 不联网验证十二个判据。
  - MCP 服务器 `node plugin/bin/a3dfm.mjs mcp`：零依赖的 stdio JSON-RPC 2.0，双时代（2026-07-28 的每请求 `_meta`——带协议版本与客户端能力，与 2025-11-25 的 `initialize` 握手）；九个工具的 schema 合计约 1190 token（预算 1200），每个工具的输入都是闭合的（拼错的参数按名字拒绝），规格按十个专题由 `inspect(topic)` 渐进披露；`--log` 记录会话、`--replay` 按哈希回放校验；`applyScene` 的 `canonical: true` 另带三份 SHA-256 回执，回放一并比对。协议规则对着 MCP 2026-07-28 的原文逐条核对过（2026-12-23），写在[插件的 README](plugin/README.md)“MCP 服务器”一节。整个套件是一个 Agent Plugins 标准的插件（`plugin/`；`node scripts/dev/pack.mjs` 把它打成 `a3dfm-plugin-<发布>.zip`）：插件绑定引擎的一个发布而不内置它：项目里有就用项目的，版本不一致就由工程自己的依赖管理升到或降到绑定的发布，还没有就拒绝并指路——`a3dfm engine install` 按工程的方式把它集成进去，所以不用克隆、不用构建，除了 `sheet`、`visual` 与判据背后的检查之外都能在插件里跑。
  - 受控改进 `engine.rsi(spec)`：把目标写成指标（取景距离、材质与环境字段、拾取命中、lint、物理、间隙），Objective Spec 一次给定、运行中不可改；候选一律在暂存修订上求值，接受才提交、拒绝即回滚，已发布状态、tick 与拾取选中不被触碰；声明式变异算子、确定性参数扫描（`sweep`）、带种子的偏移（`jitter`）与显式提议（`set`），预算与接受策略写在 Spec 里；同 Spec 同种子得到逐位相同的历史，无头、不读像素。入口：`node plugin/bin/a3dfm.mjs rsi scene.mjs --spec spec.json`、MCP 的 `rsi` 工具与页面的“静态 RSI”按钮，跑的是同一个循环。
  - 视觉闭环与 CI 门禁：`a3dfm diff` / `visual` / `repair` 把渲染与参考图逐像素比较（PSNR、SSIM、剪影 IoU、边缘 IoU、差异热图）并在 lint 与物理发现上自动修复；`.github/workflows/gpu-gate.yml` 在 SwiftShader 上自动跑 WGSL 编译与 127 条物理判据（两个后端）；`scripts/check/bench-hw.mjs` 一键采集多硬件基准。

---

## 16 阶内置演示展厅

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
| 13 | `city` | 暮光港湾 · 浮光之城：一座活着的幻想港湾。三层台地上的小城沿着山坡叠到山顶的城堡，窗里的灯按街区一阵阵亮起、熄灭；步道、栈桥和广场上有提灯的居民走来走去，两条帆船沿着航线进出港湾，码头尽头的吊车把货箱甩出去又收回来，烟囱冒着烟，广场的井口喷着一圈水花；海雾贴着水面漂，三座浮空岛悬在城里——最大的一座垂下一条瀑布——远山上还有几座，海鸥、升起的灯盏、萤火虫和偶过的流星在天上，灯塔的光束一圈圈扫过；一个循环（1440 tick）里天色从黄昏走到深夜再回来。全部由页面层用引擎已有的通用机制搭成：地面是六块高度场，房屋、塔、树和船是程序化网格，不会动的部分按材质合并成少量网格，会动的都在轨道或发射器上（63 条轨道）；整章 135 个实体、49 032 个三角形。原来放在这一章的守望者（程序化角色）已下架，人物建模暂停。 |
| 14 | `yggdrasil` | 黑龙尼德霍格与世界树：世界之树从根源之井里长出来，树冠是一片扩散出来的场；黑龙盘在树根上按回合一咬一撕地啃噬树干，松鼠沿根、树干与枝在龙与鹰之间传话，四只牡鹿在树冠的枝上啃嫩芽，诺伦舀井水浇根。鹰、松鼠、牡鹿与龙都在通用的雕刻管线上，运动按神话与真实规律来 |
| 15 | `rain` | 雨夜奥丁阻击战 · 父亲断后：暴雨夜的六米城市高架，两侧四十栋高楼夹出峡谷。父亲掷出手提箱诱开二十个蒙皮刺客，回身断后，在气幕慢动作里踏步挥刀，跃斩奥丁与八足马，血雾里吼儿子开车走，最后掷刀引开神枪、迈巴赫冲破水壁。48 秒、2880 tick、九个镜头，逐镜头焦距与跟随镜头都由页面层采样轨道完成；四位人物是积木做法（乐高式的圆柱头、印刷的脸、积木块身体与扣上去的发件、兜帽、盔、披风，一套页面层的套件 `brick_common` / `brick_parts`）：父亲是 17 骨骼、8 645 顶点的蒙皮网格，41 个关键姿态、双脚按落脚表钉在路面上；儿子是九成的积木身体，一跳上车坐在方向盘前；奥丁是戴翼盔、留长胡、披披风的积木骑手，挺枪时胸与手臂一起带着枪；二十名刺客各带 11 根骨骼，眼睛从自发光图里发光；八足马是 22 骨骼、19 036 顶点的蒙皮网格，马具站在它的表面上；楼间立着三色的霓虹招牌。499 个实体、477 条轨道、106 个网格、38 张贴图（主角档），两个散射场、三盏实物灯 |
| 16 | `flange` | 工业级法兰圈 · 精密机加工：深色检测台上的对焊法兰圈，全部几何与贴图由本章在运行时程序化生成（主角资产档）。主体是回转体车削面（外径 3.24、凸面密封面高出 0.045、内孔与两端倒角、车削同心刀纹的法线/粗糙度/高度贴图），盘面上 12 个真实贯穿的螺栓孔（孔壁、孔口倒角与上下端面三角网格逐孔对齐，无假贴图孔）；下方锻造锥颈、圆角过渡与机加工底座各成一体；旁边是一只较小规格的金属缠绕垫片（8 孔定位环 + 密封环）；浅钢托盘里放着两根带真实螺纹齿形的螺柱、7 只倒角六角螺母与 2 只垫圈。花岗岩平板、工位柜、气瓶、双色补光灯与 720 tick 环绕推拉镜头构成完整的工业产品展示；一帧的三角形数万 |

---

## 设计边界、一致性说明与实测基准

**v0.1 收尾（2026-12-04）**：当前目标已达成——初级建模、时空结构的动画效果、游戏制作的基础能力（现阶段指骨骼动画，以及动植物和人物的精细化建模）。遗留问题已写进 V2 计划，V2 的开发近期起步，见[下一版设计文档 §18](docs/agentfield-next-version-design.md)与 [V2 路线图](docs/archive/agentfield-v2-roadmap.md)。

**V2（2026-12-04 至 12-11；Protocol 62 / Plan 66）**：五个里程碑的工作包除收尾件外都已落地——Agent 基础设施（紧凑观察、批量场景协议、MCP 服务器、资源释放、规范化回执、受控改进循环与视觉闭环）、骨骼动画落到场景、SSR 重构与每拍 CPU 降本、大世界内核（`Int64` 坐标、浮动原点、锚、四档实体预算、可见性契约与帧间增量）、多重网格 `paint`、体积法线着色与双向阴影、场的跨 tick 延续、材质与原生几何补缺、抗锯齿与降噪、CI GPU 门禁。**没有达到的如实记**：压轴角色「守望者」按参考图的精度没有达标（第 13 章未列入目录；游戏级建模是 V2 新计划的主线之一），以及几个性能验收数。剩余内容的逐条清单在[下一版设计文档 §18.5](docs/agentfield-next-version-design.md)，各工作包的状态在 [V2 路线图 §八](docs/archive/agentfield-v2-roadmap.md)。

**V2.1（2026-12-11 至 12-21，已闭合；`main`，Protocol 74 / Plan 75）**：主线是把建模手段沉淀成引擎机制，后半程是加固与深化（图形数学与几何内核的二十一个工作包：P0 与 P1 落地，P2 三个包量过、不建）。已落地：资产预算与页面换章释放、骨架声明 / 绑定 / 报告（含空气缝门控与测地距离权重）、Catmull-Clark 细分与拓扑报告、雕刻 / 发丝 / 布料建造器、UV 参数域（切缝 + LSCM）、`oscillate` / `rate` / `pattern` 轨道与逆运动学、卡通着色 / 描边 / 色阶 / 各向异性 / 折射率，以及 lint 的九条就绪尺子；2026-12-13 的审查补上了被漏测掩盖的缺陷（细分把建造器的 UV 接缝当成边界、细分法线朝内、振荡轨道循环接缝、守望者眨眼轨道被覆盖）。未做或挂起：页面改用引擎的骨架 / 权重 / 雕刻 / 图集（K1，从未通过；2026-12-13 起人物建模暂停，守望者下架，第 13 章改为幻想城市）、多边形编辑操作与折痕、3DGS（核显上一帧约为门槛的两倍，C1 暂不做）、B0 的精确率 / 召回与肢体互穿。完整状态见 [V2.1 开发计划](docs/archive/v2.1-dev-plan.md)，终态在其第十一节。

为避免概念混淆，下面是 V2 收尾时（Protocol 62 / Plan 66，提交 `6e41bd3`）的工程边界与实测结果：

1. **确定性真值与 PNG 回执的区别**：
   - `stateHash` / `planHash` 由 `engine.wasm` 内的 Q16.16 定点权威世界产生，跨浏览器、跨 GPU 逐位一致；内部采用高速 64 位非密码学乘法摘要（详见 [`docs/deterministic-hash-spec.md`](docs/deterministic-hash-spec.md)），用于变更检测、缓存键与确定性回归，不作为密码学防篡改签名。
   - 导出的 PNG 回执中的 `output.sha256` 是对本次生成的 PNG 文件字节流计算的标准 SHA-256，用于验证交付文件完整性；跨机器复现一致性请比对同回执中的 `stateHash` 与 `planHash`。
2. **双后端“物理一致”的精确粒度**：
   - 并非跨 WebGPU / WebGL2 逐像素 bit-exact，而是通过 `scripts/check/gpu.mjs` 中的 **102 项解析判据（双后端共 202 项，线性辐射度与几何闭式解，容差 1%–8%，0 失败）** 以及三道像素门禁：两档比对容差（无贴图场景平均色差 `≤ 0.5/255` 且 `≥ 99%` 在 16 级内；带贴图场景因硬件 mip 舍入差异为 `≤ 8/255` 且 `≥ 88%` 在 16 级内）、相差超过 48 级的像素占比的逐章棘轮（上限只下调）、重复与顺序（同一帧画两遍、隔着别的章节再画一遍，逐字节相同）。
   - Agent 决策所依赖的 `applyScene()`、`patchScene()`、`observe()`、`observeText()`、`query()`、`lint()`、`checkPhysics()`、`rsi()` 与 `renderPlan()` 全部来自 `engine.wasm`，与 GPU 后端无关。
3. **两类扩散能力的状态区分**：
   - **已交付可用**：2D 参数域几何引导边缘保持扩散填色（`engine.paint`）与 3D 散点/噪声体积场（`engine.scatter`：`isotropic / anisotropic / advect / noise`），均为纯确定性数学算子并通过双后端物理判据。
   - **实验性研究**：`packages/core/ml/ml_diffusion.mbt` 中的 727 参数学习型扩散网络目前处于实验阶段（实测未达到替代固定扩散算子的质量门槛），不参与场景渲染。
4. **当前空间、资源与事务边界**：
   - **空间范围**：权威坐标是 Q16.16 定点（最小步长 `1.526e-5`）；实体、相机与主光的世界位置以 `Int64` 存放，量程 ±2^30 单位，相机离开 ±16 的盒子后，计划里的位置改以吸附到整单位的相机位置为原点（V2 工作包 3.1，2026-12-06）。粒子、碰撞体与散点场写在一个 32 位的锚帧里（`engine.anchor`，±16 的盒子），锚可以放在世界任何地方；一个世界只有一个锚；分块索引与逐块的局部帧量过之后暂不做（触发条件见[下一版设计文档 §17.14](docs/agentfield-next-version-design.md)）。实体预算由作者声明（`engine.worldBudget({ entities })`，四档 64 / 256 / 1024 / 4096，不进任何哈希）。
   - **事务回滚**：`engine.transact()` 与 `beginRevision/rollbackRevision` 覆盖 `World` 状态、实体标签以及事务内新建的网格/贴图配额（失败回滚自动回收 ID 与字节配额，双后端 GPU 缓存按内容哈希校验）。
   - **数值校验**：任何不是数的值——`NaN`、`Infinity`、字符串、缺分量的向量、超出 Int32 的整数——在每条命令入口被拒绝（`-5` / `-6`）且不触碰状态，诊断点名参数（`AF202`）；在此之前 `cameraFocal([0, 6, NaN])` 会把相机放到目标正上方并返回 0。
   - **测试分层**：`npm test` 与 GitHub Actions 自动运行 282 项 MoonBit 内核测试（两个 wasm 目标各一遍，JS 目标上另有定点包 33 项与运行时包 8 项）+ 552 项无头 Node 桥接/协议/契约/场景回归测试（五十七个文件，两个引擎构建各一遍；含时空结构与天体物质的校验、哈希、替换与删除保护，周期性轨道（`angles` / `wrap`）的取模边界与循环接缝，骨骼蒙皮的调色板闭式值、阴影随骨骼转动与重建的场景找回自己装饰过的网格，第 11 章断言轮缘弧长等于路面行程、踏板始终在曲柄末端、鹈鹕的闭式生成器在全部 720 个 tick 上有限且循环首尾逐位一致、引擎骨架上的鹈鹕对它逐部件不超出上界（刚体件与双眼精确）、脚始终落在踏板上、皮肤贴图集每个纹素不透明且色阶行是整行纯色、法线贴图逐纹素为单位向量、自发光贴图只在口腔区域亮且喉深舌亮、收拢成点的环各自只有一个法线、循环接缝逐实体重合、十三章共用一个资源库仍不超限、目录里的卡片与列出来的章节一致，七类形态参照资产（机械、轴向、多足、人形、有翼、混合肢体、植物）的关节类型/轴/限位/父级图、闭式行波、足端步态、翼尖与手端链由世界矩阵反解逐条验收，逐材质折射率的默认值/边界/分组/提交回滚与规范化哈希由桥接测试覆盖，K1 头/脸体块与 `sculpt` 重算法线的方向由几何判据覆盖，两个渲染器的自定义网格表随内核上限（128）而不是写死的 64，非数值输入在每条命令入口被拒绝且不触碰状态，`closed / caps / miter` 等布尔构建标志按给定值读取）（含无头构建第 09 章断言各行星自转轴等于 IAU 自转极且金星逆向、第 10 章断言场景预算、地坪以外的材质不参与屏间反射、皮带与产品同速、搬运全程产品落在夹爪中心）（含 `llms.txt` 与 schema 逐字节同步门禁）；GPU 着色器与双后端像素/物理验证由 `scripts/check/gpu.mjs` 在 SwiftShader 与真机上执行，CI 在 SwiftShader 上自动跑 WGSL 编译与物理判据（127 条 × 两个后端，254 条判定）。
5. **实测性能基准**：
   - **CPU 计划求值与分组**（`node scripts/check/plan-bench.mjs`，Node 22，2026-12-11，Protocol 62 / Plan 66）：16 实体静止 `57 µs/帧`；64 实体静止 `57 µs/帧`、全动态 `225 µs/帧`；1024 实体静止 `0.46 ms/帧`、全动态 `0.93 ms/帧`；4096 实体静止 `2.0 ms/帧`。
   - **真实核显帧时间**（Intel UHD Graphics 730，768×480 `final` 档，页面档位，30 帧中位数，WebGL2 / WebGPU；Protocol 61 / Plan 65，提交 `dd235f8`，由 `node scripts/check/bench-hw.mjs` 采集，完整矩阵见[下一版设计文档附录 A.2](docs/agentfield-next-version-design.md)）：`solar` `9.9 / 19.5 ms`、`forge` `11.9 / 16.4`、`studio` `14.7 / 17.4`、`physics` `15.3 / 17.8`、`orrery` `18.9 / 19.6`、`atmosphere` `27.5 / 20.5`、`lens` `25.9 / 24.3`、`gallery` `30.0 / 27.1`、`pelican` `27.4 / 32.9`、`atrium` `39.8 / 29.3`；`blackhole`（960×600）`24.4 / 26.2`、`assembly`（1536×960）`100.8 / 72.1`。1920×1080：`studio` `52.4 / 45.0 ms`、`blackhole` `67.7 / 65.6`、`pelican` `100.8 / 65.2`、`gallery` `112.7 / 87.4`、`atrium` `122.3 / 82.5`。**如实记**：V2 路线图主线三的目标（核显 768×480 全场景 ≥ 60 fps）没有达到，里程碑里的 `gallery` ≤ 22 ms、`atrium` ≤ 18 ms 也没有达到；重反射、体积与 1080p 仍有余量，逐条见[下一版设计文档 §18.5](docs/agentfield-next-version-design.md)。

---

## 目录结构

```text
a3dfm/
├── moon.mod                 # MoonBit 模块清单（asdshuaishuai/a3dfm）
├── .moonignore              # 推到包管理（mooncakes.io）的包只装引擎的 wasm 包，其余都留在仓库里
├── .toolchain-version       # 仓库用哪一个 MoonBit 工具链构建（官方安装脚本认的版本号）；CI 按它装，门禁核对本机
├── package.json             # 根级脚本入口（check / build / test / dev / llms / agent / mcp / bench / tiers / pack / licenses）
├── llms.txt                 # Agent API 规格（自动生成，按专题分组，末尾带场景模板与自修复示例）
├── plugin/                  # agent 插件（Agent Plugins 标准）：bin/a3dfm.mjs 是命令行与 MCP 服务器的入口，lib/ 是工具与判据，skills/ 是技能，scenes/ 是示例场景
├── packages/                # 引擎核心模块（纯引擎，零演示代码）
│   ├── core/                #   后端无关权威世界（fixed / assets / ml / world / protocol / time / sim / scatter / sky）
│   ├── wasm/                #   Wasm ABI 出口（编译两次：demo/web/engine-gc.wasm 与 engine.wasm）
│   └── runtime/             #   纯 JS/ESM 运行时（ffi / authoring / renderer[webgpu & webgl2] / bridge）
├── demo/                    # 独立演示工程与静态展厅
│   ├── src/                 #   暗色展厅外壳与 01–16 展示章节（第 13 章是幻想城市，第 14 章是黑龙尼德霍格与世界树，第 15 章是雨夜高架桥，第 16 章是工业法兰圈；编译为 demo/web/demo.js）
│   └── web/                 #   静态站点入口（index.html / style.css 是源文件，其余由构建生成）
├── docs/                    # 《使用说明》usage.md；在用的设计文档；archive/（已闭合、已实施、被取代的）；releases.md（发布记录）。索引 docs/README.md，每份带状态
├── scripts/                 # 工具链：dev（服务、复制、烘焙、打包 agent 插件）/ check（核对与基准，发布的核对 release.mjs 在这里）/ agent（模型行为基准）
├── tests/                   # Node 领域自动化测试（552 项，五十八个文件）
└── .github/workflows/       # deploy-pages.yml（构建、测试并发布展厅）；gpu-gate.yml（SwiftShader 上的 WGSL 编译与物理判据门禁）
```

---

## 本地构建与运行

环境要求：**MoonBit CLI**（`moon`）与 **Node.js 22+**。`moon` 的版本以 `.toolchain-version` 为准——CI 按它装，`npm test` 核对本机：

```sh
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- "$(cat .toolchain-version)"
```

```sh
npm run check   # 全目标类型检查
npm run build   # 编译 engine-gc.wasm / engine.wasm / runtime.js / demo.js 并复制到 demo/web/
npm run dev     # 启动本地展厅服务：http://127.0.0.1:4173/
npm test        # 完整门禁：格式检查 → MoonBit 测试（两个 wasm 目标）→ Release 构建 → Node 测试（两个引擎构建各一遍）
npm run agent -- …          # agent 工具的命令行（schema / lint / observe / gym / rsi / criteria …）；`npm run agent -- help <命令>` 印出一条命令自己的说明；npm run mcp 是 MCP 服务器
node scripts/dev/pack.mjs  # 把 agent 插件打成 zip（tmp/pack/a3dfm-plugin-<插件版本>.zip，名字就是 HEAD 上插件的标签）
node scripts/dev/quickstart.mjs  # 引擎发布页上的快速开始（tmp/release/quickstart.zip：《使用说明》2.1 的最小页面加上引擎三个文件）
node scripts/check/release.mjs build|pack|assets|public|live …  # 发布的核对（《分支与发布》3.3）：提交构建出来就是那个版本、打包、附件下载回来逐项核对、公开地址、线上展厅
```

## 分支与发布

仓库只有三个长期分支：`main`（当前发布的那一个版本与文档，推送只构建与测试）、`dev`（日常开发落在这里，推送即部署展厅——页面层跟 `dev` 的头，引擎取自发布标签的 `dist/`），和每次发布自己的归档分支 `archive/<版本>`（归档分支是存档，都留着不删）；**分支的当前基线是一条**，三个分支都在同一个提交上。**引擎按年月日发布，版本号就是标签**：`<阶段>.<YY>.<M>.<D>`，如 `alpha.26.12.23`，同一天再发是 `.2`。**agent 插件追随引擎**：引擎发布的时候，插件必然跟着发布一次（`alpha.26.12.23.ver1`，绑定这个引擎版本）；两次引擎发布之间插件可以随时更新（`.ver2`、`.ver3`…），绑定不变——始终是当前最新的那个引擎版本。**插件兼容 5 个版本的引擎迭代**：窗口里更旧的版本照常运行，破坏性改动之前的拒绝并提醒升级。**提交不伴随发布，发布只在用户允许的时候做**：什么时候三个分支达到一致的基线，什么时候才算当前阶段正式结束，在那一刻发布新的构建产物和标签；兼容窗口里的旧版本留着。做法见[《分支与发布》](docs/branches-and-releases.md)，每一次发布了什么在[《发布记录》](docs/releases.md)。

## 文档

都在 `docs/`，用中文写；[索引](docs/README.md)给每一份标了状态。想知道“做到哪了、接下来做什么”，读[一页纸](docs/agentfield-status-and-plan.md)；要用引擎，读[《使用说明》](docs/usage.md)；改引擎之前，读[引擎设计（权威）](docs/agentfield-engine-design.md)与[四条基准线](docs/baselines-and-repair-workflow.md)。不再变化的文档（闭合了的 V2.1 开发计划、实施完或被取代的方案、吸收完了的调研）在 [`docs/archive/`](docs/archive/README.md)，每份标题下有一行说明：状态、落在哪、为什么还值得读。

---

## License

本项目采用 **[GNU Affero General Public License v3.0（AGPL-3.0-only）](LICENSE)** 强传染性开源协议：任何分发、修改或通过网络/Web 服务向用户提供本引擎衍生作品的商业或非商业项目，均须在同等 AGPL-3.0 协议下完整公开其源代码。

**在公开站点上查看**（宽窗口的顶栏有一个协议入口；页脚用一两句话说明协议，并给出下面这些链接，窄窗口和手机宽度下页脚也在屏幕内）：

- 页面：[许可全文](https://asdshuaishuai.github.io/a3dfm/license.html) · [第三方软件声明](https://asdshuaishuai.github.io/a3dfm/notice.html) · [源代码](https://asdshuaishuai.github.io/a3dfm/source.html)（写明这一版是从哪个提交构建的）
- 原文：[LICENSE](https://asdshuaishuai.github.io/a3dfm/LICENSE) · [NOTICE](https://asdshuaishuai.github.io/a3dfm/NOTICE) · [licenses/Apache-2.0.txt](https://asdshuaishuai.github.io/a3dfm/licenses/Apache-2.0.txt)

每次推送到 `main`，GitHub Actions 的工作流 `Build, Test & Deploy Demo to GitHub Pages`（[deploy-pages.yml](.github/workflows/deploy-pages.yml)）都重新构建、测试并发布站点；上面这些文件缺一个或内容为空，发布那一步就直接失败，所以线上不会出现不带许可的版本。

### 第三方软件与声明

发布的 `demo/web`（`engine-gc.wasm`、`engine.wasm`、`runtime.js`、`demo.js`）里有两样不属于本项目的东西。本项目的 AGPL 不能代替它们的许可义务，所以随发布物一同给出声明：

- **MoonBit 标准库**（[moonbitlang/core](https://github.com/moonbitlang/core)）：Apache License 2.0，每个源文件带 International Digital Economy Academy 的版权头，它自己的 `NOTICE` 里是改编自 fdlibm、V8、Go、musl、FreeBSD 的那些部分的归属。按 Apache-2.0 第 4(a)、4(c)、4(d) 条，发布物附上许可证副本（`licenses/Apache-2.0.txt`）与上游 NOTICE（见 [NOTICE](NOTICE)）。
- **MoonBit 编译器的运行时**：编译器在它生成的代码里嵌入的那部分。编译器按 MoonBit Public Source License 授权，其「编译器例外」允许嵌入部分按 MIT 传达；`NOTICE` 里引用了这条例外并附 MIT 全文。

声明随发布物放在三个地方：

- **站点根的原文**：`LICENSE`（项目的 AGPL）、`NOTICE`（上游 NOTICE 原文、编译器例外与 MIT 全文）、`licenses/Apache-2.0.txt`。页面页脚的「许可全文」「第三方软件声明」打开的是显示同一份文字的页面（`license.html`、`notice.html`），页面上可以下载原文；「源代码」指向构建该页面的那个提交。
- **每个发布物自身**：两个 JS 文件开头是一段许可注释，两个 `engine*.wasm` 末尾各是一个名为 `license` 的自定义节（引擎忽略自定义节，去掉它之后与构建输出逐字节相同，`tests/license.test.mjs` 守着这一点）。
- **仓库里的参考副本**：[NOTICE](NOTICE) 与 [licenses/Apache-2.0.txt](licenses/Apache-2.0.txt)。站点上发布的那份由 `npm run build` 从**构建它的那套工具链**现场生成（`scripts/dev/licenses.mjs`），因为 `moon` 总是安装最新的标准库，不同版本的 NOTICE 不一样；`npm run licenses` 检查仓库里的副本覆盖了已安装工具链的全部声明，`node scripts/dev/licenses.mjs --write` 重新生成。
