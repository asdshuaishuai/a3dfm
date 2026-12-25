# a3dfm 确定性内容《哈希规范》（Protocol 46 / Plan 47；§5 为 V2 工作包 1.8 的增补）

本文记录 `a3dfm` 当前使用的内容摘要算法、覆盖范围、与 PNG 交付回执 SHA-256 的分工、回执层的规范化 SHA-256 摘要（§5），以及面向 V2 的升级边界。

> **状态（2026-12-23 归档整理时标）：规范，在用。** §1、§2、§5 的算法是现行的算法（镜像实现在 `tests/helpers.mjs`）。§3 的覆盖范围与“默认向后兼容混入规则”写于 Protocol 46 / Plan 47；此后协议升到 74 / 75，新加进各层哈希的东西记在 `AGENTS.md` 的落地条目里（凡写着“只有非默认时才进哈希”的都是），没有回到这里重写。标题里的版本号是写下那时的。

---

## 1. 两类哈希的分工

| 哈希字段 | 产出位置 | 算法 | 用途与语义 | 跨浏览器/跨 GPU 一致性 |
|---|---|---|---|---|
| `stateHash` / `installHash` / `planHash` / `snapshotHash` / `simDigest` | `engine.wasm`（`packages/core/` + `packages/wasm/`） | 64 位非密码学乘法摘要 | 变更检测、渲染缓存失效键、确定性回放校验 | **严格逐位一致**（同种子、同命令序列、同 tick 必得同值） |
| `externalFeedDigest` | `packages/runtime/bridge.mbt` | 标准 64 位 FNV-1a | 内容寻址页面层通过 `updateMesh` 推送的外部顶点流（`(tick, meshId, meshHash)`） | 依赖页面推送函数本身是否确定性 |
| `receipt.output.sha256` | `demo/src/app_dom.mbt` | Web Crypto `SHA-256` | 对导出的 PNG 文件字节流计算完整性指纹 | **不跨设备一致**（GPU 浮点舍入与浏览器 PNG/zlib 编码参数不同） |
| `canonical.worldSha256` / `installSha256` / `planSha256` | `engine.wasm`（`canonical_digest`；SHA-256 本体在 `packages/core/fixed/sha256.mbt`） | SHA-256（FIPS 180-4） | 交付回执的规范化摘要：权威世界、安装区与它引用的每个网格和贴图的字节、当前 tick 的计划；按需计算（§5） | **严格逐位一致**（同种子、同命令序列、同 tick、同资源 id） |

**重要约定**：跨机器或跨后端验证“是否复现了同一确定性世界与同一帧渲染计划”，应比对回执里的 `stateHash` 与 `planHash`，而不是 `output.sha256`。要对外引用一份交付（防篡改、可由第三方复核）时，引用回执里 `canonical` 的三份 SHA-256（§5）：64 位摘要是场景的名字，不是承诺。

---

## 2. 内核 64 位摘要算法定义

核心混合函数定义在 `packages/core/fixed/error.mbt`（`hash_u64`）并在 `packages/core/assets/`、`packages/wasm/engine.mbt` 与 `tests/helpers.mjs` 中保持完全一致的镜像实现：

```text
SEED  = 14_694_088_237_337_031_017  (0xCBF2_9CE4_8422_2325 的变体初始值)
PRIME = 10_995_951_162_821          (非密码学 64 位奇数乘子)

mix(h, v) = ((h ^ (v as u64)) * PRIME) mod 2^64
```

- **整数与 Q16.16 定点字段**：按无符号 32 位位模式（`reinterpret_as_uint().to_uint64()`）依次混入。
- **浮点字段**（仅用于已求值的网格顶点、散点场像素、烘焙通道与计划矩阵）：按 IEEE-754 binary32 原始 32 位位模式（`reinterpret_as_uint().to_uint64()`）混入，不做十进制字符串格式化。
- **文本展示格式**：16 位小写十六进制定长字符串（`padStart(16, "0")`）。

> **安全边界声明**：该 64 位乘法摘要是**非密码学哈希**（且常量不同于标准 FNV-1a 的 `1_099_511_628_211` / `14_695_981_039_346_656_037`），其目标是极低开销的确定性变更检测与回归锁定，**不提供抗恶意碰撞的密码学安全性**。外部防篡改的承诺由回执层的标准 SHA-256 规范化摘要承担（§5，V2 工作包 1.8 落地）。

---

## 3. 各层哈希的覆盖范围与演进规则

1. **`state_hash`（`World::state_hash`，`packages/core/world.mbt`）**：
   - 按固定顺序覆盖：`seed`、`sequence`、相机（位置/目标）、主光（位置/颜色）、环境参数（曝光、环境光色/强度、雾/大气透视、SSAO、Bloom、调色、天空模型、补光阴影、SSR 等）、存活实体表（按 ID 升序）、轨道表、发射器表、碰撞体表、补光表、散点场表。
   - **默认向后兼容规则**：历史新增的可选字段（如 `specular`、`opacityMode`、`aoTextureId`、`heightTextureId`、`heightScale`、`scatter`、`haze`、碰撞粒子参数等）仅在取值非默认时才混入哈希，保证未启用新特性的历史场景保持逐位不变。一个附带的后果：关着的特性的旋钮不进哈希——`hazeDistance` 只在 `haze > 0` 时混入，所以雾关着时改它，状态哈希不动。
   - **明确排除项**：实体展示标签 `label`（仅用于 UI/标注，不拆分实例组）、运行期视口尺寸 `frameWidth`/`frameHeight`（进入 `planHash` 而非 `stateHash`）、相机焦距 `camera.focal`（它是一条场景命令，`reset` 会还原它，但它只进入 `planHash`：`tests/state.test.mjs` 的一项测试钉住了这一点）。2026-12-05 为 §5 做敏感性对照时发现，本文此前把焦距写成了已覆盖——以代码和那条测试为准，已改正。**是否让状态哈希覆盖焦距是待定项**：引擎里没有任何缓存靠状态哈希区分焦距，计划哈希已经能命名这一帧；改的话，每一个用了非默认焦距的既有场景都会换掉状态哈希，文档与回放日志里记下的值随之作废。
2. **`install_hash`（`packages/wasm/engine.mbt`）**：
   - 覆盖当前世界实际引用的网格资源内容哈希（含顶点、索引及烘焙通道）、贴图资源内容哈希（宽、高、wrap、filter、RGBA 字节）与安装头参数。
3. **`snapshot_hash` 与 `plan_hash`**：
   - `snapshot_hash` 覆盖当前 `tick` 求值后的世界状态（含轨道求值结果、粒子状态、碰撞仿真摘要 `simDigest`），**不含 `tick` 本身**；**构造（Plan 62 起）是按部分合成**：`state_hash` 的标量前缀 → 一个标记这个构造的字 → 每个存活实体自己的 64 位哈希（`Entity::snapshot_hash`，32 个字段）的异或和 → 各表 → 求值后的场参数 → 粒子 → 仿真摘要。覆盖与旧构造相同（旧的把 13 个轨道够得着的字段折叠两遍，新的每个字段一遍），槽位的顺序不再在哈希里。帧里每个槽位那一份按实体变更计数缓存，被轨道指着的槽位每帧重算；`snapshot_hash_kept` 与直接算的逐字相同。相机焦距仍然排除（同 `state_hash`）；组级 `group_snapshot_hash` 用于判定单个实例化组在动画中是否静止，从而复用 GPU 实例缓冲。
   - `plan_hash` 在 `snapshot_hash` 之上混入 `PLAN_VERSION`、`tick`、画幅尺寸、散点场哈希与天空表参数，唯一标识一帧编译产物。

---

## 4. V2 《哈希规范》升级方向

1. 保留内部热路径的 64 位高速摘要（用于每帧实例组缓存与变更检测），并在升级主版本协议时统一收敛到标准 64 位 FNV-1a 或 `xxHash64` 常量，消除 `external_feed_hash` 与 `hash_u64` 两套常量并存的历史痕迹。
2. 在提交/导出回执层新增可选的 **`canonicalSha256`**：按规范化小端字节流对 `World` 权威快照与 `InstallManifest` 计算标准 `SHA-256`，满足跨组织、防篡改的可验证交付需求。（**已落地**，V2 工作包 1.8，2026-12-05：选了 SHA-256，没有引入 BLAKE3；见 §5。）

---

## 5. 规范化 SHA-256 回执摘要（`canonicalSha256` v1，V2 工作包 1.8，2026-12-05）

### 5.1 入口

| 入口 | 得到什么 |
|---|---|
| `engine.canonicalDigest()` | `{ version, protocol, staged, tick, sequence, code, worldSha256, installSha256, planSha256, ms }`；`code` 是计划的渲染码，`diagnostics` 在它失败时说明原因 |
| `engine.applyScene({ ops, canonical: true })` / `patchScene` | 批量结果多一个 `canonical`（同上的对象）；没有要求时是 `null`，批量被拒绝时也是 `null` |
| 页面 `agentfield.deliverPng()` | 交付回执多一个 `canonical` 字段 |
| MCP `applyScene`，参数 `canonical: true` | 结构化结果 `canonical = { version, staged, tick, world, install, plan }`，文本多一行 `canonical sha256: world … install … plan …`；`--log` 记下它，`--replay` 比对它 |

### 5.2 算法

SHA-256（FIPS 180-4），实现在 `packages/core/fixed/sha256.mbt`，由 FIPS 的三个标准向量和若干分块边界（55 / 56 / 57 / 63 / 64 / 65 / 119 / 120 字节）钉住。不用 `crypto.subtle`：目标 WebView 未必是安全上下文，无头测试与 MCP 也没有它。消息是**小端 32 位字的序列**：`Int32` 与 Q16.16 按位模式原样写入，浮点按 IEEE-754 binary64 的八个字节写入。同一份状态在任何平台上是同一串字节，摘要前不做任何格式化。

### 5.3 三份摘要

每份摘要的开头都是自己的流标签（魔数 `0x314E4341`、规范化版本 1、`PROTOCOL_VERSION`、标签），三段字节流不会混淆。

1. **`worldSha256`——权威世界**（`World::canonical_words`，`packages/core/canonical.mbt`）。头部是魔数 `0x31465741`（"AWF1"）、`CANONICAL_VERSION` 与 `PROTOCOL_VERSION`，然后是八个分段，每段一个标签：
   - 标签 1，标量：种子、`sequence`、相机位置 / 目标 / 焦距、主光位置与颜色、全部环境参数；
   - 标签 2，实体表：个数，然后每个存活实体的 38 个字（32 个字段，三个向量各展开成三个字）；
   - 标签 3，轨道表：id、目标、属性、种类、模式、插值、起点、长度、偏移、relative、angles、wrap、键数与全部键；
   - 标签 4，发射器（槽位序号与全部字段，碰撞参数在内）；标签 5，碰撞体；标签 6，补光；标签 7，散点场（全部字段，噪声源的参数在内）；
   - 标签 8，时空结构与天体物质。

   与 `state_hash` 同样排除：`label`、`last_spawned` / `last_error`、拾取、`next_id`，以及一切按 tick 求值出来的东西（已求值的位姿、粒子、仿真状态）。与 `state_hash` 不同的一点：**不做「非默认才混入」**。回执描述的是写了什么，不是变了什么，所以默认值也在流里。由此 `environment({ hazeDistance })` 在雾关着时改动 world 摘要而不改动状态哈希（计划区带着每一个环境参数，所以 plan 摘要也跟着动，而 64 位计划哈希不动）；相机焦距同理，动的是 world 摘要与两份计划摘要。两者都是有意的区别，`tests/canonical.test.mjs` 钉住了。
2. **`installSha256`——安装清单与它引用的字节**。流标签 1：头部之后是 `INSTALL` 区的字节（`emit_install` 的产物，就是渲染器读到的那一块）；流标签 2：每个被活着的实体画着的网格，按 id 升序——id、顶点数、索引数、顶点（binary64）、索引、烘焙标记与全部烘焙通道、顶点色 / 骨骼 / 蒙皮权重；流标签 3：每张被活着的实体用着的贴图——id、宽、高、wrap、filter、字节数、像素字节。资源内容直接进摘要，不经过 64 位内容哈希：后者不是密码学的，而回执的用途正是防篡改。没有被引用的资源不进摘要——世界里没有任何东西指向它们，它们也就不是这份交付的一部分。
3. **`planSha256`——这一帧的计划**。流标签 4，然后是当前 tick 的计划区字节（`render()` 的产物）；渲染失败（`code < 0`）时只有头部。

导出内部先 `emit_install()` 再 `render()`，三份摘要属于同一份状态。修订内调用，摘要描述的是候选世界（`staged: true`）；回滚后回到已发布的摘要。

**计划渲染不出来的时候**：`code` 小于 0（例如碰撞粒子的场景里，一次调用需要的仿真步数超过 3600，`-8`），world 与 install 摘要照常，plan 摘要只覆盖头部，诊断给出 `AF206`（先分块 `warmSimulation`，再要回执）。批量的回执把这条诊断并进 `batch.diagnostics`，而 `batch.code` 仍是 0——ops 已被接受，是这一 tick 的计划没有算出来。

### 5.4 字节布局

`CANONICAL` 区在 7 872 000，128 字节：八个字——魔数 `0x314E4341`、规范化版本、协议、staged、tick、`sequence`、计划的渲染码、0——然后 world / install / plan 三份摘要各 32 字节，在字节偏移 32 / 64 / 96。桥接层读成一个对象，不复制资源字节。

### 5.5 成本

按需计算，不在每帧路径上。一次调用 = 一次计划求值 + 一遍已安装的字节（Node 实测）：小场景 3–7 ms，主要是那次 `render`；每 MiB 被引用的贴图字节约 50 ms（8 MiB 约 0.40 s）；二十个 8192 顶点的网格约 0.6 s。所以回执在交付时要一次，不在每次编辑时要。

### 5.6 与 64 位摘要的分工

`stateHash` / `planHash` 仍是引擎内部的变更检测与缓存键，也是「场景的名字」。三份 SHA-256 是对外引用的东西。两者同变：`tests/canonical.test.mjs` 对实体表、世界标量、环境参数、轨道、发射器、碰撞体、补光、散点场、时空结构的每个命令做敏感性对照——只差一个命令的两个世界，world 摘要必然不同，状态哈希与它同变（例外只有 §5.3 写明的两类）。资源内容的改动（`updateMesh`、烘焙、顶点色、骨骼、贴图字节与过滤方式）只动 install 摘要，不动 world 摘要；tick 与画幅只动 plan 摘要。

### 5.7 复核一份回执时要记住的

- **资源 id 是流的一部分。** 原始 `uploadMesh` / `uploadTexture` 每次调用都新建一个资源，同一段命令在另一段资源历史之后重放会得到不同的 id，于是 world 与 install 摘要都不同；`buildMesh` 与 `uploadProceduralTexture` 按规格去重，是幂等的。要可复核，先把场景里的资源释放干净，或者只用幂等的构建。
- **`engine.frameSize` 是一条命令**，会花掉一个 `sequence`，所以改画幅会动三份摘要（world 与 install 经由 `sequence`，plan 经由画幅）。这是它现在的语义。页面层的自动质量档每降一级就发一条 `frameSize`，所以慢机器上访客读到的状态哈希会随档位变（2026-12-24 在 Firefox 上查出：`a5909506e8f3eb8d` 就是 `solar` 多一条命令的样子）；读回工具 `release.mjs live` 因此在只有状态哈希不一致时说出两边的命令计数。`frameSize` 要不要继续花掉一个 `sequence`，待用户定。
- **流的布局变了就升 `CANONICAL_VERSION`**（现在是 1），旧回执据此知道该按哪一版复核。
