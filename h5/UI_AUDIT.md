# UI / 主流程审计（2026-12-22，luo 试玩反馈后）

对照原版 `scripts/ui/AppView.lua`（3726 行）、`LocationPage.lua`、`EconomyPanel.lua`、
`scripts/App.lua` 回调表与 H5 `h5/src/ui/app.ts`。

## 原版结构

原版主界面三页（`state.currentPage`）：

- **MONTH 本月**：像素场景（热点：摸猫、自动贩卖机、健身房兼职入口、场景观察）、
  实时状态条、本月回应事件（选择后结算）、月末结果页、年度报告/年度计划。
- **LOCATIONS 地点**：每月 **2 次行动**（`HealthLocationEngine.ActionLimit`，失业 3 次）。
  地点含训练地点（攀岩/网球/骑行/游泳/综合体能/跑步负重/康复/徒步）、
  健康地点（LOAD 训练负荷/City Walk、RECOVERY 住处、按摩店、路边摊、医院等）、
  NPC 限定地点事件。行动真实改变数值，是玩家每月的主要能动性。
- **PROFILE 档案**：概览 / 身体 / 关系 三 tab，NPC 详情、月度记录、称号等。
- **经济面板**（EconomyPanel overlay）：自动贩卖机（每月限购 1 件，吃掉即生效）、
  商店（self_help 装备，永久增益）、消费记录。
- 其它系统：健身房兼职小游戏、父亲生病、车祸、债务、牙科、冷感、学生生涯、
  分手事件、成就/称号、教程、音效设置、多存档槽。

## H5 现状（审计时）

| 原版功能 | H5 现状 |
|---|---|
| 建角 01–04（身份/入场理由/愿望/年度计划） | ✅ 已有 |
| 月度回应事件 + 选择结算 | ✅ 已有（167 事件） |
| 月末结算报告 | ✅ 已有 |
| 年度计划（第 2 年） | ✅ 已有 |
| 24 月结局 + NPC 评语 | ✅ 已有 |
| **地点页：每月 2 次行动（训练/休息/社交/工作等）** | ❌ **缺失——玩家每月只能选事件选项，无主动安排** |
| 场景热点（摸猫/贩卖机/兼职） | ❌ 缺失（场景只有图） |
| 自动贩卖机 / 商店装备 | ❌ 缺失 |
| 关系页 | ⚠️ 只有列表，无互动 |
| 身体数据页 | ⚠️ 只有数据列表 |
| 月度记录/历史 | ❌ 缺失 |
| 健身房兼职、父亲生病、车祸、债务等大系统 | ❌ jam 精简版已裁（投票期扩充） |
| 多存档槽/音效/教程 | ❌ jam 精简版未做 |

结论：主循环骨架在，但缺了原版每月最核心的「去地点做 2 件事」的能动层，
所以玩起来像纯看事件。luo 反馈「主流程没跑通、功能不全」主要指此。

## 本次补齐（feat/jam-flow-places）

- 地点页（Places tab）：每月 2 次行动，8 个地点行动全部真效果：
  健身房训练 / 住处休息 / City Walk / 按摩店 / 路边摊 / 医院 / 加班接活 /
  找已认识的 NPC 聊聊（每人一个按钮，涨信任）。行动即时改数值并显示反馈，
  之后再选本月事件选项结算，闭环完整。
- 自动贩卖机（每月限购 1 件）+ 商店 3 件永久装备（泡沫轴/遮光眼罩/力量腰带，
  真实增益），不占行动次数（与原版一致：贩卖机是场景热点）。
- 摸猫热点（每月一次，降压力）。
- 月度记录：档案页新增本月行动记录与已购装备。
- 场景去掉 NPC 全身立绘叠加（luo 追加反馈），事件卡头像保留。
- 存档：行动状态存 `state.engineMeta` 可选字段，旧存档直接兼容，无需升版。

## 仍缺（投票期扩充，按原计划）

健身房兼职小游戏、训练地点 8 个专属事件链、NPC 地点限定事件、父亲生病/车祸/
债务/牙科等大系统、称号成就、多存档槽、音效。原因：jam 精简范围既定裁剪，
内容数据未提取；本次先补能动层闭环。

## 全量页面/子页面自查（2026-12-22 更新，luo 追加总任务）

对照 `scripts/ui/*.lua` 全部 62 个文件逐项标注。状态：✅ 已有 / 🟡 部分 / ⛔ 依赖未搬系统（不做假页面）。

| 原版文件 | 页面/子页面 | H5 现状 |
|---|---|---|
| StartPage | 开始页/菜单/存档弹窗/帮助 | ✅ 原版还原 |
| SetupView + GenderSelector + EntryReasonPanel + InitialBodyCard + LifeBackgroundEditor + LivingCostDropdown + RareTalentEntry + OccupationalConditionTags | 建角全流程 | ✅ 原版还原（含生活背景编辑、天赋抽取） |
| AppView（MONTH） | 本月页/CoverHeader/LiveStatus/事件卡 | ✅ 原版数值还原 |
| MonthlyScene | 颅内剧场热点/贴纸/旁白 | ✅ 已有 |
| LocationPage + LocationChrome + MonthlyHealthComponents + PermanentServiceComponents | 地点页/现场卡/常驻服务 | ✅ 原版还原（常驻服务次数语义待对齐） |
| EconomyPanel + SpendingComponents + MoneyDisplay | 贩卖机弹窗 | ✅ 已恢复弹窗（常驻 5 商品原版价/效果）；商店为地点页格子 🟡（分类 Tab/随机库存未搬） |
| ProfileOverview/Body/History/Components/ArchiveModel | 本人页四 tab | ✅ 原版还原 |
| ProfileTitlesSection | 称号分区 | ⛔ 称号系统未提取 |
| ProfileEffectsSection | 天赋与效果汇总 | 🟡 天赋卡已有，效果汇总未搬 |
| NpcRelationshipDetail + Presentation + PreviewRow | NPC 详情页/未知卡/关注按钮 | ✅ 本轮补齐（4 NPC，关注接事件优先） |
| NpcEventReviewModal | 重大事件回顾弹窗 | ✅ 本轮补齐（已完成事件+当时选择） |
| EndLifeModal | 归档本局确认 | ✅ 本轮补齐（设置内入口→最终报告） |
| BodyAnomalyPanel | 身体异常面板/医院入口 | ✅ 本轮补齐（身体 tab 顶部；原版医院确认弹窗费用模型不同，H5 走地点医院） |
| AnnualPlanModal + PlanActionButton | 年度计划弹窗 | ✅ 已有 |
| InGameInfoModals | 设置/帮助 7 主题 | ✅ 已有 |
| MainPageTutorial + ResultCoachMark | 新手引导 6 步/NPC 解锁引导 | ✅ 已有（兼职/活钱/手账引导 ⛔） |
| GameEntryLoadingPage | 入场加载 | ✅ 已有 |
| AutoEventNotice | 自动事件提示 | 🟡 职业小事件以月度面板呈现 |
| ForcedDecisionPage | 强制决策页 | 🟡 极端事件走月度事件卡，无独立强制页 |
| GameOverPage | 结局/最终报告 | ✅ 已有（24 月/归档/GameOver 共用） |
| Theme/GameUITheme/TextLayout/PixelIcon | 主题/排版/图标 | ✅ 色板逐值一致 |
| TrainingLocationComponents | 8 训练地点专属页 | ⛔ 训练地点链未提取 |
| GymPartTimeEntry/Panel/Games/JournalView/Components | 健身房兼职 | ⛔ 兼职系统未搬 |
| FatherIllnessView/FatherRecoveryModal | 父亲生病 | ⛔ 大系统未搬 |
| CarAccidentView | 车祸 | ⛔ 大系统未搬 |
| EarlyDebtRepaymentModal | 债务提前还款 | ⛔ 债务系统未搬 |
| AnnualMoneyReliefModal | 年度活钱救济 | ⛔ 依赖经济大系统 |
| StudentCareerView | 学生生涯页 | 🟡 学生身份/职业事件已有，专属页未搬 |
| SurgeryTransitionPage | 手术过渡页 | ⛔ 重伤手术未搬 |
| NpcBreakupPage | 分手页 | ⛔ 关系分流大系统未搬 |
| MoveOutModal / ResignationModal | 搬家/辞职弹窗 | ⛔ 生活背景变更操作未搬 |
| DebugTestPanel | 调试面板 | ⛔ 非玩家页面，不搬 |

结论：精简内容范围内可做的子页面已补齐；剩余 ⛔ 均为大系统依赖，投票期逐个系统扩充时连带页面一起搬。
