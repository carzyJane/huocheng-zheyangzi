# Live Like This — H5 UI 页面对照清单（阶段 3）

原则（luo 2026-12-22 明确）：UI 用原版美术资源与原版游戏流程，完整像素字体
（fusion-pixel woff2 原文件）；旧 h5 切片 UI（玩具流程）丢弃；像素手机壳只是
桌面/itch 外框，壳内是原版竖屏游戏；移动端隐藏壳全屏。

原版依据：`scripts/App.lua` 页面状态（StartPage → SetupView → MONTH /
PROFILE 页签，LOCATIONS 为已砍系统）、`scripts/ui/Theme.lua` 配色
（薄荷绿底 #dce7df / 深绿头 #17362f / 琥珀 accent #d69a45）、
SetupView 分节（01 身份登记 … 04 年度计划）、MonthlyScene 场景合成
（window 天气层 + character 状态层 + equipment 层）。

| H5 页面 | 原版对应 | 流程 | 原版素材 |
|---|---|---|---|
| 开始页 | ui/StartPage.lua | 封面 + 场景句 + 继续/新人生/语言切换/存档导入导出 | start-page-cover、frame-outer |
| 注册建角 | ui/SetupView.lua + GenderSelector + EntryReasonPanel | 01 身份登记（姓名/性别/身份+细分/居住 alone·shared）→ 02 入场理由（随身份）→ 03 初始愿望 → 04 年度计划（承诺档）→ 开始 | header-city、identity-card/home/person 图标、frame-panel |
| 月度主界面 | App MONTH 页 + ui/MonthlyScene.lua | 状态栏（健康/精力/压力/余额/年月）→ 场景合成 → 职业小事件提示 → 本月事件（NPC 立绘或场景）→ 选项 | scene/window-*、scene/character-*、scene/equipment-default、npc_*_fullbody/avatar、profile-icons、living-money-icon |
| 月结算报告 | MONTH_RESULT + ResultValueFormatter | 选择反馈 → 数值/金钱/训练/收支汇总 → 下一月（跨年先年度计划） | frame-panel、calendar/money/training 图标 |
| 年度计划（第 2 年） | ui/AnnualPlanModal.lua | 选新年度承诺档（引擎 nextMonth 已建计划，UI 改 commitment） | frame-panel、calendar 图标 |
| 人物/关系 | PROFILE 页 + NpcRelationshipDetail | 4 NPC 头像、阶段、信任、简介/口头禅（未认识显示 ???） | npc_*_avatar、relationship 图标 |
| 本人档案 | ProfileOverview/ProfileBody | 身体数据、异常、愿望/计划、倾向简表 | body/body-shape/strength/recovery 图标、character 状态图 |
| 结局页 | ui/GameOverPage.lua / EndLifeModal | 24 月总结或 game over、NPC 结局评语、再来一局/导出存档 | start-page-cover（压暗）、npc 头像、frame-outer |
| 存档 | SaveSystem（多槽→jam 单槽） | localStorage 单槽 + 导出/导入 JSON；存档点在月结算后/下月开始前，月中恢复重新 prepare | — |

手机壳（桌面端）：CSS 像素边框 + 刘海 + 状态栏（时间随游戏年月）+ 侧键，
窄边框压暗；深色桌面背景。≤600px 隐藏壳，游戏全屏。游戏区比例约 9:19.5，
内部滚动，itch 嵌入友好（相对路径 base './' 不变）。

语言：默认英文，zh 可切换（locales/en.json、zh.json 各 1111 条 + UI 字符串表）。
