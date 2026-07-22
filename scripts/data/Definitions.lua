local FirstYearContent = require("data.FirstYearContent")
local BodyEventData = require("data.BodyEventData")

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
    {
        id = "APPEAR_IN_LIFE", label = "先让它出现在生活里",
        description = "每月约 4～7 次｜成长较慢｜精力消耗低",
        hiddenWeeklyTargetRange = { 1, 1 },
    },
    {
        id = "KEEP_REGULAR", label = "尽量保持规律",
        description = "每月约 8～11 次｜成长稳定｜偶尔受生活影响",
        hiddenWeeklyTargetRange = { 2, 2 },
    },
    {
        id = "RESERVE_SPACE", label = "认真给它留出位置",
        description = "每月约 12～15 次｜成长较快｜恢复需求上升",
        hiddenWeeklyTargetRange = { 3, 3 },
    },
    {
        id = "YEAR_PRIORITY", label = "把它当成今年的重要事情",
        description = "每月约 16～19 次｜成长最快｜疲劳与冲突增加",
        hiddenWeeklyTargetRange = { 4, 5 },
    },
}

Definitions.AnnualCommitmentLabels = {}
for _, commitment in ipairs(Definitions.AnnualCommitments) do
    Definitions.AnnualCommitmentLabels[commitment.id] = commitment.label
end

Definitions.FixedEvents = {
    {
        id = "broken_sleep",
        kind = "FIXED",
        title = "睡眠连续性未达标",
        body = "你连续几天睡前仍在处理白天没有处理完的事情。事情没有因此变少。",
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
        body = "你赶在本日供餐系统停止以前吃到了东西。身体将此登记为按时吃饭。",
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
        body = "你在一个很久没有打开的夹层里找到健身卡。卡片比训练计划保存得更完整。",
        status = "已归档",
        handling = "健身房可达性略有恢复",
        conditions = {},
        facts = { "GYM_ACCESSIBLE" },
        effects = {
            { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
        },
        weight = 6,
    },
}

Definitions.BodyEvents = BodyEventData.Events
Definitions.BodyFollowupEvents = BodyEventData.FollowupEvents
Definitions.WaistBlockEvent = BodyEventData.WaistBlockEvent

Definitions.ResponseEvents = {}

for _, event in ipairs(FirstYearContent.NpcEvents) do
    table.insert(Definitions.ResponseEvents, event)
end

Definitions.AftermathEvents = {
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
        id = "WORK",
        symbol = "■",
        name = "本月负荷地点",
        baseStatus = "仍在运行",
        description = "工作、学业或照护责任在此占用时间。",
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
