# docs 索引

设计文档都在这里，用中文写；标识符、命令与测试名保持英文。工作区的英文说明在上一级的 `AGENTS.md`。

## 读什么，按什么顺序

| 顺序 | 文件 | 角色 | 什么时候读 |
|---|---|---|---|
| 1 | [`agentfield-engine-design.md`](agentfield-engine-design.md) | **权威设计**。§4–§6 IR 分层、权威状态与生命周期；§9–§13 Wasm/GPU 边界、后端契约、确定性、安全；§15 路线；§17 当前差距；**§20 审计日志**（§20.1 已落地并验证、§20.2 未覆盖、§20.3 恢复顺序） | 任何改动之前。与其它文档冲突时以它为准 |
| 2 | [`agentfield-next-version-design.md`](agentfield-next-version-design.md) | **下一版本设计与执行计划**（2026-11-30，第三版；2026-12-01 增补 §14 阶段总结与后续计划，已批准；H、阶段 5、5b 体积着色与阶段 6 第一刀已完成；§15 是状态时间的设计）。主线是时空结构上的扩散填充（散点场 → 扩散算子 → 两个后端把场画出来 → 结构派生的材质场）；渲染与建模引擎的基本能力（帧纹理、逐通道计时、通用光影、质量档）并行推进；§8 是边界（引擎不选择 GPU 还是 CPU），§12 是已批准的分阶段计划（阶段 0–4 已完成，证据在设计文档 §20.1） | 推进主线、或要动核心机制与渲染能力时。§12 与 §14 之外的内容是设计提案 |
| 3 | [`agentfield-v2-roadmap.md`](agentfield-v2-roadmap.md) | **V2 架构演进与开发路线图**（2026-12-03）：统筹大世界确定性扩展（Q40.24 + 浮动原点 + 分块 + 预估按需扩容的 64→4,096 动态分层实体预算）、强化扩散渲染（多重网格 `paint`、GPU 3D 扩散、体积双向阴影）、低端设备性能榨取（Hi-Z 半分辨率 SSR、双边 SSAO、增量网格）与 Agent/CI 闭环 | 规划 V2 里程碑与下一阶段架构立项时 |
| 4 | [`deterministic-hash-spec.md`](deterministic-hash-spec.md) | **确定性内容哈希规范**：定义内核 64 位非密码学摘要算法、各层哈希覆盖范围、默认向后兼容混入规则，以及与 PNG 交付回执 `SHA-256` 的分工 | 校验确定性回归、对接外部回放或设计 V2 回执签名时 |
| 5 | [`agentfield-renderer-gap-analysis.md`](agentfield-renderer-gap-analysis.md) | 渲染器路线图。它的 §2 现状快照早于权威文档 §20.1 的大部分条目 | 只看方向，不看现状 |
| 按需 | [`vork-source-analysis.md`](vork-source-analysis.md) | vork 的源码分析，引用了 `reference/vork/` 的文件与行号 | 要对照 vork 时。vork 只是哲学参考，不复刻其协议、Slang 或原生运行时 |

## 约定

- **审计日志只追加**：每个落地的功能在权威文档 §20.1 加一条，带证据（哈希、像素读回、GL error），后面依次是 §20.2（未覆盖）与 §20.3（恢复顺序）。总目标在 §20.2 还有条目时视为未完成，没有证据不要改这一点。
- **引用章节时带文档名**：三份文档都有 §1、§2……，写“设计文档 §20.2”而不是只写“§20.2”。
- **脚本与测试的路径**以仓库根目录的 `package.json` 和 `AGENTS.md` 的 Commands 为准；文档里的路径改动时一起改。2026-12-03 完成独立根仓 `a3dfm` 目录标准化：拆掉原 `agentfield-min/` 套娃层，划分为 `packages/{core,wasm,runtime}`、`demo/{src,web}`、`docs/`、`scripts/{dev,check,agent}` 与 `tests/`。
- **不改 `reference/vork/`**：`vork-source-analysis.md` 引用了它的行号。
