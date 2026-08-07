local NpcPresentationData = require("data.NpcPresentationData")
local NpcData = require("data.NpcData")
local NpcEncounterService = require("simulation.NpcEncounterService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcEventService = require("simulation.NpcEventService")
local TrainingLocationService = require("simulation.TrainingLocationService")
local TrainingLocationEventData = require("data.TrainingLocationEventData")
local HealthLocationEngine = require("simulation.HealthLocationEngine")
local PixelIconData = require("data.PixelIconData")

local LocationPresentationData = {}

LocationPresentationData.TrainingLocations = {
    {
        id = "climbing_gym", title = "攀岩馆", icon = "╱", iconPath = PixelIconData.climbingGym,
        traits = { "上肢", "技巧", "社交" },
        npcPoolIds = { "bi_yi", "qiao_mian" },
        unlockCondition = "完成一次攀岩邀请",
    },
    {
        id = "tennis_court", title = "网球场", icon = "○", iconPath = PixelIconData.tennisCourt,
        traits = { "耐力", "反应", "社交" },
        npcPoolIds = { "lu_si", "hao_tiantian", "dai_quan" },
        unlockCondition = "认识会带你打球的人",
    },
    {
        id = "cycling_route", title = "骑行道", icon = "◇", iconPath = PixelIconData.bicycle,
        traits = { "耐力", "放空", "晒太阳" },
        npcPoolIds = { "bi_yi", "zhen_ziran" },
        unlockCondition = "接受毕仪的骑行邀请",
    },
    {
        id = "swimming_pool", title = "游泳馆", icon = "≈", iconPath = PixelIconData.swimmingPool,
        traits = { "耐力", "恢复", "潮湿" },
        npcPoolIds = { "chi_zhou", "jing_tai", "hao_tiantian", "lu_si", "tang_bo" },
        unlockCondition = "触发一次低冲击训练建议",
    },
    {
        id = "crossfit_box", title = "CrossFit Box", icon = "×",
        traits = { "爆发", "混合体能", "集体受苦" },
        npcPoolIds = { "he_zu", "levi", "kun_kun", "zhou_kai_dan" },
        unlockCondition = "完成功能性训练体验",
    },
    {
        id = "hyrox_point", title = "Hyrox 训练点", icon = "↔",
        traits = { "耐力", "力量", "不停折返" },
        npcPoolIds = { "chang_xie", "jing_tai", "hao_tiantian", "lu_si", "bi_yi" },
        unlockCondition = "接受静态的神秘运动邀请",
    },
    {
        id = "rehab_room", title = "康复训练室", icon = "＋", iconPath = PixelIconData.hospital,
        traits = { "恢复", "动作", "重新做人" },
        npcPoolIds = { "gu_huan", "tang_bo", "levi", "kun_kun", "zhou_kai_dan", "lin_wen" },
        unlockCondition = "第一次完成医院处理",
    },
    {
        id = "hiking_route", title = "徒步路线", icon = "⌃", iconPath = PixelIconData.tree,
        traits = { "耐力", "爬坡", "暂时离线" },
        npcPoolIds = { "yue_zhen", "lin_wen", "tang_bo", "jing_tai", "bi_yi" },
        unlockCondition = "在户外发现一条可以继续走的路",
    },
}

local function ToSet(items)
    local result = {}
    if type(items) ~= "table" then return result end
    for key, value in pairs(items) do
        if type(key) == "number" then
            result[value] = true
        elseif value then
            result[key] = true
        end
    end
    return result
end

local function CopyList(items)
    local result = {}
    for index, value in ipairs(items or {}) do result[index] = value end
    return result
end

local function NpcIdsFromPool(definition)
    if not definition.npcPool then return CopyList(definition.npcPoolIds) end
    local result = {}
    for _, entry in ipairs(definition.npcPool) do table.insert(result, entry.npcId) end
    return result
end

local function HasTrainingLocationContent(locationId, npcId)
    local normalEvent = TrainingLocationEventData.NormalEvents[locationId]
    if normalEvent and normalEvent.npcBonus
        and normalEvent.npcBonus.npcId == npcId then
        return true
    end
    return NpcEventService.HasConfiguredLocationContent(npcId, locationId)
end

function LocationPresentationData.ResolveNpc(state, npcId, featured)
    if not NpcData.Get(npcId) then return nil end
    local relation = state.npcStates and state.npcStates[npcId]
        or state.npcRelations and state.npcRelations[npcId]
    local profile = NpcPresentationData.Get(state, npcId)
    local awareness = relation and relation.awarenessStage
        or (ToSet(state.heardNpcIds)[npcId] and "HEARD_ABOUT" or "UNKNOWN")
    local knownAwareness = awareness == "INTRODUCED" or awareness == "FAMILIAR"
        or awareness == "TRUSTED" or awareness == "CLOSE"
    local previewState = knownAwareness and "known" or nil
    if not previewState then
        previewState = awareness == "SEEN" and "seen"
            or (awareness == "HEARD_ABOUT" and "heard" or "unknown")
    end
    local npc = NpcData.Get(npcId)
    return {
        npcId = npcId,
        state = previewState,
        featured = featured == true,
        name = previewState == "known" and profile and profile.name or nil,
        avatar = previewState == "known" and profile and profile.avatar or nil,
        avatarText = profile and profile.avatarText,
        description = previewState == "seen" and npc and npc.seenDescription
            or (previewState ~= "known" and npc and npc.unknownDescription or nil),
        temporarilyUnavailable = relation and relation.temporarilyUnavailable == true,
        permanentlyGone = relation and relation.permanentlyGone == true,
    }
end

function LocationPresentationData.ResolveNpcPreviews(state, npcIds, featuredNpcIds)
    local featured = ToSet(featuredNpcIds)
    local result = {}
    for _, npcId in ipairs(npcIds or {}) do
        local preview = LocationPresentationData.ResolveNpc(state, npcId, featured[npcId])
        if preview then table.insert(result, preview) end
    end
    return result
end

function LocationPresentationData.MonthlyNpcPreviews(state, location)
    local npcIds = location.monthlyNpcIds
    local filtered = {}
    for _, npcId in ipairs(npcIds or {}) do
        if NpcData.Get(npcId)
            and NpcEncounterService.CanAppear(state, npcId, location.trainingLocationId or "gym") then
            table.insert(filtered, npcId)
        end
    end
    return LocationPresentationData.ResolveNpcPreviews(state, filtered)
end

function LocationPresentationData.ResolveTrainingLocations(state)
    NpcRelationshipService.EnsureAll(state)
    TrainingLocationService.Ensure(state)
    local ledger = state.currentLedger or {}
    local runtimeLocations = ledger.trainingLocationEvents or {}
    local monthClosed = ledger.settlement ~= nil
        or ledger.healthLocationsAutoSettled == true
    local resolved = {}
    for _, definition in ipairs(LocationPresentationData.TrainingLocations) do
        local npcPoolIds = {}
        for _, npcId in ipairs(NpcIdsFromPool(definition)) do
            if NpcData.Get(npcId)
                and HasTrainingLocationContent(definition.id, npcId) then
                table.insert(npcPoolIds, npcId)
            end
        end
        local runtime = runtimeLocations[definition.id]
        local locationState = TrainingLocationService.GetState(state, definition.id)
        local isUnlocked = locationState and locationState.status == "UNLOCKED"
        local isConditionMet = locationState and locationState.status == "CONDITION_MET"
        local status = "locked"
        if isUnlocked then
            status = locationState and locationState.isNew and "new" or "available"
        elseif isConditionMet then
            status = "condition_met"
        end
        local entryCommitted = runtime and runtime.entryCommitted == true
        local actionId = HealthLocationEngine.ActionId(definition.id, true)
        local handledCount = HealthLocationEngine.LocationHandledCount(
            ledger, definition.id, true
        )
        local handled = handledCount >= HealthLocationEngine.ActionLimit(state)
        local pendingHere = entryCommitted
            and HealthLocationEngine.IsPendingAction(ledger, actionId)
        local hasPendingOther = ledger.pendingLocationEntry ~= nil and not pendingHere
        local actionSpent = monthClosed or hasPendingOther
            or (HealthLocationEngine.RemainingActions(state, ledger) <= 0 and not pendingHere)
        table.insert(resolved, {
            id = definition.id,
            title = definition.title,
            icon = definition.icon,
            iconPath = definition.iconPath,
            traits = CopyList(definition.traits),
            npcPoolIds = npcPoolIds,
            unlockCondition = definition.unlockCondition,
            conditionMet = isConditionMet == true,
            conditionMetAt = locationState and locationState.conditionMetAt,
            unlockedAt = locationState and locationState.unlockedAt,
            firstVisitedAt = locationState and locationState.firstVisitedAt,
            status = status,
            currentStatus = runtime
                and (runtime.npcLocationEvent or runtime.npcIntroEvent)
                and "本月有事"
                or runtime and runtime.currentStatus
                or (status == "available" and "可前往" or nil),
            trainingPlan = runtime and runtime.trainingPlan,
            event = runtime and runtime.event,
            npcIntroEvent = runtime and runtime.npcIntroEvent,
            npcIntroPrompt = runtime and runtime.npcIntroPrompt,
            npcLocationEvent = runtime and runtime.npcLocationEvent,
            npcLocationPrompt = runtime and runtime.npcLocationPrompt,
            result = runtime and runtime.result,
            handled = handled,
            handledCount = handledCount,
            entryCommitted = entryCommitted,
            actionSpent = actionSpent,
            npcPreviews = LocationPresentationData.ResolveNpcPreviews(
                state,
                npcPoolIds
            ),
        })
    end
    return resolved
end

return LocationPresentationData
