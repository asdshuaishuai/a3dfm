# 预览版 alpha：发布注意事项

> 分支 `release/alpha` 只做一件事：把 `main` 上的当前版本作为一个**预览版 alpha** 发出去。这个分支上不开发、不合并别的改动。发布由用户找时间执行；这一页是可以照着做的步骤、门禁读数、几份草稿和已知问题。
>
> 对应的源码：`main` 的 `29902a7`（Protocol 62 / Plan 66）。整理于 2026-12-11。新方向的开发在 `dev` 上进行，不进这个分支。

## 1. 定位与承诺

**给谁**：愿意读文档、自己在网页里接引擎的早期测试者。

**只承诺三件事**：

1. 用命令与轨道搭出的场景是确定性的：同样的输入在任何机器上得到同样的 tick、哈希与回执。
2. 两个后端：WebGPU 优先，WebGL2 自动降级。
3. 回执可复现：三份 SHA-256（世界、安装、计划）。

**不承诺**：建模精度（角色到不了参考图）、资产导入（没有）、帧率（核显上重场景 30–100 ms）、非 Chromium 浏览器、API 不变。

## 2. 版本号（发之前先定）

“V2”是开发阶段的代号，不是版本号，既不是 2.0 也不是 0.2。`package.json` 里现在是 `0.1.0`，仓库从未打过标签。

| 候选 | 含义 |
|---|---|
| `v0.1.0-alpha.1`（建议） | 第一次对外预发布，沿用 `package.json` 的 0.1.0 |
| `v0.2.0-alpha.1` | 把 V2 这一阶段看作第二个小版本 |

下面一律写作 `<版本号>`。

## 3. 发布物

从一次干净构建的 `demo/web/` 里取，放在一个目录（如 `dist/`）里：

| 文件 | 大小（本次构建） | 说明 |
|---|---|---|
| `engine.wasm` | 约 3.6 MB | 内核。末尾有一个名为 `license` 的自定义节，不要剥掉 |
| `runtime.js` | 约 0.4 MB | 运行时（ESM，16 个导出）。文件开头是许可注释，不要剥掉 |
| `llms.txt` | — | Agent 用的 API 规格；用仓库根目录那一份（`npm test` 守着它与规格表同步） |
| `LICENSE`、`NOTICE`、`licenses/Apache-2.0.txt` | — | 项目的 AGPL 全文、第三方声明、Apache-2.0 全文；来自构建的 `demo/web/` |
| `SHA256SUMS` | — | 上面每个文件的 SHA-256 |

构建与校验和：

```sh
npm run check && npm test          # 0 警告；MoonBit 197 / 197；Node 314 / 314；末尾把发布物写进 demo/web/
mkdir -p dist && cp demo/web/engine.wasm demo/web/runtime.js demo/web/LICENSE demo/web/NOTICE llms.txt dist/ \
  && mkdir -p dist/licenses && cp demo/web/licenses/Apache-2.0.txt dist/licenses/
(cd dist && sha256sum engine.wasm runtime.js llms.txt LICENSE NOTICE licenses/Apache-2.0.txt > SHA256SUMS)
```

**写清楚发布物是从哪次构建来的**。工具链没有钉版本：`moon` 总是装最新的，不同版本编出的 `engine.wasm` 字节可能不同（哈希与像素应当一致），`NOTICE` 也随版本变。所以发布说明里记下 `moon --version` 与 `node -v`（整理这一页时本机是 `moon 0.1.20261207`、Node `v22.23.3`）。

可选：把整个 `demo/web/` 打成一个 zip 作为“展厅快照”。注意展厅站点跟着 `main` 走，会比标签新；**发布物以标签那次构建为准**。

## 4. 发之前的检查单

按顺序，每项做完打勾。

1. **定版本号**（第 2 节）。
2. **确认要发的提交**，工作区干净，在这个提交上跑 `npm run check && npm test`。
3. **两个环境的门禁**（第 5 节）：`wgsl`、`compare`、`physics`。
4. **非 Chromium 冒烟**：启动 `npm run dev`，在 Firefox 或 Safari 里打开 `http://127.0.0.1:4173/`，看三件事——顶栏的胶囊显示“WebGPU · GPU 优先”或“WebGL2 · GPU 降级”、画面出来了、换一章不报错。把结果写进发布说明；跑不了就写明“只验证过 Chrome / Edge”。
5. **写发布说明**：用第 9 节的草稿，补上版本号与第 4 步实际验证过的浏览器。
6. **构建发布物并做校验和**（第 3 节）。
7. **打标签并推送**（标签的推送不会触发站点部署）：

   ```sh
   git tag -a <版本号> <提交> -m "a3dfm <版本号>: preview alpha (Protocol 62 / Plan 66)"
   git push origin <版本号>
   ```

8. **建 GitHub Release，先存草稿**，检查后再发布：

   ```sh
   gh release create <版本号> dist/* --title "a3dfm <版本号>（预览版 alpha）" \
     --notes-file notes.md --verify-tag --prerelease --draft
   ```

9. **发布后读回**（第 11 节）。

## 5. 门禁命令与应当看到的读数

需要开发服务器（`npm run dev`）与验证浏览器。读数是 2026-12-11 在 `6e41bd3` 的构建上记的，之后的提交只动了文档与页面的外壳（引擎、着色器、页面脚本没动）。

```sh
npm run check && npm test                               # 0 警告；MoonBit 197 / 197；Node 314 / 314
node scripts/check/browser.mjs software                 # SwiftShader，DevTools 端口 9333
CDP_URL=http://127.0.0.1:9333 node scripts/check/gpu.mjs wgsl       # 11 个着色器模块编译通过
CDP_URL=http://127.0.0.1:9333 node scripts/check/gpu.mjs compare    # 十三章全 match；repeat and order 52 / 52
CDP_URL=http://127.0.0.1:9333 node scripts/check/gpu.mjs physics    # 94 × 2 = 188 项全过
node scripts/check/budget.mjs                           # 十三章：78 / 128 个网格，37 / 64 张贴图，7 872 512 / 8 388 608 字节
node scripts/check/browser.mjs hardware                 # 有真机时：端口 9334，同样三条
```

`compare` 打印的像素摘要应当与下表相同（页面档位，每格是 WebGL2 / WebGPU 之外分开写的四个值）：

| 章节 | SwiftShader WebGL2 | SwiftShader WebGPU | 真机 WebGL2 | 真机 WebGPU |
|---|---|---|---|---|
| `studio` | `4bcf1e4e089c6a10` | `cd2aa4dedc6ea8c4` | `c454f4b18b9b5e09` | `730c48d2782926ee` |
| `lens` | `3f68701986e24201` | `45ebbf96204d3eb8` | `1433b3a07d8fe654` | `dc88eed6d24357f6` |
| `forge` | `5de591a087bd03c8` | `3befb6ad7c0919a9` | `e9afdcd2c316aad6` | `de1755f0faa1a2da` |
| `gallery` | `16e6599e65244260` | `6b63579c7c714252` | `ec10a382d9bb0e56` | `2930ddb04e71b2e0` |
| `orrery` | `bd93aadf22e2c96b` | `320559e4fc68ec80` | `719a8156da6158d4` | `d53eb8be3a2849b8` |
| `physics` | `736967046c5841f4` | `36547cb1df8448a3` | `e3b0a1d2e6dc496a` | `f86ff15bd0f1ebd9` |
| `atmosphere` | `da20a5793003a331` | `42a59b5fb8191f81` | `7fecad90439dd93a` | `6b8ac429a763b27b` |
| `atrium` | `e7a5832f346de545` | `34dc725f4171aa9d` | `c78b465602943a48` | `97f037852c1008f5` |
| `solar` | `0ba8ee684e86db28` | `b22bcbb50c233713` | `e18b339a35608f98`（见下） | `8046d23044c597ee` |
| `assembly` | `485f4385d263e0e5` | `7aadfdff3ffdbee7` | `26e1f8121c3d71a6` | `48df013e91d2673c` |
| `pelican` | `4f26e5823c0d3c10` | `e9d1362864fc083e` | `b23a79488e12acb2` | `0f0117adfbcf3591` |
| `blackhole` | `9644098a1c1769e6` | `690ece503201f3b8` | `0839fda6c51ed91a` | `3bc9a012e5cda2c4` |
| `watcher` | `225340dcfc1ab7c2` | `5cf84f25c6d64423` | `def78e125e103798` | `b373f20f5756edbd` |

真机上 `solar` 的 WebGL2 摘要有两个可能值：有一个像素逐帧在跳（`e18b339a35608f98` / `79194025a9d7c4d3`）。读到第二个值时重跑一遍 `compare`，工具会自己报 `1 pixel apart (a rasterization tie)`。

工具链版本不同时 `engine.wasm` 的字节会变，但这些摘要与测试数不应变；变了就先查清楚再发。

## 6. 稳定范围

alpha 期间**算稳定**的（改名或改语义时，留一个版本的兼容并在发布说明里写）：

- 规格表里十个专题中的八个：`scene`、`camera`、`light`、`material`、`mesh`、`time`、`volume`、`spacetime`（共 56 条命令）。
- `authoring` 专题（8 条）里的六条：`observeText`、`applyScene`、`patchScene`、`canonicalDigest`、`frameSize`、`worldBudget`。
- 规格表之外的核心方法：`observe`、`reset`、`transact`、`beginRevision`、`commitRevision`、`rollbackRevision`、`renderAt`、`sampleTracks`、`lint`、`checkPhysics`、`query`。
- MCP 服务器的 7 个工具。
- `runtime.js` 的 16 个导出里的 5 个接入用的：`load_agent_field`、`create_agent_field`、`create_webgpu_renderer`、`create_webgl2_renderer`、`build_render_graph`。

**不算稳定**的：协议号与计划号（会升）；`abi_constants` 与线性内存的布局；`diffusion` 专题（学习式扩散，实验性，不参与渲染）；`authoring` 专题里的 `still` 与 `rsi`；页面层的 `agentfield.*`（那是演示页的接口，不是引擎的）；`renderer.*` 的内部方法与质量杠杆；其余 11 个 `runtime.js` 导出。

查当前的规格：`engine.apiSchema()`（71 条、十个专题），或读 `llms.txt`。引擎对象上共有 110 个方法，上面没有点到的都按不稳定对待。

## 7. 已知问题（随发布说明一起发）

1. **帧率**：Intel UHD 730 核显、768×480、`final` 档，多数章节 12–40 ms；`assembly`（1536×960）72–101 ms；1080p 是 45–122 ms。页面有自动质量档。
2. **浏览器与硬件**：只验证过 Chrome（软件实现 SwiftShader 与 Intel UHD 730）。Firefox、Safari、手机 WebView、其他显卡都没验证。
3. **两个后端的差异**：`atrium`、`pelican`、`forge`、`gallery` 四章有成片的像素不同（相差超过 48 级的像素占 0.6%–3.4%）；真机上 `solar` 的 WebGL2 有一个像素在跳。
4. **没有资产导入**：网格与贴图只能在引擎里程序化生成，或逐顶点、逐像素上传（单张贴图 ≤ 1024²、2 MiB，全页 8 MiB）。
5. **角色建模**：能做出人形，到不了参考图的精度；演示里的第 13 章因此没有列入目录（`?scene=watcher` 可以打开）。
6. **上限**：128 个网格、每个 8192 顶点；64 张贴图；实体四档 64 / 256 / 1024 / 4096；轨道 128 条；帧最大 1920×1080；wasm 内存最大 128 MiB。
7. **没有输入系统与存档**：键盘、指针、手柄的事件进不了命令序列，这是定位决定的，不是缺陷。
8. **窄窗口**：960 px 以下能用，画面上的标题框在手机宽度下折行得比较碎。
9. **工具链不钉版本**：从源码构建时 `moon` 的版本会影响产物的字节与 `NOTICE`。
10. **API 会变**：见第 6 节。

## 8. 接入文档：快速开始（草稿）

下面的最小示例在两个后端上实际跑过（WebGPU，以及没有 WebGPU 时的 WebGL2 兜底）：画面中央一个橙色的球，`engine.observe()` 里 `entityCount` 是 1，`stateHashHex` 是 `5288a5ed703e8e6c`，两个后端相同。

**要什么**：一个带 WebGPU 或 WebGL2 的浏览器（验证过 Chrome / Edge）；一个静态服务器（模块脚本、`fetch` 与 wasm 不能从 `file://` 加载）。把 `engine.wasm` 与 `runtime.js` 放在同一个目录。

```html
<!doctype html>
<html lang="zh-CN">
  <head><meta charset="utf-8"><title>a3dfm 最小示例</title></head>
  <body>
    <canvas id="view" width="768" height="480" style="width:768px;height:480px"></canvas>
    <script type="module">
      import { load_agent_field, create_webgpu_renderer, create_webgl2_renderer, build_render_graph } from "./runtime.js";

      let canvas = document.querySelector("#view");
      const engine = await load_agent_field("./engine.wasm");

      // WebGPU 优先。没有 WebGPU 时它不报错、而是回一个空值；试过 WebGPU 的画布要换一张新的才能拿到 WebGL2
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

      const plan = engine.renderAt(0);
      renderer.render(plan, build_render_graph(plan));
      await renderer.finish();
      console.log(engine.observe());
    </script>
  </body>
</html>
```

接下来读什么：`llms.txt`（每条命令的参数与范围，末尾有场景模板）；仓库的 `SKILL.md`（让 agent 经 MCP 操作引擎的工作流）；README 的功能列表与边界说明。

两个常见的坑：

- **WebGPU 失败不抛异常**：`create_webgpu_renderer` 在拿不到适配器或画布上下文时回空值，并且那张画布多半拿不到 WebGL2 上下文，所以兜底要换一张新画布（示例里就是这么做的）。
- **帧由三步组成**：`engine.renderAt(tick)` 给出计划，`build_render_graph(plan)` 给出通道图，`renderer.render(plan, graph)` 提交；量时间或截图之前先 `await renderer.finish()`。

## 9. 发布说明（草稿）

> ## a3dfm `<版本号>`（预览版 alpha）
>
> a3dfm（Agent Operate 3D with Moon）是一套完全用 MoonBit 从零写的 3D 空间引擎，面向 AI Agent 操控：静态的内容是空间结构，动态的内容是时空结构。它运行在浏览器里（WebAssembly + WebGPU，WebGL2 自动降级），不依赖任何第三方 3D 渲染库。
>
> **这是预览版**：给愿意读文档、自己接引擎的早期测试者。API 会变，性能与兼容性没有保证。
>
> **这个版本能做什么**
> - 用类型化的命令与整数 tick 的轨道搭场景；同样的输入在任何机器上得到同样的哈希与回执。
> - 两个后端齐平的渲染：PBR、软阴影、SSAO、屏幕空间反射、体积与散点场、天光与大气、景深、抗锯齿。
> - 大世界：±2^30 单位的坐标、跟随相机的渲染原点、最多 4096 个实体。
> - 骨骼蒙皮（骨骼就是实体，姿态由轨道驱动）、程序化建模与烘焙、扩散填色。
> - Agent 工具链：紧凑观察、批量场景协议、MCP 服务器、受控改进循环、参考图对比。
>
> **已知问题**：（把第 7 节贴进来）
>
> **怎么接进网页**：（把第 8 节贴进来）
>
> **怎么反馈**：（把第 10 节贴进来）
>
> **许可**：GNU AGPL v3（仅 v3）。发布物含 MoonBit 标准库（Apache-2.0）与 MoonBit 编译器运行时的声明，见 `NOTICE`。对应源代码：<仓库地址>/tree/<提交>。

## 10. 反馈模板（草稿）

发布前在仓库的 issue 里建三个模板（`.github/ISSUE_TEMPLATE/`）。

**报缺陷**，请附：

- 浏览器与版本、操作系统、显卡（演示页左下角的适配器信息，或 `renderer.adapterInfo`）；
- 最小复现：`applyScene` 的 `ops` JSON，或一段场景文件（`export default (engine) => { … }`）；
- 回执 JSON（`engine.canonicalDigest()` 与 `observe()` 的哈希部分）；
- 期望与实际，截图或一段录屏。

**提场景或建模问题**，请附：参考图、场景文件、在哪个距离（全身 / 半身 / 脸）看不不对。

**问用法**：先看 `llms.txt` 与 `SKILL.md`，再问。

## 11. 发布之后

1. 下载发布物，`sha256sum -c SHA256SUMS`。
2. 把下载回来的 `engine.wasm` 与 `runtime.js` 放进第 8 节的最小示例，在浏览器里打开，看到橙色的球、状态哈希是 `5288a5ed703e8e6c`。
3. 打开展厅站点：页脚的「源代码」指向发布的那次提交，「许可全文」「第三方软件声明」能打开，`/LICENSE`、`/NOTICE`、`/licenses/Apache-2.0.txt` 都在。
4. 在一页纸文档（`docs/agentfield-status-and-plan.md`）里把“阿尔法”一项改成已发布，写上版本号与日期；这一处改动走 `main`。
5. 如果这个分支上改了版本号或别的文件，发布后把它合回 `main` 与 `dev`。

## 12. 风险与不做的事

- **发布物与站点可能不是同一次构建**：站点由 GitHub Actions 每次推送 `main` 时重新构建发布；发布物建议在本地从同一次提交构建。两边哈希与像素应当一致，字节不必一致。
- **回退**：GitHub Release 可以删掉或改成草稿；站点跟着 `main`，回退站点就是把 `main` 退回上一个提交再推送。
- **不在发布物里放的东西**：`demo/web/demo.js` 是演示页的打包（带页面层），不是引擎的入口；`_build/` 是中间产物。
- **这个分支上不做的事**：新方向的开发、依赖升级、重构。它们都在 `dev` 上。
