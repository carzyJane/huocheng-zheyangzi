local UnifiedState = require("core.UnifiedState")
local Definitions = require("data.Definitions")
local BodyAgentService = require("simulation.BodyAgentService")
local NpcData = require("data.NpcData")
local GymObservationData = require("data.GymObservationData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local DentalConditionService = require("simulation.DentalConditionService")

local MonthlyScene = {}

local ASSET_ROOT = "image/ui/scene/"

local OBSERVATIONS = {
    character = {
        unwell = "[ 本人观察 ]<br>身体不适。身上有个地方不太对，但它暂时不肯说是哪儿。",
        sick = "[ 本人观察 ]　生病。今天不想运动，今天活着就算打卡。",
        exhausted = "[ 本人观察 ]<br>耗竭。不想练了，只想躺在床上吃精加工糖油混合物。",
        tired = "[ 本人观察 ]<br>疲惫。皮质醇已经有点爆炸。",
        neutral = "[ 本人观察 ]<br>状态一般。能练，但也不是非练不可。",
        energetic = "[ 本人观察 ]<br>状态良好。今天状态不错，完全不重。",
        empty = "[ 本人观察 ]<br>本月缺席。人没来。健身卡独自完成了本月训练。",
    },
    equipment = {
        default = "[ 场馆观察 ]<br>器械保持可用。你计划练腿，器械暂未收到执行记录。",
        with_items = "[ 场馆观察 ]<br>器械附近留下了一些训练痕迹。至少有人确实来过。",
    },
    window = {
        sunny = "[ 环境观察 ]<br>天气允许出门。生活是否允许，仍需另行确认。",
        overcast = "[ 环境观察 ]<br>季节正在推进。训练计划推进得相对克制。",
        rainy = "[ 环境观察 ]<br>今天下雨。训练计划和出门意愿同步受潮。",
        night = "[ 环境观察 ]<br>城市已经下班。本人负责的事情没有。",
    },
    cat = {
        resident = "[ 场馆观察 ]<br>一只肥黑猫躺在地上。你拍了拍旁边，它把尾巴挪开一点，给你留出一个理论上的位置。",
    },
}

local DEFAULT_NARRATIONS = {
    "本月的事情没有做完。身体已经先提交了阶段性意见。",
    "本月仍在运行。窗外对此提供了有限照明。",
    "生活占用了大部分前台。训练继续在后台等待。",
    "场馆保持开放。本人是否出现仍由现实决定。",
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

local function ResolveCharacter(state)
    local live = UnifiedState.Ensure(state)
    local ledger = state.currentLedger
    local training = ledger and ledger.training
    local trainingDecisionCompleted = training ~= nil and ledger.settlement ~= nil
    local thisMonthGymVisits = training
        and (training.actualVisits or training.gymVisits or 0)
        or nil
    local monthDecision = state.monthTrainingDecision or (ledger and ledger.monthTrainingDecision)
    if monthDecision and monthDecision.resolved and monthDecision.finalVisits == 0 then
        return "empty", "character-empty.png"
    end
    if trainingDecisionCompleted and thisMonthGymVisits == 0 then
        return "empty", "character-empty.png"
    end
    if state.activeIllness then
        return "sick", "character-waist-pain.png"
    end
    if next(state.seriousBodyInjuries or {}) then
        return "unwell", "character-unwell.png"
    end
    if next(state.activeAnomalies or {}) then
        return "unwell", "character-unwell.png"
    end

    local health = live.health
    local energy = live.energy
    local stress = live.stress
    local isExhausted = energy <= 15
        or health <= 25
        or stress >= 85
        or (health < 45 and energy < 30 and stress >= 70)
    if isExhausted then
        return "exhausted", "character-exhausted.png"
    end

    local warningCount = 0
    if health < 50 then warningCount = warningCount + 1 end
    if energy < 40 then warningCount = warningCount + 1 end
    if stress >= 60 then warningCount = warningCount + 1 end
    local isTired = energy < 30
        or health < 40
        or stress >= 75
        or warningCount >= 2
    if isTired then
        return "tired", "character-tired.png"
    end

    if health >= 70 and energy >= 60 and stress < 45 then
        return "energetic", "character-energetic.png"
    end
    return "neutral", "character-neutral.png"
end

function MonthlyScene.ResolveCharacterState(state)
    return ResolveCharacter(state)
end

local function ResolveEquipment(state)
    local visits = LatestVisits(state)
    if visits and visits > 0 then
        return "with_items", "equipment-with-items.png"
    end
    return "default", "equipment-default.png"
end

local function ReplacePlain(text, needle, replacement)
    local result = {}
    local position = 1
    while true do
        local startAt, endAt = text:find(needle, position, true)
        if not startAt then
            table.insert(result, text:sub(position))
            break
        end
        table.insert(result, text:sub(position, startAt - 1))
        table.insert(result, replacement)
        position = endAt + 1
    end
    return table.concat(result)
end

local function NpcAvailableForGymObservation(state, npcId)
    local npcState = NpcRelationshipService.GetState(state, npcId)
    return npcState ~= nil and npcState.introCompleted == true and npcState.isActive ~= false
        and not npcState.permanentlyGone and not npcState.temporarilyUnavailable
end

local function GymObservationEligible(state, entry, availabilityCache)
    availabilityCache = availabilityCache or {}
    for _, npcId in ipairs(entry and entry.npcIds or {}) do
        if availabilityCache[npcId] == nil then
            availabilityCache[npcId] = NpcAvailableForGymObservation(state, npcId)
        end
        if not availabilityCache[npcId] then return false end
    end
    return entry ~= nil
end

function MonthlyScene.GymObservationEligible(state, entry)
    return GymObservationEligible(state, entry, {})
end

function MonthlyScene.BuildGymObservationText(entry)
    local text = entry and entry.text or ""
    for _, npcId in ipairs(entry and entry.npcIds or {}) do
        local npc = NpcData.Get(npcId)
        if npc and npc.name then
            text = ReplacePlain(
                text,
                npc.name,
                '<link url="npc:' .. npcId .. '">' .. npc.name .. '</link>'
            )
        end
    end
    return "[ 场馆观察 ]<br>" .. text
end

local function ResolveGymObservation(state)
    local eligible = {}
    local availabilityCache = {}
    for _, entry in ipairs(GymObservationData.Entries) do
        if GymObservationEligible(state, entry, availabilityCache) then
            table.insert(eligible, entry)
        end
    end
    if #eligible == 0 then return nil end

    local month = state.time and (state.time.absoluteMonth or state.time.month) or 1
    local hash = month * 97
    for _, entry in ipairs(eligible) do
        for index = 1, #entry.id do
            hash = (hash * 33 + string.byte(entry.id, index)) % 10007
        end
    end
    return eligible[(hash % #eligible) + 1]
end

function MonthlyScene.ResolveGymObservation(state)
    return ResolveGymObservation(state)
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

local function EventTitle(sourceEventId)
    for _, event in ipairs(Definitions.BodyEvents or {}) do
        if event.id == sourceEventId then return event.title end
    end
    for _, event in ipairs(Definitions.BodyFollowupEvents or {}) do
        if event.id == sourceEventId then return event.title end
    end
    return sourceEventId or "未记录"
end

function MonthlyScene.Resolve(state)
    local ledger = state.currentLedger
    local characterVariant, characterAsset = ResolveCharacter(state)
    local characterExpression = BodyAgentService.GetMonthlyExpression(state)
    local equipmentVariant, equipmentAsset = ResolveEquipment(state)
    local gymObservation = ResolveGymObservation(state)
    local windowVariant, windowAsset = ResolveWindow(state.time.month)
    local narrationIndex = ((state.time.month - 1) % #DEFAULT_NARRATIONS) + 1
    local monthKey = string.format("year%02d-month%02d", state.time.year, state.time.month)
    local characterObservation = OBSERVATIONS.character[characterVariant]
    local equipmentObservation = gymObservation
        and MonthlyScene.BuildGymObservationText(gymObservation)
        or OBSERVATIONS.equipment[equipmentVariant]
    local strongest = nil
    local hasUndiagnosed = false
    local diagnosedAnomalies = {}
    for _, anomaly in pairs(state.activeAnomalies or {}) do
        if not anomaly.diagnosed then hasUndiagnosed = true end
        if anomaly.diagnosed then table.insert(diagnosedAnomalies, anomaly) end
        if not strongest or anomaly.level > strongest.level then strongest = anomaly end
    end
    if characterVariant == "unwell" and hasUndiagnosed then
        characterObservation = OBSERVATIONS.character.unwell
    elseif characterVariant == "unwell" and strongest then
        table.sort(diagnosedAnomalies, function(a, b)
            if a.level == b.level then return a.part < b.part end
            return a.level > b.level
        end)
        local lines = { "[ 本人观察 ]" }
        for _, anomaly in ipairs(diagnosedAnomalies) do
            table.insert(lines, string.format(
                "%s：Lv.%d %s。来源：%s。当前阶段预计还需 %d 个月。",
                anomaly.part,
                anomaly.level,
                UnifiedState.AbnormalPartLabel(anomaly.level),
                EventTitle(anomaly.sourceEventId),
                anomaly.remainingMonths or 1
            ))
        end
        characterObservation = table.concat(lines, "<br>")
    end
    local seriousLines = {}
    for _, injury in pairs(state.seriousBodyInjuries or {}) do
        local status = injury.status == "untreated" and "尚未治疗"
            or (injury.status == "pending_treatment" and "等待处理" or "仍在恢复")
        table.insert(seriousLines, string.format(
            "%s：严重伤病，%s%s。",
            injury.part or "相关部位",
            status,
            injury.remainingMonths and string.format("，预计还需%d个月", injury.remainingMonths) or ""
        ))
    end
    table.sort(seriousLines)
    if #seriousLines > 0 then
        characterObservation = "[ 本人观察 ]<br>" .. table.concat(seriousLines, "<br>")
    end
    local recoveryLines = {}
    for _, phase in pairs(state.bodyRecoveryPhases or {}) do
        table.insert(recoveryLines, string.format(
            "%s：已经不太疼了，仍在恢复期，剩余 %d 个月。",
            phase.part or "相关部位", phase.remainingMonths or 1
        ))
    end
    table.sort(recoveryLines)
    if #recoveryLines > 0 then
        characterObservation = characterObservation .. "<br>" .. table.concat(recoveryLines, "<br>")
    end
    if state.lastSeriousInjuryRecovery then
        characterObservation = characterObservation .. string.format(
            "<br>身体：%s的严重伤病治疗已经结束，接下来仍有一段恢复期。",
            state.lastSeriousInjuryRecovery.part or "相关部位"
        )
    end
    local frozenParts = state.lastBodyRecovery and state.lastBodyRecovery.frozenParts or {}
    if #frozenParts > 0 then
        characterObservation = characterObservation
            .. "<br>身体：这个月压力太高，伤势没有明显恢复。"
    end
    for _, change in ipairs(
        state.lastBodyRecovery and state.lastBodyRecovery.levelChanges or {}
    ) do
        if change.kind == "LEVEL_RECOVERED" then
            characterObservation = characterObservation .. string.format(
                "<br>身体：%s比上个月轻松了一些，目前为 Lv.%d。健康可恢复空间也重新打开了一部分。",
                change.part or "相关部位", change.level or 1
            )
        elseif change.kind == "RECOVERY_PHASE_STARTED" then
            characterObservation = characterObservation .. string.format(
                "<br>身体：%s已经不再明显疼痛，开始进入恢复期。健康可恢复空间不再受这处异常限制。",
                change.part or "相关部位"
            )
        end
    end
    local dentalEcho = DentalConditionService.MonthlyEcho(state)
    if dentalEcho then
        characterObservation = characterObservation .. "<br>" .. dentalEcho
    end
    if characterExpression == "BLACK_FACE" then
        characterObservation = characterObservation
            .. "<br>身体代理还在为“办公用品”评价黑脸。"
    end

    local defaultNarration = DEFAULT_NARRATIONS[narrationIndex]
    for _, event in ipairs(ledger and ledger.events or {}) do
        if event.category == "career" then
            defaultNarration = event.body
            break
        end
    end
    return {
        month = state.time.month,
        monthKey = monthKey,
        characterVariant = characterVariant,
        characterExpression = characterExpression,
        equipmentVariant = equipmentVariant,
        equipmentObservationKey = gymObservation and gymObservation.id or "default",
        windowVariant = windowVariant,
        assets = {
            base = ASSET_ROOT .. "scene-base.png",
            character = ASSET_ROOT .. characterAsset,
            equipment = ASSET_ROOT .. equipmentAsset,
            window = ASSET_ROOT .. windowAsset,
            cat = ASSET_ROOT .. "cat-fat-black.png",
        },
        observations = {
            defaultNarration = defaultNarration,
            characterObservation = characterObservation,
            equipmentObservation = equipmentObservation,
            windowObservation = OBSERVATIONS.window[windowVariant],
            catObservation = OBSERVATIONS.cat.resident,
        },
        observationIds = {
            character = monthKey .. "-character-" .. characterVariant
                .. "-" .. tostring(characterExpression or "default"),
            equipment = monthKey .. "-equipment-" .. equipmentVariant
                .. "-" .. tostring(gymObservation and gymObservation.id or "default"),
            window = monthKey .. "-window-" .. windowVariant,
            cat = monthKey .. "-cat-resident",
        },
    }
end

return MonthlyScene
