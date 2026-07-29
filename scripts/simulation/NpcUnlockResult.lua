local NpcData = require("data.NpcData")

local NpcUnlockResult = {}

function NpcUnlockResult.Normalize(lines, newlyIntroducedNpcIds)
    local result = {}
    for _, npcId in ipairs(newlyIntroducedNpcIds or {}) do
        local npc = NpcData.Get(npcId)
        table.insert(result, "已解锁：" .. (npc and npc.name or "新人物"))
    end
    for _, line in ipairs(lines or {}) do
        local remaining = line
        for _, npcId in ipairs(newlyIntroducedNpcIds or {}) do
            local npc = NpcData.Get(npcId)
            local name = npc and npc.name or "新人物"
            for _, prefix in ipairs({ "解锁人物：" .. name, "已解锁：" .. name }) do
                if remaining:sub(1, #prefix) == prefix then
                    remaining = remaining:sub(#prefix + 1):gsub("^[。%.%s]+", "")
                    break
                end
            end
        end
        if remaining ~= "" then table.insert(result, remaining) end
    end
    return result
end

return NpcUnlockResult
