# a3dfm 确定性内容哈希规范（v0.1 · Protocol 44 / Plan 45）

本文记录 `a3dfm` 当前使用的内容摘要算法、覆盖范围、与 PNG 交付回执 SHA-256 的分工，以及面向 V2 的升级边界。

---

## 1. 两类哈希的分工

| 哈希字段 | 产出位置 | 算法 | 用途与语义 | 跨浏览器/跨 GPU 一致性 |
|---|---|---|---|---|
| `stateHash` / `installHash` / `planHash` / `snapshotHash` / `simDigest` | `engine.wasm`（`packages/core/` + `packages/wasm/`） | 64 位非密码学乘法摘要 | 变更检测、渲染缓存失效键、确定性回放校验 | **严格逐位一致**（同种子、同命令序列、同 tick 必得同值） |
| `externalFeedDigest` | `packages/runtime/bridge.mbt` | 标准 64 位 FNV-1a | 内容寻址页面层通过 `updateMesh` 推送的外部顶点流（`(tick, meshId, meshHash)`） | 依赖页面推送函数本身是否确定性 |
| `receipt.output.sha256` | `demo/src/app_dom.mbt` | Web Crypto `SHA-256` | 对导出的 PNG 文件字节流计算完整性指纹 | **不跨设备一致**（GPU 浮点舍入与浏览器 PNG/zlib 编码参数不同） |

**重要约定**：跨机器或跨后端验证“是否复现了同一确定性世界与同一帧渲染计划”，应比对回执里的 `stateHash` 与 `planHash`，而不是 `output.sha256`。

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

> **安全边界声明**：该 64 位乘法摘要是**非密码学哈希**（且常量不同于标准 FNV-1a 的 `1_099_511_628_211` / `14_695_981_039_346_656_037`），其目标是极低开销的确定性变更检测与回归锁定，**不提供抗恶意碰撞的密码学安全性**。如需外部防篡改审计承诺，将在 V2 协议的回执层提供标准 `SHA-256` / `BLAKE3` 规范化序列化摘要。

---

## 3. 各层哈希的覆盖范围与演进规则

1. **`state_hash`（`World::state_hash`，`packages/core/world.mbt`）**：
   - 按固定顺序覆盖：`seed`、`sequence`、相机（位置/目标/焦距）、主光（位置/颜色）、环境参数（曝光、环境光色/强度、雾/大气透视、SSAO、Bloom、调色、天空模型、补光阴影、SSR 等）、存活实体表（按 ID 升序）、轨道表、发射器表、碰撞体表、补光表、散点场表。
   - **默认向后兼容规则**：历史新增的可选字段（如 `specular`、`opacityMode`、`aoTextureId`、`heightTextureId`、`heightScale`、`scatter`、`haze`、碰撞粒子参数等）仅在取值非默认时才混入哈希，保证未启用新特性的历史场景保持逐位不变。
   - **明确排除项**：实体展示标签 `label`（仅用于 UI/标注，不拆分实例组）、运行期视口尺寸 `frameWidth`/`frameHeight`（进入 `planHash` 而非 `stateHash`）。
2. **`install_hash`（`packages/wasm/engine.mbt`）**：
   - 覆盖当前世界实际引用的网格资源内容哈希（含顶点、索引及烘焙通道）、贴图资源内容哈希（宽、高、wrap、filter、RGBA 字节）与安装头参数。
3. **`snapshot_hash` 与 `plan_hash`**：
   - `snapshot_hash` 覆盖当前 `tick` 求值后的世界状态（含轨道求值结果、粒子状态、碰撞仿真摘要 `simDigest`），**不含 `tick` 本身**；组级 `group_snapshot_hash` 用于判定单个实例化组在动画中是否静止，从而复用 GPU 实例缓冲。
   - `plan_hash` 在 `snapshot_hash` 之上混入 `PLAN_VERSION`、`tick`、画幅尺寸、散点场哈希与天空表参数，唯一标识一帧编译产物。

---

## 4. V2 哈希规范升级方向

1. 保留内部热路径的 64 位高速摘要（用于每帧实例组缓存与变更检测），并在升级主版本协议时统一收敛到标准 64 位 FNV-1a 或 `xxHash64` 常量，消除 `external_feed_hash` 与 `hash_u64` 两套常量并存的历史痕迹。
2. 在提交/导出回执层新增可选的 **`canonicalSha256`**：按规范化小端字节流对 `World` 权威快照与 `InstallManifest` 计算标准 `SHA-256`，满足跨组织、防篡改的可验证交付需求。
