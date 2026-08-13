local BodyEventData = require("data.BodyEventData")
local SmallBodyAccidentData = require("data.SmallBodyAccidentData")
local InjuryCompensationEventData = require("data.InjuryCompensationEventData")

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

Definitions.BodyEvents = BodyEventData.Events
Definitions.BodyFollowupEvents = BodyEventData.FollowupEvents
Definitions.SmallBodyAccidentEvents = SmallBodyAccidentData.Events
Definitions.InjuryCompensationEvents = InjuryCompensationEventData.Events
Definitions.WaistBlockEvent = BodyEventData.WaistBlockEvent

Definitions.ResponseEvents = {}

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

return Definitions
