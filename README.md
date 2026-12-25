# a3dfm — Agent Operate 3D with Moon

[![Deploy Demo to GitHub Pages](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml/badge.svg)](https://github.com/asdshuaishuai/a3dfm/actions/workflows/deploy-pages.yml)

**a3dfm** 是一套面向 AI Agent 操控、以时空结构为基础、扩散填充为核心的底层 3D 建模、渲染与设计引擎。它完全用 [MoonBit](https://www.moonbitlang.com/) 从零编写，运行在浏览器里（WebAssembly + WebGPU，WebGL2 自动降级），不依赖任何第三方 3D 渲染库。

**在线展厅：<https://asdshuaishuai.github.io/a3dfm/>**

## 背景

AI agent 要在三维空间里建模、搭场景、做设计，需要一套它能可靠操控的引擎：同样的命令在任何机器上得到同样的结果，写错了能被指出来是哪一个参数，做出来的东西带着可以复核的回执。让 agent 去写现成引擎的脚本做不到这些——名字写错会被悄悄吞掉，同一份脚本两次跑出的结果不一定相同。

a3dfm 为此从零写了引擎。它的三条根本：

- **面向 AI Agent 操控。** 每一项能力都是 agent 能靠类型化的命令、诊断和确定的重放去操控的。
- **时空结构是基础。** 静态的内容是空间结构，动态的内容是时空结构；运动是绑在实体上的轨道，按整数 tick 求值，不是逐帧挪动。
- **扩散填充是核心。** 硬表面表达不了的东西——云、烟、毛发、材质——由散布的采样点扩散成场再着色；内容在引擎里程序化生成，不靠现成资产。

## 它是什么

一个确定性的引擎，只承诺三件事：

- 用命令与轨道搭出的场景是确定性的：同样的输入在任何机器上得到同样的 tick、哈希与回执。
- 两个后端：WebGPU 优先，WebGL2 自动降级。
- 回执可复现：世界、安装、计划三份 SHA-256。

它不是游戏引擎：没有输入系统，没有存档，键盘和指针的事件进不了命令序列。

## 特性

- **纯 MoonBit 的内核与运行时。** 权威世界在 `engine.wasm` 里，状态是 Q16.16 定点数；桥接层、两个渲染器和页面层也都是 MoonBit。
- **两个后端齐平的渲染。** PBR（可选的能量守恒 BRDF）、精确的 sRGB 颜色管线、软阴影与补光阴影、屏幕空间遮蔽与反射、体积与散点场、天光与大气、景深、抗锯齿。
- **程序化建模。** 细分曲面、多边形建模与拓扑报告、雕刻笔刷、发束与布褶、UV 参数域；逐顶点的遮蔽、曲率与厚度烘焙；扩散填色。
- **时空结构。** `engine.spaceTime` 把一段史瓦西时空挂在实体上，每个像素的光线沿零测地线积分。
- **大世界。** ±2^30 单位的坐标、跟随相机的渲染原点、四档实体预算、不改画面的块级剔除。
- **确定性的时间。** 整数 tick、五类轨道、任意 tick 精确呈现与回放；需要“记住上一个 tick”的粒子走确定性的状态时间。
- **骨骼蒙皮。** 骨骼是实体，姿态由轨道驱动，绑定有校验与报告。
- **面向 agent 的接口。** 类型化的命令与规格表、结构化诊断、场景 lint、批量场景协议、确定性的 reset/step 观察环，以及一个带 MCP 服务器的插件。

## 在线展厅

十六章，每一章只用引擎已有的通用机制搭成，`?scene=<场景 ID>` 直达某一章。

| 章 | 场景 ID | 展示什么 |
| --- | --- | --- |
| 01 | `studio` | 静态构图、金属度与粗糙度的 PBR 矩阵、清漆、天空辐照度与软影 |
| 02 | `lens` | 光学纵深柱阵、相机轨道、薄透镜景深 |
| 03 | `forge` | 车削、扫掠、挤出与 SDF 建模，烘焙的遮蔽，边缘保持的扩散填色 |
| 04 | `gallery` | 移动的补光、折射的玻璃体、锥采样的屏幕空间反射、加色光幕 |
| 05 | `orrery` | 浑天仪：父子层级变换与五类确定性轨道 |
| 06 | `physics` | 声明式碰撞体、弹跳与休眠的粒子、各向异性的散点场 |
| 07 | `atmosphere` | 程序化噪声的体积云海与多次散射 |
| 08 | `atrium` | 动态水面、焦散、屏幕空间反射与晨雾 |
| 09 | `solar` | 太阳系：开普勒轨道与自转 |
| 10 | `assembly` | 机械臂自动化封装产线 |
| 11 | `pelican` | 鹈鹕骑车：引擎骨架上的蒙皮网格 |
| 12 | `blackhole` | 史瓦西时空里的黑洞 |
| 13 | `city` | 暮光港湾 · 浮光之城：一座活着的幻想港城 |
| 14 | `yggdrasil` | 黑龙尼德霍格与世界之树 |
| 15 | `rain` | 雨夜高架桥：蒙皮人物、粒子与体积场 |
| 16 | `flange` | 工业级法兰圈：全部几何与贴图程序化生成的精密件 |

## 示例

一页最小的网页。`runtime.js` 与两个 wasm 文件按下节的三种方式之一引入：

```html
<!doctype html>
<html lang="zh-CN">
  <head><meta charset="utf-8"><title>a3dfm 最小示例</title></head>
  <body>
    <canvas id="view" width="768" height="480" style="width:768px;height:480px"></canvas>
    <script type="module">
      import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "./runtime.js";

      let canvas = document.querySelector("#view");
      // 引擎有两个构建：有 WasmGC 的设备取 engine-gc.wasm，其余取 engine.wasm，加载器自己判断
      const engine = await load_agent_field("./engine-gc.wasm", "./engine.wasm");

      // WebGPU 优先。没有 WebGPU 时回一个空值；试过 WebGPU 的画布要换一张新的才能拿到 WebGL2
      let renderer = null;
      try {
        renderer = await create_webgpu_renderer(canvas);
      } catch (error) {
        /* 没有 WebGPU */
      }
      if (!renderer) {
        const fresh = canvas.cloneNode();
        canvas.replaceWith(fresh);
        canvas = fresh;
        renderer = create_webgl2_renderer(canvas);
      }
      if (!renderer) throw new Error("这个浏览器既没有 WebGPU 也没有 WebGL2");

      engine.setRenderer(renderer);
      engine.frameSize(768, 480);
      engine.reset(1);
      engine.spawn({ shape: "orb", position: [0, 0.5, 0], scale: [0.5, 0.5, 0.5], color: 0xE07030 });
      engine.camera([2.4, 1.8, 3.2], [0, 0.4, 0]);

      // 一帧是三步：renderAt 给出计划，build_render_graph 给出通道图，render 提交；量时间或截图之前先等 finish
      const plan = engine.renderAt(0);
      renderer.render(plan, build_render_graph(plan));
      await renderer.finish();
      console.log(engine.observe());
    </script>
  </body>
</html>
```

## 使用

当前版本是 `alpha.26.12.25`（预发布）。三种引入方式任选，接好以后写法一样：

- **CDN**：页面里一行 import map，指向 `https://cdn.jsdelivr.net/gh/asdshuaishuai/a3dfm@alpha.26.12.25/dist/runtime.js`，两个 wasm 从同一个目录取。
- **npm**：`npm install https://github.com/asdshuaishuai/a3dfm/releases/download/alpha.26.12.25/a3dfm-0.0.0-alpha.26.12.25.tgz`，引擎在 `node_modules/a3dfm/dist/`。包里还有一个把引擎嵌进去的单文件：`import { load_agent_field, embedded_engine_url } from "a3dfm/embedded"`，`load_agent_field(embedded_engine_url, embedded_engine_url)`，页面上不用再有 wasm 文件（[《使用说明》2.5](docs/usage.md)）。
- **给 MoonBit 工程**（只支持 wasm）：在包管理 [mooncakes.io](https://mooncakes.io/docs/#/asdshuaishuai/a3dfm/) 上依赖 `asdshuaishuai/a3dfm@0.0.0-alpha.26.12.25`。

让 agent 替你接引擎、搭场景，用 [agent 插件 `alpha.26.12.25.ver1`](https://github.com/asdshuaishuai/a3dfm/releases/tag/alpha.26.12.25.ver1)：MCP 服务器、命令行、技能与钩子。

从源码构建：需要 `.toolchain-version` 写的那一版 MoonBit 工具链与 Node 22。

```sh
npm run build     # 构建引擎（两个 wasm 构建）、运行时与展厅页面
npm run dev       # 在本机打开展厅
npm test          # 完整门禁：格式、MoonBit 测试、构建、Node 测试
```

完整的说明——怎么拿到引擎、JavaScript 接口、确定性与预算、agent 插件、性能、已知问题——在[《使用说明》](docs/usage.md)。

## 文档

- [文档总索引](docs/README.md)：每一份文档是什么、状态如何、该先读哪一份，以及全仓库统一的名词。
- [《发布说明》](docs/releases.md)：分支、版本号、怎么发一次版本，以及每一次发布的记录。
- [《引擎设计》](docs/design/engine-design.md)：设计的正本，§20 是落地的证据。
- [`llms.txt`](llms.txt)：给模型读的 API 规格，与引擎的规格表是同一份。

## 致谢

- [MoonBit](https://www.moonbitlang.com/) 及其工具链与标准库（Apache-2.0）。
- 验证用的软件：Chrome for Testing 与 SwiftShader、Firefox、这台机器上的 Intel UHD 730。
- 分发用的服务：GitHub Pages、jsDelivr、mooncakes.io。
- 设计上参考过而并不依赖的项目与论文，列在[《设计记录》](docs/design/design-record.md)与[《V2.2 开发计划》](docs/design/v2.2-dev-plan.md)里。

## 许可

GNU AGPL v3（仅 v3），见 [`LICENSE`](LICENSE)。发布物含 MoonBit 标准库（Apache-2.0）与 MoonBit 编译器运行时的声明，见 [`NOTICE`](NOTICE) 与 [`licenses/Apache-2.0.txt`](licenses/Apache-2.0.txt)。
