local NpcPresentationData = require("data.NpcPresentationData")
local NpcData = require("data.NpcData")
local NpcEncounterService = require("simulation.NpcEncounterService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local PixelIconData = require("data.PixelIconData")

local LocationPresentationData = {}

LocationPresentationData.TrainingLocations = {
    {
        id = "gym", title = "健身房", icon = "▥", iconPath = PixelIconData.gym,
        traits = { "力量", "增肌", "三项" },
        npcPool = {
            { npcId = "lin_wen", weight = 30 },
            { npcId = "gym_unknown_01", weight = 24 },
            { npcId = "gym_unknown_02", weight = 20 },
        },
        npcPoolIds = { "lin_wen", "gym_unknown_01", "gym_unknown_02" },
        monthlyFeaturedNpcIds = { "lin_wen" },
        defaultUnlocked = true,
    },
    {
        id = "climbing_gym", title = "攀岩馆", icon = "╱", iconPath = PixelIconData.climbingGym,
        traits = { "上肢", "技巧", "社交" },
        npcPoolIds = { "climbing_unknown_01", "climbing_unknown_02", "climbing_unknown_03" },
        unlockCondition = "完成一次攀岩邀请",
    },
    {
        id = "tennis_court", title = "网球场", icon = "○", iconPath = PixelIconData.tennisCourt,
        traits = { "耐力", "反应", "社交" },
        npcPoolIds = { "tennis_unknown_01", "tennis_unknown_02", "tennis_unknown_03" },
        unlockCondition = "认识会带你打球的人",
    },
    {
        id = "cycling_route", title = "骑行道", icon = "◇", iconPath = PixelIconData.bicycle,
        traits = { "耐力", "放空", "晒太阳" },
        npcPoolIds = { "cycling_unknown_01", "cycling_unknown_02" },
        unlockCondition = "耐力达到新的阶段",
    },
    {
        id = "swimming_pool", title = "游泳馆", icon = "≈", iconPath = PixelIconData.swimmingPool,
        traits = { "耐力", "恢复", "潮湿" },
        npcPoolIds = { "swim_unknown_01", "swim_unknown_02" },
        unlockCondition = "触发低冲击训练路线",
    },
    {
        id = "strength_gym", title = "力量馆", icon = "╫", iconPath = PixelIconData.strengthGym,
        traits = { "力量", "三项", "执念" },
        npcPoolIds = { "strength_unknown_01", "strength_unknown_02", "strength_unknown_03" },
        unlockCondition = "力量训练进入稳定阶段",
    },
    {
        id = "crossfit_box", title = "CrossFit Box", icon = "×",
        traits = { "爆发", "混合体能", "集体受苦" },
        npcPoolIds = { "crossfit_unknown_01", "crossfit_unknown_02", "crossfit_unknown_03" },
        unlockCondition = "完成一次功能性训练事件",
    },
    {
        id = "hyrox_point", title = "Hyrox 训练点", icon = "↔",
        traits = { "耐力", "力量", "不停折返" },
        npcPoolIds = { "hyrox_unknown_01", "hyrox_unknown_02" },
        unlockCondition = "耐力与力量都进入稳定阶段",
    },
    {
        id = "running_track", title = "操场跑道", icon = "△",
        traits = { "耐力", "配速", "绕圈" },
        npcPoolIds = { "track_unknown_01", "track_unknown_02" },
        unlockCondition = "触发跑步路线事件",
    },
    {
        id = "rehab_room", title = "康复训练室", icon = "＋", iconPath = PixelIconData.hospital,
        traits = { "恢复", "动作", "重新做人" },
        npcPoolIds = { "rehab_unknown_01", "rehab_unknown_02" },
        unlockCondition = "完成身体异常诊断",
    },
    {
        id = "calisthenics_park", title = "街头训练区", icon = "┼", iconPath = PixelIconData.tree,
        traits = { "自重", "技巧", "围观" },
        npcPoolIds = { "calisthenics_unknown_01", "calisthenics_unknown_02" },
        unlockCondition = "触发户外训练事件",
    },
    {
        id = "hiking_route", title = "徒步路线", icon = "⌃", iconPath = PixelIconData.tree,
        traits = { "耐力", "爬坡", "暂时离线" },
        npcPoolIds = { "hiking_unknown_01", "hiking_unknown_02" },
        unlockCondition = "触发旅行或户外事件",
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

function LocationPresentationData.ResolveNpc(state, npcId, featured)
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
        table.insert(result, LocationPresentationData.ResolveNpc(state, npcId, featured[npcId]))
    end
    return result
end

function LocationPresentationData.MonthlyNpcPreviews(state, location)
    local npcIds = location.monthlyNpcIds
    local featured = location.monthlyFeaturedNpcIds
    if not npcIds and location.id == "ACTIVITY" then
        npcIds = { "lin_wen" }
        featured = { "lin_wen" }
    end
    local filtered = {}
    for _, npcId in ipairs(npcIds or {}) do
        if not NpcData.Get(npcId)
            or NpcEncounterService.CanAppear(state, npcId, location.trainingLocationId or "gym") then
            table.insert(filtered, npcId)
        end
    end
    return LocationPresentationData.ResolveNpcPreviews(state, filtered, featured or {})
end

function LocationPresentationData.ResolveTrainingLocations(state)
    NpcRelationshipService.EnsureAll(state)
    local unlocked = ToSet(state.unlockedTrainingLocations)
    local newlyUnlocked = ToSet(state.newTrainingLocationIds)
    local unavailable = ToSet(state.unavailableTrainingLocationIds)
    local conditionMet = ToSet(state.trainingLocationConditionsMet)
    local ledger = state.currentLedger or {}
    local runtimeLocations = ledger.trainingLocationEvents or {}
    local handledLocations = ledger.trainingLocationHandledIds or {}
    local resolved = {}
    for _, definition in ipairs(LocationPresentationData.TrainingLocations) do
        local npcPoolIds = NpcIdsFromPool(definition)
        local runtime = runtimeLocations[definition.id]
        local isUnlocked = definition.defaultUnlocked or unlocked[definition.id] == true
        local status = "locked"
        if isUnlocked then
            status = newlyUnlocked[definition.id] and "new" or "available"
            if unavailable[definition.id] then status = "unavailable" end
        end
        table.insert(resolved, {
            id = definition.id,
            title = definition.title,
            icon = definition.icon,
            iconPath = definition.iconPath,
            traits = CopyList(definition.traits),
            npcPoolIds = npcPoolIds,
            monthlyFeaturedNpcIds = CopyList(definition.monthlyFeaturedNpcIds),
            unlockCondition = definition.unlockCondition,
            conditionMet = conditionMet[definition.id] == true,
            status = status,
            currentStatus = runtime and runtime.npcIntroEvent and "本月有事"
                or runtime and runtime.currentStatus
                or (status == "available" and "可前往" or nil),
            expectedVisits = runtime and runtime.expectedVisits,
            trainingPlan = runtime and runtime.trainingPlan,
            event = runtime and runtime.event,
            npcIntroEvent = runtime and runtime.npcIntroEvent,
            npcIntroPrompt = runtime and runtime.npcIntroPrompt,
            result = runtime and runtime.result,
            handled = handledLocations[definition.id] == true,
            npcPreviews = LocationPresentationData.ResolveNpcPreviews(
                state,
                npcPoolIds,
                definition.monthlyFeaturedNpcIds
            ),
        })
    end
    return resolved
end

return LocationPresentationData
