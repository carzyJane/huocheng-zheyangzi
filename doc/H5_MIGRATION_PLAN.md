# H5 / itch.io 迁移蓝图

## 结论

当前项目不能直接导出为 itch.io 可运行的 HTML5 构建。项目是 UrhoX Lua 项目，`.project/settings.json` 只配置稳定版引擎资源及通用构建输出，没有 WebAssembly / Emscripten / HTML5 目标；当前 Maker 工作流的构建工具面向已绑定的 Maker 项目，不能据此假定它能产出浏览器包。

推荐先做浏览器版重写/移植，不重做游戏设计与内容。候选技术路线为 TypeScript + Vite + React（DOM/CSS UI，便于大量文本与表单）或纯 TypeScript + DOM；先用小型竖屏切片验证后再定框架。优先考虑把现有纯 Lua 模拟转换/移植为 TypeScript，保留存档和事件格式语义。

## 已有资产与复用度

- 游戏设计、事件与人物材料：约 349 个 Lua 脚本；`scripts/data/` 中有大量定义式事件数据，另外有根目录人物与系统设计 Markdown。
- 美术/UI/音频：`assets/` 约 44 MB、约 192 个常用图像/音频/字体文件（另有 Maker `.meta` 文件）。NPC 头像、立绘、场景图、像素图标、封面、字体、音乐和点击音效可以直接作为网页静态资源使用。
- 模拟核心：`scripts/simulation/`、`scripts/core/GameState.lua`、`UnifiedState.lua`、`ConditionEvaluator.lua`、`EffectExecutor.lua`、`SaveCodec.lua` 以 Lua table 和规则计算为主；其中 `MonthEngine.PrepareMonth(state)` 与 `MonthEngine.ResolveMonth(state, choiceId)` 是月度主流程候选入口。
- 明确平台耦合：`scripts/App.lua` 管理大型页面状态与 UrhoX UI；`scripts/ui/` 全部面向当前 UI 库；`SaveSystem.lua` / `UserSettings.lua` 使用引擎文件系统；`scripts/main.lua` 使用 UrhoX 启动、输入、资源和 UI API；音频模块调用引擎音频接口。以上需要重写为网页实现。
- 存档移植：现有 DTO/编码逻辑值得复用其字段约定，但文件读写、备份/恢复与多槽管理要映射到 IndexedDB（推荐）或 localStorage。考虑版本迁移、浏览器清理数据与导入/导出备份。

## 推荐分阶段

### 0. 验证与冻结范围

1. 用纯网页原型核对竖屏布局、字体加载、图片体积和触屏交互。
2. 建立内容清单：事件、人物、地点、状态字段、存档版本和关键页面。
3. 给模拟核心建立可重复的输入/输出案例，固定随机种子接口；逐模块移植时用这些案例比对原版行为。

### 1. 可玩切片

范围：开始页、角色创建、初始愿望/年度计划、首月事件与选择、月结算/报告、下一月、浏览器本地存档与继续游戏。先覆盖一条身份路线及少量 NPC/事件，UI 使用现有像素风素材。

建议先将 `GameState.CreateNew`、最小的状态规范化与存档 DTO 移到平台无关层，再移植首月所需的事件选择、选择效果和结算。需要清晰隔离 `random`，使测试与问题复现可用种子重放。

### 2. 完整模拟与内容

按模块迁移 `UnifiedState`、事件调度、条件/效果执行、职业经济、身体变化、NPC 关系、地点、伤病、年度报告和游戏结束；再导入所有身份、事件和人物内容。保留旧存档导入或提供格式迁移工具。

### 3. 体验与兼容

完成桌面/移动网页布局、触屏滚动、键盘可访问性、音量与静音设置、加载与错误恢复、保存提示、设置页、帮助/教程以及浏览器性能优化。对 44 MB 素材做按需加载、图片压缩与缓存策略评估。

### 4. itch.io 发布

Vite 生成静态 `dist/`（入口 `index.html`、JS/CSS、素材）。在 itch.io 创建 HTML 游戏项目，上传 ZIP，ZIP 根目录必须包含 `index.html`，将其设为可在浏览器中运行；配置竖屏 viewport、全屏/缩放选项、封面、截图、说明和浏览器本地存档提示。发布前检查 itch.io 对 HTML 游戏包、嵌入和全屏的当前要求。

## 架构建议

```text
src/
  domain/       # 状态、月度流程、条件/效果、模拟规则（无 DOM/浏览器 API）
  content/      # 迁移后的身份、人物、事件、地点数据
  persistence/  # IndexedDB、存档版本迁移、导入/导出
  app/          # 页面状态、路由、协调器
  ui/           # DOM/React 页面与组件
  audio/        # Web Audio/HTMLAudio 封装
public/assets/ # 迁移后的图像、字体、声音
```

## 主要风险与决策

- 全量规则与内容很多，不能把工作量等同于重新画 UI。349 个脚本中包含大量长期状态、事件依赖和旧存档兼容行为。
- Lua 数据定义不一定是无副作用的 JSON；需要脚本化提取或手工转换，优先按原有数据 schema 迁移。
- Lua 到 TypeScript 的随机数、nil/false 语义、表复制、数字/字符串转换、数组索引需要小心对齐。
- `App.lua` 与 `AppView` 协作逻辑复杂；不建议尝试把整套 UrhoX UI 自动翻译成 React。按实际玩家流程重新设计网页交互，并复用规则/文案/资产。
- 是否追求“完整内容首发”还是“先发布完整可玩的精简版”会影响周期与优先级；本计划默认先完成切片，再逐步扩充至全内容。

## 下一步

已创建独立 `h5/` 工作区与网页构建配置，完成启动页、角色创建、首月选择与结算、下月循环及浏览器本地存档的交互切片；保持 Lua 原项目不变。当前执行环境无法解析 npm registry 域名，尚未安装依赖或执行生产构建。后续在可联网环境运行 `cd h5 && npm install && npm run build`，然后以浏览器验证小屏布局、图片与存档，再根据首月切片反馈迁移正式模拟规则。
