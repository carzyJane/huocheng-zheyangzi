local UnifiedState = require("core.UnifiedState")

local MonthlyScene = {}

local ASSET_ROOT = "image/ui/scene/"

local OBSERVATIONS = {
    character = {
        neutral = "[ 本人观察 ]<br>身体仍可训练。是否应该训练，系统不代为决定。",
        tired = "[ 本人观察 ]<br>你今天坐得比练得久。身体正在等待工作结束的正式通知。",
        waist_pain = "[ 本人观察 ]<br>腰部仍在提交意见。该意见不具备自动否决权。",
        empty = "[ 本人观察 ]<br>你已经有一段时间没有稳定出现。凳子对此表示理解。",
    },
    equipment = {
        default = "[ 场馆观察 ]<br>器械保持可用。你计划练腿，器械暂未收到执行记录。",
        with_items = "[ 场馆观察 ]<br>林岚今天用过这组器械。附近留下了一些训练痕迹。",
    },
    window = {
        sunny = "[ 环境观察 ]<br>天气允许出门。生活是否允许，仍需另行确认。",
        overcast = "[ 环境观察 ]<br>季节正在推进。训练计划推进得相对克制。",
        rainy = "[ 环境观察 ]<br>今天下雨。训练计划和出门意愿同步受潮。",
        night = "[ 环境观察 ]<br>城市已经下班。实验室没有。",
    },
}

local DEFAULT_NARRATIONS = {
    "论文没有进展。肩部成果已通过肉眼评审。",
    "本月仍在运行。窗外对此提供了有限照明。",
    "生活占用了大部分前台。训练继续在后台等待。",
    "场馆保持开放。本人是否出现仍由现实决定。",
}

MonthlyScene.TutorialSteps = {
    {
        hotspot = "character",
        title = "观察本人",
        body = "人物姿态会反映疲劳、身体意见和近期训练状态。",
    },
    {
        hotspot = "equipment",
        title = "观察器械",
        body = "器械与周边物件会留下训练、场馆和人物活动的痕迹。",
    },
    {
        hotspot = "window",
        title = "观察窗外",
        body = "天气、昼夜和季节会提示这个月的生活环境。",
    },
}

local function HasFact(ledger, fact)
    return ledger and ledger.facts and (ledger.facts[fact] or 0) > 0
end

local function LatestVisits(state)
    local ledger = state.currentLedger
    if ledger and ledger.training then
        return ledger.training.actualVisits or ledger.training.gymVisits or 0
    end
    local latest = state.history and state.history[#state.history]
    if latest and latest.training then
        return latest.training.actualVisits or latest.training.gymVisits or 0
    end
    return nil
end

local function ConsecutiveAbsentMonths(state)
    local count = 0
    for index = #(state.history or {}), 1, -1 do
        local training = state.history[index].training
        local visits = training and (training.actualVisits or training.gymVisits) or 0
        if visits > 0 then break end
        count = count + 1
    end
    return count
end

local function ResolveCharacter(state)
    local live = UnifiedState.Ensure(state)
    if next(state.activeAnomalies) then
        return "waist_pain", "character-waist-pain.png"
    end
    if ConsecutiveAbsentMonths(state) >= 2 then
        return "empty", "character-empty.png"
    end
    if live.stress >= 60 or live.energy < 40 or live.health < 50 then
        return "tired", "character-tired.png"
    end
    return "neutral", "character-neutral.png"
end

local function ResolveEquipment(state)
    local visits = LatestVisits(state)
    local relation = state.npcRelations and state.npcRelations.lin_lan
    if (visits and visits > 0) or (relation and relation.monthsSinceLastSeen == 0) then
        return "with_items", "equipment-with-items.png"
    end
    return "default", "equipment-default.png"
end

local function ResolveWindow(month)
    if month == 12 or month <= 2 then
        return "night", "window-night.png"
    elseif month == 3 or month == 6 or month == 9 then
        return "rainy", "window-rainy.png"
    elseif month == 10 or month == 11 then
        return "overcast", "window-overcast.png"
    end
    return "sunny", "window-sunny.png"
end

function MonthlyScene.Resolve(state)
    local characterVariant, characterAsset = ResolveCharacter(state)
    local equipmentVariant, equipmentAsset = ResolveEquipment(state)
    local windowVariant, windowAsset = ResolveWindow(state.time.month)
    local narrationIndex = ((state.time.month - 1) % #DEFAULT_NARRATIONS) + 1
    local monthKey = string.format("year%02d-month%02d", state.time.year, state.time.month)
    local characterObservation = "[ 本人观察 ]<br>身体暂未提交正式异议。"
    local equipmentObservation = OBSERVATIONS.equipment[equipmentVariant]
    if state.currentLedger and state.currentLedger.responseEvent
        and tostring(state.currentLedger.responseEvent.id):match("^lin_wen_") then
        equipmentObservation = "[ 场馆观察 ]<br>林稳今天来过。最小的杠铃片获得了额外清洁。"
    end
    local strongest = nil
    for _, anomaly in pairs(state.activeAnomalies or {}) do
        if not strongest or anomaly.level > strongest.level then strongest = anomaly end
    end
    if strongest then
        local source = strongest.sourceEventId == "choice:train_as_planned"
            and "你曾在不适出现后继续完成原计划。"
            or "本月发生的事项仍在身体上保留记录。"
        characterObservation = string.format(
            "[ 本人观察 ]<br>%s%s。<br>来源：%s",
            strongest.part,
            UnifiedState.AbnormalPartLabel(strongest.level),
            source
        )
    end

    return {
        month = state.time.month,
        monthKey = monthKey,
        characterVariant = characterVariant,
        equipmentVariant = equipmentVariant,
        windowVariant = windowVariant,
        assets = {
            base = ASSET_ROOT .. "scene-base.png",
            character = ASSET_ROOT .. characterAsset,
            equipment = ASSET_ROOT .. equipmentAsset,
            window = ASSET_ROOT .. windowAsset,
        },
        observations = {
            defaultNarration = DEFAULT_NARRATIONS[narrationIndex],
            characterObservation = characterObservation,
            equipmentObservation = equipmentObservation,
            windowObservation = OBSERVATIONS.window[windowVariant],
        },
        observationIds = {
            character = monthKey .. "-character-" .. characterVariant,
            equipment = monthKey .. "-equipment-" .. equipmentVariant,
            window = monthKey .. "-window-" .. windowVariant,
        },
    }
end

return MonthlyScene
