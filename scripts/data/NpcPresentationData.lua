local NpcPresentationData = {}

NpcPresentationData.Order = { "lin_wen" }

NpcPresentationData.Npcs = {
    lin_wen = {
        id = "lin_wen",
        name = "林稳",
        avatarText = "林",
        code = "NPC-001",
        subtitle = "退休物理老师 / 长期训练者",
        schedule = "周二、周五",
    },
}

function NpcPresentationData.Get(state, npcId)
    local runtime = state and state.npcProfiles and state.npcProfiles[npcId]
    local configured = NpcPresentationData.Npcs[npcId]
    if not runtime and not configured then return nil end
    runtime = runtime or {}
    configured = configured or {}
    return {
        id = npcId,
        name = runtime.name or configured.name or "未命名人物",
        avatar = runtime.avatar or configured.avatar,
        avatarText = runtime.avatarText or configured.avatarText or "人",
        code = runtime.code or configured.code or "NPC-???",
        subtitle = runtime.subtitle or configured.subtitle or "资料尚未完整归档",
        schedule = runtime.schedule or configured.schedule or "出现时间不固定",
    }
end

function NpcPresentationData.KnownIds(state)
    local result = {}
    local added = {}
    for _, npcId in ipairs(NpcPresentationData.Order) do
        if state.npcRelations and state.npcRelations[npcId] then
            table.insert(result, npcId)
            added[npcId] = true
        end
    end
    for npcId in pairs(state.npcRelations or {}) do
        if not added[npcId] and NpcPresentationData.Get(state, npcId) then
            table.insert(result, npcId)
        end
    end
    return result
end

function NpcPresentationData.LinkEntries()
    local result = {}
    for _, npcId in ipairs(NpcPresentationData.Order) do
        local npc = NpcPresentationData.Npcs[npcId]
        if npc then table.insert(result, { id = npcId, name = npc.name }) end
    end
    return result
end

return NpcPresentationData
