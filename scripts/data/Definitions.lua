local FirstYearContent = require("data.FirstYearContent")

local Definitions = {}

Definitions.Wishes = {
    { id = "FEEL_BETTER", label = "想改善身体状态" },
    { id = "GET_STRONGER", label = "想变得有劲" },
    { id = "LOOK_BETTER", label = "想让自己看起来更好" },
    { id = "PROVE_CONSISTENCY", label = "想证明自己可以坚持一件事" },
    { id = "JUST_TRY", label = "暂时只是想试试看" },
}

Definitions.WishLabels = {}
for _, wish in ipairs(Definitions.Wishes) do
    Definitions.WishLabels[wish.id] = wish.label
end

Definitions.AnnualCommitments = {
    { id = "APPEAR_IN_LIFE", label = "先让它出现在生活里", hiddenWeeklyTargetRange = { 1, 1 } },
    { id = "KEEP_REGULAR", label = "尽量保持规律", hiddenWeeklyTargetRange = { 2, 2 } },
    { id = "RESERVE_SPACE", label = "认真给它留出位置", hiddenWeeklyTargetRange = { 3, 3 } },
    { id = "YEAR_PRIORITY", label = "把它当成今年的重要事情", hiddenWeeklyTargetRange = { 4, 5 } },
}

Definitions.AnnualCommitmentLabels = {}
for _, commitment in ipairs(Definitions.AnnualCommitments) do
    Definitions.AnnualCommitmentLabels[commitment.id] = commitment.label
end

Definitions.FixedEvents = {
    {
        id = "advisor_recall",
        kind = "FIXED",
        title = "组会时间完成自我调整",
        body = "导师将组会提前了两天。相关周末已自动转为工作日。",
        status = "已发生",
        handling = "无需本人参与",
        conditions = { { type = "IDENTITY_SUBTYPE", value = "GRADUATE_RESEARCHER" } },
        facts = { "HIGH_WORKLOAD", "SCHEDULE_INTERRUPTED" },
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -14 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 8 },
        },
        weight = 10,
    },
    {
        id = "experiment_repeat",
        kind = "FIXED",
        title = "实验结果未能稳定复现",
        body = "实验需要重做。肩部训练成果仍然可以稳定复现。",
        status = "已登记",
        handling = "继续观察",
        conditions = { { type = "IDENTITY_SUBTYPE", value = "GRADUATE_RESEARCHER" } },
        facts = { "MENTAL_LOAD", "LATE_WORK" },
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -10 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 6 },
        },
        weight = 9,
    },
    {
        id = "broken_sleep",
        kind = "FIXED",
        title = "睡眠连续性未达标",
        body = "你连续几天在睡前查看论文。论文没有因此变短。",
        status = "观察中",
        handling = "已纳入身体意见",
        conditions = {},
        facts = { "BROKEN_SLEEP" },
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -18 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 6 },
        },
        weight = 8,
    },
    {
        id = "canteen_schedule",
        kind = "FIXED",
        title = "进食时间发生漂移",
        body = "你在食堂停止供餐前赶到。身体将此行为登记为按时吃饭。",
        status = "已发生",
        handling = "口径暂不调整",
        conditions = {},
        facts = { "IRREGULAR_MEALS" },
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
        },
        weight = 7,
    },
    {
        id = "gym_card_found",
        kind = "FIXED",
        title = "会员身份得到确认",
        body = "你在书包夹层找到健身卡。卡片比训练计划保存得更完整。",
        status = "已归档",
        handling = "健身房可达性略有恢复",
        conditions = {},
        facts = { "GYM_ACCESSIBLE" },
        effects = {
            { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
        },
        weight = 6,
    },
    {
        id = "lab_sitting",
        kind = "FIXED",
        title = "坐姿使用时长超出建议",
        body = "你长时间保持同一姿势。腰部已提交一份不具约束力的反对意见。",
        status = "已记录",
        handling = "暂未获得处理窗口",
        conditions = {},
        facts = { "LONG_SITTING", "BODY_COMPLAINT" },
        effects = {
            { type = "STATE_DELTA", target = "liveState.health", delta = -2 },
            { type = "STATE_DELTA", target = "liveState.energy", delta = -8 },
            { type = "STATE_DELTA", target = "liveState.stress", delta = 4 },
            { type = "ABNORMAL_PART", partId = "waist", label = "腰部", level = 2, duration = 2 },
        },
        weight = 8,
    },
}

for _, event in ipairs(FirstYearContent.CareerEvents) do
    table.insert(Definitions.FixedEvents, event)
end
for _, event in ipairs(FirstYearContent.BodyEvents) do
    table.insert(Definitions.FixedEvents, event)
end

Definitions.ResponseEvents = {
    {
        id = "lin_lan_invitation",
        kind = "RESPONSE",
        title = "唯一空闲的晚上",
        body = "林岚问你今天来不来。你的腰今天也有一点不舒服。",
        conditions = {},
        decisionSignalKeys = { "MONTH_EXECUTION", "BODY_ADVICE" },
        againstBodyAdviceChoiceIds = { "train_as_planned" },
        choices = {
            {
                id = "train_as_planned",
                text = "按原计划训练",
                responseOutcome = {
                    reservedWindow = 1,
                    decidedVisit = 1,
                    decidedEffectiveSession = 1,
                    decidedSocialVisit = 1,
                },
                tags = { "training", "high_consumption", "ignore_discomfort" },
                effects = {
                    { type = "ADD_FACT", value = "IGNORED_PAIN" },
                    { type = "ADD_FACT", value = "ACCEPTED_NPC_INVITATION" },
                    { type = "ADD_TENDENCY", key = "movementRisk", value = 2 },
                    { type = "ADD_TENDENCY", key = "bodyRespect", value = -1 },
                    { type = "ADD_RELATION", npcId = "lin_lan", key = "trust", value = 1 },
                    { type = "STATE_DELTA", target = "liveState.health", delta = -2 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -16 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = 5 },
                    { type = "ABNORMAL_PART", partId = "waist", label = "腰部", level = 3, duration = 2 },
                },
            },
            {
                id = "light_activity",
                text = "只做轻量活动",
                responseOutcome = {
                    reservedWindow = 1,
                    decidedVisit = 1,
                    decidedEffectiveSession = 1,
                    decidedLightSession = 1,
                    decidedSocialVisit = 1,
                },
                tags = { "training", "light_consumption" },
                effects = {
                    { type = "ADD_FACT", value = "CHOSE_LIGHT_TRAINING" },
                    { type = "ADD_FACT", value = "ACCEPTED_NPC_INVITATION" },
                    { type = "ADD_TENDENCY", key = "bodyRespect", value = 2 },
                    { type = "ADD_RELATION", npcId = "lin_lan", key = "trust", value = 1 },
                    { type = "ADD_SHARED_EXPERIENCE", npcId = "lin_lan", value = "她知道你腰不舒服" },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -6 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                },
            },
            {
                id = "rest",
                text = "早点休息",
                responseOutcome = {
                    reservedWindow = 1,
                    decidedMissedWindow = 1,
                    decidedRest = 1,
                },
                tags = { "recovery", "rest" },
                effects = {
                    { type = "ADD_FACT", value = "CHOSE_REST" },
                    { type = "ADD_FACT", value = "MISSED_NPC_INVITATION" },
                    { type = "ADD_TENDENCY", key = "bodyRespect", value = 2 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = 12 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -8 },
                },
            },
            {
                id = "pretend_departed",
                text = "说已出发，仍在实验室",
                responseOutcome = {
                    reservedWindow = 1,
                    decidedMissedWindow = 1,
                    decidedBrokenAppointment = 1,
                },
                tags = { "work", "high_consumption", "avoidance" },
                effects = {
                    { type = "ADD_FACT", value = "MISSED_NPC_INVITATION" },
                    { type = "ADD_FACT", value = "HID_REAL_SCHEDULE" },
                    { type = "ADD_RELATION", npcId = "lin_lan", key = "trust", value = -2 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -8 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = 10 },
                },
            },
        },
    },
    {
        id = "restart_announcement",
        kind = "RESPONSE",
        title = "本月重新开始申请",
        body = "第一周的安排被打断。睡眠一般，但本月仍有少量可用窗口。",
        conditions = { { type = "MONTH_AT_LEAST", value = 2 } },
        decisionSignalKeys = { "MONTH_EXECUTION", "BODY_ADVICE" },
        againstBodyAdviceChoiceIds = {},
        choices = {
            {
                id = "keep_small_window",
                text = "保住剩余窗口",
                effects = {
                    { type = "ADD_FACT", value = "KEPT_SMALL_WINDOW" },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                },
            },
            {
                id = "restart_next_month",
                text = "下个月重新开始",
                effects = {
                    { type = "ADD_FACT", value = "POSTPONED_RESTART" },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = 5 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
                },
            },
            {
                id = "write_new_plan",
                text = "重写一份计划",
                effects = {
                    { type = "ADD_FACT", value = "CHANGED_PLAN" },
                    { type = "ADD_TENDENCY", key = "theoryReliance", value = 2 },
                },
            },
        },
    },
}

for _, event in ipairs(FirstYearContent.NpcEvents) do
    table.insert(Definitions.ResponseEvents, event)
end

Definitions.AftermathEvents = {
    {
        id = "lin_quiet_response",
        kind = "AFTERMATH",
        title = "关系观察",
        body = "你本月只和林岚见了一次。她没有问你最近为什么总是不来。",
        conditions = { { type = "FACT", value = "MISSED_NPC_INVITATION" } },
    },
    {
        id = "body_registered_rest",
        kind = "AFTERMATH",
        title = "身体反馈补充",
        body = "身体注意到你主动结束了一次计划。它暂时没有借此提出更多要求。",
        conditions = { { type = "FACT", value = "CHOSE_REST" } },
    },
    {
        id = "ordinary_training_archive",
        kind = "AFTERMATH",
        title = "训练记录补充",
        body = "其余训练未发生值得系统单独立案的事情。",
        conditions = { { type = "FACT", value = "TRAINED_REGULARLY" } },
    },
    {
        id = "no_gym_archive",
        kind = "AFTERMATH",
        title = "缺席记录",
        body = "你没有主动放弃训练。本月也没有向你提供完整的训练条件。",
        conditions = { { type = "FACT", value = "NO_GYM" } },
    },
}

Definitions.Locations = {
    {
        id = "LAB",
        symbol = "■",
        name = "实验室",
        baseStatus = "仍在运行",
        description = "论文、实验和组会在此占用时间。",
    },
    {
        id = "GYM",
        symbol = "■",
        name = "健身房",
        baseStatus = "正常营业",
        description = "长期固定地点。出现不等于完成训练。",
    },
    {
        id = "HOME",
        symbol = "■",
        name = "住处",
        baseStatus = "可用于恢复",
        description = "该功能是否被使用取决于实际睡眠。",
    },
}

return Definitions
