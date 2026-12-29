# 文档索引

a3dfm 的文档都在 `docs/` 下，用中文写；标识符、命令与测试名保持英文。给 agent 读的两样是英文：根目录的 `AGENTS.md`（操作说明）和 `docs/engine/`（引擎参考）。每份文档标着**状态**。全仓库的叫法以最后的[名词对照表](#名词对照表)为准。

## 目录

```
docs/
├─ README.md                         本索引
├─ usage.md                          《使用说明》
├─ releases.md                       《发布说明》：流程 + 历史
├─ baselines-and-repair-workflow.md  《基准线》
├─ engine/                           《引擎参考》（英文，给 agent），七份按主题分 + 索引
└─ design/
   ├─ README.md                      设计目录的索引
   ├─ engine-design.md               《引擎设计》（正本）
   ├─ design-record.md               《设计记录》
   ├─ v2.2-dev-plan.md               《V2.2 开发计划》（当前阶段）
   ├─ v2.2-milestone-1.md             《V2.2 里程碑一开发计划》（给开发模型的工作说明）
   ├─ deterministic-hash-spec.md     《哈希规范》
   ├─ decisions.md                   《决定表》
   └─ archive/                       不再变化的文档 + 删掉的文档的记录
```

四类状态：**在用**的跟着仓库走；**过渡**的是等一件事定下就撤销的；**只追加**的只往末尾加；**只进不改**的进了 `design/archive/`。

## 先读哪一份

| 你要做什么 | 先读 | 再读 |
| --- | --- | --- |
| 了解这个项目 | 根目录的 `README.md` | 《使用说明》第 0 节（三十秒版） |
| 用引擎搭一个页面或一个工程 | [《使用说明》](usage.md) | API 规格在根目录的 `llms.txt` |
| 让 agent 替你搭场景 | 《使用说明》第 7 节 | 插件自己的 `plugin/README.md` |
| 作为 agent 改这个仓库的代码 | 根目录的 `AGENTS.md` | [《引擎参考》](engine/README.md)、[《基准线》](baselines-and-repair-workflow.md) |
| 发一个版本 | [《发布说明》](releases.md)的上半 | [《决定表》](design/decisions.md)里关于发布的行 |
| 开工 V2.2 的一个工作包，或查一条遗留去了哪 | [《V2.2 开发计划》](design/v2.2-dev-plan.md) | [《设计记录》](design/design-record.md) §17、[《决定表》](design/decisions.md) |
| 查一个机制为什么是这样、量到了什么 | [《引擎设计》](design/engine-design.md) §20.1 | [《设计记录》](design/design-record.md) §17 |

## 每份文档

| 文档 | 状态 | 它是什么 |
| --- | --- | --- |
| [`usage.md`](usage.md) | **在用**，每次发布更新 | **《使用说明》**。拿到引擎、接进网页、JavaScript 接口、确定性与预算、画面与性能、agent 插件、从源码构建、已知问题 |
| [`releases.md`](releases.md) | **在用**；历史部分**只追加** | **《发布说明》**。上半是流程：三个分支、版本号、兼容窗口、发引擎的 14 步、只发插件、旧版本去留、推到包管理、发布页写什么、核对工具。下半是历史：每一次发布一节 |
| [`baselines-and-repair-workflow.md`](baselines-and-repair-workflow.md) | **在用**，是规范 | **《基准线》**。时空结构、物理规则、运动规则、接触与碰撞四条各自的不变量与判据（`TM-`、`PH-`、`MO-`、`CC-`）；穿模按七对来判；判据表由 `plugin/lib/criteria/registry.mjs` 印出，测试比对 |
| [`design/v2.2-dev-plan.md`](design/v2.2-dev-plan.md) | **在用**，每个包落地时写回 | **《V2.2 开发计划》**。定位对计划的约束、用户定的事、V2.1 留下的 54 条的去向、参考资料逐项取舍（含渲染压缩的调研与 3DGS 两个参照的调研）、八条线的工作包（线 6 渲染压缩是本阶段最重要的方向，线 7 是异步渲染与 tick 预测）、三个里程碑的顺序、验收口径；里程碑一的执行说明在《V2.2 里程碑一开发计划》 |
| [`engine/`](engine/README.md) | **在用**（英文） | **《引擎参考》**。给 agent 的规则手册：布局与命令、硬规则与 ABI、状态与时间与物理、渲染、建模与内容、agent 接口与成本、约定与陷阱 |
| [`design/`](design/README.md) | 见设计目录的索引 | 设计与规划的全部文档：《V2.2 开发计划》《引擎设计》《设计记录》《哈希规范》《决定表》与归档 |

## 约定

- **状态如实**：一份文档不再变化时，标上状态、挪进 `design/archive/`，在两个索引里各留一行；过期到没有独立价值的直接删，在归档索引的“删掉的”表里记一行去处。
- **删之前先收**：要删或收短的文档里，没实行的内容先写进《V2.2 开发计划》第 3 节（新的遗留追加在各自的节里，带着出处与触发条件；2026-12-29 起不再用暂存文档）。
- **只追加的不改写**：《发布说明》的历史、《决定表》、《引擎设计》§20.1 只往末尾加。记录里的“当前”是写下那时的，不为后来的变动改写。
- **引用章节带文档名**：写“《引擎设计》§20.1”，不写“§20.1”。
- **文档搬家，链接同改**：移动或改名一份文档的那次改动里，指向它的链接（文档里的、`AGENTS.md` 里的、脚本与测试注释里的）全部改掉。
- **路径被代码读的文档不挪**：`usage.md` 的 §2.1 被 `scripts/dev/quickstart.mjs` 读；`baselines-and-repair-workflow.md` 被 `tests/criteria.test.mjs` 读、路径还写在 `llms.txt` 里；根目录的 `README.md` 文件名被 `moon.mod`、`.moonignore` 与 `scripts/check/native.mjs` 点名。
- **用下面的名字**：写新文档、改旧文档，都按对照表；旧文档里出现旧叫法时，不要把它带到别处。

## 名词对照表

| 旧叫法 | 现名 |
| --- | --- |
| AgentField、AgentField-min、agentfield（指项目） | a3dfm |
| `agentfield-engine-design.md`；权威文档、设计文档、设计正本、正本 | 《引擎设计》`docs/design/engine-design.md` |
| `agentfield-next-version-design.md`；下一版设计文档、下一版本设计、下一版本设计与执行计划 | 《设计记录》`docs/design/design-record.md` |
| `agentfield-v2-roadmap.md`；路线图、V2 路线图 | 《V2 路线图》`docs/design/archive/v2-roadmap.md` |
| V2.1 计划 | 《V2.1 开发计划》`docs/design/archive/v2.1-dev-plan.md` |
| 一页纸、`agentfield-status-and-plan.md` | 《决定表》`docs/design/decisions.md`；它的 V2 内容在归档的《未实行事项的暂存》`docs/design/archive/pending.md` |
| 《下一阶段开发计划》、`next-stage-plan.md`（曾在 `docs/` 下） | 《V2.2 开发计划》`docs/design/v2.2-dev-plan.md`（用户 2026-12-25 定了之后改的） |
| 规范文档、基准线文档 | 《基准线》`docs/baselines-and-repair-workflow.md` |
| 发布记录 | 《发布说明》的历史部分 |
| 《分支与发布》、`branches-and-releases.md` | 《发布说明》`docs/releases.md`（已并入它的上半） |
| 长版、`agents-long-form.md`、快照日志、`snapshot-log.md` | 已删；规则的来历与读数在《引擎设计》§20.1 |
| `graphics-math-research.md` | 已删；没建的与没关的在归档的《未实行事项的暂存》`docs/design/archive/pending.md`第 2 节；没关的七条已在《V2.2 开发计划》第 3.8 节有了去向 |
| agent 套件、套件、agent 基础设施、agent suite | agent 插件（`plugin/`） |
| `agent.mjs`、`scripts/agent/agent.mjs` | `a3dfm` 命令行（`plugin/bin/a3dfm.mjs`） |
| `core/…`、`runtime/…`、`wasm/…`、`web/…`、`runtime/app_*.mbt`（2026-12-03 之前的布局） | `packages/core/…`、`packages/runtime/…`、`packages/wasm/…`、`demo/web/…`、`demo/src/app_*.mbt` |
| 烤制、烘焙（指 `npm run bake`） | 固化（顶点的 bake 仍叫烘焙） |

**不换的**：代码里的标识符——`agentfield.*`（页面接口）、`load_agent_field`、`create_agent_field`、`agentfield.metric`（宿主导入）都是现行接口；《发布说明》的历史、《决定表》的原话、《引擎设计》§20.1 与归档文档里的旧名、旧路径、旧标签是记录；`AGENTS.md` 里“原名 `AgentField-min`”这一句更名说明。
