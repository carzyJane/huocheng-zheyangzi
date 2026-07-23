local NpcPresentationData = require("data.NpcPresentationData")

local LocationPresentationData = {}

LocationPresentationData.TrainingLocations = {
    {
        id = "gym", title = "健身房", icon = "▥",
        traits = { "力量", "增肌", "三项" },
        npcPoolIds = { "lin_wen", "gym_unknown_01", "gym_unknown_02" },
        defaultUnlocked = true,
    },
    {
        id = "climbing_gym", title = "攀岩馆", icon = "╱",
        traits = { "上肢", "技巧", "社交" },
        npcPoolIds = { "climbing_unknown_01", "climbing_unknown_02", "climbing_unknown_03" },
        unlockCondition = "完成一次攀岩邀请",
    },
    {
        id = "tennis_court", title = "网球场", icon = "○",
        traits = { "耐力", "反应", "社交" },
        npcPoolIds = { "tennis_unknown_01", "tennis_unknown_02", "tennis_unknown_03" },
        unlockCondition = "认识会带你打球的人",
    },
    {
        id = "cycling_route", title = "骑行道", icon = "◇",
        traits = { "耐力", "放空", "晒太阳" },
        npcPoolIds = { "cycling_unknown_01", "cycling_unknown_02" },
        unlockCondition = "耐力达到新的阶段",
    },
    {
        id = "swimming_pool", title = "游泳馆", icon = "≈",
        traits = { "耐力", "恢复", "潮湿" },
        npcPoolIds = { "swim_unknown_01", "swim_unknown_02" },
        unlockCondition = "触发低冲击训练路线",
    },
    {
        id = "strength_gym", title = "力量馆", icon = "╫",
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
        id = "rehab_room", title = "康复训练室", icon = "＋",
        traits = { "恢复", "动作", "重新做人" },
        npcPoolIds = { "rehab_unknown_01", "rehab_unknown_02" },
        unlockCondition = "完成身体异常诊断",
    },
    {
        id = "calisthenics_park", title = "街头训练区", icon = "┼",
        traits = { "自重", "技巧", "围观" },
        npcPoolIds = { "calisthenics_unknown_01", "calisthenics_unknown_02" },
        unlockCondition = "触发户外训练事件",
    },
    {
        id = "hiking_route", title = "徒步路线", icon = "⌃",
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

function LocationPresentationData.ResolveNpc(state, npcId, featured)
    local relation = state.npcRelations and state.npcRelations[npcId]
    local profile = NpcPresentationData.Get(state, npcId)
    local heard = ToSet(state.heardNpcIds)[npcId] == true
    local previewState = relation and profile and "known" or (heard and "heard" or "unknown")
    return {
        npcId = npcId,
        state = previewState,
        featured = featured == true,
        name = previewState == "known" and profile and profile.name or nil,
        avatar = profile and profile.avatar,
        avatarText = profile and profile.avatarText,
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
    return LocationPresentationData.ResolveNpcPreviews(state, npcIds or {}, featured or {})
end

function LocationPresentationData.ResolveTrainingLocations(state)
    local unlocked = ToSet(state.unlockedTrainingLocations)
    local newlyUnlocked = ToSet(state.newTrainingLocationIds)
    local unavailable = ToSet(state.unavailableTrainingLocationIds)
    local conditionMet = ToSet(state.trainingLocationConditionsMet)
    local resolved = {}
    for _, definition in ipairs(LocationPresentationData.TrainingLocations) do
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
            traits = CopyList(definition.traits),
            npcPoolIds = CopyList(definition.npcPoolIds),
            monthlyFeaturedNpcIds = CopyList(definition.monthlyFeaturedNpcIds),
            unlockCondition = definition.unlockCondition,
            conditionMet = conditionMet[definition.id] == true,
            status = status,
            npcPreviews = LocationPresentationData.ResolveNpcPreviews(
                state,
                definition.npcPoolIds,
                definition.monthlyFeaturedNpcIds
            ),
        })
    end
    return resolved
end

return LocationPresentationData
