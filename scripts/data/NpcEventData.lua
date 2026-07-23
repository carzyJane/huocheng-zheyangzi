local NpcEventData = {}

local function LinWenChoice(id, text, trust, result, experienceId, experienceType, extraEffects)
    local effects = {
        { type = "ADD_RELATION", npcId = "lin_wen", key = "trust", value = trust },
        {
            type = "ADD_SHARED_EXPERIENCE", npcId = "lin_wen",
            value = { id = experienceId, type = experienceType or "STORY", text = result[1] },
        },
    }
    for _, effect in ipairs(extraEffects or {}) do table.insert(effects, effect) end
    return { id = id, text = text, effects = effects, resultText = result }
end

NpcEventData.Events = {
    {
        id = "lin_wen_small_plate", month = 2, title = "最小的杠铃片",
        body = "一位退休阿姨请你递一下最小的杠铃片。她训练结束后，又把它单独擦了一遍。",
        choices = {
            LinWenChoice("lin_wen_help", "帮她把片放好", 15, { "你帮她放好了杠铃片。", "她说，人最后都是输在嫌小。" }, "helped_find_small_plate"),
            LinWenChoice("lin_wen_ignore", "继续自己的训练", 2, { "你继续完成自己的训练。", "她独自把最小的片擦干净。" }, "watched_small_plate"),
        },
    },
    {
        id = "lin_wen_commands", month = 4, title = "比赛口令",
        body = "她纠正了旁边人的装片顺序，又准确说出了比赛口令。普通退休阿姨的知识范围出现了可疑扩张。",
        choices = {
            LinWenChoice("lin_wen_ask", "问她以前是否比赛", 15, { "你问了她以前的训练。", "她只回答：以前也举过一点。" }, "asked_about_competing"),
            LinWenChoice("lin_wen_no_probe", "不继续追问", 12, { "你没有追问。", "她对此表现出明显的放松。" }, "respected_commands_silence"),
        },
    },
    {
        id = "lin_wen_heavy_set", month = 6, title = "别拍我",
        body = "林稳做完一组很重的深蹲。重量太夸张，你下意识拿起手机，她看了一眼镜头：别拍我，帮我卸片。",
        choices = {
            LinWenChoice("lin_wen_no_photo", "收起手机，帮她卸片", 18, { "你收起手机，帮她卸下杠铃片。", "她第一次主动问起你的训练。" }, "respected_privacy"),
            LinWenChoice("lin_wen_photo", "还是拍下她下一组", -12, { "你还是拍了她下一组深蹲。", "她看见后没有再说什么，提前收拾东西离开了。" }, "ignored_privacy", "STORY", {
                { type = "STATE_DELTA", target = "liveState.stress", delta = 3 },
            }),
        },
    },
    {
        id = "lin_wen_record", month = 8, title = "旧成绩册",
        body = "你在旧比赛成绩中看见了林稳的名字。深蹲、卧推和硬拉后面都有全国纪录标记。",
        choices = {
            LinWenChoice("lin_wen_keep_private", "不把成绩发给别人", 18, { "你保留了这项发现。", "她说：知道就行，别把训练变成表演。" }, "protected_old_record"),
            LinWenChoice("lin_wen_share", "发给健身房群聊", -18, { "纪录很快传遍了群聊。", "此后几周，她避开了人多的时间。" }, "shared_old_record"),
        },
    },
    {
        id = "lin_wen_last_meet", month = 10, title = "更保守的开把",
        body = "林稳准备再参加一次比赛。她在两个开把重量之间犹豫，其中一个更像证明，另一个更像计划。",
        choices = {
            LinWenChoice("lin_wen_conservative", "选能稳定完成的重量", 18, { "你支持了更保守的开把。", "她拍了三下杠铃，说这次先把比赛做完。" }, "supported_conservative_opener"),
            LinWenChoice("lin_wen_prove", "纪录保持者不该保守", -8, { "你建议她证明自己仍然可以。", "她没有反驳，只把重量写回了原处。" }, "pushed_proving_opener"),
        },
    },
    {
        id = "lin_wen_key", month = 12, title = "备用钥匙",
        body = "比赛结束后，林稳把装备柜的备用钥匙放在你面前。她没有介绍这个动作的关系含义。",
        choices = {
            LinWenChoice("lin_wen_accept_key", "收下钥匙", 16, { "你收下了备用钥匙。", "你们成为了挚友。杠铃仍然不会提前下班。" }, "received_spare_key", "RELATIONSHIP", {
                { type = "SET_RELATIONSHIP_RESULT", npcId = "lin_wen", value = "挚友" },
            }),
            LinWenChoice("lin_wen_return_key", "让她自己留着", 8, { "你把钥匙推了回去。", "她说也行，下次记得帮忙搬片。" }, "returned_spare_key", "RELATIONSHIP"),
        },
    },
}

for index, event in ipairs(NpcEventData.Events) do
    event.kind = "RESPONSE"
    event.category = "npc"
    event.type = "STORY"
    event.npcIds = { "lin_wen" }
    event.locationIds = { "gym", "commercial_gym" }
    event.earliestMonth = event.month
    event.preferredMonth = event.month
    event.expireMonth = event.month + 3
    event.priority = 40
    event.canDefer = true
    event.storyStage = index
    event.conditions = {
        discoveredNpc = true,
        requiredEvents = index > 1 and { NpcEventData.Events[index - 1].id } or {},
        excludedEvents = {},
    }
    if event.id == "lin_wen_record" then event.revealedFlags = { revealedRecord = true } end
end

return NpcEventData
