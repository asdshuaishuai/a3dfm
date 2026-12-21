// The criteria of the four baselines, one row each. This table is the single source: the four
// tables of docs/baselines-and-repair-workflow.md print it (npm run agent -- criteria doc), and
// tests/criteria.test.mjs fails when the two differ. A row names the tests that stand behind it
// (`node --test` by name), the physics oracle that does, or the frames of every chapter in one
// environment ({ frames }), which a real GPU's browser measures; one with none is absent until
// the mechanism and its test are written
export const STATES = ["现有", "部分", "需补", "先红", "现无", "不排"];

export const FAMILIES = [
  { code: "TM", name: "时空结构", section: "2.1", methods: "N" },
  { code: "PH", name: "物理规则", section: "2.2", methods: "N、G" },
  { code: "MO", name: "运动规则", section: "2.3", methods: "N、S" },
  { code: "CC", name: "接触与碰撞", section: "2.4", methods: "N、S、G" },
];

// `statusCell` is the fifth cell of the document's table as it reads: the state, and what
// qualifies it in brackets. `runs` is a list of [file, test name] pairs, { oracle } or
// { frames: environment }
function row(id, statement, method, tolerance, statusCell, runs = []) {
  const at = statusCell.indexOf("（");
  const status = at < 0 ? statusCell : statusCell.slice(0, at);
  const note = at < 0 ? "" : statusCell.slice(at + 1, -1);
  if (!STATES.includes(status)) throw new Error(`${id}: ${status} is not a state`);
  return { id, family: id.split("-")[0], statement, method, tolerance, status, note, statusCell, runs };
}

const TIME = "tests/time.test.mjs";
const FRAME = "tests/frame.test.mjs";
const SEEK = [TIME, "stateful colliding particles are deterministic, seek via checkpoints, respect budgets, and isolate rendering edits"];
const SEAMS = [
  [TIME, "hold and ease interpolation stay on their keys and repeat at the seam"],
  [TIME, "an oscillate track is a deterministic sine and repeats at the seam"],
  [TIME, "a rate track integrates per-second velocity and repeats at the loop seam"],
  [TIME, "a pattern track joins its last key back to the first at the loop seam"],
];
const ORBIT = [TIME, "orbit tracks follow ellipses and loop modes wrap time"];
const TEMPORAL = "tests/temporal.test.mjs";
const COST = "tests/cost.test.mjs";
// the cost model (GM-9): what a frame asks of the GPU, in units read off the plan, and what
// each unit costs on the GPU the model was calibrated on
const COST_MODEL = [
  [COST, "the cost model's statement is whole"],
  [COST, "every calibration scene builds, and its statement says what the scene asks for"],
  [COST, "the projection measures what a draw covers on screen"],
  [COST, "the table frozen in the engine is the fit of the calibration on record"],
  [COST, "the model estimates the calibration's frames within a quarter of their measured work"],
];

export const CRITERIA = [
  // 2.1 time structure
  row("TM-01", "确定性：同一串命令求值两次，三个哈希逐位相同", "N", "逐位", "现有",
    [["tests/state.test.mjs", "linear frame plans are deterministic across replay"]]),
  row("TM-02", "循环闭合：每一条 loop 轨道在 0 与长度 L 处的值相同，速度按短路径相同", "N、S", "值 1e-6，速度 1e-4", "部分（各轨道种类有，章节级只有世界树）", [ORBIT]),
  row("TM-03", "接缝连续：loop 与 pingpong 轨道在接缝两侧的一阶差分一致；噪声轨道接缝处幅度不下陷", "N", "幅度比 1 ± 0.02", "部分（接缝有测试；噪声接缝的下陷是 ANI-8，不排期）",
    [...SEAMS, ["tests/rotation.test.mjs", "a rotation's velocity is taken the short way round"]]),
  row("TM-04", "出生 tick 的纯函数性：在任意两个「当前 tick」读同一个粒子，出发位姿相同", "N", "逐位", "需补（本批只验过诺伦的水）"),
  row("TM-05", "求值可重入：在同一个世界上原地求值两次，等于在副本上求值", "N", "逐位", "不排（ANI-3）"),
  row("TM-06", "根实体的框架：根实体上的任何轨道都不得抹掉作者的朝向，除非显式声明要替换", "N", "逐位", "先红（ANI-11）"),
  row("TM-07", "轨道 id 的冲突可见：占用一个已经有轨道的 id 必须是显式的替换，并在观察里留下标记或诊断", "N", "无静默替换", "先红（ANI-11）"),
  row("TM-08", "seek 一致：向前步进、从 checkpoint 回退、从头重算，三路的仿真摘要相同", "N", "逐位", "现有", [SEEK]),
  row("TM-09", "预算：超过单次步数上限返回 AF206 且 tick 不动；`warmSimulation` 分片后最终到达目标 tick", "N", "逐条", "现有",
    [SEEK, ["tests/scatter.test.mjs", "a field that carries is state time: the plan says so, a jump beyond one call's budget is warmed in slices, and a seek lands on the same bits"]]),
  row("TM-10", "帧无关：锚与渲染原点只平移结果", "N", "1e-3", "现有",
    [[FRAME, "a scene a million units away plans and picks exactly as the same scene somewhere else outside the box"], [FRAME, "a jet and its field plan exactly the same a million units away, with the anchor where the scene stands"]]),
  row("TM-11", "页面纯度：一章用一份固定的动作脚本做两次 `gym` 回放，哈希序列逐位相同", "S", "逐位", "需补（新章节起；`gym` 能力已有，脚本没有）"),
  // a chapter's frame is held twice: by the cost model's estimate of it, which needs no GPU,
  // and by what was measured on a real one, which needs that environment's browser
  row("TM-12", "成本不退化：每章一帧的工作量——成本模型在标定过的 GPU 上的估计，以及真机上量到的（原样、相对同一会话里最轻的帧各比一次，都超才算超）——和每个新 tick 的计划耗时，分别不超过记录值的 1.10 倍与 1.25 倍", "N、G", "10%（计划耗时 25%）", "现有（成本模型 GM-9，2026-12-19；真机帧的预算要有该环境的浏览器，否则读作需要浏览器）",
    [...COST_MODEL,
     [COST, "every chapter's frame stays inside its recorded budget by the cost model's estimate"],
     [COST, "a new tick of every chapter is planned inside its recorded budget"],
     { frames: "hardware" }, { frames: "vulkan" }]),
  // the declared render history (next-version design §17.49): a frame may keep something of
  // the frames before it only through it, and what it keeps is a pure function of the film
  row("TM-13", "跨帧历史是声明的：同一序列画两遍帧逐字节相同，一部片子的首帧不取决于之前放过什么，seek 之后重来，关着逐字节不变；运动的东西上历史被邻域包络夹住，拖影不过一个着色纹素，暗缝不糊", "N、G", "逐位；17 帧后离全分辨率帧不比首帧远；拖影 ≤ 2 px，暗缝保住 75% 以上", "现有",
    [[TEMPORAL, "the history starts over on an installation, a size or a seek, and grows on a held tick"],
     [TEMPORAL, "whether a film starts over is settled before its first frame is sampled, so a first frame never depends on what stood before it"],
     { oracle: "temporalRest" }, { oracle: "temporalConverge" }, { oracle: "temporalReplay" }, { oracle: "temporalReset" }, { oracle: "temporalOff" }, { oracle: "temporalMotion" }]),

  // 2.2 physics
  row("PH-01", "抛体的位置与时间对照闭式解，重力取发射器声明的值", "N", "1/256", "现有",
    [["tests/frame-world.test.mjs", "particles fly from the pose the emitter was launched in, the same on the kept world as on a copy: closed form and stateful"]]),
  row("PH-02", "恢复系数：碰后与碰前的法向速度之比等于声明的 `restitution`", "N", "±0.02", "需补"),
  row("PH-03", "摩擦：切向速度乘以 (1 − 声明的 `friction`)", "N", "±0.02", "需补"),
  row("PH-04", "阻力：线性衰减对照闭式解", "N", "±0.02", "需补"),
  row("PH-05", "静止：落在水平面上 120 tick 之后位置逐位不变", "N", "逐位", "需补"),
  row("PH-06", "唤醒：支撑移走之后 2 tick 内恢复下落", "N", "2 tick", "需补"),
  row("PH-07", "移动的碰撞体：平移的碰撞体把速度交给粒子；转动的碰撞体给出接触点的表面速度", "N", "±0.02", "需补（平移：机制有，没有尺子；转动不排，余 6）"),
  row("PH-08", "不穿模：以允许的最大速度射向厚度为 τ 的板，任何一个 tick 粒子都不出现在板的另一侧", "N", "0 次", "先红"),
  row("PH-09", "穿透深度：求解之后不超过 1/256", "N", "1/256", "需补"),
  row("PH-10", "父链上的碰撞体：挂在转动父实体上的盒，粒子在它的链上世界位置反弹", "N", "1/256", "先红（PHY-4）"),
  row("PH-11", "检测与仿真一致：同一对实体，`checkPhysics` 与仿真同判", "N", "逐条一致", "先红（PHY-4）"),
  row("PH-12", "对照：关掉碰撞时粒子穿过地面", "G", "现有读数", "现有（`particleCollide`）", [{ oracle: "particleCollide" }]),
  row("PH-13", "成本不退化：每步耗时不超过记录值的 1.10 倍", "N", "10%", "需补（预算随规模自适应是 ANI-7，不排期）"),
  row("PH-14", "回放：同一 seed 的碰撞粒子序列逐位可复现", "N", "逐位", "现有", [SEEK]),

  // 2.3 motion
  row("MO-01", "连续：被求值的位姿在相邻 tick 没有跳变，位置与速度的一阶差分不超过场景声明的上限（未声明取引擎的默认上限）", "N", "按声明", "部分（轨道接缝有测试，实体级没有）", [SEAMS[0]]),
  row("MO-02", "有界：被求值的位姿落在场景声明的建模空间内——世界坐标 ±`MAX_WORLD`、锚帧 ±16、场景声明的活动范围", "N", "0 次越界", "部分（前两项现有，活动范围没有声明）",
    [[FRAME, "a track's place is written to the step a million units out, and one past the edge of the world is refused"]]),
  row("MO-03", "支撑不滑：声明为支撑的部位在支撑相内相对被支撑面的位移不超过声明的容差", "S、N", "声明容差", "现无（没有声明；`bakeIK` 有基础，页面没用）"),
  row("MO-04", "贴面：声明为贴面的部位与载体面的距离落在声明的范围内", "S", "声明范围", "部分（世界树的松鼠一处，0.11 到 0.17）",
    [[TIME, "the ash's squirrel is one mesh off the sculpting pipeline on eight bones"]]),
  row("MO-05", "跟随与不打滑：声明为滚动的轮，角速度等于线速度除以半径；声明为握持或固定的部位相对所附着的实体不动", "S、N", "±2%；1/256", "部分（鹈鹕的闭链）",
    [[TIME, "the pelican rides a closed loop: wheels matched to the road, cranks matched to the pedals, feet on the pedals"]]),
  row("MO-06", "关节限位：任何一个 tick 骨链都不出现声明范围之外的弯曲", "N", "逐 tick", "现无（B0 的未做项：只校验先后，不执行）"),
  row("MO-07", "循环闭合：周期运动在值与速度上闭合", "N", "同 TM-02、TM-03", "部分", [ORBIT]),
  row("MO-08", "入镜：动了的实体在该章镜头时间表之内", "S", "逐动作", "部分（lint 与世界树）",
    [["tests/authoring.test.mjs", "lint reports an empty, unseen, engulfing or microscopic scene"]]),
  row("MO-09", "运动报告：全章扫描，没有违反声明的滑步、穿地与跳变", "S", "0 条", "需补（`motionReport` 现有，只报穿地与贴地滑动，没有当门禁）"),
  row("MO-10", "声明可核：一条运动规范的声明可校验（范围合法、互不矛盾）并进快照哈希；声明是结构，检查是它在 tick 上的求值", "N", "逐条", "现无（没有声明机制）"),

  // 2.4 contact and collision, by the standard's clauses
  row("CC-01", "标准 1：球与平面，法线与深度对照闭式解", "N", "1/256", "需补"),
  row("CC-02", "标准 1：球与盒，最近点，棱上与角上的法线", "N", "1/256", "需补"),
  row("CC-03", "标准 1：盒与盒（15 轴），最浅的分离轴与深度", "N", "1/256", "部分（`tests/obb.test.mjs`）",
    [["tests/obb.test.mjs", "a turned box that only meets an upright one with its corner is not in it"],
     ["tests/obb.test.mjs", "the depth of a meeting is measured along the direction that parts the two boxes least"],
     ["tests/obb.test.mjs", "a sphere meets a turned box by the box and not by the upright one around it"],
     ["tests/obb.test.mjs", "what stands in the empty corner of a turned box is not inside it"],
     ["tests/obb.test.mjs", "upright boxes read as they always did"]]),
  row("CC-04", "标准 1：接触点落在两个实体的接触面上，到两个面的距离都不超过 1/256", "N", "1/256", "现无（没有接触点）"),
  row("CC-05", "标准 1：落在盒顶的静止高度等于顶面加半径", "N", "1/256", "需补"),
  row("CC-06", "标准 1：棱上的静止，法线取棱的角平分方向，或按声明的规则滑落", "N", "1/256", "需补"),
  row("CC-07", "标准 4：斜面，滑落加速度等于 g (sin θ − μ cos θ)，g 与 μ 取场景声明的值", "N", "±0.02", "需补"),
  row("CC-08", "标准 4：反弹序列，相邻两次反弹高度之比等于恢复系数的平方", "N", "±0.02", "需补"),
  row("CC-09", "标准 3：薄壁不穿", "N", "同 PH-08", "先红"),
  row("CC-10", "标准 4：移动平台携带，粒子随平台的速度运动", "N", "±0.02", "需补"),
  row("CC-11", "标准 6：父链上的碰撞体", "N", "同 PH-10", "先红"),
  row("CC-12", "标准 2：接触记录是结构，同一条接触在同一个 tick 求值两次逐位相同，并进快照哈希", "N", "逐位", "现无（没有接触记录）"),
  row("CC-13", "标准 5：堆叠，三个盒子 600 tick 位置逐位不变、不抖", "N", "逐位", "不排（刚体求解：开发计划 §10.4「本阶段不做」、GAME-2）"),
  row("CC-14", "标准 4：推动，A 推 B，B 沿接触法线运动、不穿透", "N", "1/256", "不排（同上）"),
  row("CC-15", "标准 5：承载，支撑移除之后下落", "N", "同 PH-06", "不排（同上）"),
  row("CC-16", "标准 3：脚、爪、身体与地面、枝不穿透，按求值位姿判断", "S", "0.01", "现无（ANI-5：碰撞体按绑定姿态）"),
  row("CC-17", "标准 5：支撑相至少有一个接触点，没有长期悬空", "S", "逐支撑相", "现无"),
  row("CC-18", "标准 3：角色之间、角色与道具不相交，`checkPhysics` 的重叠为 0", "S", "0 条", "需补"),
  row("CC-19", "视觉接地：接触处的遮蔽与阴影读数高于非接触处", "G", "两个后端、两个环境", "现无"),
  row("CC-20", "标准 3：肢体互穿，同一具骨架的肢体之间不相交", "N、S", "0 条", "现无（B0 的未做项：肢体互穿检查未做）"),
  row("CC-21", "标准 3：蒙皮后的表面在求值位姿上不穿模，绑定姿态与每一个采样的 tick 上，皮肤顶点都不进入声明了碰撞的实体", "S", "ε", "现无（ANI-5）"),
  row("CC-22", "标准 3：网格与网格，没有碰撞体的两个网格三角形互不相交", "S", "0 对", "现无（`lint` 没有这把尺子）"),
  row("CC-23", "标准 3：全程扫描，在一段运动的全部 tick 上（不是一个采样），声明过的一对都不互相穿透", "S", "0 个 tick", "现无"),
];

// the register only grows: every criterion is added here with the commit that added it, and
// one that is retired, relaxed or given a new baseline is written here again with why
export const HISTORY = [
  ...CRITERIA.map((criterion) => criterion.id === "TM-13"
    ? { id: criterion.id, at: "2026-12-17", commit: "1f93cb4", change: "added", reason: "the declared render history landed (next-version design §17.49): its replay, its reset and off again are a criterion of the time-structure baseline" }
    : {
      id: criterion.id,
      at: "2026-12-16",
      commit: null,
      change: "added",
      reason: "added with the register itself, on the third edition of the baselines document (F0)",
    }),
  // the second entry of TM-12: the cost model landed (GM-9), and a row that only recorded
  // became a budget
  {
    id: "TM-12",
    at: "2026-12-19",
    commit: "0d5aee7",
    change: "rebaselined",
    reason: "the cost model landed: every chapter's frame is held by its estimate on the calibrated GPU and by what a real one measured, and a new tick's plan by a fixed load's measure, each to a tenth over what was recorded of it, where the row only asked for a record",
  },
];

export function byId(id) {
  return CRITERIA.find((criterion) => criterion.id === id);
}

// the criteria a call names: by id, by family prefix, by state, or all of them
export function select({ ids = [], prefix, status, all = false } = {}) {
  if (all) return [...CRITERIA];
  return CRITERIA.filter((criterion) =>
    ids.includes(criterion.id) ||
    (prefix && criterion.id.startsWith(prefix)) ||
    (status && criterion.status === status));
}

export const escapePattern = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

// the four tables as the document prints them, with their headings
export function tables() {
  const lines = [];
  for (const family of FAMILIES) {
    lines.push(`**判据**`, "", "| 编号 | 判据 | 测法 | 容差或目标 | 状态 |", "|---|---|---|---|---|");
    for (const criterion of CRITERIA.filter((item) => item.family === family.code)) {
      lines.push(`| ${criterion.id} | ${criterion.statement} | ${criterion.method} | ${criterion.tolerance} | ${criterion.statusCell} |`);
    }
    lines.push("");
  }
  return lines.join("\n").trimEnd();
}
