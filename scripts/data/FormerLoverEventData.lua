local NpcData = require("data.NpcData")

local FormerLoverEventData = {}

local function StateEffect(target, delta)
    return { type = "STATE_DELTA", target = "liveState." .. target, delta = delta }
end

local function Choice(id, text, resultText, effects)
    return {
        id = id,
        text = text,
        resultText = { resultText },
        effects = effects or {},
    }
end

local function Event(npc, stage, suffix, title, body, choices, options)
    options = options or {}
    local locations = npc.homeLocations or {}
    if #locations == 0 then locations = { "gym" } end
    return {
        id = "former_" .. npc.id .. "_" .. suffix,
        title = "《" .. title .. "》",
        body = body,
        category = "npc",
        source = "npc",
        eventCategory = "FORMER_LOVER_EVENT",
        eventNpcId = npc.id,
        eventBadge = "♟ 前任事件",
        handlingPriority = "normal",
        type = "COMMON",
        npcIds = { npc.id },
        locationIds = locations,
        priority = options.priority or 40,
        occupiesMajorSlot = false,
        canDefer = false,
        schedulerManagedPending = false,
        repeatable = true,
        formerLoverEvent = true,
        formerLoverStage = stage,
        formerLoverCooldownMonths = options.cooldownMonths or 1,
        conditions = {
            introCompleted = true,
            requiredRelationshipResult = "FORMER_LOVER",
        },
        choices = choices,
    }
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

local Events = {}

for _, npcId in ipairs(NpcData.Order) do
    local npc = NpcData.Get(npcId)
    if npc and npc.romanceAvailable == true then
        local name = npc.name
        table.insert(Events, Event(
            npc,
            "AWKWARD",
            "awkward_equipment",
            "同一台器械，两套时间表",
            name .. "刚把水杯放在你原计划使用的器械旁。\n\n"
                .. "你们同时看了一眼器械，又同时看向别处。\n\n"
                .. name .. "：“你先。”\n\n"
                .. "这句话只是在讨论器械。至少表面上是。",
            {
                Choice(
                    "former_" .. npc.id .. "_ask_sets",
                    "问还剩几组",
                    name .. "：“两组。”你们完成了一次没有附加含义的器械沟通。",
                    { StateEffect("stress", 1) }
                ),
                Choice(
                    "former_" .. npc.id .. "_let_first",
                    "让对方先用",
                    "你点了点头。双方都没有把礼貌解释成别的东西。",
                    { StateEffect("stress", -1) }
                ),
                Choice(
                    "former_" .. npc.id .. "_move_away",
                    "换到旁边训练",
                    "你换了一个区域。路线绕远了一点，关系没有重新开始。",
                    { StateEffect("energy", -1), StateEffect("stress", -2) }
                ),
            },
            { priority = 72, cooldownMonths = 3 }
        ))

        table.insert(Events, Event(
            npc,
            "SETTLED",
            "settled_greeting",
            "已经可以正常说几组了",
            name .. "正在使用你计划里的器械。\n\n"
                .. name .. "：“还剩两组。可以轮。”\n\n"
                .. "你说好。\n\n"
                .. "你们没有讨论以前，也没有假装不认识。",
            {
                Choice(
                    "former_" .. npc.id .. "_share_equipment",
                    "正常轮流使用",
                    "器械在你们之间来回使用。没有人把这理解为关系回温。",
                    { StateEffect("stress", -2) }
                ),
                Choice(
                    "former_" .. npc.id .. "_brief_greeting",
                    "简单打个招呼",
                    name .. "也打了招呼。对话停在一个刚好不尴尬的位置。",
                    { StateEffect("stress", -1) }
                ),
                Choice(
                    "former_" .. npc.id .. "_sets_only",
                    "只确认器械时间",
                    "你们只谈组数、重量和休息时间。过去没有加入这次训练。"
                ),
            },
            { priority = 46, cooldownMonths = 3 }
        ))
    end
end

local SPECIAL_LOCATION_IDS = {
    lu_si = { "tennis_court" },
    bi_yi = { "climbing_gym", "cycling_route" },
    qiao_mian = { "climbing_gym" },
    dai_quan = { "tennis_court" },
    zhen_ziran = { "cycling_route" },
}
local locationEvents = {}
for _, event in ipairs(Events) do
    local locations = SPECIAL_LOCATION_IDS[event.eventNpcId]
    if locations then
        local locationEvent = Copy(event)
        locationEvent.id = event.id .. "_location"
        locationEvent.locationIds = Copy(locations)
        locationEvent.trigger = "LOCATION_VISIT"
        locationEvent.eventType = "FORMER_LOVER"
        table.insert(locationEvents, locationEvent)
    end
end
for _, event in ipairs(locationEvents) do table.insert(Events, event) end

FormerLoverEventData.Events = Events

return FormerLoverEventData
