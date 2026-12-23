# 《活成这样子》Live Like This — 完整移植计划（2026-12-23 luo 授权）

原则：原版流程/玩法/UI 细节 1:1，内容全量；英文翻译延续 receipts/shape up 润色风格；
push/PR 只在里程碑节点；每里程碑测试全绿 + 部署预览 + 汇报；脚本提取省 token。

## 全量盘点（对照 jam 精简版）

- NPC：原版 19 人（NpcData.Order），jam 版 6 人。缺 13 人：tang_bo 唐薄、lu_si 露斯、
  hao_tiantian 浩天天、a_ruo 阿若、zhou_xu 周序、qiao_mian 乔眠、dai_quan 戴全、
  zhen_ziran 甄自然、chi_zhou 迟昼、he_zu 何足、chang_xie 长鞋、gu_huan 顾环、yue_zhen 越真。
- 事件数据文件未提取：ARuo/HaoTiantian/LuSi/TangBo/ZhouXu 专属链、NpcEventData 其余 NPC、
  VenueShort、SpecialLocation、NewSpecialLocation、RelationshipPost、FormerLover、
  LifeStatusMajor（66）、CareerMajor 全量（jam 只取 minCareerMonths≤12）、BodyEcho、
  SmallBodyAccident、InjuryCompensation、TrainingLocation、GymObservation。
- 系统未搬（UI_AUDIT ⛔）：健身房兼职、训练地点链（8 地点）、父亲生病、车祸、债务、
  牙科、重伤手术+保险、感冒、商店全量（分类 Tab/随机库存）、学生职业、失业、
  称号成就、多存档、离婚/搬家/辞职、breakup、forced decision 独立页、
  auto-event notice、稀有天赋 9 个未接效果、常驻服务行动语义、年度活钱救济、
  兼职/活钱/阿若手账/特殊场馆解锁引导、body-agent BLACK_FACE、异常明细行。
- **月份上限：原版无上限。** TwentyYearEndingService 已在原版移除
  （UnifiedState.lua:126「Removed legacy voluntary twenty-year ending state」），
  事件 expireMonth=2400。完整版解除 24 月封顶：无限月推进，直到 GameOver/归档；
  「预知后事，敬请期待」动画保留为 demo 终点兼容（COMPLETED_24 仅 demo 模式触发，
  完整版按原版结局 GameOverResult）。jam 期调参（Levi earliestMonth×0.75、
  linwen_intro 60→1、Zhou/Levi 优先级加成、月 12 固定 major event、链间隔减半）
  在完整版逐项回滚到原版数值。

## 分期（每期 = 一个里程碑：测试全绿 + 预览部署 + 汇报，push/PR 只在此节点）

1. **NPC 全量 + 事件全量提取翻译**（本期）：extract.mjs 扩到 19 NPC + 全部事件数据文件；
   修复 Lua false→true 序列化源头 bug；新字符串全量英译（receipts 风格）；
   引擎加载全部事件池（调度先沿用现有优先级链，jam 调参保留待第 2 期回滚）；
   19 NPC 头像/立绘进 assets 管线；validate/test/sim 全绿。
2. **原版节奏回滚 + 无限月**：解除 24 月封顶、回滚 jam 调参、MajorEventScheduler
   原版候选池竞争、NPC 六池调度（intro/common/story/cross/deep/final）+保底+队列、
   GameOverResult 全量结局、年度报告/计划全量。
3. **地点与训练**：HealthLocationEngine 全量（常驻服务行动语义对齐）、训练地点 8 链
   + TrainingLocationService/专属页、NPC 地点限定事件、特殊场馆解锁引导。
4. **经济全量**：商店分类/随机库存、债务系统+提前还款、年度活钱救济、保险
   （EmployeeMedicalInsurance）、失业系统。
5. **伤病全量**：重伤手术+过渡页、牙科、感冒、小事故/补偿、BodyEcho、异常诊断/恢复
   阶段、body-agent 层。
6. **人生大系统**：父亲生病、车祸、学生职业全量、CareerMajor/LifeStatusMajor 服务层、
   健身房兼职（小游戏+手账+引导）。
7. **关系后期**：breakup/FormerLover/RelationshipPost、离婚/搬家/辞职操作、
   forced decision 独立页、auto-event notice。
8. **元系统收尾**：称号成就、稀有天赋 9 效果、多存档槽、效果汇总、教程补全、
   全量验收（长局 sim + 逐页对照 UI_AUDIT 清零）。

## 已知风险

- 新事件池引入未知 effect/condition 类型：validate 必须报错清零，引擎逐个接，
  不许 no-op 假装。
- false 序列化修复后 content.ts 的 jam 期修复逻辑需复核（allowlist 保留无害，
  repeatable 判定需按真值重验）。
- 内容体积：事件 JSON + locale 预计数倍增长，JS bundle 需 code-split（既有待办）。
